#!/usr/bin/env python3
"""Slice the ASHEN chroma-key sprite sheets into normalized RGBA assets.

Dependencies: Pillow and NumPy (python -m pip install Pillow numpy).
Run from any directory with: python scripts/process_assets.py
"""

from __future__ import annotations

import argparse
import json
import re
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
MANIFEST_PATH = ROOT / "assets_manifest.json"
KEY_RGB = np.array([0, 255, 0], dtype=np.uint8)
KEY_GREEN = (0, 255, 0)
BORDER_PX = 14
FEATHER_PX = 30

# Output canvas, maximum sprite extent within that canvas, and vertical anchor.
# The output canvas remains uniform within each sheet; sequence members share a
# common scale so animation frames do not change apparent size between frames.
SHEET_LAYOUT: dict[str, tuple[int, int, str]] = {
    "01": (128, 112, "bottom"),
    "02": (128, 112, "center"),
    "03": (128, 112, "bottom"),
    "04": (128, 112, "bottom"),
    "05": (128, 112, "bottom"),
    "06": (192, 176, "bottom"),
    "07": (128, 112, "center"),
    "08": (128, 128, "center"),
    "09": (128, 112, "center"),
    "10": (64, 56, "center"),
}


def smoothstep01(values: np.ndarray) -> np.ndarray:
    """Smoothly map values clamped to [0, 1] onto [0, 1]."""
    values = np.clip(values, 0.0, 1.0)
    return values * values * (3.0 - 2.0 * values)


def apply_chroma_key(cell: Image.Image, clear_border: bool) -> Image.Image:
    """Key neon green, feather edge pixels, despill, and return RGBA."""
    rgba = np.asarray(cell.convert("RGBA"), dtype=np.uint8).copy()
    if clear_border:
        rgba[:BORDER_PX, :, 3] = 0
        rgba[-BORDER_PX:, :, 3] = 0
        rgba[:, :BORDER_PX, 3] = 0
        rgba[:, -BORDER_PX:, 3] = 0

    rgb = rgba[:, :, :3].astype(np.float32)
    red = rgb[:, :, 0]
    green = rgb[:, :, 1]
    blue = rgb[:, :, 2]
    dominance = green - np.maximum(red, blue)

    # At the requested hard-key threshold (G > 190 and dominance > 90),
    # key_strength is 1.0. A 30-level ramp below each threshold feathers
    # antialiased green edges without touching dark, muted mossy greens.
    green_score = (green - (190.0 - FEATHER_PX)) / FEATHER_PX
    dominance_score = (dominance - (90.0 - FEATHER_PX)) / FEATHER_PX
    key_strength = smoothstep01(np.minimum(green_score, dominance_score))

    original_alpha = rgba[:, :, 3].astype(np.float32) / 255.0
    alpha = np.rint(original_alpha * (1.0 - key_strength) * 255.0).astype(np.uint8)

    # Remove green spill only from partially transparent antialiased pixels.
    edge = (alpha > 0) & (alpha < 255)
    despilled_green = np.minimum(green, np.maximum(red, blue))
    rgba[:, :, 1][edge] = np.rint(despilled_green[edge]).astype(np.uint8)
    rgba[:, :, 3] = alpha
    rgba[alpha == 0, :3] = 0
    return Image.fromarray(rgba, mode="RGBA")


def alpha_crop(image: Image.Image) -> Image.Image:
    """Crop to the visible alpha bounds, rejecting empty cells."""
    alpha = np.asarray(image, dtype=np.uint8)[:, :, 3]
    ys, xs = np.nonzero(alpha > 0)
    if xs.size == 0:
        raise ValueError("Sprite cell became fully transparent during chroma-keying")
    return image.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))


