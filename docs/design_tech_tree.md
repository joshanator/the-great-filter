# Deep-Dive 1: Historical Achievements & Tech Tree — *The Great Filter*

> [!NOTE]
> This spec defines the complete **81-achievement historical progression** across all **9 Ages**, how **Named Geniuses** drive discoveries, how **Age Transitions** unlock, and how **Dependents** evolve into a late-game optimization engine.

---

## 1. How Research & Geniuses Work

### Insight vs. Genius Breakthroughs
- **Insight** is your civilization's research currency, generated every turn by staffed research buildings (*Storyteller Circles, Libraries, Universities, Research Labs, Data Centers*) and by **Geniuses**.
- **Two Tiers of Achievements:**
  1. **Foundational Achievements** *(e.g., Pottery, Irrigation, Banking, Electricity)* — Can be unlocked with **Insight alone** (a Genius assigned simply multiplies speed by **2x–3x**).
  2. **Breakthrough Achievements** *(marked `★`, e.g., Calculus, Germ Theory, Relativity, Transistors, AI Alignment, Dimensional Manifold)* — **Require a Genius** assigned to the Research Slot (or a Genome late-game bypass) to spark the discovery!
- **Active Research Queue:** You can actively research **1 Achievement** at a time (expandable to 2–3 via Universities, Computing, and Genome nodes). You see all currently eligible achievements whose prerequisites are met.

### Named Geniuses & Discipline Affinity
Every time a Genius spawns, they arrive as an **individually named, glowing hero unit** with one of **6 Historical Disciplines**:
- **Math** *(e.g., Pythagoras, Al-Khwarizmi, Hypatia, Euler, Noether, Ramanujan)*
- **Physics** *(e.g., Archimedes, Galileo, Newton, Maxwell, Curie, Einstein, Feynman)*
- **Biology** *(e.g., Hippocrates, Ibn Sina, Pasteur, Mendel, Fleming, Franklin, Doudna)*
- **Engineering** *(e.g., Imhotep, Da Vinci, Watt, Tesla, Wright, Goddard, Hopper)*
- **Society** *(e.g., Hammurabi, Aristotle, Gutenberg, Smith, Nightingale, Keller)*
- **Compute** *(e.g., Lovelace, Turing, Shannon, Von Neumann, Hinton)*

**Discipline Synergy & Burn-on-Discovery:**
- **No Lifespan / Aging:** Geniuses never expire on a timer. While stationed in a Research building (or idle), they passively generate bonus **Insight** each turn.
- **Burnt for Discoveries:** Committing a Genius to spark a **Breakthrough (`★`)** (or instantly rush a Foundational Achievement) **consumes ("burns") that Genius** into history—permanently engraving their name on that Achievement in your Run Chronicle (*"Relativity — Discovered by Albert"*) and creating a tense tactical choice between keeping their passive Insight vs. burning them for a pivotal breakthrough now!
- **Discipline Match:** Burning a Genius whose Discipline matches the Achievement triggers a **Eureka Bonus** (e.g., instant free Card Draft, resource windfall, or delaying a matching Extinction Threat by 2 turns) and slashes the Insight cost by **50%**.

### Multi-Path Age Advancement
To unlock the **Age Transition** (Score Bonus + Free Era Draft + Free Deck Purge + **3D Earth Map Zoom-Out**), you don't have to grind *every* tech in an Age:
- Each Age designates **3 Keystone Achievements** *(marked `◆`)*.
- Discovering **any 2 of the 3 Keystones** unlocks the button to advance to the next Age! *(You can advance immediately—or stay 1–2 extra turns to grab a crucial Extinction countermeasure before zooming out.)*

---

## 2. The Spine of Human Discovery

```mermaid
flowchart TD
    A1["Age 1: Dawn\nFire / Knapping / Language"] --> A2["Age 2: Agrarian\nAgriculture / Pottery / Irrigation"]
    A2 --> A3["Age 3: Bronze & Classical\nWriting / Metallurgy / Astronomy / Geometry"]
    A3 --> A4["Age 4: Medieval & Renaissance\nPrinting Press / Algebra / Compass / Scientific Method"]
    A4 --> A5["Age 5: Industrial\nSteam / Calculus / Germ Theory / Electricity"]
    A5 --> A6["Age 6: Atomic\nRelativity / Quantum / Antibiotics / Rocketry"]
    A6 --> A7["Age 7: Information\nTransistors / Internet / DNA Sequencing / ML"]
    A7 --> A8["Age 8: Singularity\nFusion / AI Alignment / Nanotech / Neural Interfaces"]
    A8 --> A9["Age 9: Post-Human\nDyson Swarm / Quantum Gravity / Dimensional Conduit"]
```

