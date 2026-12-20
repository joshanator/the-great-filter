# Deep-Dive 4: The 3D Human Genome Helix, Scoring & Achievements — *The Great Filter*

> [!NOTE]
> This spec defines the **incremental roguelike meta-progression engine** of ***The Great Filter***: how runs score into **Evolution Points (EP)**, the interactive **3D rotating DNA Double Helix** in Godot 4, all **48 Genome Nodes** (4 color-coded strands + 8 Cross-Strand Gold Keystones), **Filter Ascension** replayability, and **Steam Achievements**.

---

## 1. The Interactive 3D DNA Helix Experience (Godot 4)

Instead of a flat 2D upgrade menu, the meta-progression screen is a **live, tactile 3D centerpiece** floating in deep bioluminescent space:
- **Camera & Feel:**
  - Drag horizontally to **rotate** the double helix smoothly; scroll vertically (or click strand bookmarks) to **glide up the chromosome** from Base Pair 1 *(Dawn Survival)* up to Base Pair 12 *(Post-Human Apex)*.
  - Background gently drifts with subtle cellular bokeh particles and faint starlight.
- **Visual Node States:**
  - **Locked Rung:** Translucent dark glass nucleotide; hovering shows preview & prerequisite link.
  - **Affordable Rung:** Pulses softly in its strand color (*Emerald / Sapphire / Amber / Violet*) with rising spore particles.
  - **Sequenced (Purchased):** Click triggers a crisp harmonic synth chime + a **golden-white bioluminescent wave** racing along both sugar-phosphate backbones as the base-pair snaps into radiant bloom!
- **Cross-Strand Gold Keystones:** Every 3rd tier, linking adjacent nodes across two strands illuminates a glowing **Golden Hydrogen Bridge** across the center of the helix—unlocking major run-transforming perks!
- **Free Toggle / Loadout Control:** Once unlocked, any node can be toggled ON/OFF before starting a run (great for challenge runs and Steam achievements without punishing players).

---

## 2. Run Scoring & Evolution Points (EP) Economy

Every run—even a brutal 6-turn early Ice Age wipe—feels immediately rewarding and unlocks new DNA rungs.

### Run Score Formula
| Score Category | Formula | Purpose |
| :--- | :--- | :--- |
| **Ages Survived** | Age 1 (`100`) · Age 2 (`250`) · Age 3 (`500`) · Age 4 (`900`) · Age 5 (`1,500`) · Age 6 (`2,400`) · Age 7 (`3,800`) · Age 8 (`6,000`) · **Age 9 Victory (`+12,000`)** | Primary progression curve |
| **Historical Achievements** | `+40` per Foundational · `+90` per Genius Breakthrough (`★`) · `+30` per Discipline Eureka Match | Rewards science & clever Genius burns |
| **Extinctions Averted** | `+150` per `[CRISIS]` survived · `+400` per `[FILTER]` neutralized or survived | Rewards active risk management |
| **Peak Population** | `100 × log₁₀(Peak Population)` *(e.g., 10 → 100 pts; 1M → 600 pts; 10B → 1,000 pts)* | Smooth scaling from 2 to 10 Billion |
| **Ascension Multiplier** | `1.0x` base (`+0.25x` per Filter Ascension Tier) | Post-victory mastery |

### Converting Score → Evolution Points (EP)
$$\text{Run EP} = \left\lfloor \frac{\text{Total Score}}{20} \right\rfloor \times (1 + \text{Genomics/DNA Multipliers}) + \text{First-Time Discovery Bonuses}$$

### First-Time Discovery Bonuses *(Anti-Grind & Collectible Joy!)*
- **Extinction Archive (54 Collectible Deaths):** The **first time** humanity dies to any of the 54 threats awards **`+15 to +200 EP`** depending on Age! Dying to a brand-new disaster (*Carrington Solar Storm*, *Deceptive Alignment Coup*, *False Vacuum Decay*) always feels exciting rather than frustrating.
- **Chronicle of Humanity (81 Collectible Techs):** First-time discovery of any Historical Achievement awards **`+10 EP`** permanently into your Archive.
- **Milestones / Steam Achievements:** Completing major feats awards **`+25 to +300 EP`**.

### Target Run Pacing
- **Run 1** *(likely dies in Age 1 Frost/Predators)*: Earns **~20–30 EP** → buys 2–3 starter DNA nodes immediately → Run 2 feels noticeably snappier!
- **Runs 2–5:** Break into Ages 2–4, unlocking Specialist training, Shop pruning, and first Gold Keystones.
- **Runs 6–12:** Reach Industrial, Atomic, Information & Singularity Ages—encountering dramatic anthropogenic filters (*Nuclear Winter, Climate Tipping, Unaligned AGI, Grey Goo*).
- **Runs 12–18:** Achieve **First Post-Human Transcendence Victory**, unlocking **Filter Ascensions (Tiers 1–10)**!

---

## 3. The Complete 48-Node Human Genome Tree

