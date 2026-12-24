class_name CivilizationSoul
extends RefCounted

## Gives every run of The Great Filter a living cultural identity, moral weight,
## active Ethos Doctrines, poetic Era Awakening Vignettes, Named Genius quotes,
## and a Living Civilization Chronicle book!

# Three moral/cultural axes (-10..+10):
#   stewardship: + Earth Stewards  <-> - Titan Extractors
#   solidarity:  + Solidarity      <-> - Vanguard of Ambition
#   tradition:   + Keepers of Mem  <-> - Pioneers of Frontier
var stewardship: int = 0
var solidarity: int = 0
var tradition: int = 0

var chronicle: Array = [] # Array of {turn: int, age: int, kind: String, title: String, body: String}


func reset() -> void:
	stewardship = 0
	solidarity = 0
	tradition = 0
	chronicle.clear()


func shift(d_stew: int, d_sol: int, d_trad: int, reason: String = "", turn: int = 1, age: int = 1) -> void:
	var prev_docs := _get_doctrine_ids()
	stewardship = clampi(stewardship + d_stew, -10, 10)
	solidarity = clampi(solidarity + d_sol, -10, 10)
	tradition = clampi(tradition + d_trad, -10, 10)
	var now_docs := _get_doctrine_ids()
	for did in now_docs:
		if not (did in prev_docs):
			var info := _get_doctrine_info(did)
			add_chronicle(turn, age, "ethos", "Doctrine Awakened: %s" % String(info["name"]),
				"Guided by %s, humanity embraced %s — %s" % [
					reason if not reason.is_empty() else "its defining choices",
					String(info["name"]),
					String(info["effect_short"]),
				])


func add_chronicle(turn: int, age: int, kind: String, title: String, body: String) -> void:
	chronicle.append({
		"turn": turn,
		"age": age,
		"kind": kind,
		"title": title,
		"body": body,
	})
	if chronicle.size() > 80:
		chronicle.pop_front()


func apply_card_ethos(card: Dictionary, turn: int, age: int) -> void:
	var cid := String(card.get("id", ""))
	var ctype := String(card.get("type", ""))
	if ctype == "BURDEN":
		return
	var d_stew := 0
	var d_sol := 0
	var d_trad := 0

	# Carbon & ecology footprint
	var carbon := int(card.get("carbon_per_turn", 0))
	if carbon < 0:
		d_stew += 2
	elif carbon > 0:
		d_stew -= 2

	# Thematic card ethos signatures
	if cid in ["herb_apothecary", "aqueduct", "botanical_gardens", "solar_farm", "megabattery_park",
			"atmospheric_scrubber", "arcology_dome", "synth_biosphere", "oneill_habitat", "desalination_plant",
			"ozone_protocol", "climate_accord", "climate_thermostat_act", "relic_voyager_golden_record"]:
		d_stew += 1
	elif cid in ["coal_plant", "steel_factory", "coke_smelter", "assembly_plant", "turbine_station",
			"chemical_works", "belt_foundry", "mercury_disassembler", "smart_matter_yard", "relic_bessemer_patent"]:
		d_stew -= 1

	if cid in ["civic_bathhouse", "plague_sanctuary", "royal_infirmary", "modern_hospital", "surgical_pavilion",
			"rehab_institute", "neural_commons", "connectome_sanctuary", "workers_charter", "who_initiative",
			"harmonic_ascension", "printing_house", "ai_safety_core", "interpretability_lab", "formal_proof_audit"]:
		d_sol += 2
	elif cid in ["chariot_garrison", "bronze_phalanx", "castle_keep", "compute_cluster", "antimatter_collider",
			"penrose_engine", "imperial_decree", "bastion_volley"]:
		d_sol -= 1

	if cid in ["storyteller_circle", "elder_hall", "clay_archive", "ziggurat_temple", "great_library",
			"cathedral_university", "scholarly_fellowship", "cosmic_seed_vault", "grand_amphitheater",
			"relic_gilgamesh_tablet", "relic_magna_carta"]:
		d_trad += 2
	elif cid in ["observatory", "royal_academy", "silicon_fab", "quantum_core", "cloud_datacenter",
			"orbital_megaport", "space_elevator_anchor", "transcendence_conduit", "matrioshka_brain",
			"metric_weaver", "age_of_reason", "global_hackathon"]:
		d_trad -= 2

	if d_stew != 0 or d_sol != 0 or d_trad != 0:
		shift(d_stew, d_sol, d_trad, String(card.get("name", cid)), turn, age)


