# The Great Filter

An incremental roguelike hex-map deckbuilder built in **Godot 4.3** (`GL Compatibility`) for PC (Steam).

Lead humanity from **Adam & Eve** across **12 complete Ages of real human history**—from Paleolithic campfires and Neolithic river canals to the Industrial Power Grid, Atomic Deterrence, **full 3D Planet Earth**, AI Alignment, Interplanetary Expansion, and **Post-Human Transcendence**. Allocate **Normal citizens, trained Specialists, Named Geniuses, and Dependents** across evolving 3D hex settlements while bracing against **53 escalating Extinction Horizon threats**. Every extinction converts your civilization's legacy into **Evolution Points (EP)** to sequence an interactive **3D Human Genome Double Helix** for future runs—until humanity constructs all 3 Kardashev-II Megaprojects and steps beyond 3D spacetime.

## Key Features
- **12 Historical Ages & Powers-of-Ten Scale:** Progress seamlessly from the 19-hex Paleolithic valley (`1x` individuals) through expanding regional dioramas (`10x` → `250K` metros) into a **92-tile 3D Goldberg Planet Earth Globe** (`10M` → `1B` cohorts) with **30 authentic geographic regions**, lacy clouds, city lights, polar auroras, orbiting LEO satellite fleets, and progressive **Dyson Swarm / Matrioshka Brain / Transcendence Conduit** orbital rings.
- **170 Real Historical Technologies:** Branching 12-Age tech tree with **Live Quick-Search** (`Ctrl+F` / `/`), **Next Keystone** & **Active Tech** jump buttons, live **Turns-to-Discovery ETA**, **Genius Breakthrough Walls** (spend Named Geniuses for `+1` chip or `+2` discipline-matched **Eureka**), **Historical Knowledge Diffusion**, clickable Card Unlock previews, and recursive Keystone & Post-Human Megaproject auto-research.
- **Tactical Deckbuilder + 3D Holographic Placement:** **216 cards** with **88 bespoke painterly illustrations** spanning all 12 eras (including **100% unique artwork across all 33 Age Reformation Relics** and **all 3 Post-Human Victory Megaprojects**), uniform overlapping fan rack with `1`–`9` hotkeys, **1-click Hex Inspector Evolve/Upgrade buttons**, **3D Holographic Placement Ghosts**, golden synergy arcs & **amber incompatible-resource caution highlights** on both Flat Dioramas and the curved 3D Earth Globe, **Deck Viewer** with **AT-RISK Counter Filters** & hypergeometric Next-Dawn Draw Odds, **0-AP Batch Obsolete Salvage** (`R`), **Age 12 Megaproject Soft-Lock Immunity** (prune, raze & replacement protection + overflow top-of-draw delivery), and **Survival-Aware Smart Auto-Staff** (`F`) + **One-Click Worker Rebalance** (`Shift+F`).
- **53 Extinction Horizon Threats & 38 Historical Era Dilemmas:** Live readiness meters (`READY` vs `AT RISK`), **interactive Horizon-to-Hand counter spotlighting** (hovering any Horizon threat highlights both 3D map hexes AND glows/lifts matching counter cards in hand with `★ COUNTER` badges), multi-turn Cataclysms with 3D Snow / Volcanic Ash / Plague particle fields, orbital defense beams, clickable Era System & Horizon 3D map scan + camera focus, **gilded painterly Era Awakening & Extinction Ledger hero banners**, and 38 era-themed Council Dilemmas (84 choices, 100% bespoke consequence chronicles & bipolar Civilization Soul ethos shifts).
- **5 Earth Cradles, Great Filter Ascension Tiers I–IV & Shareable Seeds:** Choose from 5 historic starting cradles (*East African Rift*, *Tigris-Euphrates Bend*, *Aegean & Levant*, *Yellow River*, *Andean Highlands*), climb **Filter I–IV** ascension difficulties, share deterministic **Run Seeds**, or play the global UTC **Daily Earth Challenge**.
- **Interactive 3D Human Genome Helix, Steam Progression & Audio Suite:** GPU-instanced rotatable 3D DNA helix meta-tree (`28` traits) with **100% free between-run DNA Respec**, full keyboard browsing (`↑/↓` & `Enter`), auto-scroll camera focus, Ready filter & complete 27-modifier active bonuses readout, 4-tab **Extinction Archive & Codex** with **Lineage Mastery %** & **12 Steam Achievements**, multi-profile **crash-safe atomic Save/Load with `.bak` auto-recovery**, **23-stream procedural acoustic SFX + 5 Evolving Era Ambient Soundscapes**, Fullscreen (`F11`) & Settings (`F1`), Steam Deck `1280×800` & `1920×1080` layout verification, and Steamworks offline-sync bridge (`src/platform/steam_bridge.gd`).

## Core PC Controls
| Shortcut | Action |
|---|---|
| `1`–`9` | Arm / Play Card `1`–`9` in Hand (or Pick Dawn Shop / Dilemma / Relic `1`–`4`) |
| `Shift` + `1`–`4` | Run 1-AP Era Action (Forage / Scout / Observe / Safeguard) |
| `F` / `Shift+F` | Smart Auto-Staff Idle / Rebalance All Workers by Survival & Era Priority |
| `R` / `M` | Salvage Obsolete Hand Cards (`R`) / Reroll Dawn Shop (`R`) / Modernize in Reformation (`M`) |
| `Space` | End Turn (Smart Misclick Guard) / Start Turn from Dawn Shop |
| `T` / `K` / `V` / `G` | Toggle Tech Tree (`Ctrl+F` search) / Civilization Soul / Deck Viewer / 3D Genome Helix (`↑/↓` & `Enter`) |
| `WASD` / `Q` `E` / Scroll | Pan/Orbit & Zoom 3D Diorama or 3D Planet Earth Globe |
| `F1` / `F11` / `ESC` | Settings & Controls / Fullscreen / Peek Map in Shop / Cancel or Close Modal |

## Running Locally
1. Install **Godot 4.3+** (Standard edition).
2. Open `project.godot` in Godot and press **F5** (Play).

## Running Automated Headless Simulation Tests (474+ Assertions)
```bash
godot4 --headless --audio-driver Dummy --path . -s res://tests/run_tests.gd
```

## Design Documentation
See `docs/` for the living design suite:
- `docs/game_design_document.md`
- `docs/design_tech_tree.md`
- `docs/design_extinction_horizon.md`
- `docs/design_deckbuilder_hexes.md`
- `docs/design_genome_meta.md`
- `docs/visual_art_direction.md`