def square_tile_crop(image: Image.Image) -> Image.Image:
    """Remove key spacing and make a centered square crop for a tileset cell."""
    crop = alpha_crop(image)
    width, height = crop.size
    side = max(width, height)
    square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    square.alpha_composite(crop, ((side - width) // 2, (side - height) // 2))
    return square.resize((128, 128), Image.Resampling.NEAREST)


def group_name(output_path: str) -> str:
    """Return the animation/effect group name from a sliced output filename."""
    stem = Path(output_path).stem
    return re.sub(r"_\d+$", "", stem)


def normalized_frame(
    crop: Image.Image,
    canvas_size: int,
    inner_size: int,
    anchor: str,
    common_scale: float,
) -> Image.Image:
    width, height = crop.size
    scaled_size = (max(1, round(width * common_scale)), max(1, round(height * common_scale)))
    sprite = crop.resize(scaled_size, Image.Resampling.NEAREST)
    output = Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
    x = (canvas_size - sprite.width) // 2
    if anchor == "bottom":
        margin = (canvas_size - inner_size) // 2
        y = canvas_size - margin - sprite.height
    else:
        y = (canvas_size - sprite.height) // 2
    output.alpha_composite(sprite, (x, y))
    return output


def ensure_transparent_pixel(image: Image.Image) -> Image.Image:
    """Guarantee at least one transparent pixel, even for fully opaque tile art.

    For opaque tiles, make the darkest interior texel transparent so tile edges
    remain intact and the tiny transparency sits naturally in a crack/shadow.
    """
    rgba = np.asarray(image, dtype=np.uint8).copy()
    alpha = rgba[:, :, 3]
    if np.any(alpha == 0):
        rgba[alpha == 0, :3] = 0
        return Image.fromarray(rgba, mode="RGBA")

    rgb = rgba[:, :, :3].astype(np.uint16)
    luminance = rgb[:, :, 0] * 299 + rgb[:, :, 1] * 587 + rgb[:, :, 2] * 114
    height, width = alpha.shape
    interior = np.ones((height, width), dtype=bool)
    if height > 2 and width > 2:
        interior[0, :] = interior[-1, :] = False
        interior[:, 0] = interior[:, -1] = False
    y, x = np.unravel_index(np.argmin(np.where(interior, luminance, 65535)), luminance.shape)
    rgba[y, x, :3] = 0
    rgba[y, x, 3] = 0
    return Image.fromarray(rgba, mode="RGBA")


def load_manifest() -> dict[str, Any]:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    sheets = manifest.get("sheets", [])
    if manifest.get("budget_total") != 10 or len(sheets) != 10:
        raise ValueError("Expected a 10-sheet ASHEN asset manifest")
    if manifest.get("default_resolution") != [1024, 1024]:
        raise ValueError("Expected 1024x1024 source sheets")
    for sheet in sheets:
        if len(sheet.get("slices", [])) != 16:
            raise ValueError(f"Sheet {sheet.get('id')} must contain 16 slices")
        if [item.get("index") for item in sheet["slices"]] != list(range(16)):
            raise ValueError(f"Sheet {sheet.get('id')} slices must be row-major indices 0..15")
    return manifest


def process_assets() -> list[Path]:
    manifest = load_manifest()
    written: list[Path] = []

    for sheet in manifest["sheets"]:
        sheet_id = sheet["id"]
        if sheet_id not in SHEET_LAYOUT:
            raise ValueError(f"No normalization settings for sheet {sheet_id}")
        source_path = ROOT / sheet["raw_filename"]
        if not source_path.is_file():
            raise FileNotFoundError(f"Missing source sprite sheet: {source_path}")
        with Image.open(source_path) as opened:
            source = opened.convert("RGBA")
        if source.size != (1024, 1024):
            raise ValueError(f"{source_path} must be 1024x1024, got {source.size}")

        rows = int(sheet["grid"]["rows"])
        cols = int(sheet["grid"]["cols"])
        cell_width = int(sheet["grid"]["cell_width"])
        cell_height = int(sheet["grid"]["cell_height"])
        if (rows, cols, cell_width, cell_height) != (4, 4, 256, 256):
            raise ValueError(f"Unexpected cell grid in sheet {sheet_id}")

        crops: list[tuple[dict[str, Any], Image.Image]] = []
        for item in sheet["slices"]:
            index = int(item["index"])
            row, col = divmod(index, cols)
            cell = source.crop((col * cell_width, row * cell_height,
                                (col + 1) * cell_width, (row + 1) * cell_height))
            keyed = apply_chroma_key(cell, clear_border=sheet_id != "08")
            crop = alpha_crop(keyed)
            crops.append((item, crop))

        if sheet_id == "08":
            for item, crop in crops:
                output = ensure_transparent_pixel(square_tile_crop(crop))
                destination = ROOT / item["output_path"]
                destination.parent.mkdir(parents=True, exist_ok=True)
                output.save(destination, format="PNG", optimize=True)
                written.append(destination)
            continue

        canvas_size, inner_size, anchor = SHEET_LAYOUT[sheet_id]
        grouped: dict[str, list[tuple[dict[str, Any], Image.Image]]] = {}
        for item, crop in crops:
            grouped.setdefault(group_name(item["output_path"]), []).append((item, crop))

        # Give every frame in an animation group the same scale, based on the
        # largest pose, to avoid scale jitter while keeping unrelated props/effects independent.
        scales: dict[str, float] = {}
        for name, frames in grouped.items():
            largest_extent = max(max(crop.size) for _, crop in frames)
            scales[name] = inner_size / largest_extent

        for name, frames in grouped.items():
            for item, crop in frames:
                output = normalized_frame(crop, canvas_size, inner_size, anchor, scales[name])
                output = ensure_transparent_pixel(output)
                destination = ROOT / item["output_path"]
                destination.parent.mkdir(parents=True, exist_ok=True)
                output.save(destination, format="PNG", optimize=True)
                written.append(destination)

    if len(written) != 160 or len({path.relative_to(ROOT).as_posix() for path in written}) != 160:
        raise RuntimeError(f"Expected 160 unique outputs, wrote {len(written)}")
    return written


def verify_outputs() -> int:
    manifest = load_manifest()
    output_paths = [ROOT / item["output_path"] for sheet in manifest["sheets"] for item in sheet["slices"]]
    if len(output_paths) != 160 or len(set(output_paths)) != 160:
        raise AssertionError("Manifest does not contain 160 unique output paths")

    for path in output_paths:
        if not path.is_file() or path.stat().st_size == 0:
            raise AssertionError(f"Missing or empty output: {path}")
        with Image.open(path) as opened:
            if opened.format != "PNG":
                raise AssertionError(f"Not a PNG: {path}")
            image = opened.convert("RGBA")
            rgba = np.asarray(image, dtype=np.uint8)
        if rgba.shape != (image.height, image.width, 4) or image.mode != "RGBA":
            raise AssertionError(f"Output is not RGBA: {path}")
        if not np.any(rgba[:, :, 3] == 0):
            raise AssertionError(f"Output has no fully transparent pixels: {path}")
        rgb = rgba[:, :, :3]
        leftover_key = np.all(rgb == KEY_RGB, axis=2)
        if np.any(leftover_key):
            raise AssertionError(f"Leftover #00FF00 pixels in {path}")
        green_dominance = rgb[:, :, 1].astype(np.int16) - np.maximum(
            rgb[:, :, 0].astype(np.int16), rgb[:, :, 2].astype(np.int16)
        )
        visible_key = (rgba[:, :, 3] > 0) & (rgb[:, :, 1] > 190) & (green_dominance > 90)
        if np.any(visible_key):
            raise AssertionError(f"Visible chroma-key green remains in {path}")
    return len(output_paths)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--verify-only", action="store_true", help="verify existing extracted sprites without reprocessing")
    args = parser.parse_args()
    if not args.verify_only:
        process_assets()
    count = verify_outputs()
    print(f"Verified {count} transparent RGBA PNG sprites from the ASHEN manifest.")


if __name__ == "__main__":
    main()