---

## 3. Complete 9-Age Historical Achievements Catalog (81 Achievements)

> **Legend:** `◆` = Age Keystone (need 2 of 3 to advance Age) · `★` = Requires a Genius to spark · `♿` = Unlocks Dependent Accommodation

### Age 1: Dawn Age *(Paleolithic — 19-Hex Home Valley)*
| Achievement | Disc. | Prereq | Effect / Unlocks | Extinction Counter Tie-In |
| :--- | :---: | :--- | :--- | :--- |
| **Controlled Fire** `◆` | Eng | None | +1 Warmth per Hearth; unlocks *Flint Workshop* | Counters *Frost* & *Predators* |
| **Stone Knapping** `◆` | Eng | None | +1 Materials from Gatherers; unlocks *Hunting Party* | Counters *Apex Predators* |
| **Spoken Language** `◆` | Soc | None | +1 Hand Size (permanent for run); unlocks *Storyteller Circle* | Improves event outcomes |
| **Tailored Clothing** | Eng | Fire | -30% Cold population loss; +1 Warmth/turn | Counters *Ice Age* |
| **Foraging Lore** | Bio | None | +1 Food from Forest & Plains hexes | Counters *Starvation* |
| **Tracking & Spears** | Eng | Knapping | Unlocks *Spear Defense* Countermeasure card | Neutralizes *Predator Surge* |
| **Cave Art & Ritual** `★` | Soc | Language | +1 Wealth/turn; +25% Genius spawn chance | Boosts Score & Discovery |
| **Counting & Tally Sticks** `★` | Math | Language | +20% Insight from all sources; reveals exact Food deficit turns | Early Horizon clarity |
| **Early Herbalism** | Bio | Foraging | Reduces injury/illness Dependent generation by 25% | Mitigates early sickness |

### Age 2: Agrarian Age *(Neolithic — 37-Hex Home Sub-Region)*
| Achievement | Disc. | Prereq | Effect / Unlocks | Extinction Counter Tie-In |
| :--- | :---: | :--- | :--- | :--- |
| **Agriculture** `◆` | Bio | Foraging | Unlocks *River Farmstead* & *Plow Upgrade* cards | Counters *Starvation* |
| **Pottery & Storage** `◆` | Eng | Fire | Unlocks *Granary* (carry surplus Food across droughts); +1 Wealth | Counters *Megadrought* |
| **Animal Domestication** `◆` | Bio | Tracking | +2 Food on Plains; +1 Materials on Hills | Food & labor multiplier |
| **Irrigation** | Eng | Agriculture | River-adjacent hexes produce +50% Food; unlocks *Irrigation Canal* | Counters *Megadrought* |
| **Weaving & Looms** | Eng | Clothing | +2 Warmth & +1 Wealth from Villages | Counters *Major Glaciation* |
| **Village Governance** | Soc | Language | Unlocks *Elder Hall* (trains **Specialists**!) | Enables Specialist tier |
| **Early Calendar** `★` | Math | Counting | Tightens Extinction Horizon ETA uncertainty by 25% | Reveals seasonal threats |
| **Copper Smelting** `★` | Eng | Fire, Pottery | +2 Materials/turn; prerequisite for Age 3 Metallurgy | Unlocks early metal tools |
| **Masonry & Shelter** | Eng | Knapping | Unlocks *Stone Shelter* upgrade (+Housing, stormproof) | Mitigates *Supervolcano* ash |

### Age 3: Bronze & Classical Age *(61-Hex Sub-Region — Introduces `Metals`)*
| Achievement | Disc. | Prereq | Effect / Unlocks | Extinction Counter Tie-In |
| :--- | :---: | :--- | :--- | :--- |
| **Writing & Cuneiform** `◆` | Soc | Governance | Unlocks *Clay Archive / Library* (Specialist); +1 Card Draw | Prevents knowledge loss |
| **Bronze & Iron Metallurgy** `◆` | Eng | Copper | Unlocks `Metals` resource & *Mine / Forge* buildings | Counters *Bronze Collapse* |
| **Classical Geometry** `◆` `★` | Math | Calendar | Unlocks *Aqueduct* & *Monument*; -20% Building Material cost | Stabilizes cities |
| **Astronomy** `★` | Phys | Calendar | Reveals hidden Celestial Threats (*Asteroids*) on Horizon! | Early Asteroid detection |
| **Sailing & Navigation** | Eng | Metallurgy | Unlocks Coastal *Port* (high Wealth & Map exploration) | Counters regional famine |
| **Code of Laws** | Soc | Writing | Unlocks *Courthouse*; purges 1 *Unrest/Burden* card per Age | Counters *Systemic Collapse* |
| **Coinage & Trade** | Soc | Metallurgy | +25% Shop Wealth; unlocks Shop Reroll discount | Accelerates deckbuilding |
| **Classical Medicine** | Bio | Herbalism | Unlocks *Apothecary* (Specialist); +15% Population growth & lower illness deaths | Mitigates *Regional Plague* |
| **Philosophy & Logic** `★` | Soc | Writing | Unlocks *Academy*; +35% Genius spawn chance | Feeds Scientific Method |