### Strand A: Physiology & Survival *(Emerald — 10 Nodes)*
| Tier | Node Name | Max Rank | Cost (EP) | Effect |
| :-: | :--- | :-: | :---: | :--- |
| 1 | **Efficient Metabolism** | 3 | `10 / 25 / 60` | `-15% / -25% / -35%` Food upkeep across all humans (including Dependents). |
| 2 | **Cold Adaptation** | 1 | `15` | `+2` starting Warmth; `-30%` casualties from Glacial Snaps & Ice Ages. |
| 3 | **Physical Fortitude** | 1 | `25` | `+1` Materials/turn from Origin Capital; `-25%` Predator & natural disaster casualties. |
| 4 | **Adaptive Immunity** | 2 | `35 / 80` | `-30% / -60%` casualties from Plagues, Zoonotic Spillover, Flu & Superbugs. |
| 5 | **Thermoregulation** | 1 | `55` | `-35%` casualties & Food loss from Megadroughts, Wet-Bulb Heat & Climate Tipping. |
| 6 | **Radiotolerance** | 1 | `90` | `-50%` casualties from Nuclear Winter, Solar EMP & Cosmic Radiation. |
| 7 | **Extremophile Genome** | 1 | `140` | Desert & Tundra hexes lose their `-1 Food` penalty and grant `+1 Materials`! |

### Strand B: Cognition & Innovation *(Sapphire — 10 Nodes)*
| Tier | Node Name | Max Rank | Cost (EP) | Effect |
| :-: | :--- | :-: | :---: | :--- |
| 1 | **Inquisitive Minds** | 2 | `10 / 30` | `+20% / +45%` global Insight generation from all sources. |
| 2 | **Spark of Genius** | 3 | `15 / 40 / 95` | `+40% / +80% / +130%` Genius spawn chance per population growth cycle. |
| 3 | **Pattern Recognition** | 2 | `20 / 55` | Shrinks Extinction Horizon ETA uncertainty by `35% / 65%` from Turn 1! |
| 4 | **Accelerated Apprenticeship** | 1 | `45` | `-35%` Wealth cost to train Normal humans into Specialists. |
| 5 | **Eureka Synapse** | 1 | `75` | Discipline-matched Genius burns grant `+50%` stronger Eureka bonuses (and refund 1 AP). |
| 6 | **Parallel Cortex** | 1 | `130` | Start every run with **2 simultaneous Research Slots** unlocked from Age 1! |

### Strand C: Demographics & Society *(Amber — 10 Nodes)*
| Tier | Node Name | Max Rank | Cost (EP) | Effect |
| :-: | :--- | :-: | :---: | :--- |
| 1 | **Fertile Lineage** | 3 | `10 / 25 / 65` | `+25% / +55% / +90%` population growth speed from Adam & Eve onward. |
| 2 | **Sturdy Constitution** | 2 | `15 / 45` | `-20% / -40%` Dependent birth & disaster-injury rate. |
| 3 | **Generational Wealth** | 1 | `30` | `+3` starting Wealth & `+1` passive Wealth/turn from Origin Capital. |
| 4 | **Cooperative Instinct** | 1 | `50` | `-25%` Social & Geopolitical Strain Risk Vector buildup across all Ages. |
| 5 | **Polymath Lineage** | 1 | `80` | **25% chance a burnt Genius is NOT consumed** on discovery (stacks with *Biological Longevity*!). |
| 6 | **Early Inclusion** | 1 | `110` | Every stage of the **Dependent Accommodation Ladder** unlocks **1 Age earlier**! |
| 7 | **Remnant Spark** | 1 | `160` | **Once per run:** if a Great Filter wipes humanity to 0, **2 survivors endure** with 1 emergency turn! |

### Strand D: Epigenetic Legacy & Deck Mastery *(Violet — 10 Nodes)*
| Tier | Node Name | Max Rank | Cost (EP) | Effect |
| :-: | :--- | :-: | :---: | :--- |
| 1 | **Ancestral Memory** | 2 | `15 / 65` | `+1 / +2` permanent Starting Hand Size (5 → 6 → 7 cards drawn/turn). |
| 2 | **Selective Tradition** | 1 | `20` | `50%` cheaper Card Pruning (burning obsolete cards) in the per-turn Shop. |
| 3 | **Chosen Cradle** | 1 | `25` | Choose between **3 randomized Earth starting regions** before Turn 1! |
| 4 | **Archive Lock** | 1 | `40` | Unlocks **Freeze 1 Shop Card** (carry over to next turn) from Turn 1. |
| 5 | **Market Intuition** | 1 | `55` | `+1` extra Card Slot in the Shop + 1 free Reroll per Age. |
| 6 | **Reformation Mastery** | 1 | `85` | `+1` extra Free Deck Purge & 4-card Relic Draft choice on every Age Transition. |
| 7 | **Heirloom Blueprint** | 2 | `100 / 220` | Pick **1 / 2 unlocked non-Age-9 cards** to start directly in your Turn 1 Starter Deck! |

