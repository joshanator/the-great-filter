class_name CardArt
extends Control

## Crisp procedural vector illustration window for every card in The Great Filter.
## Draws bespoke atmospheric miniature dioramas & iconic emblems with layered skies,
## terrain silhouettes, firelight glow, and subtle framing — zero external paid assets.

static var _tex_cache: Dictionary = {}

var card_id: String = ""
var card_type: String = "STRUCTURE"
var mesh_type: String = ""
var accent_color: Color = Color(0.88, 0.68, 0.34)
var _art_tex: Texture2D = null


static func _get_card_texture(cid: String) -> Texture2D:
	if cid.is_empty():
		return null
	if _tex_cache.has(cid):
		return _tex_cache[cid] as Texture2D
	var tex: Texture2D = null
	for ext: String in [".jpg", ".png"]:
		var res_path := "res://assets/cards/%s%s" % [cid, ext]
		var abs_path := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var img := Image.new()
			if img.load(abs_path) == OK:
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
				break
		if ResourceLoader.exists(res_path):
			var loaded := ResourceLoader.load(res_path)
			if loaded is Texture2D:
				tex = loaded as Texture2D
				break
	_tex_cache[cid] = tex
	return tex


func setup(card: Dictionary, accent: Color) -> void:
	card_id = String(card.get("id", ""))
	card_type = String(card.get("type", "STRUCTURE"))
	mesh_type = String(card.get("mesh_type", ""))
	accent_color = accent
	_art_tex = _get_card_texture(card_id)
	if _art_tex == null:
		_art_tex = _get_card_texture(_resolve_curated_art_key(card))
	custom_minimum_size = Vector2(0, 84)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func setup_hero_banner(art_key: String, accent: Color, height: float = 152.0) -> void:
	card_id = art_key
	card_type = "RELIC"
	mesh_type = ""
	accent_color = accent
	_art_tex = _get_card_texture(art_key)
	custom_minimum_size = Vector2(0, height)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


