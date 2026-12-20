# Game Design Document (v0.3): *The Great Filter*

> [!NOTE]
> **v0.3 Locked Core Design + Vertical Slice Spec.** Title locked: ***The Great Filter***. All foundational pillars, turn loop rules, resource economy, map zoom-out progression, human classes, and deckbuilding rules are unified. We are now iterating through deep-dive system specs before scaffolding the **Godot 4** project.

---

## 1. High-Level Vision & Pillars

**Title:** ***The Great Filter***

**Elevator Pitch:**
Lead humanity from **Adam & Eve on a wild, primordial slice of Earth** through 9 Ages of real human history—surviving overlapping existential threats through hex-grid building, deckbuilding, and workforce allocation—until an extinction event wipes humanity out. Each collapse scores your run and awards **Evolution Points** to rewrite the **Human Genome** on a glowing, interactive 3D DNA helix, empowering future runs to zoom further out across Earth until humanity reaches the **Post-Human Age** and transcends this dimension.

**Core Pillars:**
1. **Humans Are the Primary Currency:** Every hex tile, invention, and disaster counter hinges on how you grow, train, risk, and allocate your people.
2. **Powers-of-Ten Scale Progression:** Both the **3D Earth Map** and **Population Tokens** zoom out together each Age—from 2 people around a campfire in a 19-hex valley to billions spanning continents and orbital rings.
3. **The Extinction Horizon:** Multiple looming extinction events tick down simultaneously with fuzzy, probabilistic timelines—rewarding scouting, science, and tough triage.
4. **Real History Meets Deckbuilding:** Building cards stay in your deck (redraw to expand *or* stack-upgrade existing tiles), paired with a per-turn Resource Shop and free Age-Transition Reforms.
5. **Tactile 3D Diorama Built for Steam (Godot 4):** Animated tiny humans working hexes, dynamic disaster shaders, interactive 3D DNA double-helix, zero-cost cohesive art pipeline, and native Steamworks hooks.

---

## 2. Core Gameplay Loop (Turn Structure)

```mermaid
flowchart LR
    A["1. Dawn & Horizon\n(Tick Threats, Events,\nFood Upkeep & Growth)"] --> B["2. Draw Phase\n(Draw Hand of Cards)"]
    B --> C["3. Build & Play\n(Place/Stack Hex Cards,\nPlay Policies)"]
    C --> D["4. Allocate Humans\n(Assign Normal, Specialists,\nGeniuses to Hexes)"]
    D --> E["5. Harvest & Discover\n(Collect Yields,\nUnlock Historical Techs)"]
    E --> F["6. Shop & Discard\n(Buy / Reroll / Prune Cards,\nDiscard Hand)"]
    F -->|Survive| A
    F -->|Age Completed| G["Age Transition\n(Score Bonus, Free Draft,\nFree Purge, Map Zoom-Out!)"]
    G --> A
    A -->|Population = 0| H["Extinction Cinematic\n& Run Ledger"]
    H --> I["3D Human Genome Helix\n(Spend Evolution Points\n& Meta Deck Unlocks)"]
    I -->|New Run| A
```

### Turn Phases
1. **Dawn & Horizon:** Active threats on the **Extinction Horizon** tick down (with variance). Minor historical events may fire. **All humans (including Dependents) eat Food**—surplus Food + Fertility grows your population; deficits cause starvation/deaths.
2. **Draw:** Draw your hand (default 5 cards) from your Civilization Deck.
3. **Build & Play:**
   - **Building Cards stay in your deck!** Playing a Building Card lets you either:
     - **Build** it on a valid empty hex, **OR**
     - **Stack / Upgrade** it directly on top of an existing matching building (upgrading Level 1 → 2 → 3, or evolving it into its next-era tier!).
   - Play **Policy / Action / Countermeasure Cards** by paying their resource/AP cost.
4. **Allocate Humans:**
   - Hex buildings produce **only when staffed**. Assign human tokens to tiles and watch tiny 3D humans hop-walk over and start working.
   - Assign **Geniuses** to Research / Discovery slots or Laboratories to rapidly unlock real Historical Achievements.
5. **Harvest & Discover:** Staffed hexes emit yields; filled Insight meters trigger Historical Achievement discoveries (permanent run buffs, new card unlocks, threat countermeasures, or Dependent accommodations).
6. **Shop & Discard:** Spend **Wealth** in the round's **Card Shop** (Balatro / Dominion feel) to buy new cards, reroll stock, or **Prune/Burn** obsolete cards from your deck. Unplayed cards discard.
7. **Age Transition (Reformation & Zoom-Out):** Surviving an Age awards Age Score, grants a **free 1-of-3 Era Draft** + **free Deck Purge**, promotes your Population Cohort scale, and smoothly **zooms the 3D Earth camera out** to the next geographic scale!

