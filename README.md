# The Great Filter

An incremental roguelike hex-map deckbuilder built in **Godot 4.3** for PC (Steam).

Lead humanity from **Adam & Eve** on a randomized stylized 3D Earth valley through **9 Ages of real human history**—allocating **Normal citizens, trained Specialists, burn-on-discovery Named Geniuses, and Dependents** across evolving hex buildings while surviving overlapping existential threats on the **Extinction Horizon**. Every extinction converts your civilization's legacy into **Evolution Points (EP)** to sequence an interactive **3D Human Genome Double Helix** for future runs—until humanity reaches the **Post-Human Age** and transcends this dimension.

## Milestone 1 (Playable Vertical Slice — Ages 1–2)
- **Stylized 3D Earth Hex Diorama:** Procedural beveled hex island with elevation, animated water shader, waterfalls, creeping Ice Age frost, modular Lv 1–3 3D buildings, and bouncy animated tiny 3D humans (including glowing golden Named Geniuses).
- **Powers-of-Ten Age Zoom-Out:** Transition seamlessly from the **19-hex Dawn Age Home Valley** (individual humans) to the **37-hex Agrarian Age Sub-Region** (`10x` Cohorts) while your starting settlement condenses into an **Origin Capital** with inherited bonuses.
- **Deckbuilder + Sticky Allocation:** Persistent building cards that place, stack (`Lv 1 → 3`), or evolve older buildings; per-turn **Wealth Shop** with Reroll, Card Pruning & Freeze; free Age-Transition Reformation; sticky human allocation with an amber warning safeguard before downgrading a **Specialist → Normal**.
- **Real Historical Achievements (18 Milestones in M1):** 9 Dawn Age + 9 Agrarian Age techs, 2-of-3 Keystone Age Advancement, Discipline-matched Genius burn-on-discovery Eureka bonuses.
- **Extinction Horizon & 6-Vector Choice-Driven Risk Engine:** 12 early-era threats (Starvation, Apex Predators, Glacial Snap, Genetic Bottleneck, Flash Flood, Wildfire, Megadrought, Major Glaciation, Toba Supervolcano, Zoonotic Plague, Soil Salinization, Tribal Raids) weighted dynamically by your biome & building choices.
- **Interactive 3D Human Genome Helix:** Rotatable glowing 3D DNA double-helix with 16 Milestone 1 DNA nodes across 4 strands + 2 Gold Hydrogen Bridges, persistent save/load, Extinction Archive first-discovery bonuses, and Steamworks abstraction (`src/platform/steam_bridge.gd`).

## Running Locally
1. Install **Godot 4.3+** (Standard edition).
2. Open `project.godot` in Godot and press **F5** (Play).

## Running Automated Headless Simulation Tests
```bash
godot4 --headless --path . --script res://tests/run_tests.gd
```

## Design Documentation
See `docs/` for the full living design suite:
- `docs/game_design_document.md`
- `docs/design_tech_tree.md`
- `docs/design_extinction_horizon.md`
- `docs/design_deckbuilder_hexes.md`
- `docs/design_genome_meta.md`
- `docs/visual_art_direction.md`