static func _resolve_curated_art_key(card: Dictionary) -> String:
	var cid := String(card.get("id", ""))
	var ctype := String(card.get("type", "STRUCTURE"))
	var mesh := String(card.get("mesh_type", ""))
	var age := int(card.get("age", 1))

	if ctype == "RELIC":
		# Guarantee 3 completely distinct thematic painterly artworks in every Age 2-12 Reformation Relic Draft!
		if cid.contains("voyager_golden_record"):
			return "art_counter_climate" # Pale Blue Dot Photograph
		if cid.contains("voyager_plate"):
			return "art_relic_modern" # Golden Voyager Disc
		if cid.contains("mars"):
			return "art_interplanetary_mars"
		if cid.contains("lunar") or cid.contains("moon") or cid.contains("apollo"):
			return "art_interplanetary_lunar"
		if cid.contains("rocket") or cid.contains("orbital"):
			return "art_atomic_rocket"
		if cid.contains("chain") or cid.contains("manhattan") or cid.contains("nuclear") or cid.contains("atom") or cid.contains("curie"):
			return "art_atomic_reactor"
		if cid.contains("fusion") or cid.contains("tokamak") or cid.contains("solar"):
			return "art_singularity_fusion"
		if cid.contains("dyson") or cid.contains("crown_of_sol") or cid.contains("star") or cid.contains("kardashev"):
			return "art_posthuman_dyson"
		if cid.contains("seed_of_cosmos") or cid.contains("akashic"):
			return "art_posthuman_vault"
		if cid.contains("conduit") or cid.contains("omega") or cid.contains("transcend") or cid.contains("upload"):
			return "art_posthuman_conduit"
		if cid.contains("ai") or cid.contains("turing") or cid.contains("align") or cid.contains("neural"):
			return "art_singularity_ai_safety"
		if cid.contains("wafer") or cid.contains("silicon"):
			return "art_atomic_cleanroom"
		if cid.contains("quantum") or cid.contains("photonic"):
			return "art_quantum_nexus"
		if cid.contains("aslov") or cid.contains("compact") or cid.contains("treaty") or cid.contains("accord") or cid.contains("pax") or cid.contains("medici"):
			return "art_counter_treaty"
		if cid.contains("internet") or cid.contains("web") or cid.contains("arpanet"):
			return "art_info_datacenter"
		if cid.contains("elevator") or cid.contains("ring") or cid.contains("seed"):
			return "art_interplanetary_elevator"
		if cid.contains("dynamo"):
			return "art_industrial_dynamo"
		if cid.contains("steam") or cid.contains("watt") or cid.contains("engine") or cid.contains("rail"):
			return "art_industrial_rail"
		if cid.contains("bessemer"):
			return "art_industrial_foundry"
		if cid.contains("crispr") or cid.contains("mrna") or cid.contains("gene") or cid.contains("biosphere"):
			return "art_counter_bio"
		if cid.contains("ibn_sina") or cid.contains("canon"):
			return "herb_apothecary"
		if cid.contains("penicillin") or cid.contains("vaccine") or cid.contains("pasteur"):
			return "art_industrial_hospital"
		if cid.contains("astrolabe") or cid.contains("principia") or cid.contains("galileo") or cid.contains("newton") or cid.contains("telescope") or cid.contains("antikythera"):
			return "art_renaissance_observatory"
		if cid.contains("gutenberg") or cid.contains("press"):
			return "art_renaissance_press"
		if cid.contains("archimedes"):
			return "art_classical_aqueduct"
		if cid.contains("alexandria") or cid.contains("library") or cid.contains("codex"):
			return "art_classical_library"
		if cid.contains("compass") or cid.contains("caravel"):
			return "art_renaissance_caravel"
		if cid.contains("uluburun") or cid.contains("trireme") or cid.contains("harbor"):
			return "art_classical_harbor"
		if cid.contains("magna") or cid.contains("cathedral") or cid.contains("charter"):
			return "art_medieval_cathedral"
		if cid.contains("castle"):
			return "art_medieval_citadel"
		if cid.contains("gilgamesh"):
			return "clay_archive"
		if cid.contains("hammurabi") or cid.contains("bronze"):
			return "art_bronze_ziggurat"
		return "art_relic_ancient" if age <= 6 else "art_relic_modern"
	if ctype == "COUNTERMEASURE":
		if age <= 2:
			return "warmth_expedition"
		if cid.contains("mrna") or cid.contains("vaccin") or cid.contains("variolation") or cid.contains("quarantine") or cid.contains("bio") or cid.contains("plague"):
			return "art_counter_bio"
		if cid.contains("climate") or cid.contains("ozone") or cid.contains("clean_air") or cid.contains("thermostat") or cid.contains("weather") or cid.contains("carbon"):
			return "art_counter_climate"
		if cid.contains("treaty") or cid.contains("decree") or cid.contains("accord") or cid.contains("peace") or cid.contains("pact"):
			return "art_counter_treaty"
		if cid.contains("value_lock") or cid.contains("kill_switch") or cid.contains("cyber") or cid.contains("emp") or cid.contains("higgs") or cid.contains("firewall"):
			return "art_counter_cyber"
		if cid.contains("relativistic_shield") or cid.contains("solar_shield"):
			return "art_interplanetary_shield"
		if cid.contains("asteroid") or cid.contains("laser") or cid.contains("kessler") or cid.contains("debris") or cid.contains("orbital"):
			return "art_atomic_satellite"
		if cid.contains("bastion") or cid.contains("garrison"):
			return "art_medieval_citadel"
		return "art_countermeasure_shield"
	if ctype == "POLICY":
		if age <= 2:
			return "supply_forage" if cid.contains("forage") or cid.contains("harvest") or cid.contains("barter") else "spark_of_curiosity"
		if cid.contains("caravan") or cid.contains("silk") or cid.contains("atlas"):
			return "art_silk_caravan"
		if cid.contains("guild") or cid.contains("merchant"):
			return "art_medieval_guildhall"
		if cid.contains("caravel") or cid.contains("maritime") or cid.contains("ocean") or cid.contains("voyage"):
			return "art_renaissance_caravel"
		if cid in ["lunar_mission"]:
			return "art_interplanetary_lunar"
		if cid in ["torchship_fleet"]:
			return "art_interplanetary_kuiper"
		if cid in ["deep_space_beacon"]:
			return "art_atomic_rocket"
		if cid in ["metric_weaver", "harmonic_ascension"]:
			return "art_posthuman_conduit"
		if cid in ["formal_proof_audit", "alignment_audit"]:
			return "art_counter_cyber"
		if cid in ["global_hackathon"]:
			return "art_quantum_nexus"
		return "art_policy_charter"

	# High-specificity Structure overrides across Eras
	if cid.contains("phalanx") or cid.contains("chariot"):
		return "art_bronze_phalanx"
	if cid.contains("mint"):
		return "art_classical_mint"
	if cid.contains("amphitheater") or cid.contains("colosseum") or cid.contains("agora"):
		return "art_classical_amphitheater"
	if cid.contains("lighthouse"):
		return "art_classical_lighthouse"
	if cid.contains("royal_granary") or cid.contains("tithe_barn"):
		return "art_medieval_granary"
	if cid.contains("clocktower") or cid.contains("clockwork"):
		return "art_medieval_clocktower"
	if cid.contains("guildhall") or cid.contains("guild"):
		return "art_medieval_guildhall"
	if cid.contains("chemical_works") or cid.contains("alchemical"):
		return "art_industrial_chemical"
	if cid.contains("botanical") or cid.contains("arboretum"):
		return "art_renaissance_botanical"
	if cid.contains("shipyard") or cid.contains("oceanic"):
		return "art_renaissance_caravel"
	if cid.contains("turbine") or cid.contains("telegraph") or cid.contains("broadcast") or cid.contains("dynamo"):
		return "art_industrial_dynamo"
	if cid.contains("airhub") or cid.contains("airport") or cid.contains("jet"):
		return "art_atomic_jetport"
	if cid.contains("silicon_fab") or cid.contains("robotic_mega") or cid.contains("semiconductor"):
		return "art_atomic_cleanroom"
	if cid.contains("megabattery") or cid.contains("battery"):
		return "art_info_battery"
	if cid.contains("subsea") or cid.contains("fiber"):
		return "art_info_subsea_fiber"
	if cid.contains("maglev"):
		return "art_singularity_maglev"
	if cid.contains("mag_shield") or cid.contains("femto_lattice") or cid.contains("heliosph"):
		return "art_interplanetary_shield"
	if cid.contains("kuiper") or cid.contains("comet") or cid.contains("belt_foundry"):
		return "art_interplanetary_kuiper"
	if cid.contains("oneill") or cid.contains("habitat_cyl"):
		return "art_interplanetary_oneill"
	if cid.contains("venus_aerostat") or cid.contains("aerostat"):
		return "art_interplanetary_venus"
	if cid.contains("penrose") or cid.contains("zero_point") or cid.contains("kugelblitz"):
		return "art_posthuman_penrose"
	if cid.contains("seed_vault") or cid.contains("akashic") or cid.contains("multiverse"):
		return "art_posthuman_vault"
	if cid.contains("nanofab") or cid.contains("synth_biosphere") or cid.contains("connectome") or cid.contains("molecular"):
		return "art_singularity_nanofab"
	if cid.contains("matrioshka"):
		return "art_posthuman_matrioshka"
	if cid.contains("hydro") or cid.contains("dam") or cid.contains("tidal") or cid.contains("desalin") or cid.contains("geotherm"):
		return "art_industrial_hydro"
	if cid.contains("lunar") or cid.contains("mass_driver") or cid.contains("asteroid") or cid.contains("mercury_mass"):
		return "art_interplanetary_lunar"
	if cid.contains("agribus") or cid.contains("fertilizer") or cid.contains("vertical_farm") or cid.contains("hydroponic") or cid.contains("synthetic_food"):
		return "art_green_agribusiness"
	if cid.contains("satellite") or cid.contains("orbital_solar") or cid.contains("orbital_ring") or cid.contains("defense_laser") or cid.contains("comms_array"):
		return "art_atomic_satellite"

	# Curated Structure Art by architectural family & era
	match mesh:
		"ziggurat":
			return "art_bronze_ziggurat"
		"library":
			if cid.contains("printing") or cid.contains("press"):
				return "art_renaissance_press"
			return "art_classical_library"
		"aqueduct":
			return "art_classical_aqueduct"
		"port":
			if age >= 5 and age <= 7:
				return "art_renaissance_caravel"
			return "art_classical_harbor" if age <= 8 else "art_interplanetary_mars"
		"castle":
			return "art_medieval_citadel"
		"windmill":
			return "art_medieval_windmill"
		"cathedral", "apothecary":
			return "art_medieval_cathedral" if age >= 3 else "herb_apothecary"
		"observatory":
			if age <= 2:
				return "clay_archive"
			return "art_renaissance_observatory" if age <= 7 else "art_atomic_satellite"
		"bank":
			return "art_classical_library" if age <= 4 else "art_medieval_guildhall"
		"university":
			if age <= 5:
				return "art_medieval_cathedral"
			if age == 6:
				return "art_renaissance_observatory"
			if age <= 9:
				return "art_industrial_hospital"
			return "art_singularity_ai_safety"
		"foundry", "coal_plant", "factory":
			if age <= 5 and mesh == "foundry":
				return "art_bronze_forge"
			if cid.contains("rail") or cid.contains("steel") or cid.contains("assembly"):
				return "art_industrial_rail"
			if age <= 9:
				return "art_industrial_foundry"
			return "art_singularity_nanofab" if age == 10 else "art_interplanetary_mars"
		"hospital":
			return "art_industrial_hospital"
		"biotech":
			return "art_counter_bio"
		"nuclear_plant":
			return "art_atomic_reactor"
		"launchpad":
			return "art_atomic_rocket" if age <= 9 else "art_interplanetary_mars"
		"datacenter":
			if cid.contains("quantum") or cid.contains("compute") or cid.contains("mind_node"):
				return "art_quantum_nexus"
			return "art_info_datacenter"
		"solar_farm", "scrubber":
			return "art_info_renewables"
		"fusion":
			if cid.contains("maglev"):
				return "art_industrial_rail"
			return "art_singularity_fusion"
		"ai_safety":
			if cid.contains("cyber") or cid.contains("zero_trust") or cid.contains("firewall"):
				return "art_counter_cyber"
			return "art_singularity_ai_safety"
		"arcology":
			if cid.contains("sunshade") or cid.contains("climate"):
				return "art_counter_climate"
			return "art_singularity_arcology"
		"space_elevator":
			return "art_interplanetary_elevator"
		"planetary_laser":
			return "art_atomic_satellite"
		"dyson":
			return "art_posthuman_dyson"
		"matrioshka":
			return "art_posthuman_matrioshka"
		"conduit":
			return "art_posthuman_conduit"
		"archive":
			return "clay_archive" if age <= 2 else ("art_classical_library" if age <= 6 else "art_posthuman_conduit")
		"tower":
			if age <= 2:
				return "watchtower"
			if age <= 4:
				return "art_classical_lighthouse"
			if cid.contains("clock"):
				return "art_medieval_guildhall"
			if age <= 6:
				return "art_medieval_citadel"
			return "art_info_datacenter"
		"workshop":
			if age <= 2:
				return "flint_workshop"
			if age <= 3:
				return "art_bronze_forge"
			if cid.contains("lens") or cid.contains("clock"):
				return "art_medieval_guildhall"
			return "art_renaissance_press"
		"farm", "granary", "canal":
			if age <= 2:
				return "river_farmstead" if mesh == "farm" else ("granary" if mesh == "granary" else "irrigation_canal")
			if mesh == "canal":
				return "art_classical_aqueduct"
			if age <= 3:
				return "art_bronze_ziggurat"
			if age <= 6:
				return "art_medieval_windmill"
			return "art_green_agribusiness"
		"hall":
			return "elder_hall" if age <= 2 else ("art_bronze_ziggurat" if age == 3 else ("art_classical_lighthouse" if age == 4 else ("art_medieval_guildhall" if age == 5 else "art_policy_charter")))
		"camp":
			return "forager_camp"

	if age <= 3:
		return "art_bronze_ziggurat"
	elif age == 4:
		return "art_classical_library"
	elif age == 5:
		return "art_medieval_citadel"
	elif age == 6:
		return "art_renaissance_press"
	elif age == 7:
		return "art_industrial_foundry"
	elif age == 8:
		return "art_atomic_reactor"
	elif age == 9:
		return "art_info_datacenter"
	elif age == 10:
		return "art_singularity_fusion"
	elif age == 11:
		return "art_interplanetary_elevator"
	return "art_posthuman_dyson"


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 10.0 or h < 10.0:
		return

	if _art_tex != null:
		# Aspect-covered centered crop so the painterly 16:9 illustration fills cleanly with zero distortion
		var tsz := _art_tex.get_size()
		var target_aspect := w / h
		var src_aspect := tsz.x / maxf(1.0, tsz.y)
		var src_rect := Rect2(Vector2.ZERO, tsz)
		if src_aspect > target_aspect:
			var crop_w := tsz.y * target_aspect
			src_rect = Rect2((tsz.x - crop_w) * 0.5, 0.0, crop_w, tsz.y)
		else:
			var crop_h := tsz.x / target_aspect
			src_rect = Rect2(0.0, (tsz.y - crop_h) * 0.5, tsz.x, crop_h)
		draw_texture_rect_region(_art_tex, Rect2(0.0, 0.0, w, h), src_rect, Color.WHITE)
		# Subtle vignette shadows along top & bottom edges for collectible-card depth
		_draw_vertical_gradient(Rect2(0.0, 0.0, w, 12.0), Color(0.0, 0.0, 0.0, 0.34), Color(0.0, 0.0, 0.0, 0.0), 4)
		_draw_vertical_gradient(Rect2(0.0, h - 14.0, w, 14.0), Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.42), 4)
		# Crisp gilded hairline frame & inner bezel
		draw_rect(Rect2(0.5, 0.5, w - 1.0, h - 1.0), Color(accent_color.r, accent_color.g, accent_color.b, 0.78), false, 1.5)
		draw_rect(Rect2(2.5, 2.5, w - 5.0, h - 5.0), Color(0.0, 0.0, 0.0, 0.38), false, 1.0)
		return

	var key := mesh_type if not mesh_type.is_empty() else card_id
	# 1. Atmospheric gradient backdrop tailored to the card's mood (fallback if no image asset)
	var sky_top := Color(0.10, 0.16, 0.26)
	var sky_bot := Color(0.28, 0.24, 0.20)
	match key:
		"camp", "farm":
			sky_top = Color(0.16, 0.30, 0.44)
			sky_bot = Color(0.68, 0.48, 0.28)
		"quarry", "stone_house", "granary":
			sky_top = Color(0.18, 0.22, 0.32)
			sky_bot = Color(0.50, 0.40, 0.30)
		"hearth", "warmth_expedition", "relic_first_flame":
			sky_top = Color(0.06, 0.08, 0.16)
			sky_bot = Color(0.32, 0.14, 0.10)
		"cave":
			sky_top = Color(0.12, 0.18, 0.28)
			sky_bot = Color(0.34, 0.28, 0.24)
		"tower", "watchtower", "relic_oracle_bones":
			sky_top = Color(0.08, 0.14, 0.28)
			sky_bot = Color(0.26, 0.34, 0.46)
		"circle", "archive", "spark_of_curiosity":
			sky_top = Color(0.06, 0.10, 0.22)
			sky_bot = Color(0.16, 0.26, 0.42)
		"canal", "rain_ritual_canal":
			sky_top = Color(0.08, 0.22, 0.36)
			sky_bot = Color(0.22, 0.48, 0.56)
		"apothecary":
			sky_top = Color(0.08, 0.20, 0.18)
			sky_bot = Color(0.18, 0.38, 0.28)
		"workshop", "hall":
			sky_top = Color(0.16, 0.13, 0.18)
			sky_bot = Color(0.46, 0.28, 0.18)
		"spear_defense":
			sky_top = Color(0.18, 0.08, 0.10)
			sky_bot = Color(0.42, 0.16, 0.12)
		"burden_famine_panic":
			sky_top = Color(0.12, 0.07, 0.14)
			sky_bot = Color(0.28, 0.14, 0.22)
		"foundry", "coal_plant", "factory", "ziggurat":
			sky_top = Color(0.12, 0.08, 0.10)
			sky_bot = Color(0.46, 0.22, 0.12)
		"library", "aqueduct", "university", "bank", "cathedral":
			sky_top = Color(0.10, 0.22, 0.36)
			sky_bot = Color(0.56, 0.48, 0.34)
		"port", "windmill", "castle":
			sky_top = Color(0.08, 0.20, 0.38)
			sky_bot = Color(0.48, 0.44, 0.38)
		"observatory", "launchpad", "celestial_chart", "space_elevator", "planetary_laser":
			sky_top = Color(0.04, 0.06, 0.18)
			sky_bot = Color(0.14, 0.24, 0.44)
		"nuclear_plant", "fusion", "datacenter", "solar_farm":
			sky_top = Color(0.05, 0.08, 0.18)
			sky_bot = Color(0.12, 0.32, 0.48)
		"hospital", "biotech", "arcology", "scrubber", "ai_safety":
			sky_top = Color(0.06, 0.18, 0.24)
			sky_bot = Color(0.16, 0.44, 0.42)
		"dyson", "matrioshka", "conduit", "relic_omega_blueprint":
			sky_top = Color(0.04, 0.04, 0.14)
			sky_bot = Color(0.28, 0.16, 0.38)
		_:
			if card_type == "POLICY":
				sky_top = Color(0.08, 0.16, 0.28)
				sky_bot = Color(0.18, 0.34, 0.46)
			elif card_type == "RELIC":
				sky_top = Color(0.22, 0.16, 0.08)
				sky_bot = Color(0.48, 0.34, 0.14)
			elif card_type == "COUNTERMEASURE":
				sky_top = Color(0.16, 0.07, 0.12)
				sky_bot = Color(0.38, 0.16, 0.16)

	_draw_vertical_gradient(Rect2(0, 0, w, h), sky_top, sky_bot, 10)

	# 2. Card-specific miniature vector diorama illustration!
	match key:
		"camp":
			if card_id == "hunting_party":
				_draw_hunting_party(w, h)
			else:
				_draw_forager_camp(w, h)
		"quarry":
			_draw_stone_gatherer(w, h)
		"hearth":
			_draw_hearth_fire(w, h)
		"cave":
			_draw_cave_shelter(w, h)
		"tower":
			_draw_watchtower(w, h)
		"circle":
			_draw_storyteller_circle(w, h)
		"workshop":
			_draw_workshop(w, h)
		"farm":
			_draw_river_farm(w, h)
		"granary":
			_draw_granary(w, h)
		"canal":
			_draw_canal(w, h)
		"hall":
			_draw_elder_hall(w, h)
		"apothecary":
			_draw_apothecary(w, h)
		"stone_house":
			_draw_stone_shelter(w, h)
		"archive":
			_draw_archive(w, h)
		"supply_forage":
			_draw_supply_cache(w, h)
		"spark_of_curiosity":
			_draw_spark_curiosity(w, h)
		"emergency_rations":
			_draw_emergency_rations(w, h)
		"spear_defense":
			_draw_spear_defense(w, h)
		"warmth_expedition":
			_draw_great_bonfire(w, h)
		"rain_ritual_canal":
			_draw_reservoir(w, h)
		"relic_first_flame":
			_draw_relic_flame(w, h)
		"relic_fertile_crescent":
			_draw_relic_crescent(w, h)
		"relic_oracle_bones":
			_draw_relic_oracle(w, h)
		"burden_famine_panic":
			_draw_burden_famine(w, h)
		# Age 3-12 Bespoke Vector Illustrations!
		"ziggurat":
			_draw_ziggurat(w, h)
		"windmill":
			_draw_windmill(w, h)
		"castle":
			_draw_castle(w, h)
		"cathedral":
			_draw_cathedral(w, h)
		"bank":
			_draw_bank(w, h)
		"solar_farm":
			_draw_solar_farm(w, h)
		"space_elevator":
			_draw_space_elevator(w, h)
		"planetary_laser":
			_draw_planetary_laser(w, h)
		"foundry", "coal_plant", "factory":
			_draw_industrial_foundry(w, h, key)
		"library", "university":
			_draw_classical_library(w, h, key == "university")
		"aqueduct":
			_draw_aqueduct(w, h)
		"port":
			_draw_trade_port(w, h)
		"observatory", "celestial_chart":
			_draw_observatory(w, h)
		"nuclear_plant":
			_draw_nuclear_plant(w, h)
		"hospital", "biotech":
			_draw_medical_center(w, h, key == "biotech")
		"launchpad":
			_draw_launchpad(w, h)
		"datacenter", "ai_safety":
			_draw_ai_facility(w, h, key == "ai_safety")
		"fusion":
			_draw_fusion_tokamak(w, h)
		"scrubber", "arcology":
			_draw_arcology_eco(w, h, key == "scrubber")
		"dyson":
			_draw_dyson_swarm(w, h)
		"matrioshka":
			_draw_matrioshka_brain(w, h)
		"conduit":
			_draw_transcendence_conduit(w, h)
		_:
			_draw_era_card_emblem(w, h)

	# 3. Crisp inner vignette & gilded hairline frame
	draw_rect(Rect2(0.5, 0.5, w - 1.0, h - 1.0), Color(accent_color.r, accent_color.g, accent_color.b, 0.65), false, 1.5)
	draw_rect(Rect2(2.5, 2.5, w - 5.0, h - 5.0), Color(0.0, 0.0, 0.0, 0.35), false, 1.0)