---

## 3. Humanity: 4 Classes & Synchronized Scale Progression

### The Four Human Classes
| Class | Role & Staffing Rules | How You Get Them | Key Strategic Hook |
| :--- | :--- | :--- | :--- |
| **Normal** | Backbone workforce. Staffs all general gathering, farming, mining, housing, factory, and labor tiles at full output. | Natural growth (starts with **2: Adam & Eve**). | Simple, versatile workhorse; can be trained into Specialists. |
| **Specialist** | Skilled professional. **Required** to staff advanced tiles (Clinics, Universities, Power Plants, Observatories, AI Safety Labs). | Trained by investing Normal humans + Wealth/turns at training buildings (Guilds, Academies, Universities). | **Emergency Downgrade:** Can be placed into a Normal slot in a crisis, **permanently downgrading them back into a Normal human** (with a clear confirmation warning). |
| **Genius** | Rare, **individually named** trailblazer (inspired by real figures: Archimedes, Hypatia, Newton, Curie, Turing, etc.). Drives **Historical Achievements**. | Low base spawn chance per growth cycle, boosted by **Genome Cognition nodes**, Libraries, and Wonders. | Never merged into cohorts—always a glowing individual hero token on the map! |
| **Dependent** | Citizens unable to perform standard labor (children, elders, disabled). **Consumes Food** every turn and **cannot be allocated** to any tile by default. | Natural demographic share of growth, aging, or disaster injury. | **Late-Game Optimization:** Early on, pure Food overhead. Discovering real advancements (*Assistive Tools, Medicine, Accessibility, Automation, Remote Knowledge Work, Neural Interfaces*) unlocks slots that accommodate Dependents—turning idle food consumers into late-game Specialists or even Genius breakthroughs! |

### Map Zoom-Out + Population Cohort Synchronization
Every time you advance Ages, your **map slice of Earth** and your **workforce token scale** zoom out together so you always command a snappy ~6–25 tokens on a crisp board:

| Ages | Map Slice of Earth | Approx. Hexes | 1 Workforce Token = | Visual Landmark Continuity |
| :--- | :--- | :---: | :---: | :--- |
| **Age 1** (Dawn) | **Home Valley / Basin** *(randomized Earth region)* | ~19 | `1x` Individual (starts at 2!) | Campfire & Caves |
| **Age 2–3** (Agrarian → Classical) | **Home Sub-Region** *(e.g., Nile + Levant, Aegean, Yellow River)* | ~37–61 | `10x` Clan → `1K` City | Age 1 camp becomes your **Origin Capital** hex with inherited bonuses! |
| **Age 4–5** (Renaissance → Industrial) | **Continental / Hemispheric Theater** | ~91 | `100K` Metropolis | Earlier cities consolidate into Regional Hubs |
| **Age 6–8** (Atomic → Singularity) | **Full Stylized Planetary Earth** | ~150+ | `10M` Nation → `1B` Bloc | Global power grids, oceans, satellites |
| **Age 9** (Post-Human) | **Earth + Orbital / Solar Halo Ring** | Earth + 18 Orbitals | Planetary Consciousness | Dyson collectors & **Transcendence Conduit** |

---

## 4. Resource Economy (4 Timeless Core + Era Strategic Nuance)

Your top HUD stays clean and readable (**5–6 icons max** at any point in a run):

### 4 Timeless Core Resources (Always Active)
1. **Food** — Consumed every turn by all humans (including Dependents). Surplus fuels growth.
2. **Materials** — Raw/refined physical inputs (wood/stone → steel/composites). Pays for building & upgrading hex structures.
3. **Wealth** — Barter surplus → Coin → Capital → Credits. Fuels the **per-turn Card Shop**, Deck Pruning, Rerolls, and Specialist Training.
4. **Insight** — Science & discovery progress generated by Geniuses and research tiles. Unlocks **Real Historical Achievements**.