static func preview_dilemma_ethos(choice: Dictionary) -> Dictionary:
	var explicit: Dictionary = choice.get("ethos", {})
	if not explicit.is_empty():
		return {
			"stewardship": int(explicit.get("stewardship", 0)),
			"solidarity": int(explicit.get("solidarity", 0)),
			"tradition": int(explicit.get("tradition", 0)),
		}
	var eff: Dictionary = choice.get("effects", {})
	var d_stew := 0
	var d_sol := 0
	var d_trad := 0
	if int(eff.get("climate_cool", 0)) > 0 or int(eff.get("climate_heat", 0)) < 0:
		d_stew += 2
	if int(eff.get("climate_heat", 0)) > 0:
		d_stew -= 2
	if int(eff.get("alignment_boost", 0)) > 0 or int(eff.get("golden_age_boost", 0)) >= 40:
		d_sol += 2
	var risk: Dictionary = eff.get("risk", {})
	if int(risk.get("eco", 0)) < 0 and d_stew == 0:
		d_stew += 1
	if int(risk.get("eco", 0)) >= 2 and d_stew == 0:
		d_stew -= 1
	if int(risk.get("soc", 0)) < 0 or int(eff.get("spawn_dependent", 0)) > 0:
		d_sol += 2
	if int(risk.get("soc", 0)) >= 2 or int(risk.get("hub", 0)) >= 2 or int(risk.get("ai", 0)) >= 2:
		d_sol -= 2
	if float(eff.get("casualty_chance", 0.0)) > 0.0:
		d_sol -= 1
	if eff.has("spawn_genius"):
		d_trad -= 1
	if int(eff.get("delay_all_threats", 0)) > 0:
		d_trad += 1
	return {
		"stewardship": d_stew,
		"solidarity": d_sol,
		"tradition": d_trad,
	}


static func format_ethos_tags(deltas: Dictionary) -> Array[String]:
	var tags: Array[String] = []
	var st := int(deltas.get("stewardship", 0))
	var so := int(deltas.get("solidarity", 0))
	var tr := int(deltas.get("tradition", 0))
	if st > 0:
		tags.append("+%d Earth Stewards" % st)
	elif st < 0:
		tags.append("+%d Titan Extractors" % absi(st))
	if so > 0:
		tags.append("+%d Solidarity" % so)
	elif so < 0:
		tags.append("+%d Vanguard Ambition" % absi(so))
	if tr > 0:
		tags.append("+%d Keepers of Memory" % tr)
	elif tr < 0:
		tags.append("+%d Frontier Pioneers" % absi(tr))
	return tags


func apply_dilemma_ethos(choice: Dictionary, title: String, turn: int, age: int) -> void:
	var deltas := preview_dilemma_ethos(choice)
	var d_stew := int(deltas["stewardship"])
	var d_sol := int(deltas["solidarity"])
	var d_trad := int(deltas["tradition"])
	if d_stew != 0 or d_sol != 0 or d_trad != 0:
		shift(d_stew, d_sol, d_trad, title, turn, age)


func _get_doctrine_ids() -> Array[String]:
	var ids: Array[String] = []
	if stewardship >= 3:
		ids.append("earth_stewards")
	elif stewardship <= -3:
		ids.append("titan_extractors")
	if solidarity >= 3:
		ids.append("covenant_solidarity")
	elif solidarity <= -3:
		ids.append("vanguard_ambition")
	if tradition >= 3:
		ids.append("keepers_memory")
	elif tradition <= -3:
		ids.append("pioneers_frontier")
	return ids