func _draw_vertical_gradient(rect: Rect2, top_col: Color, bot_col: Color, steps: int = 8) -> void:
	var sh := rect.size.y / float(steps)
	for i in range(steps):
		var t := float(i) / float(maxi(1, steps - 1))
		var col := top_col.lerp(bot_col, t)
		draw_rect(Rect2(rect.position.x, rect.position.y + sh * i, rect.size.x, sh + 1.0), col, true)


func _draw_stars(w: float, h: float, count: int = 9) -> void:
	var pts := [
		Vector2(0.12, 0.18), Vector2(0.26, 0.12), Vector2(0.42, 0.22),
		Vector2(0.68, 0.14), Vector2(0.84, 0.24), Vector2(0.76, 0.34),
		Vector2(0.18, 0.34), Vector2(0.55, 0.10), Vector2(0.90, 0.12),
	]
	for i in range(mini(count, pts.size())):
		var p := Vector2(pts[i].x * w, pts[i].y * h)
		draw_circle(p, 1.4 if i % 2 == 0 else 1.0, Color(1.0, 0.96, 0.80, 0.80))


func _draw_forager_camp(w: float, h: float) -> void:
	# Warm sun disk
	draw_circle(Vector2(w * 0.78, h * 0.26), 13.0, Color(1.0, 0.86, 0.48, 0.85))
	draw_circle(Vector2(w * 0.78, h * 0.26), 20.0, Color(1.0, 0.78, 0.35, 0.20))
	# Rolling meadow hills
	draw_polygon(PackedVector2Array([Vector2(0, h), Vector2(0, h * 0.62), Vector2(w * 0.38, h * 0.48), Vector2(w * 0.72, h * 0.64), Vector2(w, h * 0.56), Vector2(w, h)]), PackedColorArray([Color(0.24, 0.48, 0.26)]))
	# River ribbon
	draw_polygon(PackedVector2Array([Vector2(w * 0.60, h * 0.62), Vector2(w * 0.82, h * 0.62), Vector2(w * 0.96, h), Vector2(w * 0.44, h)]), PackedColorArray([Color(0.24, 0.64, 0.82, 0.92)]))
	# Stylized A-frame hide tent
	draw_polygon(PackedVector2Array([Vector2(w * 0.22, h * 0.84), Vector2(w * 0.42, h * 0.30), Vector2(w * 0.62, h * 0.84)]), PackedColorArray([Color(0.84, 0.66, 0.40)]))
	draw_polygon(PackedVector2Array([Vector2(w * 0.42, h * 0.30), Vector2(w * 0.62, h * 0.84), Vector2(w * 0.50, h * 0.84)]), PackedColorArray([Color(0.66, 0.48, 0.26)]))
	draw_polygon(PackedVector2Array([Vector2(w * 0.37, h * 0.84), Vector2(w * 0.42, h * 0.56), Vector2(w * 0.47, h * 0.84)]), PackedColorArray([Color(0.18, 0.12, 0.08)]))
	# Pine trees & berry bush
	draw_polygon(PackedVector2Array([Vector2(w * 0.07, h * 0.76), Vector2(w * 0.15, h * 0.42), Vector2(w * 0.23, h * 0.76)]), PackedColorArray([Color(0.14, 0.36, 0.20)]))
	draw_circle(Vector2(w * 0.68, h * 0.78), 7.0, Color(0.18, 0.44, 0.22))
	draw_circle(Vector2(w * 0.66, h * 0.76), 2.0, Color(0.96, 0.32, 0.32))
	draw_circle(Vector2(w * 0.71, h * 0.79), 2.0, Color(0.96, 0.32, 0.32))