### Era Strategic Resources (Max 1–2 Active Per Age — Retire Cleanly When Superseded)
| Ages | Active Strategic Resource(s) | Gameplay Nuance & Threat Tie-In |
| :--- | :--- | :--- |
| **Ages 1–2** | **Warmth** *(Fire / Hides / Fuel)* | Protects population from cold snaps, predators, and the **Ice Age** Great Filter. |
| **Ages 3–4** | **Metals** *(Bronze / Iron)* | Required for advanced tools, aqueducts, ships, fortifications, and military/disaster resilience. |
| **Ages 5–6** | **Metals** + **Power** *(Coal / Oil / Nuclear)* | Fuels factories, hospitals, radar, and rocketry. Burning dirty fuel accelerates **Climate Collapse** on the Extinction Horizon! |
| **Ages 7–8** | **Power** + **Compute** *(Silicon / AI)* | Supercharges Insight, automation, and Dependent accommodation—but unchecked Compute accelerates **Unaligned AGI**! |
| **Age 9** | **Exotic Energy** + **Compute** | Powers the 3 **Post-Human Transcendence** megaprojects. |

---

## 5. The 9 Ages, Real History & Extinction Horizon

### The Extinction Horizon (Multi-Threat Survival Radar)
At all times, **2 to 4 existential threats** appear on the **Extinction Horizon** with estimated arrival windows (`ETA: 4–7 turns`), uncertainty bands, and countermeasure hints:
- **Probabilistic & Dynamic:** Threats roll hidden timers inside their displayed window. Player actions can speed them up (e.g., over-industrializing speeds up *Climate Collapse*; scaling raw Compute without *AI Alignment* speeds up *Rogue AGI*) or slow/neutralize them.
- **Scouting & Foresight:** Early threats show wide fuzzy bands (`3–11 turns`) or `[?] Unknown Anomaly`. Building **Watchtowers, Astronomy, Seismographs, Epidemiology Labs, Deep-Space Radar, and AI Safety Institutes** narrows the ETA window and unlocks specific **Countermeasure Cards**.

### Era Progression Overview
| # | Age | Signature Historical Achievements | Sample Extinction Horizon Threats |
| :- | :--- | :--- | :--- |
| **1** | **Dawn Age** *(Paleolithic)* | Controlled Fire, Stone Knapping, Language, Tailored Clothing, Spears | Starvation, Apex Predator Swarm, Severe Frost / Early Ice Age |
| **2** | **Agrarian Age** *(Neolithic)* | Agriculture, Animal Domestication, Pottery, Irrigation, Weaving | Megadrought / Famine, Major Ice Age Glaciation, Supervolcano (Toba) |
| **3** | **Bronze & Classical** | Writing, Metallurgy, Geometry, Astronomy, Law Codes, Medicine | Bronze Age Collapse, Regional Plague, Early Asteroid Strike |
| **4** | **Medieval & Renaissance** | Printing Press, Compass, Algebra, Optics, Banking, Scientific Method | Black Death Pandemic, Little Ice Age, Volcanic Winter |
| **5** | **Industrial Age** | Steam Engine, Germ Theory, Vaccines, Electricity, Classical Physics, Assistive Tech | Industrial Famine/Smog Collapse, Cholera/Flu Pandemic, Climate Tipping (Early) |
| **6** | **Atomic Age** | Relativity, Quantum Mechanics, Penicillin, Nuclear Fission, Radar, Rocketry | Global Nuclear Winter, Kessler Cascade, Detected Asteroid |
| **7** | **Information Age** | Transistors, Computing, Internet, DNA Sequencing, Renewables, Accessibility Tech | Runaway Climate Collapse, Engineered Bioweapon, Economic/Grid Collapse |
| **8** | **Singularity Age** | Nuclear Fusion, AI Alignment, Nanotech, Orbital Defense, Neural Interfaces | **Unaligned Superintelligent AI**, Grey Goo Nanites, Chicxulub-Class Impact |
| **9** | **Post-Human Age** | Dyson Swarm, Matrioshka Brain, Quantum Gravity, Dimensional Manifold | **False Vacuum Decay**, Dark Forest / Cosmic Event, Singularity Divergence |

**Victory Condition (Post-Human Age):** Stabilize remaining threats and complete the **3 Transcendence Megaprojects** (*Stellar Energy Mastery → Unified Consciousness → Dimensional Conduit*) to ascend humanity beyond this dimension!

---

## 6. Meta-Progression: The 3D Human Genome Helix

Every extinction (or victory) calculates your **Civilization Score** (Ages Survived + Achievements Discovered + Peak Population + Threats Averted + First-Time Feats) and converts it into **Evolution Points (EP)**.