static func _get_doctrine_info(did: String) -> Dictionary:
	match did:
		"earth_stewards":
			return {
				"id": "earth_stewards", "name": "Earth Stewards", "axis": "Stewardship",
				"color": Color(0.36, 0.94, 0.64),
				"effect_short": "+15% Food, -1 Climate Heat/t (Age 7+), +10% Disaster Resilience",
			}
		"titan_extractors":
			return {
				"id": "titan_extractors", "name": "Titan Extractors", "axis": "Extraction",
				"color": Color(1.0, 0.62, 0.32),
				"effect_short": "+20% Materials, -10% Build Cost (+1 Carbon/t in Ages 7–9)",
			}
		"covenant_solidarity":
			return {
				"id": "covenant_solidarity", "name": "Covenant of Solidarity", "axis": "Solidarity",
				"color": Color(0.54, 0.90, 1.0),
				"effect_short": "-0.12 Mortality, +2 Civic Cohesion, +15% Golden Age, Dependents +1 Ins",
			}
		"vanguard_ambition":
			return {
				"id": "vanguard_ambition", "name": "Vanguard of Ambition", "axis": "Ambition",
				"color": Color(0.96, 0.56, 0.84),
				"effect_short": "+25% Genius Birth Chance, +15% Insight, +1 Breakthrough Tick on Eureka",
			}
		"keepers_memory":
			return {
				"id": "keepers_memory", "name": "Keepers of Memory", "axis": "Tradition",
				"color": Color(1.0, 0.86, 0.44),
				"effect_short": "+1 Max Hand Size, +20% Golden Age Momentum",
			}
		"pioneers_frontier":
			return {
				"id": "pioneers_frontier", "name": "Pioneers of the Frontier", "axis": "Innovation",
				"color": Color(0.56, 0.82, 1.0),
				"effect_short": "+15% Insight, -12% Shop Card Costs",
			}
	return {}


func get_active_doctrines() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for did in _get_doctrine_ids():
		out.append(_get_doctrine_info(did))
	return out


func get_doctrine_modifiers() -> Dictionary:
	var mods := {
		"food_mult": 0.0,
		"materials_mult": 0.0,
		"insight_mult": 0.0,
		"build_cost_discount": 0.0,
		"shop_discount": 0.0,
		"mortality_reduction": 0.0,
		"disaster_resistance": 0.0,
		"genius_chance": 0.0,
		"golden_age_rate": 0.0,
		"hand_size_bonus": 0,
		"cohesion_bonus": 0,
		"climate_delta": 0,
		"dependent_insight": 0,
		"eureka_extra_tick": 0,
	}
	for did in _get_doctrine_ids():
		match did:
			"earth_stewards":
				mods["food_mult"] += 0.15
				mods["climate_delta"] -= 1
				mods["disaster_resistance"] += 0.10
			"titan_extractors":
				mods["materials_mult"] += 0.20
				mods["build_cost_discount"] += 0.10
				mods["climate_delta"] += 1
			"covenant_solidarity":
				mods["mortality_reduction"] += 0.12
				mods["cohesion_bonus"] += 2
				mods["golden_age_rate"] += 0.15
				mods["dependent_insight"] += 1
			"vanguard_ambition":
				mods["genius_chance"] += 0.25
				mods["insight_mult"] += 0.15
				mods["eureka_extra_tick"] += 1
			"keepers_memory":
				mods["hand_size_bonus"] += 1
				mods["golden_age_rate"] += 0.20
			"pioneers_frontier":
				mods["insight_mult"] += 0.15
				mods["shop_discount"] += 0.12
	return mods


func get_civilization_title(age: int, region_name: String = "Earth") -> String:
	var short_place := region_name.strip_edges()
	var lower := short_place.to_lower()
	if lower.contains("rift"):
		short_place = "the Rift Valley"
	elif lower.contains("tigris") or lower.contains("mesopotam"):
		short_place = "Tigris-Euphrates"
	elif lower.contains("aegean") or lower.contains("levant") or lower.contains("mediterranean"):
		short_place = "the Aegean"
	elif lower.contains("yellow"):
		short_place = "the Yellow River"
	elif lower.contains("andean") or lower.contains("andes"):
		short_place = "the Andes"
	elif short_place.is_empty():
		short_place = "Terra"
	var adj := "Enduring"
	var best_mag := 0
	if abs(stewardship) > best_mag:
		best_mag = abs(stewardship)
		adj = "Verdant" if stewardship > 0 else "Iron-Forged"
	if abs(solidarity) > best_mag:
		best_mag = abs(solidarity)
		adj = "Harmonic" if solidarity > 0 else "Ascendant"
	if abs(tradition) > best_mag:
		best_mag = abs(tradition)
		adj = "Ancestral" if tradition > 0 else "Luminous"

	if age <= 1:
		return "The %s Hearth-Tribe" % adj if best_mag >= 2 else "The First Tribe of %s" % short_place
	elif age == 2:
		return "The %s River Clans" % adj
	elif age <= 4:
		return "The %s Polis of %s" % [adj, short_place]
	elif age <= 6:
		return "The %s Commonwealth" % adj
	elif age <= 8:
		return "The %s Republic of Terra" % adj
	elif age <= 10:
		return "The %s Planetary Union" % adj
	elif age == 11:
		return "The %s Solar Federation" % adj
	return "The %s Architects of Sol" % adj