func _draw_hunting_party(w: float, h: float) -> void:
	draw_circle(Vector2(w * 0.22, h * 0.26), 11.0, Color(1.0, 0.62, 0.30, 0.85))
	draw_polygon(PackedVector2Array([Vector2(0, h), Vector2(0, h * 0.66), Vector2(w * 0.5, h * 0.56), Vector2(w, h * 0.68), Vector2(w, h)]), PackedColorArray([Color(0.28, 0.36, 0.20)]))
	# Trees + crossed flint spears
	for tx in [0.12, 0.84]:
		draw_polygon(PackedVector2Array([Vector2(w * (tx - 0.07), h * 0.76), Vector2(w * tx, h * 0.38), Vector2(w * (tx + 0.07), h * 0.76)]), PackedColorArray([Color(0.14, 0.28, 0.16)]))
	draw_line(Vector2(w * 0.34, h * 0.86), Vector2(w * 0.64, h * 0.24), Color(0.76, 0.56, 0.34), 3.0, true)
	draw_line(Vector2(w * 0.66, h * 0.86), Vector2(w * 0.36, h * 0.24), Color(0.76, 0.56, 0.34), 3.0, true)
	# Flint spearheads
	draw_polygon(PackedVector2Array([Vector2(w * 0.64, h * 0.24), Vector2(w * 0.68, h * 0.16), Vector2(w * 0.60, h * 0.20)]), PackedColorArray([Color(0.88, 0.90, 0.94)]))
	draw_polygon(PackedVector2Array([Vector2(w * 0.36, h * 0.24), Vector2(w * 0.32, h * 0.16), Vector2(w * 0.40, h * 0.20)]), PackedColorArray([Color(0.88, 0.90, 0.94)]))


func _draw_stone_gatherer(w: float, h: float) -> void:
	# Mountain ridge backdrop
	draw_polygon(PackedVector2Array([Vector2(0, h), Vector2(0, h * 0.55), Vector2(w * 0.28, h * 0.26), Vector2(w * 0.56, h * 0.54), Vector2(w * 0.82, h * 0.30), Vector2(w, h * 0.52), Vector2(w, h)]), PackedColorArray([Color(0.38, 0.35, 0.32)]))
	draw_polygon(PackedVector2Array([Vector2(0, h), Vector2(0, h * 0.72), Vector2(w, h * 0.68), Vector2(w, h)]), PackedColorArray([Color(0.46, 0.40, 0.34)]))
	# Chiseled boulders in foreground
	draw_polygon(PackedVector2Array([Vector2(w * 0.24, h * 0.86), Vector2(w * 0.32, h * 0.54), Vector2(w * 0.48, h * 0.50), Vector2(w * 0.54, h * 0.86)]), PackedColorArray([Color(0.68, 0.66, 0.64)]))
	draw_polygon(PackedVector2Array([Vector2(w * 0.48, h * 0.50), Vector2(w * 0.54, h * 0.86), Vector2(w * 0.68, h * 0.86), Vector2(w * 0.64, h * 0.62)]), PackedColorArray([Color(0.52, 0.50, 0.48)]))
	draw_polygon(PackedVector2Array([Vector2(w * 0.58, h * 0.88), Vector2(w * 0.66, h * 0.66), Vector2(w * 0.78, h * 0.70), Vector2(w * 0.80, h * 0.88)]), PackedColorArray([Color(0.76, 0.74, 0.70)]))
	# Timber hammer/pick silhouette
	draw_line(Vector2(w * 0.36, h * 0.76), Vector2(w * 0.50, h * 0.36), Color(0.58, 0.38, 0.20), 3.0, true)
	draw_line(Vector2(w * 0.42, h * 0.34), Vector2(w * 0.58, h * 0.40), Color(0.86, 0.88, 0.92), 4.0, true)


func _draw_hearth_fire(w: float, h: float) -> void:
	_draw_stars(w, h, 7)
	# Dark ground + warm radial firelight glow
	draw_rect(Rect2(0, h * 0.66, w, h * 0.34), Color(0.16, 0.12, 0.10), true)
	draw_circle(Vector2(w * 0.50, h * 0.58), 38.0, Color(1.0, 0.52, 0.14, 0.22))
	draw_circle(Vector2(w * 0.50, h * 0.60), 24.0, Color(1.0, 0.70, 0.22, 0.32))
	# Stone ring
	for ox in [-22.0, -11.0, 0.0, 11.0, 22.0]:
		draw_circle(Vector2(w * 0.50 + ox, h * 0.76 + abs(ox) * 0.12), 5.5, Color(0.46, 0.44, 0.42))
	# Layered flames
	draw_polygon(PackedVector2Array([Vector2(w * 0.38, h * 0.74), Vector2(w * 0.46, h * 0.36), Vector2(w * 0.50, h * 0.20), Vector2(w * 0.56, h * 0.40), Vector2(w * 0.62, h * 0.74)]), PackedColorArray([Color(0.98, 0.40, 0.12)]))
	draw_polygon(PackedVector2Array([Vector2(w * 0.43, h * 0.74), Vector2(w * 0.50, h * 0.32), Vector2(w * 0.57, h * 0.74)]), PackedColorArray([Color(1.0, 0.78, 0.20)]))
	draw_polygon(PackedVector2Array([Vector2(w * 0.47, h * 0.74), Vector2(w * 0.50, h * 0.50), Vector2(w * 0.53, h * 0.74)]), PackedColorArray([Color(1.0, 0.96, 0.76)]))
	# Floating sparks
	for sp in [Vector2(0.44, 0.22), Vector2(0.56, 0.18), Vector2(0.52, 0.10)]:
		draw_circle(Vector2(w * sp.x, h * sp.y), 1.8, Color(1.0, 0.86, 0.36))


func _draw_cave_shelter(w: float, h: float) -> void:
	draw_polygon(PackedVector2Array([Vector2(0, h), Vector2(0, h * 0.52), Vector2(w * 0.24, h * 0.18), Vector2(w * 0.74, h * 0.22), Vector2(w, h * 0.58), Vector2(w, h)]), PackedColorArray([Color(0.42, 0.38, 0.34)]))
	# Snow cap highlight
	draw_polygon(PackedVector2Array([Vector2(w * 0.20, h * 0.26), Vector2(w * 0.24, h * 0.18), Vector2(w * 0.74, h * 0.22), Vector2(w * 0.66, h * 0.28)]), PackedColorArray([Color(0.84, 0.88, 0.92, 0.65)]))
	# Cave opening with warm amber firelight inside!
	draw_polygon(PackedVector2Array([Vector2(w * 0.32, h * 0.88), Vector2(w * 0.36, h * 0.48), Vector2(w * 0.50, h * 0.38), Vector2(w * 0.64, h * 0.48), Vector2(w * 0.68, h * 0.88)]), PackedColorArray([Color(0.12, 0.09, 0.08)]))
	draw_circle(Vector2(w * 0.50, h * 0.74), 16.0, Color(1.0, 0.62, 0.22, 0.45))
	draw_circle(Vector2(w * 0.50, h * 0.78), 7.0, Color(1.0, 0.86, 0.38, 0.92))


func _draw_watchtower(w: float, h: float) -> void:
	_draw_stars(w, h, 6)
	draw_polygon(PackedVector2Array([Vector2(0, h), Vector2(0, h * 0.70), Vector2(w * 0.5, h * 0.58), Vector2(w, h * 0.74), Vector2(w, h)]), PackedColorArray([Color(0.24, 0.34, 0.24)]))
	# Timber tower legs & platform
	draw_line(Vector2(w * 0.42, h * 0.82), Vector2(w * 0.46, h * 0.26), Color(0.64, 0.44, 0.26), 3.0, true)
	draw_line(Vector2(w * 0.58, h * 0.82), Vector2(w * 0.54, h * 0.26), Color(0.64, 0.44, 0.26), 3.0, true)
	draw_line(Vector2(w * 0.44, h * 0.60), Vector2(w * 0.56, h * 0.44), Color(0.54, 0.36, 0.20), 2.0, true)
	draw_rect(Rect2(w * 0.40, h * 0.24, w * 0.20, h * 0.10), Color(0.76, 0.56, 0.32), true)
	# Sweeping sightline cone + glowing brazier
	draw_polygon(PackedVector2Array([Vector2(w * 0.50, h * 0.20), Vector2(w * 0.96, h * 0.08), Vector2(w * 0.96, h * 0.34)]), PackedColorArray([Color(0.65, 0.92, 1.0, 0.22)]))
	draw_circle(Vector2(w * 0.50, h * 0.20), 5.0, Color(1.0, 0.86, 0.36))