### The 8 Cross-Strand Gold Keystones *(Hydrogen Bridges)*
| Bridge | Strands Linked | Cost (EP) | Transformative Effect |
| :--- | :---: | :---: | :--- |
| **1. Prometheus Gene** | Phys + Cog | `45` | Start every run with **Controlled Fire** already discovered & 1 Hearth placed! |
| **2. Eden's Blessing** | Phys + Demo | `60` | Start Turn 1 with **3 Humans** instead of 2 *(faster opening tempo!)*. |
| **3. Cassandra's Eye** | Cog + Deck | `85` | All hidden `[?] Unknown Anomalies` are **immediately revealed** the turn they spawn! |
| **4. Homo Sapiens Sapiens** | Cog + Demo | `110` | Start Turn 1 with **1 Named Genius** already standing in your starting valley! |
| **5. Adaptive Civilization** | Phys + Deck | `135` | Start every Age with a free `Retain` **Emergency Countermeasure** card in hand. |
| **6. Collective Unconscious** | Demo + Deck | `150` | Carry `25%` of unspent Insight across Age Transitions + `+15%` EP earned per run. |
| **7. Aligned Mind** | Cog + Phys | `190` | Cuts **Technological Hubris** Risk Vector buildup by `35%` (vital vs. AGI & Grey Goo!). |
| **8. Transcendent Seed** | All 4 Strands | `300` | `-25%` cost on all Age 9 Post-Human Megaprojects & unlocks **Filter Ascension Tiers**! |

---

## 4. Endgame Replayability: Filter Ascensions & Steam Achievements

### Filter Ascensions *(Post-Victory Difficulty Tiers 1–10)*
Beating Age 9 unlocks optional **Filter Ascension** modifiers (like *Slay the Spire* Ascensions / *Hades* Heat) that award `+25% EP` and golden Steam badges per tier:
- **Ascension 1:** Threats spawn with `+1` tighter base ETA.
- **Ascension 2:** Natural Dependent birth ratio `+10%`.
- **Ascension 3:** Start with 1 *Burden* card in your Starter Deck.
- **Ascension 4:** Player Risk Vectors accelerate threats `25%` faster.
- **Ascension 5:** Up to **5 simultaneous threats** can appear on the Extinction Horizon!
- *(Scales up to Ascension 10: **"The Fermi Paradox"** — ruthless survival test for hardcore Steam players!)*

### Representative Steam Achievements *(35+ Total via `GodotSteam`)*
- **Progression:** *First Spark* (Discover Controlled Fire) · *Zoom Out* (Reach Age 2) · *Atomic Dawn* (Reach Age 6) · *Beyond Spacetime* (Win Post-Human Transcendence) · *Fermi Defied* (Win on Filter Ascension 10).
- **Extinction Archive (Humorous & Iconic):** *Frozen Assets* (Freeze in your first Ice Age) · *Paperclip Maximized* (Fall to Unaligned AGI) · *Et Tu, Chatbot?* (Fall to Deceptive Alignment Coup) · *Grey World* (Dissolve to Grey Goo) · *Nothing Left* (Witness False Vacuum Decay) · *Connoisseur of Doom* (Archive 25 unique Extinctions).
- **Skill & Playstyle Challenges:** *Zero Coal* (Win without ever placing a Coal Plant) · *Not Today, Chicxulub* (Intercept a Killer Asteroid/Comet) · *No Downgrades* (Win without ever downgrading a Specialist) · *Inclusive Future* (Have 100% of Dependents staffed in Age 8–9) · *Eureka Chain* (Trigger 5 Discipline-matched Genius burns in one run) · *Tall Valley* (Reach Age 5 with ≤ 6 built hexes).

---

## 5. Complete Design Suite Ready — Let's Build!

All four core design pillars of ***The Great Filter*** are now documented and aligned:
1. [game_design_document.md](file:///home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/bd85c560-4ece-4fe8-a20a-604902bc8b2e/game_design_document.md) — Master Vision, Core Loop, Scale Progression, Resources, Architecture & Roadmap
2. [design_tech_tree.md](file:///home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/bd85c560-4ece-4fe8-a20a-604902bc8b2e/design_tech_tree.md) — 81 Real Historical Achievements, Burn-on-Discovery Geniuses, 5-Stage Dependent Accommodation
3. [design_extinction_horizon.md](file:///home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/bd85c560-4ece-4fe8-a20a-604902bc8b2e/design_extinction_horizon.md) — 6-Vector Choice-Driven Risk Engine & 54 Extinction Horizon Threats
4. [design_deckbuilder_hexes.md](file:///home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/bd85c560-4ece-4fe8-a20a-604902bc8b2e/design_deckbuilder_hexes.md) — Card Anatomy, 7 Hex Upgrade Chains, Sticky Allocation, Biomes & Shop Economy
5. [design_genome_meta.md](file:///home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/bd85c560-4ece-4fe8-a20a-604902bc8b2e/design_genome_meta.md) — Interactive 3D DNA Helix, 48 Genome Nodes, EP Scoring, Ascensions & Steam Achievements