### Age 4: Medieval & Renaissance Age *(91-Hex Continental Theater)*
| Achievement | Disc. | Prereq | Effect / Unlocks | Extinction Counter Tie-In |
| :--- | :---: | :--- | :--- | :--- |
| **Printing Press** `◆` | Eng | Writing, Metallurgy | +50% Insight globally; unlocks *University* & **Scholarly Accommodation** `♿` | Counters *Superstition* |
| **Algebra & Zero** `◆` `★` | Math | Geometry | -15% Insight cost for all future Achievements | Unlocks Calculus & Banking |
| **Scientific Method** `◆` `★` | Phys | Philosophy, Printing | Unlocks 2nd simultaneous Research Slot; Geniuses give +100% passive Insight | Unlocks modern science |
| **Magnetic Compass** | Eng | Sailing | Unlocks *Oceanic Shipyard* & cross-sea tile expansion | Escapes regional disasters |
| **Optics & Telescopes** `★` | Phys | Astronomy | Unlocks *Observatory* (Specialist); cuts Celestial ETA uncertainty 60% | Tracks Asteroids/Comets |
| **Banking & Credit** | Soc | Coinage, Algebra | Unlocks *Bank* (+Wealth); allows borrowing Wealth in emergencies | Smooths Shop economy |
| **Human Anatomy** | Bio | Medicine, Printing | Unlocks *Quarantine* Countermeasure card; halves plague deaths | Counters *Black Death* |
| **Mechanical Clockwork** | Eng | Metallurgy | +1 Action Point (AP) every 2nd turn; unlocks *Windmill* | Boosts turn tempo |
| **Gunpowder & Fortification** | Eng | Metallurgy | Unlocks *Bastion*; counters raids/collapse events | Stabilizes empires |

### Age 5: Industrial Age *(91-Hex Continental — Introduces `Power`)*
| Achievement | Disc. | Prereq | Effect / Unlocks | Extinction Counter Tie-In |
| :--- | :---: | :--- | :--- | :--- |
| **Steam Engine** `◆` | Eng | Clockwork, Metallurgy | Unlocks `Power` resource, *Factory* & *Rail Hub* (huge Materials) | *(Warning: coal adds Climate tick!)* |
| **Calculus & Mechanics** `◆` `★` | Math | Algebra, Sci. Method | +30% output from all Engineering & Physics buildings | Unlocks Electricity & Rocketry |
| **Germ Theory & Sanitation** `◆` `★` | Bio | Anatomy, Optics | Unlocks *Hospital* (Specialist); neutralizes pre-modern Plagues! | Counters *Cholera / Flu* |
| **Electromagnetism** `★` | Phys | Calculus | Unlocks *Power Grid* & *Telegraph*; clean Power path | Precursor to Electronics |
| **Vaccination** | Bio | Germ Theory | Unlocks *Mass Immunization* Countermeasure; -30% Dependent injury rate | Counters *Pandemics* |
| **Thermodynamics** `★` | Phys | Steam Engine | +30% Power yield; reveals *Climate Tipping* meter on Horizon | Early Climate warning |
| **Public Education** | Soc | Printing, Banking | -40% Specialist training cost; +1 Specialist slot capacity | Solves mid-game bottleneck |
| **Prosthetics & Assistive Tools** `♿` | Bio | Anatomy, Steam | **Dependents can now be trained into Specialists** & work Clinics/Offices! | Huge Dependent unlock! |
| **Synthetic Fertilizers** | Bio | Germ Theory | +100% Food from Farms; ends natural Famine threats | Counters *Industrial Famine* |