func _draw_storyteller_circle(w: float, h: float) -> void:
	_draw_stars(w, h, 9)
	draw_rect(Rect2(0, h * 0.68, w, h * 0.32), Color(0.14, 0.22, 0.20), true)
	# Standing monoliths
	for mx in [0.22, 0.35, 0.65, 0.78]:
		draw_rect(Rect2(w * mx - 4.0, h * 0.44, 8.0, h * 0.32), Color(0.56, 0.58, 0.62), true)
	# Central glowing wisdom orb & fire
	draw_circle(Vector2(w * 0.50, h * 0.64), 18.0, Color(0.45, 0.84, 1.0, 0.25))
	draw_circle(Vector2(w * 0.50, h * 0.68), 6.0, Color(1.0, 0.82, 0.34))
	draw_arc(Vector2(w * 0.50, h * 0.48), 16.0, 0.0, TAU, 24, Color(0.52, 0.88, 1.0, 0.55), 1.5, true)


func _draw_workshop(w: float, h: float) -> void:
	draw_rect(Rect2(0, h * 0.66, w, h * 0.34), Color(0.30, 0.24, 0.20), true)
	# Kiln / Forge dome
	draw_circle(Vector2(w * 0.50, h * 0.66), 24.0, Color(0.68, 0.44, 0.28))
	draw_rect(Rect2(w * 0.26, h * 0.66, w * 0.48, h * 0.24), Color(0.58, 0.36, 0.22), true)
	draw_circle(Vector2(w * 0.50, h * 0.76), 10.0, Color(1.0, 0.58, 0.16))
	draw_circle(Vector2(w * 0.50, h * 0.78), 5.0, Color(1.0, 0.90, 0.42))


func _draw_river_farm(w: float, h: float) -> void:
	draw_circle(Vector2(w * 0.80, h * 0.24), 12.0, Color(1.0, 0.88, 0.46, 0.90))
	draw_rect(Rect2(0, h * 0.52, w, h * 0.48), Color(0.76, 0.62, 0.24), true)
	# Furrow lines + winding river
	for fy in [0.60, 0.70, 0.80, 0.90]:
		draw_line(Vector2(0, h * fy), Vector2(w * 0.55, h * fy), Color(0.58, 0.44, 0.16), 1.5)
	draw_polygon(PackedVector2Array([Vector2(w * 0.58, h * 0.52), Vector2(w * 0.76, h * 0.52), Vector2(w * 0.92, h), Vector2(w * 0.52, h)]), PackedColorArray([Color(0.22, 0.68, 0.86)]))
	# Farmhouse
	draw_rect(Rect2(w * 0.18, h * 0.46, w * 0.24, h * 0.24), Color(0.84, 0.74, 0.58), true)
	draw_polygon(PackedVector2Array([Vector2(w * 0.14, h * 0.48), Vector2(w * 0.30, h * 0.28), Vector2(w * 0.46, h * 0.48)]), PackedColorArray([Color(0.68, 0.42, 0.20)]))


func _draw_granary(w: float, h: float) -> void:
	draw_rect(Rect2(0, h * 0.68, w, h * 0.32), Color(0.44, 0.36, 0.22), true)
	for gx in [0.34, 0.62]:
		draw_circle(Vector2(w * gx, h * 0.42), 14.0, Color(0.82, 0.68, 0.42))
		draw_rect(Rect2(w * gx - 14.0, h * 0.42, 28.0, h * 0.40), Color(0.76, 0.60, 0.36), true)
		draw_rect(Rect2(w * gx - 5.0, h * 0.66, 10.0, h * 0.16), Color(0.22, 0.16, 0.10), true)


func _draw_canal(w: float, h: float) -> void:
	draw_rect(Rect2(0, h * 0.54, w, h * 0.46), Color(0.24, 0.50, 0.28), true)
	draw_polygon(PackedVector2Array([Vector2(w * 0.34, h * 0.40), Vector2(w * 0.66, h * 0.40), Vector2(w * 0.88, h), Vector2(w * 0.12, h)]), PackedColorArray([Color(0.20, 0.72, 0.92)]))
	draw_line(Vector2(w * 0.34, h * 0.40), Vector2(w * 0.12, h), Color(0.76, 0.72, 0.64), 3.0, true)
	draw_line(Vector2(w * 0.66, h * 0.40), Vector2(w * 0.88, h), Color(0.76, 0.72, 0.64), 3.0, true)


func _draw_elder_hall(w: float, h: float) -> void:
	draw_rect(Rect2(0, h * 0.68, w, h * 0.32), Color(0.24, 0.22, 0.20), true)
	draw_rect(Rect2(w * 0.22, h * 0.44, w * 0.56, h * 0.36), Color(0.68, 0.54, 0.38), true)
	draw_polygon(PackedVector2Array([Vector2(w * 0.16, h * 0.46), Vector2(w * 0.50, h * 0.20), Vector2(w * 0.84, h * 0.46)]), PackedColorArray([Color(0.56, 0.30, 0.18)]))
	draw_rect(Rect2(w * 0.44, h * 0.58, w * 0.12, h * 0.22), Color(1.0, 0.78, 0.32), true)


func _draw_apothecary(w: float, h: float) -> void:
	draw_circle(Vector2(w * 0.50, h * 0.52), 26.0, Color(0.28, 0.86, 0.56, 0.22))
	# Glowing green botanical leaf & mortar emblem
	draw_polygon(PackedVector2Array([Vector2(w * 0.34, h * 0.62), Vector2(w * 0.66, h * 0.62), Vector2(w * 0.58, h * 0.84), Vector2(w * 0.42, h * 0.84)]), PackedColorArray([Color(0.62, 0.58, 0.52)]))
	draw_polygon(PackedVector2Array([Vector2(w * 0.50, h * 0.60), Vector2(w * 0.38, h * 0.34), Vector2(w * 0.50, h * 0.20), Vector2(w * 0.62, h * 0.34)]), PackedColorArray([Color(0.32, 0.88, 0.54)]))
	draw_line(Vector2(w * 0.50, h * 0.24), Vector2(w * 0.50, h * 0.62), Color(0.84, 1.0, 0.88), 2.0, true)


func _draw_stone_shelter(w: float, h: float) -> void:
	draw_rect(Rect2(0, h * 0.72, w, h * 0.28), Color(0.34, 0.34, 0.36), true)
	draw_rect(Rect2(w * 0.24, h * 0.38, w * 0.52, h * 0.44), Color(0.64, 0.64, 0.68), true)
	draw_polygon(PackedVector2Array([Vector2(w * 0.20, h * 0.40), Vector2(w * 0.50, h * 0.20), Vector2(w * 0.80, h * 0.40)]), PackedColorArray([Color(0.46, 0.48, 0.54)]))
	draw_rect(Rect2(w * 0.45, h * 0.60, w * 0.10, h * 0.22), Color(0.24, 0.18, 0.14), true)
	draw_rect(Rect2(w * 0.30, h * 0.50, 10.0, 10.0), Color(1.0, 0.82, 0.36), true)
	draw_rect(Rect2(w * 0.64, h * 0.50, 10.0, 10.0), Color(1.0, 0.82, 0.36), true)


func _draw_archive(w: float, h: float) -> void:
	_draw_stars(w, h, 8)
	draw_rect(Rect2(w * 0.24, h * 0.26, w * 0.22, h * 0.56), Color(0.76, 0.60, 0.40), true)
	draw_rect(Rect2(w * 0.54, h * 0.26, w * 0.22, h * 0.56), Color(0.84, 0.68, 0.46), true)
	for ly in [0.38, 0.50, 0.62, 0.72]:
		draw_line(Vector2(w * 0.28, h * ly), Vector2(w * 0.42, h * ly), Color(0.36, 0.24, 0.14), 2.0)
		draw_line(Vector2(w * 0.58, h * ly), Vector2(w * 0.72, h * ly), Color(0.36, 0.24, 0.14), 2.0)


func _draw_supply_cache(w: float, h: float) -> void:
	draw_circle(Vector2(w * 0.50, h * 0.52), 28.0, Color(0.40, 0.82, 1.0, 0.18))
	draw_polygon(PackedVector2Array([Vector2(w * 0.32, h * 0.52), Vector2(w * 0.68, h * 0.52), Vector2(w * 0.62, h * 0.82), Vector2(w * 0.38, h * 0.82)]), PackedColorArray([Color(0.78, 0.58, 0.32)]))
	draw_circle(Vector2(w * 0.44, h * 0.46), 8.0, Color(0.42, 0.82, 0.40))
	draw_circle(Vector2(w * 0.56, h * 0.46), 8.0, Color(0.76, 0.74, 0.70))
	draw_circle(Vector2(w * 0.50, h * 0.38), 7.0, Color(0.96, 0.76, 0.28))


func _draw_spark_curiosity(w: float, h: float) -> void:
	_draw_stars(w, h, 8)
	var c := Vector2(w * 0.50, h * 0.50)
	draw_circle(c, 26.0, Color(0.38, 0.80, 1.0, 0.22))
	draw_circle(c, 14.0, Color(0.68, 0.92, 1.0, 0.40))
	for i in range(8):
		var a := float(i) * TAU / 8.0
		var r := 24.0 if i % 2 == 0 else 14.0
		draw_line(c, c + Vector2(cos(a), sin(a)) * r, Color(1.0, 0.94, 0.58), 2.2, true)
	draw_circle(c, 6.0, Color(1.0, 0.98, 0.86))


