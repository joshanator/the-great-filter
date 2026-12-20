# Visual Art Direction & Asset Bible — *The Great Filter*

> [!NOTE]
> These three concept targets lock our visual North Star across the entire arc of ***The Great Filter*** — from the cozy 19-hex **Dawn Age Valley** to the global **Singularity Age Earth** and the glowing **3D Human Genome Helix**.

---

## 1. Visual Concept Targets

````carousel
![Age 1: Dawn Age 3D Hex Diorama — creeping frost, animated tiny humans, glowing golden Genius, warm stone-and-gold Extinction Horizon HUD](/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/bd85c560-4ece-4fe8-a20a-604902bc8b2e/dawn_age_diorama_1797776185295.jpg)
<!-- slide -->
![Age 8: Singularity Age Zoomed-Out Earth — Arcologies, orbital rings, Unaligned AGI neon-red hex corruption vs. sapphire AI Safety Core dome, sleek holographic HUD](/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/bd85c560-4ece-4fe8-a20a-604902bc8b2e/singularity_age_earth_1797776185295.jpg)
<!-- slide -->
![Meta-Progression: Interactive 3D Human Genome Double Helix — 4 luminous strands, glowing golden hydrogen bridges, locked crystalline upper rungs](/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/bd85c560-4ece-4fe8-a20a-604902bc8b2e/genome_helix_tree_1797776183672.jpg)
````

---

## 2. How We Build This Exact Look in Godot 4 (Zero Paid Assets)

Every single visual element in those mockups is 100% achievable in **Godot 4** using clean procedural generation, custom `.gdshader` shaders, and curated **CC0 (Public Domain)** models unified under one lighting & color-grading pipeline:

| Visual Pillar | Exact Godot 4 Implementation | Asset Source (100% Free) |
| :--- | :--- | :--- |
| **Floating Beveled 3D Hex Diorama** | Procedural `ArrayMesh` hex prisms with layered earth/soil cliff sides, bevel caps, subtle elevation variation, river carving, and waterfall particles off diorama edges. | 100% Procedural GDScript + Custom Shaders |
| **Animated Water & Disaster Shaders** | Custom Godot Spatial Shaders: turquoise animated foam rivers; **Frost Creep** blend uniform per hex; **Unaligned AGI** red glowing hexagonal circuit Voronoi overlay; **AI Safety Dome** Fresnel holographic sphere! | Custom `.gdshader` shaders |
| **Buildings Across 9 Ages** | Modular low-poly props placed per hex + Level 2/3 additive details (smoke, banners, towers, energy rings), unified through a shared **Stylized Warm/Cool Rim-Lit Material**. | **Kenney CC0** (Hexagon, Nature, Medieval, City, Space Kits) + **Quaternius CC0** + Procedural Godot Primitives |
| **Animated Tiny Humans** | Charming low-poly stylized capsule/meeple rigs with procedural bounce-walk along hex splines, chopping/building tweens, Specialist hats/badges, and a **radiant golden Fresnel + bloom aura** for Named Geniuses! | Procedural Godot 3D Mesh + `Tween` / `AnimationPlayer` |
| **Interactive 3D DNA Double Helix** | Procedural twisted tube meshes (`SurfaceTool` / `ImmediateMesh`) for the twin glass backbones, glowing sphere/cylinder base-pair rungs with emissive Fresnel glass shaders, `WorldEnvironment` ACES Filmic Glow/Bloom, and GPU stardust particles (`GPUParticles3D`). | 100% Procedural Godot 4 3D + Bloom |
| **Age-Evolving Game UI & Curved Cards** | Custom Godot `Theme` presets that smoothly morph across eras: **Carved Stone & Gold** (Ages 1–3) → **Parchment & Brass** (Ages 4–5) → **Translucent Obsidian & Cyan** (Ages 6–9). Curved interactive card fan with hover lift, smooth drag-to-hex snapping, and valid-tile glow highlights! | Custom Godot `StyleBoxTexture` / `StyleBoxFlat` + Generated Illustrated Card Art |

---

## 3. Ready for Milestone 1 Implementation?

With the **5 Design Specs + Visual Art Direction Bible** locked, our **Milestone 1 Playable Vertical Slice** build plan will deliver:
1. **Clean Godot 4 Project Architecture** with headless automated simulation tests (`src/sim/`).
2. **Playable Age 1 (19-Hex Floating Dawn Valley) → Age 2 (37-Hex Zoom-Out Sub-Region)** stylized 3D diorama with camera orbit/zoom, animated water, creeping frost shader, and animated tiny humans (Adam & Eve → Specialists & glowing golden Named Geniuses!).
3. **Full Turn-Based Deckbuilder Loop:** curved interactive card hand, drag-to-hex building/stacking/evolving, sticky human allocation with Specialist downgrade confirmation, Historical Achievement discovery (burn-on-discovery Geniuses), per-turn Wealth Shop + Card Pruning, and Age Transition Reformation.
4. **Live Extinction Horizon Radar:** probabilistic ETA countdowns, 6-Vector Risk Footprint telemetry, and playable early crises (*Starvation, Apex Predators, Glacial Snap Ice Age, Megadrought, Supervolcano*).
5. **Interactive 3D Human Genome Helix:** glowing rotatable 3D DNA screen with the 12 Milestone 1 DNA nodes, Run Score → EP conversion, Extinction Archive first-discovery bonus, and persistent Save/Load carrying upgrades straight into Run 2!
