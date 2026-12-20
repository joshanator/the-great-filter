# Deep-Dive 3: Deckbuilder, Buildings & Hex Upgrade Chains — *The Great Filter*

> [!NOTE]
> This spec defines the exact tactile rules of the **card-to-hex loop**: card anatomy, keywords, stacking vs. era-evolution upgrades, the 7 building chains across all 9 Ages, zero-tedium sticky human allocation, biome adjacencies, and the per-turn Shop & Age-Transition Reformation economy.

---

## 1. Card Anatomy & Keywords

Every card in your curved 3D-styled hand is readable at a glance:

```text
┌───────────────────────────────────────┐
│ [1 AP]  [3 Mat]         [STRUCTURE]   │
│                                       │
│       === RIVER FARMSTEAD ===         │
│       (3D Diorama Card Render)        │
│                                       │
│  Slot: [1 Normal]   Biome: River/Pln  │
│  Yield: +4 Food (+2 per adj. Canal)   │
│  Evolves: Forager Camp (50% refund)   │
│  Risk: None         [Stackable Lv1-3] │
└───────────────────────────────────────┘
```

### The Five Card Types
| Type | Role | Lifecycle |
| :--- | :--- | :--- |
| **`STRUCTURE`** | Builds on an empty matching hex, **stacks** onto a copy (Lv 1→3), or **evolves** an older building in the same chain. | **Stays in your deck** (cycles to discard) so redraws let you expand or stack-upgrade! |
| **`POLICY`** | Civic/economic actions (*Expedition, Barter Trail, Emergency Rations, Forced March, Research Sprint*). | Cycles through deck unless marked `Exhaust`. |
| **`COUNTERMEASURE`** | Tech-unlocked crisis tools (*Spear Defense, Quarantine, De-Escalation, Orbital Deflection, Value Lock, Higgs Anchor*). | Usually `Retain` + `Exhaust` (hold until the crisis window, then fire for huge impact!). |
| **`RELIC`** | Unique build-around cards drafted at **Age Transitions** or carried via Genome Heirloom (*Library of Alexandria, Printing Guild, Apollo Program*). | Permanent deck centerpiece; often `Innate` or passive-triggering. |
| **`BURDEN`** | Negative clog cards injected by crises/neglect (*Famine, Superstition, Smog, Disinformation*). | Dead draw until purged via Shop, Age Reformation, or Civic Tech (*Laws, Cybersecurity, Governance*). |

### Core Keywords
- **`Stackable`:** Play onto an existing identical building to level it up without consuming another hex:
  - **Lv 1:** 100% Base Output
  - **Lv 2:** **175% Output** (same human staffing cost — huge workforce efficiency!)
  - **Lv 3 (Masterwork):** **250% Output** + unlocks a **Lv 3 Synergy Bonus** (e.g., Lv 3 *Hearth* grants +1 Fertility; Lv 3 *University* boosts Genius spawn rate; Lv 3 *Factory* produces +1 Wealth).
- **`Evolves: [Previous Building]`:** Play directly over an older-era building in the same chain to **morph the 3D model** into the new era, **refund 50% of its Material cost**, and **carry over its Stack Level** (a Lv 3 *Forager Camp* evolves into a Lv 2 *River Farmstead* immediately!).
- **`Retain`:** Stays in your hand across turns instead of discarding (crucial for timing Countermeasures).
- **`Exhaust`:** Removed from your deck for the remainder of the run after playing.
- **`Innate`:** Guaranteed in your opening hand on Turn 1 of every Age.
- **`Risk: ▲ +N [Vector]`:** Clearly displays how placing/running this card feeds the 6-Vector Risk Engine (e.g., *Coal Plant: ▲ +2 ECO*; *AI Cluster: ▲ +3 HUB*).

---

## 2. The 7 Cross-Age Hex Building Upgrade Chains

Every hex tile on Earth can evolve visually and mechanically across all 9 Ages without throwing away your layout:

| Chain | Age 1 (Dawn) | Age 2–3 (Agrarian/Classical) | Age 4–5 (Ren/Industrial) | Age 6–7 (Atomic/Info) | Age 8–9 (Singularity/Post-Human) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **1. Sustenance** *(Food)* | Forager Camp *(1 Normal)* | River Farmstead / Irrigation Canal *(1 Normal)* | Windmill Estate *(1 Normal)* | Mechanized Farm / Bio-Farm *(1 Normal)* | Vertical Hydroponics / Bio-Arcology *(1 Normal / ♿)* |
| **2. Industry** *(Mat/Metals)* | Stone Gatherer *(1 Normal)* | Flint Workshop → Mine & Forge *(1 Normal)* | Steam Factory *(2 Normal, ▲ECO)* | Automated Fab Lab *(1 Spec)* | Molecular Nanoforge *(1 Spec, ▲HUB)* |
| **3. Shelter** *(Pop Cap/Defense)* | Cave Shelter *(Unstaffed)* | Stone Shelter → Aqueduct Town *(Unstaffed)* | Fortified City / Bastion *(1 Normal)* | Nuclear Bunker *(Unstaffed)* | **Arcology** *(Massive Cap + Disaster Proof)* |
| **4. Knowledge** *(Insight/Train)* | Storyteller Circle *(1 Normal)* | Elder Hall *(Trains Spec)* → Library *(1 Spec)* | University *(1 Spec + Genius Slot)* | Research Lab / Data Center *(1 Spec, ▲HUB)* | **Matrioshka Orbital Node** *(1 Spec/Genius)* |
| **5. Commerce** *(Wealth/Civic)* | Barter Trail *(Policy)* | Pottery Kiln → Coastal Port / Courthouse *(1 Normal)* | Bank / Guildhall *(1 Spec)* | Rail Hub / Global Exchange *(1 Spec)* | **Unified Noosphere Hub** *(1 Spec / ♿)* |
| **6. Energy** *(Warmth→Power)* | Hearth Fire *(1 Normal)* | Weaving Loom / Charcoal Kiln *(1 Normal)* | Coal Plant *(1 Normal, ▲ECO)* | Nuclear Plant *(1 Spec, ▲SOC)* OR Solar Array *(Clean)* | Fusion Reactor → **Dyson Collector** *(Orbital)* |
| **7. Foresight** *(Horizon/Counter)* | Watchtower *(1 Normal)* | Apothecary *(1 Spec)* | Observatory / Hospital *(1 Spec)* | Orbital Radar / Biotech Lab *(1 Spec)* | AI Safety Core / Orbital Defense → **Higgs Anchor** |

> [!TIP]
> **Two Distinct Build Archetypes:**
> - **Tall (Stacking):** Stack buildings to Lv 3 on your safest, highest-adjacency hexes → insane yield per human, great when population is small, *but* vulnerable to localized strikes (Meteor, Tsunami, Flood, Crop Blight)!
> - **Wide (Dispersed):** Spread copies across multiple biomes → resilient against regional wipes and unlocks cross-biome synergies, *but* needs more humans and Law/Governance to prevent Social Strain!

---

## 3. Turn Tempo, Action Points & Sticky Human Allocation

### Action Points (AP) & Hand Rhythm
- **Base Turn Budget:** **3 AP** and **5 Cards Drawn** per turn.
  - Most basic Structures & Policies cost **1 AP**; major Megastructures / Revolutions cost **2 AP**; tactical quick-policies cost **0 AP**.
  - AP can be increased via *Mechanical Clockwork* (+1 AP every 2nd turn), *Global Governance* (+1 AP/turn), Policy cards, and Genome nodes.
- **Deck Reshuffle:** Standard roguelike deckbuilder cycle — when Draw Pile empties, Discard Pile shuffles back in.

### Zero-Tedium Human Allocation UX
1. **Sticky Staffing:** Assigned humans **stay on their hexes from turn to turn**! You never have to re-assign 15 workers every single turn—you only allocate newly born humans, staff brand-new buildings, or redeploy people to react to an incoming Extinction Threat.
2. **Instant Visual Clarity:**
   - Unstaffed buildings show a pulsing hollow silhouette icon (`0/1`) and dimmed lights/smoke.
   - Staffed buildings animate immediately: tiny 3D humans hop-walk along hex paths to the tile and start working (smoke puffs from Hearths/Factories, golden sparkles over Libraries, orbiting drones around Fab Labs).
3. **Specialist Training & Downgrade Rule:**
   - **Training:** Drag a Normal human into a staffed Training Building (*Elder Hall / Academy / University*) and pay `3 Wealth` (discounted by *Public Education* & Genome). Next Dawn, they pop out as a **Specialist**!
   - **Emergency Downgrade:** Dragging a **Specialist** onto a Normal-only building highlights the hex in **bright amber warning** (`⚠ PERMANENT DOWNGRADE: Specialist → Normal`) with a quick confirmation click so it's always an intentional emergency call.
4. **Genius Deployment:**
   - **Stationed:** Drop a Genius onto any Knowledge building (or the central Research Slot) to passively generate massive **Insight** each turn.
   - **Burn to Discover:** Click **"Spark Discovery"** on an eligible Breakthrough (`★`) to permanently **burn** that Genius into history—triggering their Discipline Match Eureka Bonus and engraving their name on the Achievement!
5. **Quick Controls:** `Auto-Fill Idle` button (smartly fills open Normal/Specialist slots without downgrading Specialists), `Unassign` right-click on any hex, and Cohort Scale indicator at the top bar.