func _draw_emergency_rations(w: float, h: float) -> void:
	draw_circle(Vector2(w * 0.50, h * 0.50), 26.0, Color(0.46, 0.86, 0.52, 0.22))
	draw_circle(Vector2(w * 0.50, h * 0.58), 16.0, Color(0.82, 0.56, 0.32))
	draw_rect(Rect2(w * 0.43, h * 0.32, w * 0.14, h * 0.18), Color(0.74, 0.48, 0.26), true)
	draw_rect(Rect2(w * 0.38, h * 0.28, w * 0.24, 5.0), Color(0.92, 0.74, 0.42), true)


func _draw_spear_defense(w: float, h: float) -> void:
	draw_circle(Vector2(w * 0.50, h * 0.50), 28.0, Color(1.0, 0.36, 0.24, 0.22))
	draw_line(Vector2(w * 0.26, h * 0.82), Vector2(w * 0.74, h * 0.20), Color(0.88, 0.68, 0.42), 3.2, true)
	draw_line(Vector2(w * 0.74, h * 0.82), Vector2(w * 0.26, h * 0.20), Color(0.88, 0.68, 0.42), 3.2, true)
	draw_polygon(PackedVector2Array([Vector2(w * 0.50, h * 0.34), Vector2(w * 0.62, h * 0.50), Vector2(w * 0.50, h * 0.74), Vector2(w * 0.38, h * 0.50)]), PackedColorArray([Color(0.86, 0.32, 0.24)]))


func _draw_great_bonfire(w: float, h: float) -> void:
	draw_circle(Vector2(w * 0.50, h * 0.54), 38.0, Color(1.0, 0.48, 0.14, 0.32))
	draw_polygon(PackedVector2Array([Vector2(w * 0.28, h * 0.84), Vector2(w * 0.40, h * 0.26), Vector2(w * 0.50, h * 0.10), Vector2(w * 0.60, h * 0.28), Vector2(w * 0.72, h * 0.84)]), PackedColorArray([Color(1.0, 0.38, 0.12)]))
	draw_polygon(PackedVector2Array([Vector2(w * 0.38, h * 0.84), Vector2(w * 0.50, h * 0.24), Vector2(w * 0.62, h * 0.84)]), PackedColorArray([Color(1.0, 0.82, 0.24)]))
	draw_polygon(PackedVector2Array([Vector2(w * 0.45, h * 0.84), Vector2(w * 0.50, h * 0.48), Vector2(w * 0.55, h * 0.84)]), PackedColorArray([Color(1.0, 0.98, 0.82)]))


func _draw_reservoir(w: float, h: float) -> void:
	draw_circle(Vector2(w * 0.50, h * 0.52), 28.0, Color(0.28, 0.78, 1.0, 0.28))
	draw_polygon(PackedVector2Array([Vector2(w * 0.50, h * 0.18), Vector2(w * 0.66, h * 0.58), Vector2(w * 0.50, h * 0.82), Vector2(w * 0.34, h * 0.58)]), PackedColorArray([Color(0.32, 0.82, 1.0)]))


func _draw_relic_flame(w: float, h: float) -> void:
	draw_arc(Vector2(w * 0.50, h * 0.50), 26.0, 0.0, TAU, 28, Color(1.0, 0.86, 0.38, 0.85), 2.0, true)
	_draw_great_bonfire(w, h)


func _draw_relic_crescent(w: float, h: float) -> void:
	draw_circle(Vector2(w * 0.50, h * 0.50), 26.0, Color(1.0, 0.86, 0.36, 0.22))
	draw_arc(Vector2(w * 0.50, h * 0.50), 22.0, 0.3, PI * 1.65, 24, Color(1.0, 0.88, 0.40), 5.0, true)


func _draw_relic_oracle(w: float, h: float) -> void:
	_draw_stars(w, h, 9)
	draw_arc(Vector2(w * 0.50, h * 0.50), 24.0, 0.0, TAU, 24, Color(1.0, 0.86, 0.42, 0.80), 2.0, true)
	draw_line(Vector2(w * 0.36, h * 0.34), Vector2(w * 0.64, h * 0.66), Color(1.0, 0.94, 0.72), 3.0, true)
	draw_line(Vector2(w * 0.64, h * 0.34), Vector2(w * 0.36, h * 0.66), Color(1.0, 0.94, 0.72), 3.0, true)


func _draw_burden_famine(w: float, h: float) -> void:
	draw_rect(Rect2(0, h * 0.62, w, h * 0.38), Color(0.24, 0.14, 0.18), true)
	draw_line(Vector2(w * 0.20, h * 0.66), Vector2(w * 0.38, h * 0.90), Color(0.08, 0.04, 0.08), 2.0)
	draw_line(Vector2(w * 0.58, h * 0.66), Vector2(w * 0.46, h * 0.92), Color(0.08, 0.04, 0.08), 2.0)
	draw_line(Vector2(w * 0.76, h * 0.68), Vector2(w * 0.84, h * 0.94), Color(0.08, 0.04, 0.08), 2.0)
	draw_circle(Vector2(w * 0.50, h * 0.42), 14.0, Color(0.68, 0.30, 0.64, 0.45))


func _draw_industrial_foundry(w: float, h: float, kind: String) -> void:
	draw_rect(Rect2(0, h * 0.72, w, h * 0.28), Color(0.18, 0.14, 0.14), true)
	# Twin smokestacks + smoke plumes
	var stack_x := [0.64, 0.78] if kind != "foundry" else [0.70]
	for sx in stack_x:
		draw_rect(Rect2(w * sx, h * 0.18, w * 0.08, h * 0.58), Color(0.30, 0.24, 0.24), true)
		draw_circle(Vector2(w * (sx + 0.04), h * 0.14), 8.0, Color(0.45, 0.42, 0.44, 0.48))
		draw_circle(Vector2(w * (sx + 0.10), h * 0.08), 10.0, Color(0.40, 0.38, 0.42, 0.32))
	# Foundry / Factory hall + molten orange furnace glow
	draw_rect(Rect2(w * 0.16, h * 0.42, w * 0.46, h * 0.36), Color(0.28, 0.22, 0.22) if kind == "foundry" else Color(0.32, 0.36, 0.42), true)
	draw_polygon(PackedVector2Array([Vector2(w * 0.14, h * 0.42), Vector2(w * 0.39, h * 0.26), Vector2(w * 0.64, h * 0.42)]), PackedColorArray([Color(0.22, 0.18, 0.20)]))
	draw_circle(Vector2(w * 0.38, h * 0.64), 16.0, Color(1.0, 0.46, 0.12, 0.40))
	draw_rect(Rect2(w * 0.26, h * 0.56, w * 0.24, h * 0.18), Color(1.0, 0.62, 0.18), true)


func _draw_classical_library(w: float, h: float, is_uni: bool) -> void:
	draw_rect(Rect2(0, h * 0.74, w, h * 0.26), Color(0.30, 0.28, 0.22), true)
	var marble := Color(0.88, 0.85, 0.78) if not is_uni else Color(0.78, 0.68, 0.54)
	draw_rect(Rect2(w * 0.16, h * 0.70, w * 0.68, h * 0.10), marble, true)
	for cx in [0.22, 0.34, 0.46, 0.58, 0.70]:
		draw_rect(Rect2(w * cx, h * 0.40, w * 0.06, h * 0.30), marble, true)
	draw_polygon(PackedVector2Array([Vector2(w * 0.14, h * 0.40), Vector2(w * 0.50, h * 0.16), Vector2(w * 0.86, h * 0.40)]), PackedColorArray([Color(0.20, 0.52, 0.66) if not is_uni else Color(0.24, 0.34, 0.48)]))
	if is_uni:
		draw_rect(Rect2(w * 0.44, h * 0.14, w * 0.12, h * 0.26), marble, true)
		draw_circle(Vector2(w * 0.50, h * 0.24), 4.5, Color(1.0, 0.88, 0.42))


func _draw_aqueduct(w: float, h: float) -> void:
	draw_rect(Rect2(0, h * 0.72, w, h * 0.28), Color(0.24, 0.44, 0.24), true)
	var stone := Color(0.84, 0.80, 0.70)
	draw_rect(Rect2(w * 0.06, h * 0.32, w * 0.88, h * 0.12), stone, true)
	draw_rect(Rect2(w * 0.06, h * 0.28, w * 0.88, h * 0.05), Color(0.28, 0.84, 0.98), true)
	for px in [0.12, 0.36, 0.60, 0.82]:
		draw_rect(Rect2(w * px, h * 0.42, w * 0.09, h * 0.34), stone, true)
	for ax in [0.28, 0.52, 0.75]:
		draw_arc(Vector2(w * ax, h * 0.52), 14.0, PI, TAU, 14, stone, 4.0, true)


func _draw_trade_port(w: float, h: float) -> void:
	draw_rect(Rect2(0, h * 0.66, w, h * 0.34), Color(0.08, 0.34, 0.56), true)
	draw_line(Vector2(0, h * 0.76), Vector2(w, h * 0.76), Color(0.42, 0.82, 0.96, 0.45), 1.5)
	# Galleon ship + billowing white sail + lighthouse
	draw_polygon(PackedVector2Array([Vector2(w * 0.38, h * 0.72), Vector2(w * 0.76, h * 0.72), Vector2(w * 0.68, h * 0.84), Vector2(w * 0.44, h * 0.84)]), PackedColorArray([Color(0.46, 0.28, 0.14)]))
	draw_line(Vector2(w * 0.56, h * 0.22), Vector2(w * 0.56, h * 0.72), Color(0.58, 0.40, 0.22), 2.5)
	draw_polygon(PackedVector2Array([Vector2(w * 0.56, h * 0.24), Vector2(w * 0.78, h * 0.64), Vector2(w * 0.56, h * 0.66)]), PackedColorArray([Color(0.96, 0.94, 0.88)]))
	draw_rect(Rect2(w * 0.14, h * 0.34, w * 0.10, h * 0.40), Color(0.84, 0.82, 0.78), true)
	draw_circle(Vector2(w * 0.19, h * 0.30), 7.0, Color(1.0, 0.88, 0.36))


