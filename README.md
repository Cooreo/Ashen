# ASHEN

ASHEN is a 2D top-down dark-fantasy action-combat and boss-rush game set in an ash-choked ruined cathedral. It features crisp pixel art, deliberate greatsword combat, parries, a gauge-powered Soul-Lance, three enemy waves, and a multi-phase boss encounter. See [GAME_DESIGN.md](GAME_DESIGN.md) for the complete game design specification.

## Controls

| Action | Input | Details |
| --- | --- | --- |
| Move | `WASD` / Arrow keys | Move at `220 px/s`. |
| Shadow Dash | `Space` | `580 px/s` burst, `0.16s` duration, `0.22s` invulnerability, `0.65s` cooldown. |
| Greatsword Combo | `Left-Click` / `J` | Three-hit combo: `15` → `20` → `32` damage. |
| Ember Parry | `Right-Click` / `Shift` / `K` | `0.18s` parry window; successful parries negate damage and grant `35` Ashen Gauge. |
| Ashen Soul-Lance | `Q` / `E` / `Middle-Click` | Requires `100` Ashen Gauge; piercing `360 px` beam for `85` true damage. |

## Repository Layout

- `game/` — Godot game project structure, including folders for assets, scenes, gameplay scripts, and shaders.
- `scripts/` — Repository-level scripts and tooling.
- `raw_assets/` — Source assets before they are integrated into the game.

## Builds & CI/CD

GitHub Actions validates the Godot 4.3 project and builds Windows x86_64 and Web exports on pushes to `main` or `arena/**` branches, pull requests to `main`, version tags (`v*`), and manual dispatches. Download the Windows executable and ZIP package from the workflow run's **Actions → Artifacts** section. Pushing a `v*` tag also publishes a GitHub Release with both Windows files.

To publish the Web build, open **Settings → Pages** and set **Source** to **GitHub Actions**. Successful builds on `main` deploy the Web preview to GitHub Pages.

To customize gameplay, enemy stats, or sprites locally, open `game/project.godot` in Godot 4.3 or newer. The export presets are in `game/export_presets.cfg`.