You spend EP on an interactive, glowing **3D DNA Double Helix** floating in deep space—orbiting and scrolling down four color-coded genetic strands:
1. **Physiology Strand (Emerald):** *Efficient Metabolism* (-Food upkeep), *Thermoregulation* (Cold/Heat resistance), *Adaptive Immunity* (Plague survival), *Radiotolerance*.
2. **Cognition Strand (Sapphire):** *Neuroplasticity* (+Insight yield), *Spark of Genius* (+Genius spawn chance), *Quick Study* (-Specialist training cost), *Threat Foresight* (Tighter Extinction Horizon ETA estimates).
3. **Demographics Strand (Amber):** *Fertility Boost* (Faster early growth from Adam & Eve), *Polymath Lineage* (Chance a burnt Genius sparks a second discovery), *Genetic Resilience* (Lower Dependent birth/injury ratio), *Remnant Spark* (Survive 1 wipe with 2 survivors).
4. **Epigenetic Legacy / Deck Strand (Violet):** *Ancestral Memory* (+1 Hand Size), *Cultural Pruning* (Cheaper Shop card removal), *Migration Instinct* (Reroll/pick starting Earth region), *Heirloom Blueprint* (Start runs with 1 unlocked card in deck).

---

## 7. Concrete Milestone 1 Spec (Playable Vertical Slice: Ages 1–2)

To validate the fun immediately, **Milestone 1** delivers a complete, replayable, gorgeous vertical slice covering **Age 1 (Dawn Age)** → **Age 2 (Agrarian Age)** → **Extinction** → **3D Genome Helix** → **Run 2**:

### Starting State (Turn 1)
- **Map:** 19-hex stylized 3D diorama of a randomized Earth birthplace (*East African Savanna*, *Mesopotamian Valley*, or *Mediterranean Coast*), with elevated hills, river/water shader, swaying trees, and animated tiny humans.
- **Population:** **2 Normal Humans** *(Adam & Eve)* + **0 Dependents**.
- **Starting Resources:** `6 Food | 4 Materials | 2 Wealth | 0 Insight | 2 Warmth`.
- **Starting 10-Card Deck:**
  - `3x Forager Camp` (Building — Food on Forest/Plains; stacks to Lv 2/3)
  - `2x Stone Gatherer` (Building — Materials on Hills/Plains)
  - `2x Hearth Fire` (Building — Warmth + reduces Cold threat)
  - `1x Cave Shelter` (Building — Housing cap + Fertility boost)
  - `1x Barter Trail` (Policy — Gain Wealth + draw 1 card)
  - `1x Spark of Curiosity` (Policy — Gain Insight; bonus if a Genius is present)

### Milestone 1 Shop & Unlockable Cards (Ages 1–2 Pool — 16 Cards)
- **Age 1 Additions:** *Hunting Party* (Food + counters Predators), *Watchtower* (sharpens Horizon ETAs), *Storyteller Circle* (Insight + boosts Genius chance), *Flint Workshop* (Materials + unlocks Spears), *Migration Scout* (reveals bonus yield on a hex), *Emergency Rations* (Policy: convert Materials → Food).
- **Age 2 (Agrarian) Additions (after Map Zoom-Out to 37 hexes!):** *River Farmstead* (high Food), *Granary* (stores Food against Drought/Famine), *Irrigation Canal* (boosts adjacent Farms), *Pottery Kiln* (Wealth + Materials), *Village Elder Hall* (trains **Specialists**!), *Herb Apothecary* (requires Specialist; lowers Dependent rate & counters Illness), *Clay Tablet Archive* (requires Specialist; huge Insight), *Plow Upgrade* (evolves Forager Camp → Farmstead), *Terrace Shelter* (high Warmth + Housing), *Adaptive Tools* (early Dependent accommodation prototype!).

### Milestone 1 Historical Achievements (10 Real Milestones)
1. **Controlled Fire** → +1 Warmth from all Hearths; unlocks *Flint Workshop*
2. **Stone Knapping** → +1 Materials from Gatherers; counters Predator threat
3. **Spoken Language** → +1 Hand Size or +10% Insight; unlocks *Storyteller Circle*
4. **Tailored Clothing** → -30% Cold / Ice Age damage
5. **Cave Art** → +1 Wealth per turn & boosts Genius spawn rate
6. **Agriculture** *(Age 2 Key)* → Unlocks Age 2 Transition & *River Farmstead*
7. **Animal Domestication** → +2 Food from Plains hexes
8. **Pottery** → +Food storage buffer & +Wealth
9. **Irrigation** → River-adjacent hexes gain +50% Food
10. **Early Herbalism** → Halves disease casualties & reduces Dependent ratio

