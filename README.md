# The Great Filter

An incremental roguelike hex-map deckbuilder built in **Godot 4.3** (`GL Compatibility`) for PC (Steam).

Lead humanity from **Adam & Eve** across **12 complete Ages of real human history**—from Paleolithic campfires and Neolithic river canals to the Industrial Power Grid, Atomic Deterrence, **full 3D Planet Earth**, AI Alignment, Interplanetary Expansion, and **Post-Human Transcendence**. Allocate **Normal citizens, trained Specialists, Named Geniuses, and Dependents** across evolving 3D hex settlements while bracing against **53 escalating Extinction Horizon threats**. Every extinction converts your civilization's legacy into **Evolution Points (EP)** to sequence an interactive **3D Human Genome Double Helix** for future runs—until humanity constructs all 3 Kardashev-II Megaprojects and steps beyond 3D spacetime.

## Key Features
- **12 Historical Ages & Powers-of-Ten Scale:** Progress seamlessly from the 19-hex Paleolithic valley (`1x` individuals) through expanding regional dioramas (`10x` → `250K` metros) into a **92-tile 3D Goldberg Planet Earth Globe** (`10M` → `1B` cohorts) complete with clouds, city lights, orbiting LEO satellite fleets, and progressive **Dyson Swarm / Matrioshka Brain / Transcendence Conduit** orbital rings.
- **170 Real Historical Technologies:** Branching era tech tree with **Genius Breakthrough Walls** (spend Named Geniuses for `+1` chip or `+2` discipline-matched **Eureka**), **Historical Knowledge Diffusion** on past-era walls, clickable Card Unlock previews, and automatic Prototype Blueprints on new structure inventions.
- **Tactical Deckbuilder + Sticky Allocation:** Hand-crafted cards with era-authentic stats, overlapping fan rack, **Deck Viewer** with quick-filters and **Era Health** modernity bar, **0-AP Batch Obsolete Salvage**, Building-to-Building Hex Adjacency Synergies with 3D energy arcs, and sticky staffing with permanent Specialist-to-Normal downgrade confirmation.
- **53 Extinction Horizon Threats & Interactive 3D Map Scan:** Live readiness meters (`READY` vs `AT RISK`), multi-turn Cataclysms with 3D atmospheric Snow / Volcanic Ash / Plague particle fields, hoverable threat highlighting (Cyan counters · Amber unstaffed · Crimson hazards), and **1-click Threat Camera Focus**.
- **5 Earth Cradles, Great Filter Ascension Tiers I–IV & Shareable Seeds:** Choose from 5 historic starting cradles (*East African Rift*, *Mesopotamian Bend*, *Aegean & Levant*, *Yellow River*, *Andean Highlands*), climb **Filter I–IV** ascension difficulties, share deterministic **Run Seeds**, or play the global UTC **Daily Earth Challenge**.
- **Interactive 3D Human Genome Double Helix & Steam Progression:** Rotatable 3D DNA helix meta-tree with Ready filter & active bonuses readout, 4-tab **Extinction Archive & Codex** (including **Hall of Civilizations**, **Chronicle of Science**, and **12 Steam Achievements**), multi-profile Save/Load, **Procedural Era Ambient Soundscapes**, and Steamworks bridge (`src/platform/steam_bridge.gd`).

## Running Locally
1. Install **Godot 4.3+** (Standard edition).
2. Open `project.godot` in Godot and press **F5** (Play).

## Running Automated Headless Simulation Tests (365+ Assertions)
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