---

## 4. Earth Biomes, Adjacency & Map Zoom-Out Inheritance

### The 7 Biomes
| Biome | Natural Bonus | Signature Structures | Geographic Risk Exposure |
| :--- | :--- | :--- | :--- |
| **River / Floodplain** | +1 Food on Food structures | Irrigation Canal, River Farmstead, Hydro | Flash Flood (Age 1), Soil Salinization (Age 2) |
| **Plains / Savanna** | +1 Food or +1 Housing cap | Farmstead, Town, Rail Hub, Solar Array | Megadrought, Wildfire, Dust Bowl |
| **Forest / Jungle** | +1 Materials on Industry | Forager Camp, Hunting Party, Biotech Lab | Apex Predators (Age 1), Wildfire |
| **Hills / Mountains** | +1 Materials / +1 Metals; +1 Defense | Stone Gatherer, Mine, Observatory, Bunker | Supervolcano (Volcanic Arcs) |
| **Coast / Ocean** | +1 Wealth on Commerce; Food via Fishing | Coastal Port, Oceanic Shipyard, Wind Array | Thera Mega-Tsunami, Sea-Level Rise (Climate) |
| **Desert / Tundra** | Harsh early (-1 Food); rich late (+2 Solar/Oil) | Oil/Solar Array, Deep Bunker, Fusion | Extreme Cold / Wet-Bulb Heatwave |
| **Orbital Halo** *(Age 9)* | +50% Energy & Compute; immune to surface disasters | Dyson Collector, Matrioshka Node, **Transcendence Conduit** | Kessler Syndrome, Gamma-Ray Burst, Dark Forest |

### How Map Zoom-Out Preserves Your Hard Work (Age Transitions)
When you advance from Age 1 (19-hex Home Valley) → Age 2 (37-hex Sub-Region) → Age 4 (91-hex Continent) → Age 6 (150+ hex Full Earth):
- Your previous map doesn't just vanish! It smoothly **condenses into an Origin Capital Hex** on the new larger scale—carrying an **Inherited Landmark Badge** equal to the top 3 strengths of what you built (e.g., *"Cradle of Fire: +3 Food, +2 Warmth, +1 Insight permanently without staffing"*).
- The camera pulls smoothly upward in 3D as the surrounding terrain hexes rise up from the mist with a satisfying ripple animation, giving you fresh Earth biomes to expand into while your Capital glows at the heart of your civilization!

---

## 5. The Per-Turn Shop & Age-Transition Reformation

### Per-Turn Civilization Shop *(Balatro / Dominion Economy)*
Accessible during your turn (using **Wealth** produced by your civilization):
- **4 Card Slots:**
  - `2x` Era Structure Cards (drawn from current Age + unlocked Achievements)
  - `1x` Era Policy / Upgrade Card
  - `1x` **Adaptive Crisis Slot** (whenever an Extinction Horizon threat is ≤ 5 turns away, this slot biases heavily toward relevant **Countermeasure** or defensive cards!)
- **Card Pricing:** Common `3 Wealth` · Uncommon `5 Wealth` · Rare / Countermeasure `7 Wealth`.
- **Shop Reroll:** Starts at `2 Wealth` (+1 per reroll in the same turn; discounted by *Coinage*).
- **Prune / Burn Card:** Pay `3 Wealth` (+1 per prune in the same Age; 50% off with *Selective Tradition* DNA) to permanently remove any obsolete or Burden card from your deck!
- **Freeze 1 Slot:** Unlocked via *Banking* or Genome — lock a great Shop card to carry over into next turn's Shop.

### Free Age-Transition Reformation
Every time you complete 2 of 3 Age Keystones and click **Advance Age**:
1. **Age Survival Score Awarded** (multiplied by remaining population & averted Filters).
2. **Free 1-of-3 Era Relic / Keystone Draft** (pick 1 powerful era-defining card for `0 Wealth`).
3. **2 Free Deck Purges** (cleanly retire early-era cards like *Forager Camp* or *Hearth Fire* so your deck stays razor-sharp in the Industrial & Information Ages!).
4. **Population Cohort Promotion & 3D Earth Zoom-Out!**

---

## 6. Quick Check Before Deep-Dive 4
Take a look at [design_deckbuilder_hexes.md](file:///home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/bd85c560-4ece-4fe8-a20a-604902bc8b2e/design_deckbuilder_hexes.md):
- How do you feel about the **Sticky Human Allocation** + **Map Zoom-Out Origin Capital Inheritance**?
- Ready for our final deep-dive — **Deep-Dive 4: The 3D Human Genome Helix, Scoring & Achievements** — before we finalize our build plan and scaffold Godot 4?