### Milestone 1 Extinction Horizon Threats (5 Threats)
1. **Starvation Cascade** *(triggered dynamically if Food hits 0 for 2 turns)*
2. **Apex Predator Surge** *(ETA: 3–6 turns in Age 1; countered by Spears/Hunting Party/Fire)*
3. **Severe Glacial Snap (Ice Age)** *(Age 1 Great Filter, ETA: 8–12 turns; visual frost creeps over 3D hexes; countered by Warmth + Clothing + Shelters)*
4. **Megadrought / Dust Bowl** *(Age 2 threat, ETA: 6–10 turns; countered by Granaries + Irrigation)*
5. **Toba-Class Supervolcano** *(Rare wild-card threat, fuzzy ETA `12–22 turns`; dramatic ash cloud shader — usually kills early runs until Genome upgrades carry you past!)*

### Milestone 1 Genome DNA Nodes (12 Starter Nodes on the 3D Helix)
- *Efficient Metabolism I & II* (-15% / -30% Food consumption)
- *Cold Adaptation* (+2 starting Warmth & -25% Ice Age losses)
- *Fertile Lineage I & II* (Faster population growth from Adam & Eve)
- *Spark of Genius I* (+50% Genius spawn chance; start with 1 Genius hint)
- *Inquisitive Minds* (+25% Insight gain)
- *Keen Instincts* (Tightens Extinction Horizon ETA uncertainty by 40%)
- *Sturdy Constitution* (-25% Dependent spawn rate)
- *Ancestral Memory* (+1 starting Hand Size)
- *Selective Tradition* (50% cheaper Deck Pruning in Shop)
- *Chosen Cradle* (Pick between 3 randomized Earth starting valleys)

---

## 8. Art, Audio & Godot 4 Technical Architecture

### Zero-Cost Stylized 3D Diorama Pipeline
- **Procedural 3D Hex Terrain & Water:** Generated cleanly in GDScript (`ArrayMesh`) with beveled hex tops, elevation steps, rivers, animated stylized water foam shader, and dynamic disaster shaders (creeping ice frost, volcanic ash, industrial smog, AI red circuitry).
- **CC0 3D Buildings & Props:** Curated **CC0 (Public Domain)** low-poly packs (Kenney Hexagon/Nature/City/Space Kits, Quaternius) unified through one custom stylized color-grading & rim-light shader so every era looks cohesive.
- **Animated Tiny Humans:** Procedural stylized 3D meeple/capsule rigs with bouncy walk cycles, working animations (chopping, hammering, studying), distinct silhouettes/colors per class (Normal, Specialist with cap/badge, glowing golden Genius with aura, Dependent).
- **3D DNA Double Helix:** Procedurally generated glowing 3D helix mesh + bloom + floating base-pair node shaders inside a dedicated Godot 3D scene.
- **Cards & UI:** Custom curved interactive card hand (hover lift, drag-to-hex snap with valid-tile glow highlights), crisp non-web stylized game UI theme (parchment-to-obsidian-to-holographic UI evolution across Ages!), and CC0 audio effects.

### Project Directory Layout (Godot 4)
```text
project-root/
├── project.godot
├── data/                     # Pure JSON/Resource content tables (Ages, Cards, Techs, Threats, DNA)
├── src/
│   ├── sim/                  # Deterministic, testable pure game simulation (no 3D dependencies)
│   │   ├── game_state.gd
│   │   ├── hex_map.gd
│   │   ├── deck_manager.gd
│   │   ├── population.gd
│   │   ├── tech_tree.gd
│   │   ├── extinction_horizon.gd
│   │   ├── genome_tree.gd
│   │   └── run_scorer.gd
│   ├── visuals/              # 3D Diorama, Hex Mesh Builder, Disaster Shaders, Animated Humans, 3D DNA
│   ├── ui/                   # Curved Card Hand, Shop, Horizon HUD, Tech Tree, Run Ledger
│   └── platform/             # Save/Load + GodotSteam wrapper (Achievements & Cloud Saves)
├── assets/                   # CC0 models, shaders, custom card art, audio
└── tests/                    # Automated headless Godot unit tests for sim rules
```

---

## 9. Ready to Iterate or Kick Off?

Only two quick things left before we spin up the actual **Godot 4** workspace and start building **Milestone 1**:
1. **Working Title & Repository:** Pick a title (or keep a working codename) and decide whether we should create a **brand-new folder/GitHub repo** for this game (separate from `terraforming-mars`).
2. **Any tweaks to Milestone 1?** Anything you'd change in the starter deck, the 5–6 resource bar, the Age Zoom-Out flow, or the first 12 DNA nodes?