static func get_era_vignette(age: int, civ_title: String) -> Dictionary:
	match age:
		1:
			return {
				"age": 1,
				"art_key": "hearth_fire",
				"epoch": "AGE I · PALEOLITHIC DAWN",
				"headline": "Two Souls Beneath an Unforgiving Sky",
				"prose": "No walls, no grain, no metal — only bare hands, sparks struck from flint, and the fragile warmth of one another. Keep the hearth alive, read the coming frost, and kindle the first spark of human memory.",
				"retired": "",
				"awakened": "✦ PRIMARY SURVIVAL: Food, Stone & Timber, Hearth Warmth, & Tribal Lore",
			}
		2:
			return {
				"age": 2,
				"art_key": "river_farmstead",
				"epoch": "AGE II · THE AGRARIAN DAWN",
				"headline": "The River Remembers the Seed",
				"prose": "%s stepped out of the wild valley and taught the earth to feed tenfold. With tilled soil and sealed granaries come turning Seasons — and the first clans who dare to plan beyond tomorrow." % civ_title,
				"retired": "",
				"awakened": "✦ AWAKENED: 4-Turn Seasons, Granary Storage Cap, Soil Fertility & Specialist Halls",
			}
		3:
			return {
				"age": 3,
				"art_key": "art_bronze_ziggurat",
				"epoch": "AGE III · THE BRONZE AGE",
				"headline": "Copper, Tin, and the First Written Word",
				"prose": "Out of glowing kilns pours liquid bronze; into wet clay, scribes press the first laws and epics of %s. Cities now rise taller than any forest — and must hold their people together in Civic Cohesion." % civ_title,
				"retired": "✕ SHIFTED: Hearth Warmth becomes contextual (only rises if Cold/Ash threatens)",
				"awakened": "✦ AWAKENED: Civic Cohesion (Harmony vs Unrest), Trade Barges & Civic Decrees",
			}
		4:
			return {
				"age": 4,
				"art_key": "art_classical_aqueduct",
				"epoch": "AGE IV · CLASSICAL ANTIQUITY",
				"headline": "Marble Columns and Wine-Dark Seas",
				"prose": "%s consolidates its ancient villages into a gleaming realm of aqueducts, iron mountains, and sea-faring harbors. Philosophers measure the circumference of Earth while empires test the limits of civic order." % civ_title,
				"retired": "✕ CONSOLIDATED: Ancient village clusters merge into Capital Legacy yields",
				"awakened": "✦ AWAKENED: Mountain Iron Mining, Ocean Maritime Trade Networks & Great Libraries",
			}
		5:
			return {
				"age": 5,
				"art_key": "art_medieval_cathedral",
				"epoch": "AGE V · THE MEDIEVAL AGE",
				"headline": "Windmills, Cathedrals, and the Long Winter",
				"prose": "Heavy plows turn dark northern loam while stone keeps and guildhalls shelter %s through famine and pestilence. Inside candlelit scriptoria and universities, algebra and optics quietly sharpen the future." % civ_title,
				"retired": "",
				"awakened": "✦ AWAKENED: Three-Field Rotation, Blast Furnaces, Craft Guilds & Plague Sanctuaries",
			}
		6:
			return {
				"age": 6,
				"art_key": "art_renaissance_observatory",
				"epoch": "AGE VI · THE RENAISSANCE",
				"headline": "Ink, Brass, and the Horizon Broken Open",
				"prose": "Movable type carries a single idea across an entire continent overnight! %s raises brass telescopes to Jupiter's moons, unleashing Stage 1 Dependent Empowerment as scholars and artisans of every body shape the Enlightenment." % civ_title,
				"retired": "✕ CONSOLIDATED: Regional districts consolidate across a 91-hex continent",
				"awakened": "✦ AWAKENED: Printing Press (Stage 1 Dependent Insight), Ocean Caravels & Calculus",
			}
		7:
			return {
				"age": 7,
				"art_key": "art_industrial_rail",
				"epoch": "AGE VII · THE INDUSTRIAL AGE",
				"headline": "Steam, Steel, and the Rising Sky",
				"prose": "Humanity leaves the age of wood and hearth-fire behind forever. %s cables its cities to humming dynamos and Bessemer furnaces — unlocking breathtaking production while the sky begins to warm with carbon." % civ_title,
				"retired": "✕ RETIRED FOREVER: Paleolithic Hearth Warmth is obsolete!",
				"awakened": "⚡ AWAKENED: Electrical Power Grid (150% Powered / 50% Brownout) & Planetary CO2 Heat",
			}
		8:
			return {
				"age": 8,
				"art_key": "art_atomic_rocket",
				"epoch": "AGE VIII · THE ATOMIC AGE",
				"headline": "The Split Atom and Footprints on the Moon",
				"prose": "%s unlocks the fire inside the nucleus itself and rides pillars of flame above the atmosphere. Assistive medicine empowers millions, even as a single miscalculation could wrap Earth in nuclear ash." % civ_title,
				"retired": "",
				"awakened": "✦ AWAKENED: Nuclear Fission, Orbital Rockets, Silicon ICs & Stage 2 Dependent Tech",
			}
		9:
			return {
				"age": 9,
				"art_key": "art_counter_climate",
				"epoch": "AGE IX · THE INFORMATION AGE — PLANET EARTH",
				"headline": "A Pale Blue Dot Wired in Light",
				"prose": "For the first time, %s looks back and sees the ENTIRE living Earth suspended in velvet night. Local valleys dissolve into a single planetary home governed by clean power, atmospheric healing, and the birth of artificial minds." % civ_title,
				"retired": "✕ RETIRED: Regional Seasons & Granary Spoilage (conquered by Global Logistics!)",
				"awakened": "✦ AWAKENED: Full 3D Rotating Planet Earth, Global Compute & AI Alignment Race",
			}
		10:
			return {
				"age": 10,
				"art_key": "art_singularity_fusion",
				"epoch": "AGE X · THE SINGULARITY AGE",
				"headline": "Star-Fire Bottled, Minds Awakened",
				"prose": "Inside superconducting tokamaks, %s ignites miniature suns while frontier superintelligence awakens across planetary clusters. Will humanity lock its deepest values into its creations — and uplift every Dependent mind through Neural Accessibility?" % civ_title,
				"retired": "",
				"awakened": "✦ AWAKENED: Nuclear Fusion, Mechanistic AI Alignment & Stage 3 Neural Accessibility",
			}
		11:
			return {
				"age": 11,
				"art_key": "art_interplanetary_mars",
				"epoch": "AGE XI · THE INTERPLANETARY AGE",
				"headline": "Cradle No Longer — The Solar Commonwealth",
				"prose": "An equatorial Orbital Ring now gleams around Earth as %s tethers the sky with Space Elevators, blooms greenhouses beneath Martian domes, and raises magnetic shields against the dark cosmos." % civ_title,
				"retired": "✕ MASTERED: Planetary Climate mastered — Exotic Mass & Stellar Energy take command",
				"awakened": "✦ AWAKENED: Geostationary Orbital Ring, Mars Colonies & Planetary Defense Lasers",
			}
		12:
			return {
				"age": 12,
				"art_key": "art_posthuman_dyson",
				"epoch": "AGE XII · THE POST-HUMAN HORIZON",
				"headline": "Beyond Hunger, Beyond Entropy, Beyond 3D Spacetime",
				"prose": "A golden Dyson Swarm encircles the Sun as %s stands at the final Great Filter. Upload consciousness to transcend biological hunger, stabilize the quantum vacuum, and construct all 3 Transcendence Megaprojects to carry humanity's spark into eternity." % civ_title,
				"retired": "✕ TRANSCENDED: Consciousness Uploading retires biological Food upkeep forever (∞ UPLOADED!)",
				"awakened": "★ FINAL GOAL: Dyson Swarm + Matrioshka Brain + Transcendence Conduit → ASCENSION!",
			}
	return {"age": age, "art_key": "hearth_fire", "epoch": "AGE %d" % age, "headline": "A New Chapter", "prose": "Humanity advances.", "retired": "", "awakened": ""}