### Age 6: Atomic Age *(150+ Hex Full Stylized Earth)*
| Achievement | Disc. | Prereq | Effect / Unlocks | Extinction Counter Tie-In |
| :--- | :---: | :--- | :--- | :--- |
| **Relativity** `◆` `★` | Phys | Electromagnetism | Unlocks *Deep Physics Lab*; prerequisite for Nuclear & Space GPS | Unlocks Nuclear & Cosmic |
| **Quantum Mechanics** `◆` `★` | Phys | Relativity | Prerequisite for Transistors, Lasers, and Fusion | Unlocks Information Age |
| **Rocketry & Satellites** `◆` | Eng | Calculus, Thermo | Unlocks *Launchpad* & *Orbital Radar* (reveals all Earth/Space threats) | Counters *Asteroid* & *Kessler* |
| **Nuclear Fission** `★` | Phys | Relativity | Unlocks *Nuclear Plant* (massive zero-carbon `Power`) | *(Unlocks Nuclear War risk!)* |
| **Antibiotics (Penicillin)** | Bio | Vaccination | +25% global Population growth; halves biological casualties | Counters *Bacterial Plagues* |
| **Radar & Early Warning** | Eng | Electromagnetism | Cuts ALL Extinction Horizon ETA uncertainty by 50%; unlocks *Bunker* | Mitigates *Nuclear Winter* |
| **Arms Control Treaties** | Soc | Public Ed, Fission | Unlocks *De-Escalation* Countermeasure card | Neutralizes *Nuclear War* |
| **Information Theory** `★` | Math | Calculus, Telegraph | Unlocks *Mainframe*; +1 Card Draw per turn | Precursor to Computing |
| **Green Revolution** | Bio | Fertilizers | Converts Desert/Tundra tiles to viable farmland | Counters *Nuclear/Volcanic Winter* |

### Age 7: Information Age *(Full Earth — Introduces `Compute`)*
| Achievement | Disc. | Prereq | Effect / Unlocks | Extinction Counter Tie-In |
| :--- | :---: | :--- | :--- | :--- |
| **Transistors & Microchips** `◆` `★` | Comp | Quantum, Info Theory | Unlocks `Compute` resource & *Fab Lab / Data Center* | Fuels modern scaling |
| **Global Internet** `◆` | Comp | Transistors, Satellites | Global adjacency sharing for Insight; +1 Hand Size | Unlocks *Remote Knowledge Work* |
| **DNA Sequencing (Genomics)** `◆` `★` | Bio | Antibiotics, Transistors | Unlocks *Biotech Lab*; +25% bonus **Evolution Points** at run end! | Counters *Engineered Bioweapon* |
| **Renewable Energy Grid** | Eng | Quantum, Thermo | Unlocks *Solar/Wind Array*; reverses `Climate Collapse` escalation | Counters *Climate Tipping* |
| **Machine Learning** `★` | Comp | Transistors, Internet | Doubles `Compute` & Insight output; unlocks *AI Cluster* | *(Accelerates Unaligned AGI!)* |
| **Universal Accessibility & Remote Work** `♿` | Soc | Internet, Assistive | **Dependents staff ANY Specialist/Knowledge/Compute tile at 100%** + can spawn **Geniuses**! | Peak human inclusion! |
| **Biosafety & mRNA Defense** | Bio | DNA Sequencing | Unlocks *Rapid Vaccine* Countermeasure card | Neutralizes *Bioweapon* |
| **Geoengineering & Carbon Capture** | Eng | Renewables | Unlocks *Atmospheric Scrubber* (actively pushes back Climate ETA) | Emergency Climate counter |
| **Cybersecurity & Grid Resilience** | Comp | Internet | Blocks *Grid Collapse* & *Disinformation* Burden cards | Stabilizes digital era |

### Age 8: Singularity Age *(Near-Future Earth + Low Orbit)*
| Achievement | Disc. | Prereq | Effect / Unlocks | Extinction Counter Tie-In |
| :--- | :---: | :--- | :--- | :--- |
| **Nuclear Fusion** `◆` `★` | Phys | Fission, Quantum | Unlocks *Fusion Reactor* (near-limitless clean `Power` + `Exotic Energy`) | Solves energy limits forever |
| **AI Alignment Theory** `◆` `★` | Comp | Machine Learning | Unlocks *AI Safety Core* & *Value Lock* Countermeasure | **Essential vs. Unaligned AGI!** |
| **Molecular Nanotechnology** `◆` `★` | Eng | Quantum, Fab Lab | Cuts all Building/Megaproject Material costs by 50% | *(Risk: Grey Goo if uncontained!)* |
| **Orbital Defense Grid** | Eng | Rocketry, Fusion | Unlocks *Kinetic Impactor / Laser Array* | Neutralizes *Chicxulub Asteroid* |
| **Cybernetics & Neural Interfaces** `♿` | Bio | Genomics, ML | **Full Dependent Optimization:** Dependents staff ANY tile at 100% or upgrade to Specialists! | Unlocks 100% pop efficiency |
| **Biological Longevity** | Bio | Genomics | **50% chance a burnt Genius is NOT consumed** on discovery (can spark multiple breakthroughs!) | Supercharges endgame research |
| **Nanite Containment Protocols** | Comp | Nanotech, Alignment | Unlocks *Kill-Switch Mesh* Countermeasure | Neutralizes *Grey Goo* |
| **Arcology Engineering** | Eng | Nanotech, Fusion | Unlocks *Arcology* (massive Housing + Food + Disaster Immunity) | Survives surface calamities |
| **Global Planetary Governance** | Soc | Internet, Arms Control | Removes all Burden cards from deck; +1 Action Point/turn | Unites humanity for Age 9 |