func _draw_observatory(w: float, h: float) -> void:
	_draw_stars(w, h, 9)
	draw_circle(Vector2(w * 0.76, h * 0.24), 11.0, Color(0.94, 0.90, 0.72, 0.85))
	draw_rect(Rect2(0, h * 0.74, w, h * 0.26), Color(0.18, 0.20, 0.28), true)
	draw_arc(Vector2(w * 0.44, h * 0.74), 28.0, PI, TAU, 20, Color(0.84, 0.72, 0.40), 16.0, true)
	draw_line(Vector2(w * 0.48, h * 0.54), Vector2(w * 0.74, h * 0.26), Color(1.0, 0.88, 0.46), 5.0, true)


func _draw_nuclear_plant(w: float, h: float) -> void:
	draw_rect(Rect2(0, h * 0.76, w, h * 0.24), Color(0.16, 0.22, 0.28), true)
	# Twin cooling towers + cyan reactor dome
	for tx in [0.22, 0.68]:
		draw_polygon(PackedVector2Array([Vector2(w * (tx - 0.12), h * 0.78), Vector2(w * (tx - 0.08), h * 0.28), Vector2(w * (tx + 0.08), h * 0.28), Vector2(w * (tx + 0.12), h * 0.78)]), PackedColorArray([Color(0.76, 0.78, 0.82)]))
		draw_circle(Vector2(w * tx, h * 0.20), 9.0, Color(0.88, 0.94, 0.98, 0.38))
	draw_circle(Vector2(w * 0.45, h * 0.64), 16.0, Color(0.28, 0.90, 1.0, 0.35))
	draw_arc(Vector2(w * 0.45, h * 0.76), 16.0, PI, TAU, 16, Color(0.32, 0.92, 1.0), 4.0, true)


func _draw_medical_center(w: float, h: float, is_biotech: bool) -> void:
	draw_rect(Rect2(0, h * 0.74, w, h * 0.26), Color(0.14, 0.30, 0.26), true)
	if is_biotech:
		# Glowing DNA double-helix motif
		for i in range(7):
			var y := h * (0.18 + float(i) * 0.095)
			var dx := sin(float(i) * 0.95) * w * 0.16
			draw_line(Vector2(w * 0.50 - dx, y), Vector2(w * 0.50 + dx, y), Color(0.46, 0.96, 0.78, 0.70), 2.0)
			draw_circle(Vector2(w * 0.50 - dx, y), 4.0, Color(0.36, 0.94, 1.0))
			draw_circle(Vector2(w * 0.50 + dx, y), 4.0, Color(1.0, 0.86, 0.38))
	else:
		draw_rect(Rect2(w * 0.22, h * 0.32, w * 0.56, h * 0.46), Color(0.92, 0.94, 0.96), true)
		draw_rect(Rect2(w * 0.46, h * 0.40, w * 0.08, h * 0.28), Color(0.96, 0.22, 0.22), true)
		draw_rect(Rect2(w * 0.38, h * 0.50, w * 0.24, h * 0.08), Color(0.96, 0.22, 0.22), true)


func _draw_launchpad(w: float, h: float) -> void:
	_draw_stars(w, h, 8)
	draw_rect(Rect2(0, h * 0.78, w, h * 0.22), Color(0.22, 0.24, 0.28), true)
	draw_rect(Rect2(w * 0.30, h * 0.26, w * 0.06, h * 0.54), Color(0.88, 0.36, 0.18), true)
	# Rocket body + exhaust plume
	draw_circle(Vector2(w * 0.52, h * 0.76), 16.0, Color(1.0, 0.62, 0.18, 0.55))
	draw_rect(Rect2(w * 0.46, h * 0.30, w * 0.12, h * 0.44), Color(0.95, 0.96, 0.98), true)
	draw_polygon(PackedVector2Array([Vector2(w * 0.46, h * 0.30), Vector2(w * 0.52, h * 0.14), Vector2(w * 0.58, h * 0.30)]), PackedColorArray([Color(0.92, 0.34, 0.18)]))


func _draw_ai_facility(w: float, h: float, is_safety: bool) -> void:
	var glow := Color(0.32, 0.98, 0.72) if is_safety else Color(0.24, 0.88, 1.0)
	draw_circle(Vector2(w * 0.50, h * 0.48), 28.0, Color(glow.r, glow.g, glow.b, 0.24))
	if is_safety:
		draw_arc(Vector2(w * 0.50, h * 0.48), 22.0, 0.0, TAU, 24, glow, 3.0, true)
		draw_polygon(PackedVector2Array([Vector2(w * 0.50, h * 0.26), Vector2(w * 0.64, h * 0.44), Vector2(w * 0.50, h * 0.72), Vector2(w * 0.36, h * 0.44)]), PackedColorArray([Color(1.0, 0.86, 0.38)]))
	else:
		for sx in [0.24, 0.44, 0.64]:
			draw_rect(Rect2(w * sx, h * 0.24, w * 0.12, h * 0.58), Color(0.10, 0.14, 0.22), true)
			for ly in [0.32, 0.44, 0.56, 0.68]:
				draw_line(Vector2(w * (sx + 0.02), h * ly), Vector2(w * (sx + 0.10), h * ly), glow, 2.2)


func _draw_fusion_tokamak(w: float, h: float) -> void:
	draw_circle(Vector2(w * 0.50, h * 0.50), 32.0, Color(0.56, 0.42, 1.0, 0.30))
	draw_arc(Vector2(w * 0.50, h * 0.50), 22.0, 0.0, TAU, 28, Color(0.68, 0.54, 1.0), 7.0, true)
	draw_arc(Vector2(w * 0.50, h * 0.50), 22.0, 0.0, TAU, 28, Color(0.36, 0.94, 1.0), 2.5, true)
	draw_circle(Vector2(w * 0.50, h * 0.50), 8.0, Color(0.95, 0.98, 1.0))


func _draw_arcology_eco(w: float, h: float, is_scrubber: bool) -> void:
	draw_rect(Rect2(0, h * 0.72, w, h * 0.28), Color(0.14, 0.36, 0.24), true)
	if is_scrubber:
		for tx in [0.28, 0.60]:
			draw_rect(Rect2(w * tx, h * 0.28, w * 0.14, h * 0.48), Color(0.86, 0.90, 0.94), true)
			draw_circle(Vector2(w * (tx + 0.07), h * 0.40), 7.0, Color(0.28, 0.92, 0.98))
	else:
		draw_circle(Vector2(w * 0.50, h * 0.70), 32.0, Color(0.28, 0.88, 0.76, 0.55))
		draw_arc(Vector2(w * 0.50, h * 0.72), 32.0, PI, TAU, 24, Color(0.68, 0.98, 0.92), 2.5, true)
		draw_polygon(PackedVector2Array([Vector2(w * 0.46, h * 0.72), Vector2(w * 0.50, h * 0.18), Vector2(w * 0.54, h * 0.72)]), PackedColorArray([Color(1.0, 0.86, 0.38)]))


func _draw_dyson_swarm(w: float, h: float) -> void:
	_draw_stars(w, h, 9)
	draw_circle(Vector2(w * 0.50, h * 0.50), 30.0, Color(1.0, 0.76, 0.20, 0.35))
	draw_circle(Vector2(w * 0.50, h * 0.50), 15.0, Color(1.0, 0.94, 0.52))
	draw_arc(Vector2(w * 0.50, h * 0.50), 26.0, 0.0, TAU, 28, Color(1.0, 0.82, 0.28), 3.0, true)
	draw_arc(Vector2(w * 0.50, h * 0.50), 34.0, 0.4, PI + 0.4, 20, Color(0.36, 0.92, 1.0), 2.5, true)


func _draw_matrioshka_brain(w: float, h: float) -> void:
	_draw_stars(w, h, 9)
	draw_circle(Vector2(w * 0.50, h * 0.50), 30.0, Color(0.28, 0.92, 1.0, 0.28))
	for rad in [12.0, 21.0, 30.0]:
		draw_arc(Vector2(w * 0.50, h * 0.50), rad, 0.0, TAU, 24, Color(0.36, 0.94, 1.0) if rad < 25.0 else Color(1.0, 0.84, 0.34), 2.5, true)
	draw_circle(Vector2(w * 0.50, h * 0.50), 6.0, Color(1.0, 0.98, 0.90))


func _draw_transcendence_conduit(w: float, h: float) -> void:
	_draw_stars(w, h, 9)
	draw_circle(Vector2(w * 0.50, h * 0.50), 32.0, Color(0.84, 0.36, 1.0, 0.34))
	draw_rect(Rect2(w * 0.22, h * 0.20, w * 0.08, h * 0.66), Color(0.18, 0.18, 0.26), true)
	draw_rect(Rect2(w * 0.70, h * 0.20, w * 0.08, h * 0.66), Color(0.18, 0.18, 0.26), true)
	draw_rect(Rect2(w * 0.20, h * 0.16, w * 0.60, h * 0.08), Color(1.0, 0.84, 0.34), true)
	draw_arc(Vector2(w * 0.50, h * 0.54), 19.0, 0.0, TAU, 28, Color(0.92, 0.44, 1.0), 4.5, true)
	draw_circle(Vector2(w * 0.50, h * 0.54), 11.0, Color(0.46, 0.96, 1.0, 0.85))