static func get_genius_quote(gname: String, disc: String) -> String:
	var quotes := {
		"Imhotep": "\"Build in stone so memory outlives the flood.\"",
		"Archimedes": "\"Give me a place to stand, and I shall move the Earth.\"",
		"Hypatia": "\"Reserve your right to think, for even to think wrongly is better than not to think at all.\"",
		"Euclid": "\"There is no royal road to geometry.\"",
		"Hippocrates": "\"Wherever the art of Medicine is loved, there is also a love of Humanity.\"",
		"Hammurabi": "\"That the strong might not injure the weak, I set down law in stone.\"",
		"Leonardo da Vinci": "\"Learning never exhausts the mind.\"",
		"Galileo Galilei": "\"And yet it moves.\"",
		"Isaac Newton": "\"If I have seen further, it is by standing on the shoulders of giants.\"",
		"Johannes Gutenberg": "\"It is a press, certainly, but a press from which shall flow inexhaustible streams.\"",
		"Ibn Sina": "\"The knowledge of anything is not complete unless its causes are known.\"",
		"Al-Khwarizmi": "\"What is easiest and most useful in arithmetic, men constantly require.\"",
		"Marie Curie": "\"Nothing in life is to be feared, it is only to be understood.\"",
		"Albert Einstein": "\"Imagination is more important than knowledge.\"",
		"Nikola Tesla": "\"The present is theirs; the future, for which I really worked, is mine.\"",
		"Ada Lovelace": "\"The Analytical Engine weaves algebraical patterns just as the Jacquard loom weaves flowers.\"",
		"Alan Turing": "\"We can only see a short distance ahead, but we can see plenty there that needs to be done.\"",
		"Rosalind Franklin": "\"Science and everyday life cannot and should not be separated.\"",
		"Grace Hopper": "\"A ship in port is safe, but that is not what ships are built for.\"",
		"Katherine Johnson": "\"Like what you do, and then you will do your best.\"",
		"Louis Pasteur": "\"Chance favors the prepared mind.\"",
		"Charles Darwin": "\"Endless forms most beautiful and most wonderful have been, and are being, evolved.\"",
		"Florence Nightingale": "\"How very little can be done under the spirit of fear.\"",
		"Emmy Noether": "\"Every symmetry of nature guards a timeless conservation law.\"",
		"Jennifer Doudna": "\"The power to edit life carries the sacred duty to heal it wisely.\"",
		"Tim Berners-Lee": "\"This is for everyone.\"",
	}
	if quotes.has(gname):
		return String(quotes[gname])
	match disc:
		"Engineering": return "\"Shape the world with steady hands, and shelter will endure.\""
		"Biology": return "\"Every seed, every heartbeat is a promise kept against extinction.\""
		"Physics": return "\"Look past the dark — the universe is written in light and law.\""
		"Math": return "\"In number and symmetry, we outrun the chaos of time.\""
		"Society": return "\"No lone spark survives the winter; together we become a sun.\""
		"Compute": return "\"May the minds we build remember the tenderness that made us human.\""
	return "\"A single mind can bend the arc of an entire era.\""