### Age 9: Post-Human Age *(Earth + Orbital Halo — Victory Arc!)*
| Achievement | Disc. | Prereq | Effect / Unlocks | Victory / Extinction Tie-In |
| :--- | :---: | :--- | :--- | :--- |
| **Dyson Swarm** `◆` | Eng | Fusion, Orbital Grid | Unlocks *Stellar Collector* (massive `Exotic Energy`) | **Victory Megaproject 1/3** |
| **Matrioshka Computing** `◆` `★` | Comp | AI Alignment, Dyson | Unlocks *Orbital Brain* (near-infinite `Compute` & Insight) | **Victory Megaproject 2/3** |
| **Quantum Gravity** `◆` `★` | Phys | Quantum, Relativity, Matrioshka | Unifies physics; reveals *False Vacuum Decay* counter path | Prerequisite for Transcendence |
| **Consciousness Uploading** `★` | Bio | Neural Interfaces, Longevity | Humanity no longer requires Food; immune to biological extinctions! | Ultimate survival buff |
| **Vacuum Stabilization** `★` | Phys | Quantum Gravity | Unlocks *Higgs Anchor* Countermeasure | Counters *False Vacuum Decay* |
| **Relativistic Shielding** | Eng | Dyson Swarm | Neutralizes *Dark Forest / Gamma-Ray Burst* threats | Cosmic survival |
| **Dimensional Manifold Theory** `★` | Math | Quantum Gravity | Unlocks blueprint for the **Transcendence Conduit** | Final scientific breakthrough |
| **Unified Noosphere** | Soc | Uploading, Governance | Merges all remaining human classes into Ascended Minds (3x all output) | Endgame climax |
| **Dimensional Transcendence** `★` | Phys | Manifold + Dyson + Matrioshka | **WIN CONDITION:** Build & activate the **Transcendence Conduit** to lead humanity beyond 3D spacetime! | **VICTORY!** |

---

## 4. The 5-Stage Dependent Accommodation Ladder (Summary)

Your idea to make Dependents a **pure Food constraint early** and a **rewarding late-game optimization** creates one of the coolest mechanical arcs in the game:

| Stage | Age & Trigger | What Changes for Dependents |
| :---: | :--- | :--- |
| **1** | **Ages 1–3** *(Default)* | Consumes Food every turn; **cannot be allocated** anywhere. (Use *Herbalism / Medicine* & Genome traits to keep ratio manageable.) |
| **2** | **Age 4** (*Printing Press*) | **Scholarly Accommodation:** Dependents can staff *Libraries* & *Archives* at 50% efficiency. |
| **3** | **Age 5** (*Prosthetics & Assistive Tools*) | Dependents can now be **trained into Specialists** at 50% Wealth cost and staff *Clinics / Telegraph / Design* tiles! |
| **4** | **Age 7** (*Universal Accessibility & Remote Work*) | Dependents staff **any Specialist / Knowledge / Compute tile at 100%**, AND gain a chance to **spark Named Geniuses**! |
| **5** | **Age 8** (*Cybernetics & Neural Interfaces*) | **Complete Optimization:** Dependents can be allocated to **any hex tile at 100%** (turning all accumulated Dependents into an explosive late-game labor surge). |

---

## 5. Quick Feedback Check Before Deep-Dive 2
Look over [design_tech_tree.md](file:///home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/bd85c560-4ece-4fe8-a20a-604902bc8b2e/design_tech_tree.md) and tell me:
- Are there any **must-have real historical achievements** you want added or swapped?
- How do you feel about **Named Geniuses having a lifespan** (retiring after ~6–10 turns until Longevity) and **Discipline Affinities** (2x speed + Eureka bonus)?
- Ready to move to **Deep-Dive 2: The Extinction Horizon Catalog**, or want to tweak the Tech Tree first?