func _draw_ziggurat(w: float, h: float) -> void:
	draw_rect(Rect2(0, h * 0.76, w, h * 0.24), Color(0.36, 0.24, 0.14), true)
	draw_rect(Rect2(w * 0.14, h * 0.62, w * 0.72, h * 0.18), Color(0.76, 0.54, 0.32), true)
	draw_rect(Rect2(w * 0.24, h * 0.46, w * 0.52, h * 0.17), Color(0.82, 0.60, 0.36), true)
	draw_rect(Rect2(w * 0.35, h * 0.32, w * 0.30, h * 0.15), Color(0.86, 0.66, 0.42), true)
	draw_rect(Rect2(w * 0.41, h * 0.20, w * 0.18, h * 0.13), Color(0.16, 0.36, 0.72), true)
	draw_circle(Vector2(w * 0.50, h * 0.18), 8.0, Color(1.0, 0.84, 0.34, 0.75))


func _draw_windmill(w: float, h: float) -> void:
	draw_rect(Rect2(0, h * 0.72, w, h * 0.28), Color(0.32, 0.50, 0.22), true)
	draw_polygon(PackedVector2Array([Vector2(w * 0.38, h * 0.78), Vector2(w * 0.42, h * 0.32), Vector2(w * 0.58, h * 0.32), Vector2(w * 0.62, h * 0.78)]), PackedColorArray([Color(0.86, 0.80, 0.68)]))
	draw_polygon(PackedVector2Array([Vector2(w * 0.40, h * 0.34), Vector2(w * 0.50, h * 0.18), Vector2(w * 0.60, h * 0.34)]), PackedColorArray([Color(0.54, 0.24, 0.16)]))
	var c := Vector2(w * 0.50, h * 0.36)
	for a in [0.4, 1.97, 3.54, 5.11]:
		var tip := c + Vector2(cos(a), sin(a)) * 28.0
		draw_line(c, tip, Color(0.46, 0.30, 0.16), 3.0, true)
		var side := Vector2(-sin(a), cos(a)) * 7.0
		draw_polygon(PackedVector2Array([c + (tip - c) * 0.25, tip, tip + side, c + (tip - c) * 0.25 + side]), PackedColorArray([Color(0.96, 0.94, 0.86, 0.92)]))


func _draw_castle(w: float, h: float) -> void:
	draw_rect(Rect2(0, h * 0.76, w, h * 0.24), Color(0.24, 0.34, 0.20), true)
	var st := Color(0.62, 0.61, 0.58)
	draw_rect(Rect2(w * 0.20, h * 0.44, w * 0.60, h * 0.36), st, true)
	draw_rect(Rect2(w * 0.16, h * 0.30, w * 0.16, h * 0.50), st.lightened(0.08), true)
	draw_rect(Rect2(w * 0.68, h * 0.30, w * 0.16, h * 0.50), st.lightened(0.08), true)
	draw_rect(Rect2(w * 0.40, h * 0.24, w * 0.20, h * 0.56), st.lightened(0.14), true)
	draw_polygon(PackedVector2Array([Vector2(w * 0.14, h * 0.30), Vector2(w * 0.24, h * 0.14), Vector2(w * 0.34, h * 0.30)]), PackedColorArray([Color(0.20, 0.32, 0.54)]))
	draw_polygon(PackedVector2Array([Vector2(w * 0.66, h * 0.30), Vector2(w * 0.76, h * 0.14), Vector2(w * 0.86, h * 0.30)]), PackedColorArray([Color(0.20, 0.32, 0.54)]))
	draw_polygon(PackedVector2Array([Vector2(w * 0.50, h * 0.10), Vector2(w * 0.64, h * 0.16), Vector2(w * 0.50, h * 0.22)]), PackedColorArray([Color(0.92, 0.22, 0.20)]))


func _draw_cathedral(w: float, h: float) -> void:
	draw_rect(Rect2(0, h * 0.76, w, h * 0.24), Color(0.24, 0.26, 0.28), true)
	var lime := Color(0.86, 0.82, 0.74)
	draw_rect(Rect2(w * 0.24, h * 0.42, w * 0.52, h * 0.38), lime, true)
	for sx in [0.24, 0.62]:
		draw_rect(Rect2(w * sx, h * 0.28, w * 0.14, h * 0.52), lime.lightened(0.06), true)
		draw_polygon(PackedVector2Array([Vector2(w * sx, h * 0.28), Vector2(w * (sx + 0.07), h * 0.08), Vector2(w * (sx + 0.14), h * 0.28)]), PackedColorArray([Color(0.24, 0.32, 0.42)]))
	draw_circle(Vector2(w * 0.50, h * 0.50), 9.0, Color(1.0, 0.78, 0.32))
	draw_arc(Vector2(w * 0.50, h * 0.50), 9.0, 0.0, TAU, 16, Color(0.32, 0.24, 0.18), 2.0, true)


func _draw_bank(w: float, h: float) -> void:
	draw_rect(Rect2(0, h * 0.76, w, h * 0.24), Color(0.28, 0.26, 0.22), true)
	var m := Color(0.92, 0.90, 0.85)
	draw_arc(Vector2(w * 0.50, h * 0.40), 22.0, PI, TAU, 20, Color(0.96, 0.80, 0.32), 14.0, true)
	draw_rect(Rect2(w * 0.18, h * 0.38, w * 0.64, h * 0.08), m, true)
	for bx in [0.22, 0.36, 0.50, 0.64, 0.74]:
		draw_rect(Rect2(w * bx, h * 0.46, w * 0.05, h * 0.28), m, true)
	draw_rect(Rect2(w * 0.14, h * 0.72, w * 0.72, h * 0.08), m, true)


func _draw_solar_farm(w: float, h: float) -> void:
	draw_rect(Rect2(0, h * 0.68, w, h * 0.32), Color(0.56, 0.44, 0.26), true)
	draw_circle(Vector2(w * 0.76, h * 0.22), 14.0, Color(1.0, 0.92, 0.44, 0.85))
	for px in [0.14, 0.38, 0.62]:
		draw_polygon(PackedVector2Array([Vector2(w * px, h * 0.74), Vector2(w * (px + 0.06), h * 0.44), Vector2(w * (px + 0.24), h * 0.44), Vector2(w * (px + 0.18), h * 0.74)]), PackedColorArray([Color(0.12, 0.34, 0.78)]))
		draw_line(Vector2(w * (px + 0.03), h * 0.59), Vector2(w * (px + 0.21), h * 0.59), Color(0.46, 0.82, 1.0), 1.5)


func _draw_space_elevator(w: float, h: float) -> void:
	_draw_stars(w, h, 9)
	draw_arc(Vector2(w * 0.50, h * 1.18), w * 0.62, PI * 1.15, PI * 1.85, 24, Color(0.16, 0.52, 0.86), 18.0, true)
	draw_line(Vector2(w * 0.50, h * 0.76), Vector2(w * 0.50, h * 0.06), Color(0.32, 0.94, 1.0), 4.0, true)
	draw_rect(Rect2(w * 0.36, h * 0.68, w * 0.28, h * 0.12), Color(0.28, 0.32, 0.42), true)
	draw_rect(Rect2(w * 0.30, h * 0.22, w * 0.40, h * 0.08), Color(1.0, 0.84, 0.36), true)


func _draw_planetary_laser(w: float, h: float) -> void:
	_draw_stars(w, h, 9)
	draw_rect(Rect2(0, h * 0.76, w, h * 0.24), Color(0.18, 0.22, 0.28), true)
	draw_arc(Vector2(w * 0.34, h * 0.78), 22.0, PI, TAU, 18, Color(0.36, 0.42, 0.52), 12.0, true)
	draw_line(Vector2(w * 0.40, h * 0.58), Vector2(w * 0.88, h * 0.12), Color(0.32, 0.94, 1.0), 5.0, true)
	draw_line(Vector2(w * 0.40, h * 0.58), Vector2(w * 0.88, h * 0.12), Color(0.92, 0.98, 1.0), 2.0, true)
	draw_circle(Vector2(w * 0.82, h * 0.18), 9.0, Color(1.0, 0.52, 0.22, 0.85))


func _draw_era_card_emblem(w: float, h: float) -> void:
	_draw_stars(w, h, 6)
	draw_circle(Vector2(w * 0.50, h * 0.50), 26.0, Color(accent_color.r, accent_color.g, accent_color.b, 0.26))
	draw_arc(Vector2(w * 0.50, h * 0.50), 20.0, 0.0, TAU, 24, accent_color, 2.5, true)
	draw_polygon(PackedVector2Array([Vector2(w * 0.50, h * 0.28), Vector2(w * 0.62, h * 0.50), Vector2(w * 0.50, h * 0.72), Vector2(w * 0.38, h * 0.50)]), PackedColorArray([accent_color.lightened(0.25)]))


func _draw_generic_emblem(w: float, h: float) -> void:
	draw_circle(Vector2(w * 0.50, h * 0.50), 22.0, Color(accent_color.r, accent_color.g, accent_color.b, 0.28))
	draw_arc(Vector2(w * 0.50, h * 0.50), 18.0, 0.0, TAU, 24, accent_color, 2.0, true)