func build_soul_epitaph(victory: bool, age: int, region_name: String, fatal_name: String) -> String:
	var title := get_civilization_title(age, region_name)
	var docs := get_active_doctrines()
	var ethos_phrase := "seeking balance amid storm and starlight"
	if not docs.is_empty():
		var dnames: Array[String] = []
		for d in docs:
			dnames.append(String(d["name"]))
		ethos_phrase = "remembered as " + " & ".join(dnames)
	if victory:
		return "%s — %s — carried the fragile spark lit in %s all the way across twelve Ages, past every Great Filter, and stepped together beyond 3D spacetime." % [
			title, ethos_phrase, region_name
		]
	return "Here ends the chronicle of %s (%s). Born in %s and felled in Age %d by %s — yet every lesson they bought in hardship now echoes forward inside humanity's Genome." % [
		title, ethos_phrase, region_name, age, fatal_name
	]


func serialize() -> Dictionary:
	return {
		"stewardship": stewardship,
		"solidarity": solidarity,
		"tradition": tradition,
		"chronicle": chronicle.duplicate(true),
	}


func deserialize(d: Dictionary) -> void:
	stewardship = int(d.get("stewardship", 0))
	solidarity = int(d.get("solidarity", 0))
	tradition = int(d.get("tradition", 0))
	chronicle = d.get("chronicle", []).duplicate(true)
