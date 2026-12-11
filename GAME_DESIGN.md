# ASHEN — Game Design

## Overview

ASHEN is a 2D top-down dark-fantasy action-combat and boss-rush game set in an ash-choked, ruined cathedral. The game uses a `1280x720` viewport and crisp pixel art. Combat emphasizes deliberate melee timing, defensive parries, evasive movement, and powerful gauge-driven attacks.

## Player Stats & Controls

| Action | Input | Specification |
| --- | --- | --- |
| Move | `WASD` / Arrow keys | Maximum HP: `100`; movement speed: `220 px/s`. |
| Shadow Dash | `Space` | Burst speed of `580 px/s` for `0.16s`; grants `0.22s` of invulnerability frames; `0.65s` cooldown. |
| Greatsword Combo | `Left-Click` / `J` | Three-hit combo dealing `15` → `20` → `32` damage. Attacks include a forward step-impulse and crescent slash hitboxes. |
| Ember Parry | `Right-Click` / `Shift` / `K` | `0.18s` active parry window; `0.55s` whiff recovery. A successful parry of melee or projectile attacks negates damage, triggers `0.06s` hitstop, staggers the attacker, and grants `+35` Ashen Gauge. |
| Ashen Soul-Lance | `Q` / `E` / `Middle-Click` | Requires `100` Ashen Gauge (maximum `100`). Fires a piercing `360 px` dash-beam that deals `85` true damage, leaves burning cinder puddles, and heals `20` HP on kill. |

## Enemy Roster

Three enemy waves precede the boss encounter.

- **Ash Husk — `45` HP:** Fast swordsman with a glowing red `0.45s` telegraph before its lunge.
- **Cinder Acolyte — `40` HP:** Ranged, floating cultist that teleports and fires parryable ember fireballs dealing `15` damage.
- **Ironclad Warden — `90` HP:** Heavy halberdier protected by a frontal shield. The shield blocks light slashes and can be broken by an **Ember Parry** or **Soul-Lance**.

## Boss Encounter — Vael, The Ashen Sovereign

Vael has `450` HP and fights in two phases:

- **Phase 1 (`100%–50%` HP):** Three-arc greatsword combos, dash-thrusts, and radial cinder shockwaves.
- **Phase 2 (`<50%` HP — Kindled Ruin):** The arena shifts to orange/violet dynamic lighting. Vael spawns dash afterimages, leaps to slam molten fissures, and fires dark-flame spirals.

## Procedural Arena & Visuals

A modular ruined-cathedral generator assembles the arena from stone flagstones, ash drifts, pillars, destructible urns, and flickering braziers. Custom `.gdshader` effects provide hit-flash, shockwave distortion, and afterimage visuals.
