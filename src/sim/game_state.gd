class_name GameState
extends RefCounted

## Top-level deterministic game orchestrator for The Great Filter.
## Connects HexMap, PopulationManager, DeckManager, TechTree, ExtinctionHorizon, and GenomeTree.

signal state_changed()
signal log_added(message: String, severity: String)
signal tech_discovered(tech: Dictionary, eureka: bool, by_name: String)
signal age_transition_ready(next_age: int)
signal age_zoomed_out(new_age: int, capital_bonuses: Dictionary)
signal first_dependent_born()
signal deck_reshuffled(card_count: int)
signal tile_event_triggered(title: String, message: String, severity: String)
signal harvest_popup(coord: Vector2i, text: String, color: Color)
signal milestone_unlocked(title: String, ep: int)
signal dilemma_triggered(dilemma: Dictionary)
signal era_vignette_ready(vignette: Dictionary)
signal dramatic_event_triggered(kind: String, title: String, subtitle: String)
signal vfx_event_triggered(coord: Vector2i, kind: String)
signal run_ended(summary: Dictionary)

var data: DataLoader
var save: SaveManager
var steam: SteamBridge
var genome: GenomeTree
var rng: RandomNumberGenerator

var hex_map: HexMap
var population: PopulationManager
var deck: DeckManager
var tech_tree: TechTree
var horizon: ExtinctionHorizon
var soul: CivilizationSoul

const BASE_FOOD_STORAGE_CAP: int = 18

const RUN_MILESTONES: Array = [
	{"id": "first_settlement", "title": "First Settlement", "desc": "Build 2 structures on the map", "ep": 5},
	{"id": "spark_of_knowledge", "title": "Spark of Knowledge", "desc": "Discover your 1st Tech", "ep": 8},
	{"id": "growing_tribe", "title": "Growing Tribe", "desc": "Reach 6 Population tokens", "ep": 10},
	{"id": "genius_inspiration", "title": "Genius Inspiration", "desc": "Shatter a Breakthrough Wall", "ep": 12},
	{"id": "apex_slayer", "title": "Apex Slayer", "desc": "Conquer a Dangerous Fauna tile", "ep": 12},
	{"id": "defied_horizon", "title": "Defied the Horizon", "desc": "Survive or avert a Crisis / Filter", "ep": 15},
	{"id": "dawn_of_farming", "title": "Dawn of Farming", "desc": "Advance to Age 2 (Agrarian)", "ep": 20},
	{"id": "master_of_waters", "title": "Master of Waters", "desc": "Build an Irrigation Canal or Aqueduct", "ep": 15},
	{"id": "age_of_iron", "title": "Classical Antiquity", "desc": "Advance to Age 4 (Classical)", "ep": 25},
	{"id": "electrified_grid", "title": "Electrified Continent", "desc": "Power an Age 7+ Industrial Grid", "ep": 30},
	{"id": "planetary_earth", "title": "Blue Marble Earth", "desc": "Reach Age 9 (3D Planet Earth)", "ep": 45},
	{"id": "post_human_dawn", "title": "Orbital & Post-Human", "desc": "Reach Age 11+ (Interplanetary / Post-Human)", "ep": 60},
]

const ASCENSION_TIERS: Array = [
	{"tier": 0, "name": "Filter I · Standard", "short": "Filter I", "ep_mult": 1.0, "desc": "Canonical Great Filter balance (1.0x EP)."},
	{"tier": 1, "name": "Filter II · Harsh Earth", "short": "Filter II", "ep_mult": 1.25, "desc": "Threats arrive 1 turn faster & +12% Crisis lethality (+25% EP!)."},
	{"tier": 2, "name": "Filter III · Great Bottleneck", "short": "Filter III", "ep_mult": 1.55, "desc": "Threats 1t faster, +24% lethality, -10% Insight speed, +0.08 Mortality (+55% EP!)."},
	{"tier": 3, "name": "Filter IV · Relentless Cosmos", "short": "Filter IV", "ep_mult": 2.00, "desc": "Threats 2t faster, +36% lethality, -18% Insight speed, +0.15 Mortality (+100% EP!)."},
]

static func get_ascension_info(tier: int) -> Dictionary:
	return ASCENSION_TIERS[clampi(tier, 0, ASCENSION_TIERS.size() - 1)]

var run_active: bool = false
var awaiting_reformation: bool = false
var in_shop_phase: bool = false
var turn_number: int = 1
var current_age: int = 1
var ascension_tier: int = 0
var run_seed: int = 0
var run_seed_label: String = ""
var is_daily_run: bool = false
var _initial_seed: int = 0
var season_index: int = 0 # 0=Spring, 1=Summer, 2=Autumn, 3=Winter (active in Age 2+)
var current_region: Dictionary = {}
var climate_heat: int = 0 # Age 4+ accumulated planetary carbon heat (>6 speeds up Climate Tipping!)
var victory_achieved: bool = false
var auto_staff_on_build: bool = false
var run_save_dirty: bool = false

# Resources (All start at 0 outside of Population!)
var resources: Dictionary = {
	"food": 0,
	"materials": 0,
	"insight": 0,
	"warmth": 0,
}
var ap: int = 3
var max_ap: int = 3
var turn_bonus_warmth: int = 0
var turn_bonus_predator_def: int = 0
var turn_bonus_clarity: float = 0.0
var golden_age_meter: int = 0       # 0..100 -> crossing 100 triggers a 3-turn GOLDEN AGE!
var golden_age_turns: int = 0       # Remaining turns of active Golden Age (+1 AP, +25% yields, +25% Genius!)
var golden_ages_triggered: int = 0
var bonus_ai_alignment: int = 0     # Permanent run AI Alignment from Policies, Relics & Dilemmas
var _evo_leap_used_this_turn: bool = false
var _safeguard_delay_used_this_turn: bool = false
var reformation_modernized: bool = false

var last_dawn_summary: Dictionary = {}
var active_dilemma: Dictionary = {}
var seen_dilemmas: Array[String] = []
var next_dilemma_turn: int = 3
var claimed_milestones: Array[String] = []
var milestone_ep_earned: int = 0
var danger_tiles_conquered: int = 0

var event_log: Array = [] # Array of {turn: int, text: String, severity: String}
var last_run_summary: Dictionary = {}


static func _portable_seed_hash(text: String) -> int:
	# Pure-GDScript 31-bit FNV-1a hash: guaranteed identical across Linux/Windows/macOS and Godot builds.
	var h: int = 2166136261 & 0x7FFFFFFF
	var bytes := text.to_utf8_buffer()
	for b in bytes:
		h = int((h ^ int(b)) & 0x7FFFFFFF)
		h = int(((h * 16777619) % 2147483647) & 0x7FFFFFFF)
	if h < 100000:
		h += 100000
	return h


static func parse_seed_input(raw_text: String) -> Dictionary:
	var cleaned := raw_text.strip_edges()
	if cleaned.begins_with("#"):
		cleaned = cleaned.substr(1).strip_edges()
	if cleaned.is_empty():
		return {"seed": 0, "label": ""}
	if cleaned.is_valid_int():
		var parsed := absi(int(cleaned))
		if parsed == 0:
			parsed = 100001
		elif parsed > 2147483647:
			parsed = _portable_seed_hash(cleaned)
		return {"seed": parsed, "label": "#%d" % parsed}
	var upper := cleaned.to_upper()
	if upper.length() > 18:
		upper = upper.substr(0, 18)
	var hashed := _portable_seed_hash(upper)
	return {"seed": hashed, "label": upper}


static func get_daily_challenge_config(loader: DataLoader, date_override: Dictionary = {}) -> Dictionary:
	var d := date_override if not date_override.is_empty() else Time.get_date_dict_from_system(true)
	var yr := int(d.get("year", 2026))
	var mo := int(d.get("month", 1))
	var dy := int(d.get("day", 1))
	var date_str := "%04d-%02d-%02d" % [yr, mo, dy]
	var seed_val := _portable_seed_hash("THE_GREAT_FILTER_DAILY:" + date_str)
	var reg_id := ""
	var reg_name := "Earth"
	if loader != null and not loader.regions.is_empty():
		var idx := seed_val % loader.regions.size()
		reg_id = String(loader.regions[idx].get("id", ""))
		reg_name = String(loader.regions[idx].get("name", "Earth"))
	return {
		"date": date_str,
		"seed": seed_val,
		"label": "DAILY " + date_str,
		"region_id": reg_id,
		"region_name": reg_name,
	}


func get_seed_display_text() -> String:
	if is_daily_run:
		return "★ %s (#%d)" % [run_seed_label if not run_seed_label.is_empty() else "DAILY", run_seed]
	if not run_seed_label.is_empty() and run_seed_label != ("#%d" % run_seed):
		return "%s (#%d)" % [run_seed_label, run_seed]
	return "#%d" % run_seed


func _init(loader: DataLoader, save_mgr: SaveManager, steam_bridge: SteamBridge, seed_val: int = 0) -> void:
	data = loader
	save = save_mgr
	steam = steam_bridge
	genome = GenomeTree.new(data, save)
	rng = RandomNumberGenerator.new()
	_initial_seed = seed_val
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()

	hex_map = HexMap.new()
	population = PopulationManager.new(data, rng)
	deck = DeckManager.new(data, rng)
	var gs_weak: WeakRef = weakref(self)
	deck.discard_reshuffled.connect(func(cnt: int):
		var gs_obj: GameState = gs_weak.get_ref()
		if gs_obj != null:
			gs_obj._log("Shuffled %d card%s from Discard back into Draw Pile!" % [cnt, "" if cnt == 1 else "s"], "info")
			gs_obj.deck_reshuffled.emit(cnt)
	)
	tech_tree = TechTree.new(data)
	horizon = ExtinctionHorizon.new(data, rng)
	soul = CivilizationSoul.new()


func is_agrarian_mechanics_active() -> bool:
	# Regional 4-Turn Seasons & local Granary Spoilage govern Ages 2-8; retired on Full 3D Planet Earth (Age 9+)!
	return current_age >= 2 and current_age <= 8


func is_warmth_relevant(age_override: int = -1) -> bool:
	var a := current_age if age_override < 0 else age_override
	if a <= 2:
		return true
	if a >= 7:
		return false
	# Ages 3-6 (Bronze -> Renaissance): hearth warmth only surfaces when a cold/volcanic winter threatens!
	for inst in horizon.active_threats:
		var tid := String(inst.get("id", ""))
		var vtag := String(inst.get("visual_tag", ""))
		if vtag == "frost" or vtag == "ash" or tid in ["glacial_snap", "major_glaciation", "little_ice_age", "vesuvius_eruption", "tambora_winter"]:
			return true
	return false


func get_era_resource_profile(age_override: int = -1) -> Dictionary:
	var a := current_age if age_override < 0 else age_override
	var uploaded := bool(tech_tree.get_aggregate_effects().get("no_food_upkeep", false))
	var profile := {
		"age": a,
		"warmth_active": is_warmth_relevant(a),
		"seasons_active": a >= 2 and a <= 8,
		"cohesion_active": a >= 3 and a <= 6,
		"power_active": a >= 7,
		"climate_active": a >= 7 and a <= 10,
		"compute_active": a >= 9,
		"food_retired": uploaded,
		"food_name": "Food",
		"food_short": "Food",
		"mat_name": "Stone & Timber",
		"mat_short": "Mat",
		"ins_name": "Tribal Lore",
		"ins_short": "Ins",
		"action_group": "Tribal Actions",
		"forage_name": "Forage",
		"scout_name": "Scout",
		"observe_name": "Observe",
	}
	if a >= 3 and a <= 6:
		profile["food_name"] = "Provisions"
		profile["mat_name"] = "Ore & Masonry"
		profile["ins_name"] = "Scholarship"
		profile["action_group"] = "Civic Decrees"
		profile["forage_name"] = "Levy Grain"
		profile["scout_name"] = "Envoys"
		profile["observe_name"] = "Scholars"
	elif a >= 7 and a <= 8:
		profile["food_name"] = "Sustenance"
		profile["mat_name"] = "Industrial Steel"
		profile["mat_short"] = "Steel"
		profile["ins_name"] = "Science"
		profile["ins_short"] = "Sci"
		profile["action_group"] = "National Programs"
		profile["forage_name"] = "Supply Drive"
		profile["scout_name"] = "Telemetry"
		profile["observe_name"] = "R&D Grant"
	elif a >= 9 and a <= 10:
		profile["food_name"] = "Sustenance"
		profile["mat_name"] = "Refined Alloy"
		profile["ins_name"] = "Research"
		profile["ins_short"] = "Sci"
		profile["action_group"] = "Planetary Protocols"
		profile["forage_name"] = "Supply Grid"
		profile["scout_name"] = "Global Scan"
		profile["observe_name"] = "Compute Lab"
	elif a >= 11:
		profile["food_name"] = "Uploaded Minds" if uploaded else "Biosphere Supply"
		profile["food_short"] = "Uploaded" if uploaded else "Bio"
		profile["mat_name"] = "Exotic Matter"
		profile["mat_short"] = "Mass"
		profile["ins_name"] = "Noosphere"
		profile["ins_short"] = "Noo"
		profile["action_group"] = "Cosmic Directives"
		profile["forage_name"] = "Mass Harvest"
		profile["scout_name"] = "Deep Scan"
		profile["observe_name"] = "Noo Pulse"
	return profile


func get_civilization_title() -> String:
	return soul.get_civilization_title(current_age, String(current_region.get("name", "Earth")))


func get_current_era_vignette() -> Dictionary:
	return CivilizationSoul.get_era_vignette(current_age, get_civilization_title())


func get_region_trait() -> Dictionary:
	return current_region.get("trait", {})


func get_region_trait_effects() -> Dictionary:
	return get_region_trait().get("effects", {})


func get_season_info(idx_override: int = -1) -> Dictionary:
	var idx := season_index if idx_override < 0 else (idx_override % 4)
	match idx:
		0:
			return {
				"index": 0,
				"id": "spring",
				"name": "Spring",
				"short": "SPRING",
				"icon": "◆",
				"food_mult": 1.0,
				"bonus_materials": 1,
				"warmth_delta": 0,
				"growth_mult": 1.25,
				"spoil_rate": 0.35,
				"frost_floor": 0.0,
				"effect_short": "+25% Growth · +1 Mat",
				"summary": "Sowing Season: +25% Pop Growth & +1 Mat/t. Excess Food above Storage Cap spoils 35%.",
				"color": Color(0.54, 0.98, 0.66),
				"bg": Color(0.08, 0.22, 0.14, 0.94),
				"border": Color(0.38, 0.88, 0.56, 0.88),
			}
		1:
			return {
				"index": 1,
				"id": "summer",
				"name": "Summer",
				"short": "SUMMER",
				"icon": "★",
				"food_mult": 1.20,
				"bonus_materials": 0,
				"warmth_delta": 0,
				"growth_mult": 1.0,
				"spoil_rate": 0.50,
				"frost_floor": 0.0,
				"effect_short": "+20% Food · 50% Spoil",
				"summary": "High Sun: +20% Food yield, but Heat spoils 50% of Food above your Granary Storage Cap!",
				"color": Color(1.0, 0.88, 0.42),
				"bg": Color(0.24, 0.18, 0.06, 0.94),
				"border": Color(0.96, 0.80, 0.34, 0.90),
			}
		2:
			return {
				"index": 2,
				"id": "autumn",
				"name": "Autumn",
				"short": "AUTUMN",
				"icon": "▲",
				"food_mult": 1.35,
				"bonus_materials": 0,
				"warmth_delta": 0,
				"growth_mult": 1.0,
				"spoil_rate": 0.35,
				"frost_floor": 0.0,
				"effect_short": "+35% Harvest!",
				"summary": "Harvest Boom: +35% Food yield! Fill your Granaries before Winter slashes harvests.",
				"color": Color(1.0, 0.66, 0.34),
				"bg": Color(0.26, 0.13, 0.06, 0.94),
				"border": Color(0.96, 0.58, 0.28, 0.90),
			}
		_:
			return {
				"index": 3,
				"id": "winter",
				"name": "Winter",
				"short": "WINTER",
				"icon": "◇",
				"food_mult": 0.60,
				"bonus_materials": 0,
				"warmth_delta": -2,
				"growth_mult": 0.80,
				"spoil_rate": 0.0,
				"frost_floor": 0.26,
				"effect_short": "-40% Food · -2 Warmth",
				"summary": "Lean Frost: -40% Food & -2 Warmth (0% Spoilage). Live on Granaries & shift labor to Industry/Insight!",
				"color": Color(0.68, 0.90, 1.0),
				"bg": Color(0.08, 0.16, 0.26, 0.95),
				"border": Color(0.46, 0.82, 1.0, 0.92),
			}


func get_food_storage_cap() -> int:
	if not is_agrarian_mechanics_active():
		return -1
	var tech_eff := tech_tree.get_aggregate_effects()
	var reg_eff := get_region_trait_effects()
	var era_base := BASE_FOOD_STORAGE_CAP + maxi(0, current_age - 2) * 14
	var cap := era_base + int(tech_eff.get("food_storage_cap", 0)) + int(reg_eff.get("food_storage_cap", 0))
	for c in hex_map.tiles:
		var t: Dictionary = hex_map.tiles[c]
		var bid := String(t["building_id"])
		if bid.is_empty():
			continue
		var card := data.get_card(bid)
		var fs_cap := int(card.get("food_storage_cap", card.get("food_storage", 0)))
		if fs_cap > 0:
			cap += fs_cap * int(t["level"])
	return cap


func calculate_projected_spoilage(food_after_upkeep: int) -> int:
	if not is_agrarian_mechanics_active():
		return 0
	var cap := get_food_storage_cap()
	if cap < 0 or food_after_upkeep <= cap:
		return 0
	var rate := float(get_season_info()["spoil_rate"])
	if rate <= 0.0:
		return 0
	return maxi(1, int(ceil(float(food_after_upkeep - cap) * rate)))


func get_effective_frost_intensity() -> float:
	if current_age >= 7:
		return 0.0
	var f := horizon.get_frost_intensity()
	if is_agrarian_mechanics_active():
		f = maxf(f, float(get_season_info()["frost_floor"]))
	return f


func get_effective_max_ap() -> int:
	var mods := genome.get_modifiers()
	var tech_eff := tech_tree.get_aggregate_effects()
	var bonus := int(mods.get("starting_ap_bonus", 0)) + int(tech_eff.get("ap_bonus", 0)) + (1 if golden_age_turns > 0 else 0)
	return maxi(3, 3 + bonus)


func get_shop_discount() -> float:
	var mods := genome.get_modifiers()
	var tech_eff := tech_tree.get_aggregate_effects()
	var doc_mods := soul.get_doctrine_modifiers()
	return clampf(float(mods.get("shop_discount", 0.0)) + float(tech_eff.get("shop_discount", 0.0)) + float(doc_mods.get("shop_discount", 0.0)), 0.0, 0.55)


func is_golden_age_active() -> bool:
	return golden_age_turns > 0


func add_golden_age_momentum(raw_amount: int, reason: String = "") -> bool:
	if raw_amount <= 0:
		return false
	# Keep Golden Ages as special, celebratory peaks (don't loop infinitely while one is already active!)
	if golden_age_turns > 0:
		return false
	var mods := genome.get_modifiers()
	var tech_eff := tech_tree.get_aggregate_effects()
	var doc_mods := soul.get_doctrine_modifiers()
	var g_auras := population.get_living_genius_auras()
	var rate := minf(2.2, 1.0 + float(mods.get("golden_age_rate", 0.0)) + float(tech_eff.get("golden_age_rate", 0.0)) + float(doc_mods.get("golden_age_rate", 0.0)) + float(g_auras.get("golden_age_rate", 0.0)))
	var gain := maxi(1, int(round(float(raw_amount) * rate)))
	golden_age_meter += gain
	if golden_age_meter >= 100:
		golden_age_meter = 0
		golden_age_turns = 3
		golden_ages_triggered += 1
		max_ap = get_effective_max_ap()
		ap += 1
		var home_c := hex_map.globe_home_coord if hex_map.is_globe else Vector2i.ZERO
		var r_txt := (" (%s)" % reason) if not reason.is_empty() else ""
		_log("★★★ GOLDEN AGE DAWNED%s! 3 Turns of +1 AP, +25%% Yields, & +25%% Genius Birth Chance! ★★★" % r_txt, "gold")
		soul.add_chronicle(turn_number, current_age, "golden_age", "Golden Age #%d Dawned" % golden_ages_triggered,
			"%s entered a radiant Golden Age%s — art, discovery, and civic vigor soared across the land." % [
				soul.get_civilization_title(current_age, String(current_region.get("name", "Earth"))), r_txt
			])
		harvest_popup.emit(home_c, "★ GOLDEN AGE! +1 AP, +25% Yields!", Color(1.0, 0.90, 0.34))
		tile_event_triggered.emit("★ GOLDEN AGE!", "3 Turns of +1 AP/turn, +25%% Food/Mat/Insight, and +25%% Genius Chance!", "gold")
		dramatic_event_triggered.emit("golden_age", "★ GOLDEN AGE #%d IGNITED! ★" % golden_ages_triggered, "3 Turns: +1 AP/t  ·  +25%% All Yields  ·  +25%% Genius Birth Chance!")
		return true
	return false


func start_new_run(chosen_region_id: String = "", p_ascension_tier: int = 0, p_custom_seed: int = 0, p_seed_label: String = "", p_is_daily: bool = false) -> void:
	var mods := genome.get_modifiers()
	run_active = true
	genome.run_in_progress = true
	awaiting_reformation = false
	in_shop_phase = false
	turn_number = 1
	current_age = 1
	ascension_tier = clampi(p_ascension_tier, 0, 3)
	is_daily_run = p_is_daily
	if p_custom_seed > 0:
		run_seed = p_custom_seed
		rng.seed = run_seed
		run_seed_label = p_seed_label if not p_seed_label.is_empty() else "#%d" % run_seed
	elif _initial_seed != 0 and run_seed == 0:
		run_seed = _initial_seed
		rng.seed = run_seed
		run_seed_label = "#%d" % run_seed
	else:
		var tmp_rng := RandomNumberGenerator.new()
		tmp_rng.randomize()
		run_seed = tmp_rng.randi_range(1000000, 99999999)
		rng.seed = run_seed
		run_seed_label = "#%d" % run_seed
	season_index = 0
	climate_heat = 0
	victory_achieved = false
	turn_bonus_warmth = 0
	turn_bonus_predator_def = 0
	turn_bonus_clarity = 0.0
	golden_age_meter = 0
	golden_age_turns = 0
	golden_ages_triggered = 0
	bonus_ai_alignment = 0
	_evo_leap_used_this_turn = false
	_safeguard_delay_used_this_turn = false
	reformation_modernized = false
	last_dawn_summary.clear()
	active_dilemma.clear()
	seen_dilemmas.clear()
	next_dilemma_turn = 3
	claimed_milestones.clear()
	milestone_ep_earned = 0
	danger_tiles_conquered = 0
	event_log.clear()
	last_run_summary.clear()

	# Pick randomized or player-chosen Earth birthplace
	if not chosen_region_id.is_empty() and not data.get_region(chosen_region_id).is_empty():
		current_region = data.get_region(chosen_region_id)
	else:
		current_region = data.regions[rng.randi_range(0, data.regions.size() - 1)]

	var age_data := data.get_age(1)
	hex_map.generate(int(age_data.get("map_radius", 2)), current_region, rng, false)

	var start_humans := 2 + int(mods["extra_starting_human"])
	population.reset(start_humans)
	deck.reset(data.starter_deck, int(mods["hand_size_bonus"]))
	tech_tree.reset()
	horizon.reset(current_region, ascension_tier)
	soul.reset()
	soul.add_chronicle(1, 1, "era", "The Spark Ignites in %s" % String(current_region["name"]),
		"With %d souls and bare hands beneath an unforgiving sky (%s), %s began its long march across the Great Filters." % [
			start_humans, get_seed_display_text(), get_civilization_title()
		])

	# All resources start strictly at 0 — only your starting humans exist!
	resources = {
		"food": 0,
		"materials": 0,
		"insight": 0,
		"warmth": 0,
	}

	# Gold Bridge: Prometheus Gene starts with Fire discovered!
	if int(mods["start_with_fire"]) > 0:
		tech_tree.force_unlock("controlled_fire", 0)
		_log("Prometheus Gene active: Fire unlocked at Dawn!", "gold")

	# Gold Bridge Capstone: Transcendent Genome awakens a Named Genius on Turn 1!
	if int(mods.get("start_with_genius", 0)) > 0:
		var g0 := population.spawn_genius("", 1)
		var g0_name := String(g0["name"])
		var g0_disc := String(g0["discipline"])
		_log("Transcendent Genome active: Named Genius %s (%s) awakened at Dawn!" % [g0_name, g0_disc], "gold")
		soul.add_chronicle(1, 1, "genius", "Dawn Prodigy: %s (%s)" % [g0_name, g0_disc],
			"%s — %s" % [CivilizationSoul.get_genius_quote(g0_name, g0_disc), PopulationManager.get_genius_aura_text(g0_disc)])

	tech_tree.ensure_active_tech(current_age)
	horizon.seed_age_threats(current_age)
	hex_map.update_frost_overlay(get_effective_frost_intensity())

	max_ap = get_effective_max_ap()
	ap = max_ap
	deck.draw_opening_hand()
	_roll_dawn_shop(true)

	_log("Humanity awakens in %s (Seed %s) with %d humans and bare hands!" % [String(current_region["name"]), get_seed_display_text(), start_humans], "info")
	save_active_run()
	state_changed.emit()


func _get_missing_megaproject_cards() -> Array[String]:
	## Soft-lock immunity: in Age 12, any discovered-yet-unbuilt Transcendence Megaproject with 0 copies
	## in Draw/Hand/Discard is guaranteed to surface in the Dawn Shop!
	var missing: Array[String] = []
	if current_age < 12:
		return missing
	var mp_state: Dictionary = get_era_systems_status().get("megaprojects", {})
	var all_deck := deck.get_all_deck_cards()
	var specs := [
		{"card_id": "dyson_collector", "mp_id": "dyson_swarm", "tech": "dyson_engineering"},
		{"card_id": "matrioshka_brain", "mp_id": "matrioshka_brain", "tech": "consciousness_uploading"},
		{"card_id": "transcendence_conduit", "mp_id": "transcendence_conduit", "tech": "dimensional_manifold"},
	]
	for sp in specs:
		if bool(mp_state.get(String(sp["mp_id"]), false)):
			continue
		if not tech_tree.is_discovered(String(sp["tech"])):
			continue
		var cid := String(sp["card_id"])
		if not (cid in all_deck):
			missing.append(cid)
	return missing


func _roll_dawn_shop(reset_reroll: bool = true) -> void:
	var mods := genome.get_modifiers()
	var food_retired := bool(get_era_resource_profile().get("food_retired", false))
	deck.roll_shop(
		current_age,
		tech_tree.discovered,
		horizon.get_urgent_threats(),
		int(mods["shop_freeze"]) > 0,
		reset_reroll,
		get_shop_discount(),
		food_retired,
		_get_missing_megaproject_cards()
	)


func mark_run_dirty() -> void:
	if run_active:
		run_save_dirty = true


func get_shop_utility_currency() -> Dictionary:
	var prof := get_era_resource_profile()
	if bool(prof.get("food_retired", false)):
		return {"key": "materials", "label": String(prof.get("mat_short", "Mass"))}
	return {"key": "food", "label": String(prof.get("food_short", "Food"))}


func finish_shop_phase() -> void:
	if not in_shop_phase:
		return
	in_shop_phase = false
	mark_run_dirty()
	state_changed.emit()


func get_horizon_clarity() -> float:
	var mods := genome.get_modifiers()
	var tech_eff := tech_tree.get_aggregate_effects()
	var reg_eff := get_region_trait_effects()
	var g_auras := population.get_living_genius_auras()
	var clarity := float(mods["horizon_clarity"]) + float(tech_eff["horizon_clarity"]) + float(reg_eff.get("horizon_clarity", 0.0)) + float(g_auras["horizon_clarity"]) + turn_bonus_clarity
	for c in hex_map.tiles:
		var t: Dictionary = hex_map.tiles[c]
		var bid := String(t["building_id"])
		if bid.is_empty():
			continue
		var card := data.get_card(bid)
		if (card.has("horizon_clarity") or card.has("clarity_bonus")) and _is_tile_staffed(t, card):
			var era_eff := HexMap.get_building_era_efficiency(int(card.get("age", 1)), current_age)
			var cb := float(card.get("horizon_clarity", card.get("clarity_bonus", 0.0)))
			clarity += cb * era_eff
	return clampf(clarity, 0.0, 0.95)


func get_era_systems_status() -> Dictionary:
	var tech_eff := tech_tree.get_aggregate_effects()
	var mods := genome.get_modifiers()
	var doc_mods := soul.get_doctrine_modifiers()
	var g_auras := population.get_living_genius_auras()
	var steward := int(mods.get("planetary_stewardship", 0))
	var trade_ports := 0
	var power_gen := int(tech_eff.get("power_bonus", 0))
	var power_demand := 0
	var net_carbon := -int(tech_eff.get("climate_cooling", 0)) - (1 if (steward > 0 and current_age >= 7) else 0)
	var doc_climate := int(doc_mods["climate_delta"])
	if doc_climate < 0 and current_age >= 7:
		net_carbon += doc_climate
	elif doc_climate > 0 and current_age >= 7 and current_age <= 9:
		net_carbon += doc_climate
	var compute := int(tech_eff.get("compute_bonus", 0)) + int(g_auras["compute_bonus"])
	var ai_alignment := int(tech_eff.get("alignment_bonus", 0)) + bonus_ai_alignment + int(g_auras["alignment_bonus"]) + (4 if (steward > 0 and current_age >= 9) else 0)
	# Age 3-6 Civic Cohesion (Harmony vs Unrest) — mid-era signature social loop!
	var cohesion := 3 + int(doc_mods["cohesion_bonus"]) + int(g_auras["cohesion_bonus"]) + (3 if golden_age_turns > 0 else 0)
	var has_dyson := false
	var has_matrioshka := false
	var has_conduit := false

	const CIVIC_COHESION_CARDS := [
		"ziggurat_temple", "grand_amphitheater", "civic_bathhouse", "great_library",
		"cathedral_university", "plague_sanctuary", "royal_infirmary", "guildhall",
		"printing_house", "royal_academy", "elder_hall", "storyteller_circle",
		"clay_archive", "central_bank", "observatory", "botanical_gardens", "agora_forum",
	]

	for c in hex_map.tiles:
		var t: Dictionary = hex_map.tiles[c]
		var bid := String(t["building_id"])
		if bid.is_empty():
			continue
		var card := data.get_card(bid)
		var lvl := maxi(1, int(t.get("level", 1)))
		var mp_id := String(card.get("megaproject_id", ""))
		if mp_id == "dyson_swarm":
			has_dyson = true
		elif mp_id == "matrioshka_brain":
			has_matrioshka = true
		elif mp_id == "transcendence_conduit":
			has_conduit = true

		if not _is_tile_staffed(t, card):
			continue
		var era_eff := HexMap.get_building_era_efficiency(int(card.get("age", 1)), current_age)
		if bool(card.get("trade_node", false)):
			trade_ports += lvl
		if card.has("cohesion_output"):
			cohesion += maxi(1, int(round(float(int(card["cohesion_output"]) * lvl) * era_eff)))
		elif bid in CIVIC_COHESION_CARDS:
			cohesion += maxi(1, int(round(float(2 * lvl) * era_eff)))
		elif float(card.get("mortality_reduction", 0.0)) > 0.0 or float(card.get("genius_chance_bonus", 0.0)) > 0.0:
			cohesion += maxi(1, int(round(float(lvl) * era_eff)))
		if card.has("power_output"):
			power_gen += maxi(1, int(round(float(int(card["power_output"]) * lvl) * era_eff)))
		if card.has("power_demand"):
			power_demand += int(card["power_demand"]) * lvl
		if card.has("carbon_per_turn"):
			net_carbon += int(card["carbon_per_turn"]) * lvl
		if card.has("compute_output"):
			compute += int(card["compute_output"]) * lvl
		if card.has("alignment_output"):
			ai_alignment += int(card["alignment_output"]) * lvl

	var cohesion_strain := maxi(3, int(ceil(float(population.get_total_tokens()) * 0.65)) + int(floor(float(hex_map.get_built_tiles().size()) * 0.35)))
	var cohesion_harmony := cohesion >= cohesion_strain
	var trade_bonus_each := (maxi(0, trade_ports - 1) * 2) + int(tech_eff.get("trade_bonus", 0))
	var grid_powered := (power_demand <= 0) or (power_gen >= power_demand)
	var ai_aligned := (compute <= 0) or (ai_alignment >= compute)
	var dep_stage := 0
	if bool(tech_eff.get("dependent_empowered", false)):
		dep_stage = 3
	elif int(tech_eff.get("dependent_materials", 0)) > 0:
		dep_stage = 2
	elif int(tech_eff.get("dependent_insight", 0)) > 0:
		dep_stage = 1
	var mp_count := (1 if has_dyson else 0) + (1 if has_matrioshka else 0) + (1 if has_conduit else 0)

	return {
		"trade_ports": trade_ports,
		"trade_bonus_each": trade_bonus_each,
		"cohesion": cohesion,
		"cohesion_strain": cohesion_strain,
		"cohesion_harmony": cohesion_harmony,
		"power_gen": power_gen,
		"power_demand": power_demand,
		"grid_powered": grid_powered,
		"net_carbon": net_carbon,
		"climate_heat": climate_heat,
		"compute": compute,
		"ai_alignment": ai_alignment,
		"ai_aligned": ai_aligned,
		"dependent_stage": dep_stage,
		"no_food_upkeep": bool(tech_eff.get("no_food_upkeep", false)),
		"megaprojects": {
			"dyson_swarm": has_dyson,
			"matrioshka_brain": has_matrioshka,
			"transcendence_conduit": has_conduit,
			"count": mp_count,
			"ready_to_transcend": has_dyson and has_matrioshka and has_conduit,
		},
	}


func get_projected_yields() -> Dictionary:
	var mods := genome.get_modifiers()
	var tech_eff := tech_tree.get_aggregate_effects()
	var reg_eff := get_region_trait_effects()
	var era_sys := get_era_systems_status()
	var doc_mods := soul.get_doctrine_modifiers()
	var g_auras := population.get_living_genius_auras()

	# Dependent Accommodations (Age 6 Printing Press -> Age 8 Assistive Tech -> Age 10 Neural Accessibility -> Age 12 Uploading!)
	var base_upkeep := 0
	if not bool(era_sys["no_food_upkeep"]):
		var raw_upkeep := population.get_food_upkeep(float(mods["food_upkeep_mult"]))
		var dep_upkeep_mult := float(tech_eff.get("dependent_upkeep_mult", 0.0))
		if dep_upkeep_mult > 0.0 and dep_upkeep_mult < 1.0 and population.dependent_total > 0:
			var saved := int(floor(float(population.dependent_total) * (1.0 - dep_upkeep_mult)))
			raw_upkeep = maxi(0, raw_upkeep - saved)
		base_upkeep = raw_upkeep
	var dep_ins := population.dependent_total * (int(tech_eff.get("dependent_insight", 0)) + int(doc_mods["dependent_insight"]))
	var dep_mat := population.dependent_total * int(tech_eff.get("dependent_materials", 0))

	var out := {
		"food": int(hex_map.origin_capital_bonuses.get("food", 0)) + int(tech_eff["passive_food"]) + (1 if int(mods["starting_stockpile"]) > 0 else 0),
		"materials": int(hex_map.origin_capital_bonuses.get("materials", 0)) + int(tech_eff["passive_materials"]) + dep_mat + (1 if int(mods["physical_fortitude"]) > 0 else 0) + (1 if int(mods["starting_stockpile"]) > 0 else 0),
		"insight": int(hex_map.origin_capital_bonuses.get("insight", 0)) + dep_ins,
		"warmth": int(hex_map.origin_capital_bonuses.get("warmth", 0)) + int(tech_eff["passive_warmth"]),
		"food_upkeep": base_upkeep,
		"specialist_convert": 0,
		"mortality_reduction": float(tech_eff["mortality_reduction"]) + float(mods["dependent_reduction"]) * 0.5 + float(doc_mods["mortality_reduction"]) + float(g_auras["mortality_reduction"]) + (0.50 if bool(era_sys["no_food_upkeep"]) else 0.0),
		"era_systems": era_sys,
		"per_tile": {},
		"per_tile_breakdown": {},
	}

	var grid_powered := bool(era_sys["grid_powered"])
	var trade_bonus_each := int(era_sys["trade_bonus_each"])

	for c in hex_map.tiles:
		var t: Dictionary = hex_map.tiles[c]
		var bid := String(t["building_id"])
		if bid.is_empty():
			continue
		var card := data.get_card(bid)
		var lvl := int(t["level"])
		var era_eff := HexMap.get_building_era_efficiency(int(card.get("age", 1)), current_age)
		var max_slots := population.get_max_slots_for_tile(t, card)
		var filled := int(t["staffed_normals"]) + int(t["staffed_specialists"])
		var tile_out := {"food": 0, "materials": 0, "insight": 0, "warmth": 0, "worked": false, "feature_active": false, "feature_name": "", "feature_short": "", "feature_tag": ""}
		var bd_parts: Array[String] = []

		if card.has("warmth_passive"):
			var wp := int(floor(float(int(card["warmth_passive"]) * lvl) * era_eff))
			out["warmth"] += wp
			tile_out["warmth"] += wp
			if wp > 0:
				bd_parts.append("Passive +%d Warm" % wp)
		if card.has("mortality_reduction") and (max_slots <= 0 or filled > 0):
			var mr := float(card["mortality_reduction"]) * float(lvl) * era_eff
			out["mortality_reduction"] = float(out["mortality_reduction"]) + mr
			if mr > 0.005:
				bd_parts.append("-%.2f Mort" % mr)

		# Unstaffed buildings with 0 workers produce nothing (except passive 0-slot structures!)
		if max_slots > 0 and filled <= 0:
			out["per_tile"][c] = tile_out
			out["per_tile_breakdown"][c] = bd_parts
			continue

		tile_out["worked"] = true
		if card.has("specialist_convert_per_turn"):
			var sc := int(card["specialist_convert_per_turn"]) * (maxi(1, filled) if era_eff >= 1.0 else 1)
			out["specialist_convert"] += sc
			bd_parts.append("+%s Spec/t" % population.format_units(sc))

		# Proportional per-worker output + Full-Crew Synergy Bonus (+15%/+25% when fully staffed on Lv2+)!
		var mult := 1.0
		var crew_bonus := false
		if max_slots <= 0:
			mult = float(lvl)
		else:
			mult = float(filled)
			if filled >= max_slots and lvl >= 2:
				mult *= 1.15 if lvl == 2 else 1.25
				crew_bonus = true

		# Age 4+ Electrical Power Grid multiplier for powered structures (+50% powered / -50% brownout!)
		var power_mult := 1.0
		var uses_power := int(card.get("power_demand", 0)) > 0
		if uses_power:
			power_mult = 1.5 if grid_powered else 0.5

		var yields: Dictionary = card.get("yields", {})
		for rkey in yields:
			if out.has(rkey):
				var val := float(yields[rkey]) * mult * power_mult
				var r_lbl: String = "Mat" if String(rkey) == "materials" else ("Ins" if String(rkey) == "insight" else ("Warm" if String(rkey) == "warmth" else "Food"))
				if bid == "hearth_fire" and rkey == "warmth":
					val += float(tech_eff["hearth_warmth_bonus"]) * float(maxi(1, filled))
				if bid == "stone_gatherer" and rkey == "materials":
					val += float(tech_eff["gatherer_materials_bonus"]) * float(maxi(1, filled))
				if bid == "forager_camp" and rkey == "food":
					val += float(tech_eff["forager_food_bonus"]) * float(maxi(1, filled))
				if rkey == "food" and String(t["biome"]) == "plains":
					val += float(tech_eff["plains_food_bonus"]) + float(reg_eff.get("plains_food_bonus", 0))
				if rkey == "materials" and (String(t["biome"]) == "hills" or String(t["biome"]) == "coast"):
					val += float(reg_eff.get("hills_coast_mat_bonus", 0))
				if rkey == "food" and current_age >= 2 and HexMap.is_soil_farming_building(bid):
					var soil_info := HexMap.get_soil_info(int(t.get("soil", 3)))
					val = maxf(1.0, val + float(soil_info["food_delta"]))
				if rkey == "food" and hex_map.is_freshwater(c):
					val += float(reg_eff.get("freshwater_food_bonus", 0))
					val *= (1.0 + float(tech_eff["river_food_mult"]))
				if rkey == "food" and float(t.get("frost", 0.0)) >= 0.45:
					val = maxf(0.0, val - 1.0)
				val *= era_eff
				var iv := int(round(val))
				if era_eff < 1.0 and float(yields[rkey]) > 0.0 and iv <= 0 and val >= 0.30:
					iv = 1
				out[rkey] += iv
				tile_out[rkey] = int(tile_out.get(rkey, 0)) + iv
				if iv > 0:
					bd_parts.append("Building +%d %s" % [iv, r_lbl])

		# Age 3+ Maritime Trade Network bonus (+2 Food & +2 Mat per linked Trade Port + tech bonus!)
		if bool(card.get("trade_node", false)) and trade_bonus_each > 0:
			var tb := int(round(float(trade_bonus_each) * era_eff))
			if tb > 0:
				out["food"] += tb
				out["materials"] += tb
				tile_out["food"] += tb
				tile_out["materials"] += tb
				bd_parts.append("Trade Net +%d Food/+%d Mat" % [tb, tb])

		if uses_power:
			bd_parts.append("⚡ Powered 150%" if grid_powered else "⚠ Brownout 50%")
		if crew_bonus:
			bd_parts.append("Full Crew +%d%%" % (15 if lvl == 2 else 25))
		if era_eff < 1.0:
			bd_parts.append("Outdated %d%%" % int(round(era_eff * 100.0)))

		var adj: Dictionary = card.get("adjacency_bonus", {})
		if not adj.is_empty():
			var ab := String(adj["biome"])
			if String(t["biome"]) == ab or hex_map.has_adjacent_biome(c, ab):
				var ar := String(adj["resource"])
				if out.has(ar):
					var aa := int(floor(float(int(adj["amount"])) * era_eff))
					out[ar] += aa
					tile_out[ar] = int(tile_out.get(ar, 0)) + aa
					if aa > 0:
						var a_lbl: String = "Mat" if ar == "materials" else ("Ins" if ar == "insight" else ("Warm" if ar == "warmth" else "Food"))
						bd_parts.append("%s +%d %s" % [ab.capitalize(), aa, a_lbl])

		# Building-to-Building Hex Adjacency Synergies (heavily scaled down on outdated structures!)
		var syn := hex_map.get_adjacency_synergies(c, bid, data)
		for sk: String in ["food", "materials", "insight", "warmth"]:
			var sv := int(floor(float(int(syn.get(sk, 0))) * era_eff))
			if sv > 0:
				out[sk] += sv
				tile_out[sk] = int(tile_out.get(sk, 0)) + sv
				var s_lbl: String = "Mat" if sk == "materials" else ("Ins" if sk == "insight" else ("Warm" if sk == "warmth" else "Food"))
				bd_parts.append("Synergy +%d %s" % [sv, s_lbl])
		if float(syn.get("mortality_reduction", 0.0)) > 0.0:
			out["mortality_reduction"] = float(out["mortality_reduction"]) + float(syn["mortality_reduction"]) * era_eff

		if lvl >= 3 and era_eff >= 1.0 and (max_slots <= 0 or filled >= max_slots):
			if bid == "forager_camp":
				out["food"] += 1
				tile_out["food"] += 1
				bd_parts.append("Lv3 +1 Food")
			elif bid == "stone_gatherer":
				out["materials"] += 1
				tile_out["materials"] += 1
				bd_parts.append("Lv3 +1 Mat")
			elif bid == "river_farmstead":
				out["food"] += 2
				tile_out["food"] += 2
				bd_parts.append("Lv3 +2 Food")

		# Permanent bonus yields from compatible Bountiful Resource features!
		var fid := String(t.get("feature", ""))
		if not fid.is_empty() and not HexMap.is_dangerous_feature(fid) and HexMap.is_building_compatible_with_feature(fid, bid):
			var finfo := HexMap.get_feature_info(fid)
			var fyields: Dictionary = finfo.get("yields", {})
			for frk in fyields:
				if out.has(frk):
					var fv := int(fyields[frk])
					out[frk] += fv
					tile_out[frk] = int(tile_out.get(frk, 0)) + fv
			if float(finfo.get("mortality_reduction", 0.0)) > 0.0:
				out["mortality_reduction"] = float(out["mortality_reduction"]) + float(finfo["mortality_reduction"])
			tile_out["feature_active"] = true
			tile_out["feature_name"] = String(finfo.get("name", ""))
			tile_out["feature_short"] = String(finfo.get("short_name", ""))
			tile_out["feature_tag"] = String(finfo.get("short_tag", ""))
			bd_parts.append("★ %s (%s)" % [String(finfo.get("name", "Resource")), String(finfo.get("short_tag", ""))])

		out["per_tile"][c] = tile_out
		out["per_tile_breakdown"][c] = bd_parts

	var ga_mult := 1.25 if golden_age_turns > 0 else 1.0
	var asc_ins_pen := 0.10 if ascension_tier == 2 else (0.18 if ascension_tier >= 3 else 0.0)
	out["food"] = int(round(float(out["food"]) * (1.0 + float(tech_eff["food_mult"]) + float(doc_mods["food_mult"]) + float(g_auras["food_mult"])) * ga_mult))
	out["materials"] = int(round(float(out["materials"]) * (1.0 + float(tech_eff.get("materials_mult", 0.0)) + float(mods.get("materials_mult", 0.0)) + float(doc_mods["materials_mult"]) + float(g_auras["materials_mult"])) * ga_mult))
	var compute_ins_mult := minf(0.80, float(era_sys["compute"]) * 0.02)
	out["insight"] = int(round(float(out["insight"]) * maxf(0.5, 1.0 + float(tech_eff["insight_mult"]) + float(mods["insight_mult"]) + float(reg_eff.get("insight_mult", 0.0)) + compute_ins_mult + float(doc_mods["insight_mult"]) + float(g_auras["insight_mult"]) - asc_ins_pen) * ga_mult))
	if int(reg_eff.get("base_warmth", 0)) > 0:
		out["warmth"] = int(out["warmth"]) + int(reg_eff.get("base_warmth", 0))

	# Age 3-6 Civic Cohesion Modifier (Harmony +12% Mat / +15% Ins vs Unrest -15%!)
	if current_age >= 3 and current_age <= 6:
		if bool(era_sys["cohesion_harmony"]):
			out["materials"] = int(round(float(out["materials"]) * 1.12))
			out["insight"] = int(round(float(out["insight"]) * 1.15))
		else:
			out["materials"] = int(round(float(out["materials"]) * 0.85))
			out["insight"] = int(round(float(out["insight"]) * 0.85))

	# Apply Regional Seasonal Modifiers ONLY in Ages 2-8 (retired on 3D Planet Earth in Age 9+!)
	var season_growth_mult := 1.0
	if is_agrarian_mechanics_active():
		var sinfo := get_season_info()
		out["materials"] += int(sinfo["bonus_materials"])
		out["food"] = int(round(float(out["food"]) * float(sinfo["food_mult"])))
		out["warmth"] = maxi(0, int(out["warmth"]) + int(sinfo["warmth_delta"]))
		season_growth_mult = float(sinfo["growth_mult"])
	out["season_growth_mult"] = season_growth_mult

	# Apply Active Multi-Turn Cataclysm depletion penalties!
	var cat := horizon.get_active_cataclysm_modifiers()
	if int(cat["active_count"]) > 0:
		out["food"] = int(floor(float(out["food"]) * float(cat["food_yield_mult"])))
		out["warmth"] = maxi(0, int(out["warmth"]) - int(cat["warmth_penalty"]))
	out["cataclysm_food_drain"] = int(cat["drain_food"])
	out["cataclysm_mat_drain"] = int(cat["drain_materials"])

	# Paleolithic Hearth Warmth is retired in Ages 7-12 (and inactive in temperate Ages 3-6)!
	if not is_warmth_relevant():
		out["warmth"] = 0

	# Ages 2-8 Granary Food Storage Cap & Spoilage projection (-1 / 0 on Planet Earth Age 9+)
	var food_after_upkeep := maxi(0, int(resources["food"]) + int(out["food"]) - int(out["food_upkeep"]) - int(out["cataclysm_food_drain"]))
	out["food_storage_cap"] = get_food_storage_cap()
	out["projected_spoilage"] = calculate_projected_spoilage(food_after_upkeep)
	return out


func get_placement_yield_preview(coord: Vector2i, card_id: String) -> Dictionary:
	## Projects exact per-turn yield and era-system impact if card_id is placed/stacked on coord (assuming 1 worker if staffed).
	var empty := {"food": 0, "materials": 0, "warmth": 0, "insight": 0, "tags": []}
	if not hex_map.has_tile(coord):
		return empty
	var card := data.get_card(card_id)
	if card.is_empty() or String(card.get("type", "")) != "STRUCTURE":
		return empty

	var t := hex_map.get_tile(coord)
	var biome := String(t["biome"])
	var tech_eff := tech_tree.get_aggregate_effects()
	var reg_eff := get_region_trait_effects()
	var era_sys := get_era_systems_status()
	var prof := get_era_resource_profile()
	var grid_powered := bool(era_sys["grid_powered"])
	var era_eff := HexMap.get_building_era_efficiency(int(card.get("age", 1)), current_age)
	var slots := int(card.get("slots", 0))
	var uses_power := int(card.get("power_demand", 0)) > 0
	var power_mult := (1.5 if grid_powered else 0.5) if uses_power else 1.0

	var res := {"food": 0, "materials": 0, "warmth": 0, "insight": 0, "tags": []}
	var tags: Array[String] = []

	var yields: Dictionary = card.get("yields", {})
	for rkey in yields:
		if not res.has(rkey):
			continue
		var val := float(yields[rkey]) * power_mult
		if card_id == "hearth_fire" and rkey == "warmth":
			val += float(tech_eff["hearth_warmth_bonus"])
		if card_id == "stone_gatherer" and rkey == "materials":
			val += float(tech_eff["gatherer_materials_bonus"])
		if card_id == "forager_camp" and rkey == "food":
			val += float(tech_eff["forager_food_bonus"])
		if rkey == "food" and biome == "plains":
			val += float(tech_eff["plains_food_bonus"]) + float(reg_eff.get("plains_food_bonus", 0))
		if rkey == "materials" and (biome == "hills" or biome == "coast"):
			val += float(reg_eff.get("hills_coast_mat_bonus", 0))
		if rkey == "food" and current_age >= 2 and HexMap.is_soil_farming_building(card_id):
			var sinfo := HexMap.get_soil_info(int(t.get("soil", 3)))
			val = maxf(1.0, val + float(sinfo["food_delta"]))
		if rkey == "food" and hex_map.is_freshwater(coord):
			val += float(reg_eff.get("freshwater_food_bonus", 0))
			val *= (1.0 + float(tech_eff["river_food_mult"]))
		if rkey == "food" and float(t.get("frost", 0.0)) >= 0.45:
			val = maxf(0.0, val - 1.0)
		val *= era_eff
		res[rkey] = int(res[rkey]) + int(round(val))

	# Biome adjacency bonus
	var adj: Dictionary = card.get("adjacency_bonus", {})
	if not adj.is_empty():
		var ab := String(adj["biome"])
		if biome == ab or hex_map.has_adjacent_biome(coord, ab):
			var ar := String(adj["resource"])
			if res.has(ar):
				var aa := int(floor(float(int(adj["amount"])) * era_eff))
				res[ar] = int(res[ar]) + aa

	# Building-to-building adjacency synergies
	var syn := hex_map.get_adjacency_synergies(coord, card_id, data)
	for sk: String in ["food", "materials", "insight", "warmth"]:
		var sv := int(floor(float(int(syn.get(sk, 0))) * era_eff))
		if sv > 0:
			res[sk] = int(res[sk]) + sv

	# Compatible bountiful resource feature yields
	var fid := String(t.get("feature", ""))
	if not fid.is_empty() and not HexMap.is_dangerous_feature(fid) and HexMap.is_building_compatible_with_feature(fid, card_id):
		var finfo := HexMap.get_feature_info(fid)
		var fyields: Dictionary = finfo.get("yields", {})
		for frk in fyields:
			if res.has(frk):
				res[frk] = int(res[frk]) + int(fyields[frk])

	if card.has("warmth_passive") and bool(prof["warmth_active"]):
		var wp_v := int(floor(float(int(card["warmth_passive"])) * era_eff))
		if wp_v > 0:
			res["warmth"] = int(res["warmth"]) + wp_v
	if not bool(prof["warmth_active"]):
		res["warmth"] = 0
	if bool(prof["food_retired"]):
		res["food"] = 0

	var h_val := int(card.get("housing", card.get("housing_cap", 0)))
	if h_val > 0:
		tags.append("+%s Housing" % population.format_units(h_val))
	if int(card.get("specialist_convert_per_turn", 0)) > 0:
		tags.append("+%s Spec/t" % population.format_units(int(card["specialist_convert_per_turn"])))
	if card.has("power_output") and int(card["power_output"]) > 0:
		var p_gen := maxi(1, int(round(float(int(card["power_output"])) * era_eff)))
		tags.append("+%d⚡ Power" % p_gen)
	if int(card.get("power_demand", 0)) > 0:
		tags.append("-%d⚡ Demand" % int(card["power_demand"]))
	if int(card.get("carbon_per_turn", 0)) != 0 and bool(prof["climate_active"]):
		var cp := int(card["carbon_per_turn"])
		tags.append("%+d CO2/t" % cp)
	if int(card.get("compute_output", 0)) > 0 and bool(prof["compute_active"]):
		tags.append("+%d Compute" % int(card["compute_output"]))
	if int(card.get("alignment_output", 0)) > 0 and bool(prof["compute_active"]):
		tags.append("+%d Alignment" % int(card["alignment_output"]))
	if bool(prof["cohesion_active"]):
		var coh_v := 0
		if card.has("cohesion_output"):
			coh_v = maxi(1, int(round(float(int(card["cohesion_output"])) * era_eff)))
		elif card_id in [
			"ziggurat_temple", "grand_amphitheater", "civic_bathhouse", "great_library",
			"cathedral_university", "plague_sanctuary", "royal_infirmary", "guildhall",
			"printing_house", "royal_academy", "elder_hall", "storyteller_circle",
			"clay_archive", "central_bank", "observatory", "botanical_gardens", "agora_forum",
		]:
			coh_v = maxi(1, int(round(2.0 * era_eff)))
		elif float(card.get("mortality_reduction", 0.0)) > 0.0 or float(card.get("genius_chance_bonus", 0.0)) > 0.0:
			coh_v = maxi(1, int(round(era_eff)))
		if coh_v > 0:
			tags.append("+%d Cohesion" % coh_v)
	var fs_p := int(card.get("food_storage_cap", card.get("food_storage", 0)))
	if fs_p > 0 and is_agrarian_mechanics_active():
		tags.append("+%d Store" % fs_p)
	var hs_p := int(card.get("max_hand_size_bonus", card.get("hand_size_bonus", 0)))
	if hs_p > 0:
		tags.append("+%d Max Hand" % hs_p)
	if bool(card.get("trade_node", false)) and current_age >= 3:
		tags.append("◆ Trade Port")
	for df in ["threat_defense", "defense_bonus", "defends"]:
		var td: Dictionary = card.get(df, {})
		for dk in td:
			var dv := int(td[dk])
			if dv > 0:
				var scaled_dv := int(floor(float(dv) * era_eff))
				if era_eff < 1.0 and scaled_dv == 0:
					scaled_dv = 1
				var dth := data.get_threat(String(dk))
				var dname := String(dth.get("name", String(dk).replace("_", " ").capitalize()))
				tags.append("★ +%d vs %s" % [scaled_dv, dname])
	res["tags"] = tags
	res["per_worker"] = slots > 0
	return res


func get_projected_demographics(yields_override: Dictionary = {}) -> Dictionary:
	var yields: Dictionary = yields_override if not yields_override.is_empty() else get_projected_yields()
	var mods := genome.get_modifiers()
	var reg_eff := get_region_trait_effects()
	var food_after := int(resources["food"]) + int(yields["food"]) - int(yields["food_upkeep"]) - int(yields.get("cataclysm_food_drain", 0))
	var proj_warmth := maxi(0, int(yields["warmth"]) + (2 if int(mods["cold_adaptation"]) > 0 else 0) + turn_bonus_warmth)
	var cold_exposure := false
	var plague_or_ash := false
	var needed_warmth := maxi(4, int(ceil(float(population.get_total_tokens()) * 1.2)))
	if is_warmth_relevant() and get_effective_frost_intensity() >= 0.65 and proj_warmth < needed_warmth:
		cold_exposure = true
	for inst in horizon.get_active_cataclysms():
		var vtag := String(inst.get("visual_tag", ""))
		if is_warmth_relevant() and vtag == "frost" and proj_warmth < needed_warmth:
			cold_exposure = true
		if vtag == "plague" or vtag == "ash":
			plague_or_ash = true
	var asc_mort_pen := 0.08 if ascension_tier == 2 else (0.15 if ascension_tier >= 3 else 0.0)
	var eff_growth_delta := (1.0 + float(mods["growth_mult"]) + float(reg_eff.get("growth_mult", 0.0))) * float(yields.get("season_growth_mult", 1.0)) - 1.0
	var is_post_bio := bool((yields.get("era_systems", {}) as Dictionary).get("no_food_upkeep", false))
	return population.project_demographics(
		food_after,
		hex_map,
		eff_growth_delta,
		float(yields.get("mortality_reduction", 0.0)) - asc_mort_pen,
		cold_exposure,
		plague_or_ash,
		current_age,
		is_post_bio
	)


func has_visible_at_risk_threat() -> bool:
	if horizon == null:
		return false
	var ctx := get_projected_threat_context()
	var clarity := get_horizon_clarity()
	for inst in horizon.active_threats:
		var disp := horizon.get_display_window(inst, clarity)
		if bool(disp.get("hidden", false)):
			continue
		if bool(inst.get("active", false)):
			return true
		var st := horizon.get_threshold_status(inst, ctx)
		if bool(st.get("has_check", false)) and not bool(st.get("passed", true)):
			return true
	return false


func can_afford(cost: Dictionary) -> bool:
	for rk in cost:
		if int(resources.get(rk, 0)) < int(cost[rk]):
			return false
	return true


func get_turn_draw_count() -> int:
	# Fresh hand draw each turn: base hand size (3 + Ancestral Memory DNA) + Tech/Building +Draw/turn bonuses
	var tech_eff := tech_tree.get_aggregate_effects()
	var total := deck.hand_size_base + int(tech_eff["draw_per_turn"]) + int(tech_eff["hand_size_bonus"])
	for c in hex_map.tiles:
		var t: Dictionary = hex_map.tiles[c]
		var bid := String(t["building_id"])
		if bid.is_empty():
			continue
		var card := data.get_card(bid)
		if card.has("draw_per_turn") and int(card.get("age", 1)) >= current_age and _is_tile_staffed(t, card):
			total += int(card["draw_per_turn"])
	return total


func get_max_hand_size_breakdown() -> Dictionary:
	var tech_eff := tech_tree.get_aggregate_effects()
	var tech_bonus := int(tech_eff["hand_size_bonus"])
	var soul_bonus := int(soul.get_doctrine_modifiers()["hand_size_bonus"])
	var bldg_bonus := 0
	for c in hex_map.tiles:
		var t: Dictionary = hex_map.tiles[c]
		var bid := String(t["building_id"])
		if bid.is_empty():
			continue
		var card := data.get_card(bid)
		var per_lv := int(card.get("max_hand_size_bonus", card.get("hand_size_bonus", 0)))
		if per_lv > 0:
			var slots := int(card.get("slots", 0))
			if slots <= 0 or _is_tile_staffed(t, card):
				var lv := int(t.get("level", 1)) if bool(card.get("stackable", false)) else 1
				bldg_bonus += per_lv * lv
	var dna_bonus := maxi(0, deck.max_hand_size - DeckManager.BASE_MAX_HAND_SIZE)
	var total := deck.get_max_hand_size(tech_bonus + bldg_bonus + soul_bonus)
	return {
		"base": DeckManager.BASE_MAX_HAND_SIZE,
		"dna": dna_bonus,
		"tech": tech_bonus,
		"soul": soul_bonus,
		"buildings": bldg_bonus,
		"total": total,
	}


func get_max_hand_size() -> int:
	return int(get_max_hand_size_breakdown()["total"])


func enforce_hand_limit(reason: String = "") -> int:
	var max_h := get_max_hand_size()
	var dropped := deck.enforce_max_hand_size(max_h)
	if not dropped.is_empty():
		var why := (" (%s)" % reason) if not reason.is_empty() else ""
		_log("Hand limit %d reached%s — discarded %d excess card%s to Discard pile." % [
			max_h, why, dropped.size(), "s" if dropped.size() != 1 else ""
		], "warn")
	return dropped.size()


func can_play_card(hand_index: int, target_coord: Vector2i = Vector2i(999, 999)) -> Dictionary:
	if not run_active or awaiting_reformation:
		return {"ok": false, "reason": "Cannot play right now"}
	if in_shop_phase:
		return {"ok": false, "reason": "Finish the Beginning-of-Turn Shop first!"}
	if hand_index < 0 or hand_index >= deck.hand.size():
		return {"ok": false, "reason": "Invalid card index"}
	var cid := deck.hand[hand_index]
	var card := data.get_card(cid)
	var ap_cost := int(card.get("ap_cost", 1))
	if ap < ap_cost:
		return {"ok": false, "reason": "Not enough AP (need %d)" % ap_cost}

	var refund_ratio := 0.0
	var mode := "effect"
	var rcost: Dictionary = card.get("resource_cost", {})
	if String(card.get("type", "")) == "STRUCTURE":
		var check := hex_map.can_place_structure(target_coord, card, tech_tree.discovered, data)
		if not check["ok"]:
			return check
		mode = String(check["mode"])
		refund_ratio = float(check.get("refund_ratio", 0.0))
		if not rcost.is_empty():
			var tech_eff := tech_tree.get_aggregate_effects()
			var doc_mods := soul.get_doctrine_modifiers()
			var g_auras := population.get_living_genius_auras()
			var build_disc := clampf(float(tech_eff.get("build_cost_discount", 0.0)) + float(doc_mods["build_cost_discount"]) + float(g_auras["build_cost_discount"]), 0.0, 0.50)
			refund_ratio = clampf(1.0 - (1.0 - refund_ratio) * (1.0 - build_disc), 0.0, 0.75)

	for rk in rcost:
		var needed := int(ceil(float(rcost[rk]) * (1.0 - refund_ratio)))
		if int(resources.get(rk, 0)) < needed:
			return {"ok": false, "reason": "Need %d %s" % [needed, rk.capitalize()]}

	return {"ok": true, "mode": mode, "refund_ratio": refund_ratio}


func play_card(hand_index: int, target_coord: Vector2i = Vector2i(999, 999)) -> Dictionary:
	var check := can_play_card(hand_index, target_coord)
	if not check["ok"]:
		return check

	var cid := deck.hand[hand_index]
	var card := data.get_card(cid)
	var refund_ratio := float(check.get("refund_ratio", 0.0))

	# Pay AP & Resources
	ap -= int(card.get("ap_cost", 1))
	var rcost: Dictionary = card.get("resource_cost", {})
	for rk in rcost:
		var needed := int(ceil(float(rcost[rk]) * (1.0 - refund_ratio)))
		resources[rk] = int(resources.get(rk, 0)) - needed

	var ctype := String(card.get("type", ""))
	var conquest_outcome := ""
	var trigger_evo_leap := false
	if ctype == "STRUCTURE":
		var target_tile: Dictionary = hex_map.get_tile(target_coord)
		var fid := String(target_tile.get("feature", ""))
		var was_empty := String(target_tile.get("building_id", "")).is_empty()

		# Dangerous Fauna Tile Check: Risk of Ambush (card BURNED with no building + population loss) vs Conquest Payout!
		# Age 12 Transcendence Megaprojects neutralize local hazards outright so a win condition can never burn to an ambush.
		if was_empty and HexMap.is_dangerous_feature(fid):
			var is_mp_card := not String(card.get("megaproject_id", "")).is_empty()
			var finfo := HexMap.get_feature_info(fid)
			var fname := String(finfo.get("name", "Dangerous Fauna"))
			var fail_chance := 0.0 if is_mp_card else HexMap.get_danger_fail_chance(fid, tech_tree.discovered, cid)
			if fail_chance > 0.0 and rng.randf() < fail_chance:
				# AMBUSH! Card is forced-BURNED with zero building constructed, plus population loss!
				deck.burn_from_hand(hand_index)
				var lost := population.apply_casualties(0.01, hex_map, 0)
				var loss_txt := " & -%s %s lost" % [population.format_units(lost), population.get_unit_noun(lost)] if lost > 0 else ""
				var msg := "%s was BURNED with no benefit%s!" % [String(card["name"]), loss_txt]
				_log("⚠ AMBUSH at %s (%d,%d)! %s" % [fname, target_coord.x, target_coord.y, msg], "danger")
				tile_event_triggered.emit("AMBUSH AT %s!" % fname.to_upper(), msg, "danger")
				if population.is_extinct():
					_trigger_extinction(data.get_threat("predator_surge"))
					return {"ok": true, "ambushed": true, "lost_humans": lost, "card": card}
				mark_run_dirty()
				state_changed.emit()
				return {"ok": true, "ambushed": true, "lost_humans": lost, "card": card}
			else:
				conquest_outcome = "conquered"

		var place_res := hex_map.place_structure(target_coord, card, tech_tree.discovered, data)
		if not place_res["ok"]:
			return place_res
		var pmode := String(place_res["mode"])
		var verb := "Built" if pmode == "build" else ("Upgraded to Lv %d" % int(hex_map.tiles[target_coord]["level"]) if pmode == "stack" else ("Evolved into" if pmode == "evolve" else "Replaced outdated %s with" % String(place_res.get("replaced_name", "structure"))))
		_log("%s %s at (%d, %d)" % [verb, String(card["name"]), target_coord.x, target_coord.y], "info")

		# Era Evolution Leap Combo: first historical building evolution each turn grants +1 AP & +1 Card!
		if pmode == "evolve" and not _evo_leap_used_this_turn:
			_evo_leap_used_this_turn = true
			trigger_evo_leap = true
			ap += 1
			add_golden_age_momentum(10, "Era Evolution Leap")
			_log("★ ERA EVOLUTION LEAP! Evolving into %s refunded +1 AP, drew +1 Card, & +10%% Golden Age!" % String(card["name"]), "gold")
			harvest_popup.emit(target_coord, "★ ERA LEAP! +1 AP, +1 Card!", Color(1.0, 0.88, 0.36))

		if conquest_outcome == "conquered":
			danger_tiles_conquered += 1
			var finfo := HexMap.get_feature_info(fid)
			var fname := String(finfo.get("name", "Dangerous Fauna"))
			var payout: Dictionary = finfo.get("immediate_payout", {})
			_grant_resource_payout(payout)
			target_tile["feature"] = ""
			target_tile["feature_claimed"] = true
			var pstr := HexMap.format_payout(payout)
			_log("★ CONQUERED %s! Claimed immediate payout: %s!" % [fname, pstr], "gold")
			harvest_popup.emit(target_coord, "★ CONQUERED! %s" % pstr, Color(1.0, 0.88, 0.36))
			tile_event_triggered.emit("CONQUERED %s!" % fname.to_upper(), "Built %s & claimed %s!" % [String(card["name"]), pstr], "gold")
		elif not fid.is_empty() and not HexMap.is_dangerous_feature(fid):
			var finfo := HexMap.get_feature_info(fid)
			var fname := String(finfo.get("name", "Resource"))
			if HexMap.is_building_compatible_with_feature(fid, cid):
				if not bool(target_tile.get("feature_claimed", false)):
					var payout: Dictionary = finfo.get("immediate_payout", {})
					_grant_resource_payout(payout)
					target_tile["feature_claimed"] = true
					var pstr := HexMap.format_payout(payout)
					_log("★ Settled %s with %s! Harvested %s (+ permanent %s while worked)." % [fname, String(card["name"]), pstr, String(finfo.get("short_tag", ""))], "good")
					harvest_popup.emit(target_coord, "★ %s (%s)" % [pstr, String(finfo.get("short_name", fname))], Color(0.54, 0.98, 0.64))
					tile_event_triggered.emit("SETTLED %s" % fname.to_upper(), "Harvested %s + permanent %s while worked!" % [pstr, String(finfo.get("short_tag", ""))], "good")
				else:
					if pmode == "evolve" or pmode == "replace":
						_log("★ %s preserved & harnessed %s (%s kept!)." % [String(card["name"]), fname, String(finfo.get("short_tag", ""))], "good")
					harvest_popup.emit(target_coord, "%s %s (★ %s kept)" % [verb, String(card["name"]), String(finfo.get("short_name", fname))], Color(0.74, 0.98, 0.72))
			else:
				# Incompatible building type destroys/clears the natural resource!
				target_tile["feature"] = ""
				target_tile["feature_claimed"] = true
				_log("⚠ %s destroyed %s (incompatible building — %s bonus lost)." % [String(card["name"]), fname, String(finfo.get("short_tag", ""))], "warn")
				harvest_popup.emit(target_coord, "✕ %s Destroyed" % String(finfo.get("short_name", fname)), Color(1.0, 0.60, 0.34))
				tile_event_triggered.emit("RESOURCE DESTROYED", "%s was incompatible with %s (%s lost)!" % [String(card["name"]), fname, String(finfo.get("short_tag", ""))], "danger")
		else:
			harvest_popup.emit(target_coord, "%s %s" % [verb, String(card["name"])], Color(0.96, 0.90, 0.62))

		# Auto-staff if idle Normal human available and slot is empty normal slot!
		if String(card.get("slot_type", "none")) == "normal" and int(hex_map.tiles[target_coord]["staffed_normals"]) == 0 and population.get_idle_normals(hex_map) > 0:
			population.assign_to_hex(hex_map, target_coord, "normal", false)

		var globe_loc := hex_map.get_globe_region_name(target_coord) if hex_map.is_globe else ""
		var loc_suffix := (" in %s" % globe_loc) if not globe_loc.is_empty() else ""
		if not String(card.get("megaproject_id", "")).is_empty():
			vfx_event_triggered.emit(target_coord, "megaproject")
			var mp: Dictionary = get_era_systems_status()["megaprojects"]
			if bool(mp["ready_to_transcend"]):
				_log("★★★ ALL 3 TRANSCENDENCE MEGAPROJECTS BUILT (%s%s)! Click 'TRANSCEND REALITY!' to win! ★★★" % [String(card["name"]), loc_suffix], "gold")
				tile_event_triggered.emit("TRANSCENDENCE READY!", "Dyson Swarm + Matrioshka Brain + Transcendence Conduit complete! Ascend beyond 3D spacetime!", "gold")
			else:
				_log("★ TRANSCENDENCE MEGAPROJECT (%d/3) constructed%s: %s!" % [int(mp["count"]), loc_suffix, String(card["name"])], "gold")
		elif not globe_loc.is_empty():
			_log("%s %s%s." % [verb, String(card["name"]), loc_suffix], "info")

	elif ctype == "COUNTERMEASURE":
		var cm_home := hex_map.globe_home_coord if hex_map.is_globe else Vector2i.ZERO
		vfx_event_triggered.emit(cm_home, "countermeasure")
		var cm_res := horizon.apply_countermeasure(card)
		if cm_res["ok"]:
			var th_name := String(cm_res["threat"]["name"])
			var act := String(cm_res["action"])
			if act == "neutralized":
				_log("%s NEUTRALIZED %s!" % [String(card["name"]), th_name], "gold")
				dramatic_event_triggered.emit("filter_averted", "★ THREAT NEUTRALIZED: %s ★" % th_name, "%s averted disaster!  ·  +20%% Golden Age Momentum!" % String(card["name"]))
				add_golden_age_momentum(20, "Neutralized " + th_name)
			elif act == "ended_early":
				_log("%s BROKE %s early — humanity survived the storm!" % [String(card["name"]), th_name], "gold")
				dramatic_event_triggered.emit("filter_averted", "★ STORM BROKEN: %s ★" % th_name, "%s ended the cataclysm early!  ·  +20%% Golden Age Momentum!" % String(card["name"]))
				add_golden_age_momentum(20, "Broke " + th_name)
			elif act == "shortened":
				_log("%s shortened active %s by %d turns!" % [String(card["name"]), th_name, int(cm_res["turns"])], "gold")
			else:
				_log("%s pushed back %s by %d turns!" % [String(card["name"]), th_name, int(cm_res["turns"])], "gold")
		else:
			_log("%s played (no matching active threat — applied bonus effect)." % String(card["name"]), "warn")
	elif ctype == "RELIC":
		var rel_home := hex_map.globe_home_coord if hex_map.is_globe else Vector2i.ZERO
		vfx_event_triggered.emit(rel_home, "relic")

	# Apply instant effects (Policies, Relics, Countermeasures, Burdens)
	var eff: Dictionary = card.get("effect", {})
	for k in ["food", "materials", "insight", "warmth"]:
		if eff.has(k):
			resources[k] = max(0, int(resources.get(k, 0)) + int(eff[k]))
			if k == "warmth":
				turn_bonus_warmth += int(eff[k])
	if eff.has("clarity_boost"):
		turn_bonus_clarity = minf(0.45, turn_bonus_clarity + float(eff["clarity_boost"]))
	if eff.has("genius_bonus_insight") and not population.geniuses.is_empty():
		resources["insight"] += int(eff["genius_bonus_insight"])
	if eff.has("spawn_normal"):
		var want_sn := int(eff["spawn_normal"])
		var hcap_now := population.get_housing_cap(hex_map, current_age) + 2
		var room_sn := maxi(0, hcap_now - population.get_total_tokens())
		var add_sn := mini(want_sn, room_sn)
		if add_sn > 0:
			population.normal_total += add_sn
			population._update_peak()
		var overflow_sn := want_sn - add_sn
		if overflow_sn > 0:
			resources["food"] = int(resources["food"]) + overflow_sn * 3
			resources["materials"] = int(resources["materials"]) + overflow_sn * 3
			_log("%s: Housing near capacity — overflow converted into +%d Food & +%d Mat supplies!" % [String(card["name"]), overflow_sn * 3, overflow_sn * 3], "info")
	if eff.has("spawn_specialist"):
		population.specialist_total += int(eff["spawn_specialist"])
		population._update_peak()
		_log("%s trained +%s Specialist!" % [String(card["name"]), population.format_units(int(eff["spawn_specialist"]))], "gold")
	if eff.has("spawn_genius"):
		var sg_val = eff["spawn_genius"]
		var sg_count := int(sg_val) if typeof(sg_val) == TYPE_INT or typeof(sg_val) == TYPE_FLOAT else 1
		var sg_disc := String(sg_val) if typeof(sg_val) == TYPE_STRING else ""
		for _gi in range(maxi(1, sg_count)):
			var g := population.spawn_genius(sg_disc, current_age)
			var gn := String(g["name"])
			var gd := String(g["discipline"])
			_log("★ %s awakened Named Genius %s (%s)!" % [String(card["name"]), gn, gd], "gold")
			soul.add_chronicle(turn_number, current_age, "genius", "Mind Awakened: %s (%s)" % [gn, gd],
				"%s — %s" % [CivilizationSoul.get_genius_quote(gn, gd), PopulationManager.get_genius_aura_text(gd)])
	if eff.has("ap_gain"):
		ap += int(eff["ap_gain"])
	if eff.has("climate_cool"):
		climate_heat = maxi(0, climate_heat - int(eff["climate_cool"]))
		_log("%s cooled Earth's Climate Heat to %d!" % [String(card["name"]), climate_heat], "good")
	if eff.has("climate_heat"):
		climate_heat = clampi(climate_heat + int(eff["climate_heat"]), 0, 20)
	if eff.has("alignment_boost"):
		bonus_ai_alignment += int(eff["alignment_boost"])
		_log("%s raised permanent AI Alignment by +%d (Total Bonus: +%d)!" % [String(card["name"]), int(eff["alignment_boost"]), bonus_ai_alignment], "gold")
	if eff.has("delay_all_threats"):
		var d_cnt := horizon.delay_all_approaching_threats(int(eff["delay_all_threats"]))
		if d_cnt > 0:
			_log("%s delayed %d Horizon threat%s by +%d turns!" % [String(card["name"]), d_cnt, "" if d_cnt == 1 else "s", int(eff["delay_all_threats"])], "gold")
	if eff.has("golden_age_boost"):
		add_golden_age_momentum(int(eff["golden_age_boost"]), String(card["name"]))

	# Shape Civilization Soul Ethos from the structures & policies humanity builds!
	soul.apply_card_ethos(card, turn_number, current_age)

	# Remove played card from hand BEFORE drawing so draw cards played at Max Hand Size can use the freed slot!
	deck.play_from_hand(hand_index)

	var total_draw := int(eff.get("draw", 0)) + (1 if trigger_evo_leap else 0)
	if total_draw > 0:
		var max_h := get_max_hand_size()
		var drawn := deck.draw_cards(total_draw, max_h)
		if drawn < total_draw and deck.hand.size() >= max_h:
			_log("Hand full (%d/%d) — drew %d/%d card%s." % [deck.hand.size(), max_h, drawn, total_draw, "s" if total_draw != 1 else ""], "warn")

	# Apply Risk Footprint to Risk Engine!
	horizon.add_risk(card.get("risk", {}))

	# Feed any instant insight straight into active research
	if int(resources["insight"]) > 0 and not tech_tree.active_tech_id.is_empty():
		_apply_accumulated_insight()

	# Optional Steam QoL: Auto-staff 1 matching idle worker on newly built structure (never downgrades Specialists!)
	if auto_staff_on_build and String(card.get("type", "")) == "STRUCTURE" and conquest_outcome != "ambush" and hex_map.has_tile(target_coord):
		var st_tile := hex_map.get_tile(target_coord)
		var st_slots := population.get_max_slots_for_tile(st_tile, card)
		var st_filled := int(st_tile["staffed_normals"]) + int(st_tile["staffed_specialists"])
		if st_slots > 0 and st_filled < st_slots:
			var slot_t := String(card.get("slot_type", "normal"))
			if slot_t == "specialist" and population.get_idle_specialists(hex_map) > 0:
				assign_human(target_coord, "specialist", false)
			elif slot_t == "normal" and population.get_idle_normals(hex_map) > 0:
				assign_human(target_coord, "normal", false)

	enforce_hand_limit("storage changed")
	check_milestones()
	mark_run_dirty()
	state_changed.emit()
	return {"ok": true, "conquered": conquest_outcome == "conquered", "evo_leap": trigger_evo_leap, "card": card}


func get_recycle_info(hand_index: int) -> Dictionary:
	## Outdated cards (card age < current_age) can be permanently recycled for 0 AP -> Salvage Mat + +5% GA!
	## Burden cards can be permanently purged for 1 AP.
	if hand_index < 0 or hand_index >= deck.hand.size():
		return {"can_recycle": false}
	var cid := deck.hand[hand_index]
	var card := data.get_card(cid)
	if card.is_empty():
		return {"can_recycle": false}
	var ctype := String(card.get("type", ""))
	var cage := int(card.get("age", 1))
	if ctype == "BURDEN":
		return {
			"can_recycle": true,
			"is_burden": true,
			"ap_cost": 1,
			"mat_gain": 0,
			"ga_gain": 0,
			"label": "PURGE BURDEN (1 AP · Burn)",
			"reason": "Permanently exhausts this Burden card out of your deck for 1 AP.",
		}
	if cage < current_age and ctype != "RELIC":
		var age_diff := current_age - cage
		var mat_gain := 2 + age_diff
		return {
			"can_recycle": true,
			"is_burden": false,
			"ap_cost": 0,
			"mat_gain": mat_gain,
			"ga_gain": 5,
			"label": "↻ RECYCLE (+%d Mat · 0 AP)" % mat_gain,
			"reason": "Retire this outdated Age %d card permanently (Burn) for +%d Materials & +5%% Golden Age Momentum." % [cage, mat_gain],
		}
	return {"can_recycle": false}


func recycle_hand_card(hand_index: int) -> Dictionary:
	if not run_active or awaiting_reformation or in_shop_phase:
		return {"ok": false, "reason": "Cannot recycle right now"}
	var info := get_recycle_info(hand_index)
	if not bool(info.get("can_recycle", false)):
		return {"ok": false, "reason": "Only outdated prior-Age cards or Burdens can be recycled"}
	var ap_need := int(info.get("ap_cost", 0))
	if ap < ap_need:
		return {"ok": false, "reason": "Need %d AP" % ap_need}

	var cid := deck.hand[hand_index]
	var card := data.get_card(cid)
	deck.hand.remove_at(hand_index)
	deck.exhaust_pile.append(cid)
	ap -= ap_need

	var prof := get_era_resource_profile()
	var home_c := hex_map.globe_home_coord if hex_map.is_globe else Vector2i.ZERO
	var mat_gain := int(info.get("mat_gain", 0))
	var ga_gain := int(info.get("ga_gain", 0))
	if mat_gain > 0:
		resources["materials"] = int(resources["materials"]) + mat_gain
	if ga_gain > 0:
		add_golden_age_momentum(ga_gain, "Deck Modernization")
	if bool(info.get("is_burden", false)):
		_log("↻ Purged Burden %s permanently from your deck (-1 AP)." % String(card["name"]), "good")
		harvest_popup.emit(home_c, "Purged %s!" % String(card["name"]), Color(0.54, 0.96, 0.72))
	else:
		_log("↻ Recycled outdated %s (Burned) for +%d %s & +%d%% GA!" % [String(card["name"]), mat_gain, String(prof["mat_short"]), ga_gain], "good")
		harvest_popup.emit(home_c, "Recycled: +%d %s" % [mat_gain, String(prof["mat_short"])], Color(0.98, 0.88, 0.44))

	check_milestones()
	mark_run_dirty()
	state_changed.emit()
	return {"ok": true, "card_id": cid, "mat_gain": mat_gain}


func get_obsolete_hand_summary() -> Dictionary:
	## Summarizes all 0-AP recyclable outdated prior-Age cards currently in Hand (never includes 1-AP Burdens).
	var indices: Array[int] = []
	var total_mat := 0
	var total_ga := 0
	for i in range(deck.hand.size()):
		var info := get_recycle_info(i)
		if bool(info.get("can_recycle", false)) and not bool(info.get("is_burden", false)) and int(info.get("ap_cost", 0)) == 0:
			indices.append(i)
			total_mat += int(info.get("mat_gain", 0))
			total_ga += int(info.get("ga_gain", 0))
	return {
		"count": indices.size(),
		"total_mat": total_mat,
		"total_ga": total_ga,
		"indices": indices,
	}


func recycle_all_obsolete_in_hand() -> Dictionary:
	## Permanently salvages all 0-AP outdated prior-Age cards in Hand in one click for Materials + Golden Age Momentum.
	if not run_active or awaiting_reformation or in_shop_phase:
		return {"ok": false, "reason": "Cannot recycle right now"}
	var summ := get_obsolete_hand_summary()
	var indices: Array = summ["indices"]
	if indices.is_empty():
		return {"ok": false, "reason": "No obsolete prior-Age cards in hand"}

	var burned_names: Array[String] = []
	var total_mat := 0
	var total_ga := 0
	for k in range(indices.size() - 1, -1, -1):
		var idx := int(indices[k])
		var info := get_recycle_info(idx)
		var cid := deck.hand[idx]
		var card := data.get_card(cid)
		deck.hand.remove_at(idx)
		deck.exhaust_pile.append(cid)
		total_mat += int(info.get("mat_gain", 0))
		total_ga += int(info.get("ga_gain", 0))
		burned_names.append(String(card.get("name", cid)))

	var prof := get_era_resource_profile()
	var home_c := hex_map.globe_home_coord if hex_map.is_globe else Vector2i.ZERO
	if total_mat > 0:
		resources["materials"] = int(resources["materials"]) + total_mat
	if total_ga > 0:
		add_golden_age_momentum(total_ga, "Batch Deck Modernization")
	_log("↻ Salvaged %d obsolete card%s (%s) for +%d %s & +%d%% GA!" % [
		burned_names.size(), "s" if burned_names.size() != 1 else "",
		", ".join(burned_names), total_mat, String(prof["mat_short"]), total_ga
	], "good")
	harvest_popup.emit(home_c, "↻ Salvaged %d: +%d %s" % [burned_names.size(), total_mat, String(prof["mat_short"])], Color(0.98, 0.88, 0.44))

	check_milestones()
	mark_run_dirty()
	state_changed.emit()
	return {"ok": true, "count": burned_names.size(), "mat_gain": total_mat, "ga_gain": total_ga}


func perform_tribal_action(action_id: String) -> Dictionary:
	# Always-available 1 AP Era Actions (Tribal Actions -> Civic Decrees -> National Programs -> Planetary Protocols -> Cosmic Directives)
	if not run_active or awaiting_reformation:
		return {"ok": false, "reason": "Cannot act right now"}
	if in_shop_phase:
		return {"ok": false, "reason": "Finish the Beginning-of-Turn Shop first!"}
	if ap < 1:
		return {"ok": false, "reason": "Not enough AP (need 1)"}

	var prof := get_era_resource_profile()
	var home_c := hex_map.globe_home_coord if hex_map.is_globe else Vector2i.ZERO
	var era_step := maxi(0, current_age - 1)
	match action_id:
		"forage":
			ap -= 1
			var f_lbl := String(prof["forage_name"])
			var food_gain := (3 if tech_tree.is_discovered("foraging_lore") else 2) + era_step * 2
			var mat_gain := 1 + era_step
			if bool(prof["food_retired"]):
				var total_mass := food_gain + mat_gain
				resources["materials"] = int(resources["materials"]) + total_mass
				var txt := "+%d %s" % [total_mass, String(prof["mat_short"])]
				_log("%s (1 AP): Synthesized %s!" % [f_lbl, txt], "good")
				harvest_popup.emit(home_c, "%s: %s" % [f_lbl, txt], Color(0.54, 0.98, 0.64))
			else:
				resources["food"] = int(resources["food"]) + food_gain
				resources["materials"] = int(resources["materials"]) + mat_gain
				var txt := "+%d %s, +%d %s" % [food_gain, String(prof["food_short"]), mat_gain, String(prof["mat_short"])]
				_log("%s (1 AP): Gathered %s!" % [f_lbl, txt], "good")
				harvest_popup.emit(home_c, "%s: %s" % [f_lbl, txt], Color(0.54, 0.98, 0.64))
		"scout":
			ap -= 1
			var s_lbl := String(prof["scout_name"])
			turn_bonus_clarity = minf(0.45, turn_bonus_clarity + 0.15)
			var max_h := get_max_hand_size()
			var drew := 0
			if deck.hand.size() < max_h:
				drew = deck.draw_cards(1, max_h)
			if drew > 0:
				_log("%s (1 AP): Drew +1 card & sharpened Horizon Clarity (+15%%)!" % s_lbl, "info")
				harvest_popup.emit(home_c, "%s: +1 Card, +15%% Clarity" % s_lbl, Color(0.46, 0.90, 1.0))
			else:
				var salv := 2 + era_step * 2
				resources["materials"] = int(resources["materials"]) + salv
				_log("%s (1 AP): Hand full — salvaged +%d %s & +15%% Horizon Clarity!" % [s_lbl, salv, String(prof["mat_short"])], "info")
				harvest_popup.emit(home_c, "%s: +%d %s, +15%% Clarity" % [s_lbl, salv, String(prof["mat_short"])], Color(0.46, 0.90, 1.0))
		"observe":
			ap -= 1
			var o_lbl := String(prof["observe_name"])
			var ins_gain := (3 if not population.geniuses.is_empty() else 2) + era_step * 2
			resources["insight"] = int(resources["insight"]) + ins_gain
			_apply_accumulated_insight()
			_log("%s (1 AP): Gathered +%d %s toward active research!" % [o_lbl, ins_gain, String(prof["ins_name"])], "info")
			harvest_popup.emit(home_c, "%s: +%d %s" % [o_lbl, ins_gain, String(prof["ins_short"])], Color(0.56, 0.88, 1.0))
		"safeguard":
			var sinfo := get_safeguard_action_info()
			var mat_cost := int(sinfo["mat_cost"])
			if int(resources.get("materials", 0)) < mat_cost:
				return {"ok": false, "reason": "Need %d %s" % [mat_cost, String(prof["mat_name"])]}
			ap -= 1
			resources["materials"] = maxi(0, int(resources["materials"]) - mat_cost)
			var sname := String(sinfo["name"])
			var outcomes: Array[String] = []
			if current_age <= 2:
				turn_bonus_warmth += 2
				turn_bonus_predator_def += 1
				outcomes.append("+2 Warmth")
				outcomes.append("+1 Predator Def")
				var cr := horizon.calm_highest_risk(1)
				if int(cr["reduced"]) > 0:
					outcomes.append("-%d %s Risk" % [int(cr["reduced"]), String(cr["vector"]).to_upper()])
			elif current_age <= 6:
				var cr := horizon.calm_highest_risk(2, ["soc", "bio", "eco"])
				if int(cr["reduced"]) > 0:
					outcomes.append("-%d %s Risk" % [int(cr["reduced"]), String(cr["vector"]).to_upper()])
				add_golden_age_momentum(10, sname)
				outcomes.append("+10% GA")
				if not _safeguard_delay_used_this_turn:
					var dl := horizon.delay_nearest_threat(1)
					if bool(dl["delayed"]):
						_safeguard_delay_used_this_turn = true
						outcomes.append("+1t Delay (%s)" % String(dl["name"]))
			elif current_age <= 8:
				var cooled := mini(2, climate_heat)
				climate_heat = maxi(0, climate_heat - 2)
				if cooled > 0:
					outcomes.append("-%d CO2 Heat" % cooled)
				var cr := horizon.calm_highest_risk(2, ["eco", "geo", "soc"])
				if int(cr["reduced"]) > 0:
					outcomes.append("-%d %s Risk" % [int(cr["reduced"]), String(cr["vector"]).to_upper()])
				if not _safeguard_delay_used_this_turn:
					var dl := horizon.delay_nearest_threat(1)
					if bool(dl["delayed"]):
						_safeguard_delay_used_this_turn = true
						outcomes.append("+1t Delay (%s)" % String(dl["name"]))
			else:
				if climate_heat > 4:
					climate_heat = maxi(0, climate_heat - 2)
					outcomes.append("-2 CO2 Heat")
				else:
					bonus_ai_alignment += 1
					outcomes.append("+1 AI Alignment")
				var cr := horizon.calm_highest_risk(2, ["ai", "hub", "eco", "cos"])
				if int(cr["reduced"]) > 0:
					outcomes.append("-%d %s Risk" % [int(cr["reduced"]), String(cr["vector"]).to_upper()])
				if not _safeguard_delay_used_this_turn:
					var dl := horizon.delay_nearest_threat(1)
					if bool(dl["delayed"]):
						_safeguard_delay_used_this_turn = true
						outcomes.append("+1t Delay (%s)" % String(dl["name"]))
			var out_str := ", ".join(outcomes) if not outcomes.is_empty() else "Defenses Reinforced"
			_log("★ %s (1 AP, -%d %s): %s!" % [sname, mat_cost, String(prof["mat_short"]), out_str], "good")
			harvest_popup.emit(home_c, "%s: %s" % [sname, out_str], Color(0.46, 0.94, 0.88))
			vfx_event_triggered.emit(home_c, "safeguard")
		_:
			return {"ok": false, "reason": "Unknown era action"}

	check_milestones()
	mark_run_dirty()
	state_changed.emit()
	return {"ok": true, "action": action_id}


func get_safeguard_action_info() -> Dictionary:
	var prof := get_era_resource_profile()
	var mn := String(prof["mat_name"])
	if current_age <= 2:
		return {
			"name": "Fortify Camp",
			"mat_cost": 2,
			"short": "+2W +1Def",
			"tooltip": "Fortify Camp (1 AP, 2 %s): Immediately gain +2 Turn Warmth, +1 Predator Defense this turn, and calm your highest Extinction Risk Vector by -1." % mn,
		}
	elif current_age <= 6:
		return {
			"name": "Civic Relief",
			"mat_cost": 3,
			"short": "-2Risk +1t",
			"tooltip": "Civic Relief (1 AP, 3 %s): Calm your highest Extinction Risk Vector by -2, gain +10%% Golden Age Momentum, and push back the nearest incoming Threat by +1 turn (1/turn)." % mn,
		}
	elif current_age <= 8:
		return {
			"name": "Carbon Scrub",
			"mat_cost": 4,
			"short": "-2CO2 +1t",
			"tooltip": "Carbon Scrubbing (1 AP, 4 %s): Vent -2 Planetary Climate Heat, calm ECO/GEO Risk by -2, and delay the nearest incoming Threat by +1 turn (1/turn)." % mn,
		}
	else:
		var focus := "-2CO2" if climate_heat > 4 else "+1Align"
		return {
			"name": "Filter Shield",
			"mat_cost": 5,
			"short": "%s +1t" % focus,
			"tooltip": "Planetary Filter Shield (1 AP, 5 %s): Gain %s, calm your highest planetary Risk Vector by -2, and delay the nearest incoming Great Filter by +1 turn (1/turn)." % [mn, "-2 Climate Heat" if climate_heat > 4 else "+1 permanent AI Alignment"],
		}


func resolve_dilemma(choice_index: int) -> Dictionary:
	if active_dilemma.is_empty():
		return {"ok": false, "reason": "No active dilemma"}
	var choices: Array = active_dilemma.get("choices", [])
	if choice_index < 0 or choice_index >= choices.size():
		return {"ok": false, "reason": "Invalid choice"}
	var choice: Dictionary = choices[choice_index]
	var cost: Dictionary = choice.get("cost", {})
	if not can_afford(cost):
		return {"ok": false, "reason": "Cannot afford this choice"}
	var eff: Dictionary = choice.get("effects", {})
	var ap_need := int(eff.get("ap_cost", 0))
	if ap < ap_need:
		return {"ok": false, "reason": "Need %d AP" % ap_need}

	for rk in cost:
		resources[rk] = maxi(0, int(resources.get(rk, 0)) - int(cost[rk]))
	ap -= ap_need

	var title := String(active_dilemma.get("title", "Dilemma"))
	var outcomes: Array[String] = []
	for rk: String in ["food", "materials", "insight"]:
		if eff.has(rk):
			var amt := int(eff[rk])
			resources[rk] = maxi(0, int(resources.get(rk, 0)) + amt)
			outcomes.append("+%d %s" % [amt, "Mat" if rk == "materials" else rk.capitalize()])
	if eff.has("turn_warmth"):
		var tw := int(eff["turn_warmth"])
		turn_bonus_warmth += tw
		outcomes.append("+%d Warmth" % tw)
	if eff.has("climate_heat"):
		var ch := int(eff["climate_heat"])
		climate_heat = clampi(climate_heat + ch, 0, 20)
		outcomes.append("%+d Climate Heat" % ch)
	if eff.has("climate_cool"):
		var cc := int(eff["climate_cool"])
		climate_heat = maxi(0, climate_heat - cc)
		outcomes.append("-%d Climate Heat" % cc)
	if eff.has("clarity_bonus"):
		turn_bonus_clarity = minf(0.45, turn_bonus_clarity + float(eff["clarity_bonus"]))
		outcomes.append("+%d%% Clarity" % int(round(float(eff["clarity_bonus"]) * 100.0)))
	if eff.has("ap_gain"):
		var apg := int(eff["ap_gain"])
		ap += apg
		outcomes.append("+%d AP" % apg)
	if eff.has("alignment_boost"):
		var ab := int(eff["alignment_boost"])
		bonus_ai_alignment += ab
		outcomes.append("+%d AI Align" % ab)
	if eff.has("delay_all_threats"):
		var dt := int(eff["delay_all_threats"])
		var dcnt := horizon.delay_all_approaching_threats(dt)
		if dcnt > 0:
			outcomes.append("Delayed %d Threats +%dt" % [dcnt, dt])
	if eff.has("draw"):
		var drawn := deck.draw_cards(int(eff["draw"]), get_max_hand_size())
		if drawn > 0:
			outcomes.append("+%d Card%s" % [drawn, "" if drawn == 1 else "s"])
	if eff.has("spawn_normal"):
		var sn := int(eff["spawn_normal"])
		var hcap_d := population.get_housing_cap(hex_map, current_age) + 2
		var room_d := maxi(0, hcap_d - population.get_total_tokens())
		var add_d := mini(sn, room_d)
		if add_d > 0:
			population.normal_total += add_d
			population._update_peak()
			outcomes.append("+%s Normal" % population.format_units(add_d))
		var ov_d := sn - add_d
		if ov_d > 0:
			resources["food"] = int(resources["food"]) + ov_d * 3
			resources["materials"] = int(resources["materials"]) + ov_d * 3
			outcomes.append("+%d Food/Mat (Housing Full)" % (ov_d * 3))
	if eff.has("spawn_specialist"):
		var ss := int(eff["spawn_specialist"])
		population.specialist_total += ss
		population._update_peak()
		outcomes.append("+%s Specialist" % population.format_units(ss))
	if eff.has("spawn_dependent"):
		var sd := int(eff["spawn_dependent"])
		var dep_reason := population.add_dependent(String(eff.get("dependent_reason", "")), sd)
		population._update_peak()
		var r_lbl := PopulationManager.get_dependent_label(dep_reason, sd * population.cohort_scale)
		outcomes.append("+%s Dependent (%s)" % [population.format_units(sd), r_lbl])
		if not save.seen_dependent_tutorial:
			save.seen_dependent_tutorial = true
			save.save_to_disk()
			first_dependent_born.emit()
	if eff.has("spawn_genius"):
		var disc := String(eff["spawn_genius"])
		var g := population.spawn_genius(disc, current_age)
		var gn := String(g["name"])
		var gd := String(g["discipline"])
		outcomes.append("★ Genius %s (%s)!" % [gn, gd])
		soul.add_chronicle(turn_number, current_age, "genius", "Mind Awakened: %s (%s)" % [gn, gd],
			"%s — %s" % [CivilizationSoul.get_genius_quote(gn, gd), PopulationManager.get_genius_aura_text(gd)])
	if eff.has("golden_age_boost"):
		var gab := int(eff["golden_age_boost"])
		add_golden_age_momentum(gab, title)
		outcomes.append("+%d%% Golden Age" % gab)
	if eff.has("risk"):
		horizon.add_risk(eff["risk"])
	if eff.has("burden"):
		var b_id := String(eff["burden"])
		deck.inject_burden(b_id)
		var b_card := data.get_card(b_id)
		outcomes.append("+%s" % String(b_card.get("name", "Burden")))
	if eff.has("casualty_chance") and rng.randf() < float(eff["casualty_chance"]):
		var lost := population.apply_casualties(0.01, hex_map, 0)
		if lost > 0:
			var loss_s := "-%s %s" % [population.format_units(lost), population.get_unit_noun(lost)]
			outcomes.append("%s (Ambush!)" % loss_s)
			tile_event_triggered.emit("CASUALTY: %s" % title.to_upper(), "%s perished during \"%s\"!" % [loss_s, String(choice.get("label", title))], "danger")

	var story_log := String(eff.get("log", "")).strip_edges()
	active_dilemma.clear()
	_apply_accumulated_insight()
	var summ := ", ".join(outcomes) if not outcomes.is_empty() else String(choice.get("label", "Resolved"))
	var chron_body := "%s → %s" % [String(choice.get("label", "")), summ]
	if not story_log.is_empty():
		chron_body = "%s  (%s)" % [story_log, summ]
	soul.apply_dilemma_ethos(choice, title, turn_number, current_age)
	soul.add_chronicle(turn_number, current_age, "dilemma", title, chron_body)
	if not story_log.is_empty():
		_log("Dilemma [%s]: %s (%s)" % [title, story_log, summ], "gold")
		tile_event_triggered.emit(title.to_upper(), story_log, "gold")
	else:
		_log("Dilemma [%s]: %s → %s" % [title, String(choice.get("label", "")), summ], "gold")
	var home_c := hex_map.globe_home_coord if hex_map.is_globe else Vector2i.ZERO
	harvest_popup.emit(home_c, summ, Color(1.0, 0.88, 0.42))

	if population.is_extinct():
		var cause_id := "predator_surge"
		if current_age >= 10:
			cause_id = "unaligned_agi"
		elif current_age >= 7:
			cause_id = "climate_tipping"
		elif current_age >= 4:
			cause_id = "black_death"
		var fatal_t := data.get_threat(cause_id)
		if fatal_t.is_empty():
			fatal_t = data.get_threat("predator_surge")
		_trigger_extinction(fatal_t)
		return {"ok": true, "summary": summ, "log": story_log}

	check_milestones()
	save_active_run()
	state_changed.emit()
	return {"ok": true, "summary": summ, "log": story_log}


func _maybe_trigger_dilemma(force: bool = false) -> bool:
	if data.dilemmas.is_empty():
		return false
	if not force and (turn_number < next_dilemma_turn or not active_dilemma.is_empty()):
		return false
	var pool: Array = []
	var genius_pool: Array = []
	for d in data.dilemmas:
		var did := String(d["id"])
		if not force and (did in seen_dilemmas):
			continue
		if current_age < int(d.get("age_min", 1)) or current_age > int(d.get("age_max", 12)):
			continue
		pool.append(d)
		if bool(d.get("genius_opportunity", false)):
			genius_pool.append(d)
	if pool.is_empty():
		return false
	# Intentionally prioritize a Genius Mentorship dilemma when the tribe has 0 living Geniuses!
	var chosen: Dictionary
	if population.geniuses.is_empty() and not genius_pool.is_empty():
		chosen = genius_pool[rng.randi_range(0, genius_pool.size() - 1)]
	else:
		chosen = pool[rng.randi_range(0, pool.size() - 1)]
	active_dilemma = chosen.duplicate(true)
	var cid := String(chosen["id"])
	if not (cid in seen_dilemmas):
		seen_dilemmas.append(cid)
	next_dilemma_turn = turn_number + rng.randi_range(3, 4)
	dilemma_triggered.emit(active_dilemma)
	return true


func check_milestones() -> Array[Dictionary]:
	var newly_claimed: Array[Dictionary] = []
	var built_count := hex_map.get_built_tiles().size()
	var has_canal := false
	for c in hex_map.tiles:
		var b_id := String(hex_map.tiles[c].get("building_id", ""))
		if b_id == "irrigation_canal" or b_id == "aqueduct":
			has_canal = true
			break
	var era_sys := get_era_systems_status()
	var checks := {
		"first_settlement": built_count >= 2,
		"spark_of_knowledge": tech_tree.discovered.size() >= 1,
		"growing_tribe": population.get_total_tokens() >= 6,
		"genius_inspiration": tech_tree.breakthrough_count >= 1 or not tech_tree.wall_progress.is_empty() and _has_any_shattered_wall(),
		"apex_slayer": danger_tiles_conquered >= 1,
		"defied_horizon": (horizon.crises_survived + horizon.filters_averted) >= 1,
		"dawn_of_farming": current_age >= 2,
		"master_of_waters": has_canal,
		"age_of_iron": current_age >= 4,
		"electrified_grid": current_age >= 7 and int(era_sys["power_gen"]) > 0 and bool(era_sys["grid_powered"]),
		"planetary_earth": current_age >= 9,
		"post_human_dawn": current_age >= 11,
	}
	for m in RUN_MILESTONES:
		var mid := String(m["id"])
		if mid in claimed_milestones:
			continue
		if bool(checks.get(mid, false)):
			claimed_milestones.append(mid)
			var ep_val := int(m["ep"])
			milestone_ep_earned += ep_val
			newly_claimed.append(m)
			_log("★ RUN MILESTONE: %s (+%d EP at Run End!)" % [String(m["title"]), ep_val], "gold")
			milestone_unlocked.emit(String(m["title"]), ep_val)
	return newly_claimed


func _has_any_shattered_wall() -> bool:
	for tid in tech_tree.wall_progress:
		if tech_tree.is_inspired(String(tid)):
			return true
	return false


func get_milestone_status_list() -> Array:
	var out: Array = []
	for m in RUN_MILESTONES:
		var item := (m as Dictionary).duplicate(true)
		item["claimed"] = String(m["id"]) in claimed_milestones
		out.append(item)
	return out


func _grant_resource_payout(payout: Dictionary) -> void:
	for k in ["food", "materials", "insight", "warmth"]:
		if payout.has(k):
			var amt := int(payout[k])
			resources[k] = maxi(0, int(resources.get(k, 0)) + amt)
			if k == "warmth" and amt > 0:
				turn_bonus_warmth += amt


func assign_human(coord: Vector2i, human_class: String, allow_downgrade: bool = false) -> Dictionary:
	if in_shop_phase:
		return {"ok": false, "reason": "Finish the Beginning-of-Turn Shop first!"}
	var res := population.assign_to_hex(hex_map, coord, human_class, allow_downgrade)
	if res["ok"]:
		if bool(res.get("downgraded", false)):
			_log("Specialist permanently downgraded to Normal to staff (%d, %d)!" % [coord.x, coord.y], "warn")
		enforce_hand_limit("staffing changed")
		state_changed.emit()
	return res


func unassign_human(coord: Vector2i) -> bool:
	if in_shop_phase:
		return false
	var ok := population.unassign_from_hex(hex_map, coord)
	if ok:
		enforce_hand_limit("storage unstaffed")
		state_changed.emit()
	return ok


func _build_staff_priority_context() -> Dictionary:
	var proj := get_projected_yields()
	var era_sys: Dictionary = proj.get("era_systems", {})
	var food_net := int(proj.get("food", 0)) - int(proj.get("food_upkeep", 0))
	var warmth_now := int(proj.get("warmth", 0)) + turn_bonus_warmth
	var warmth_target := 4 if current_age <= 3 else 0
	if current_age <= 3:
		var tctx := get_projected_threat_context()
		for inst in horizon.active_threats:
			var st := horizon.get_threshold_status(inst, tctx)
			var req_k := String(st.get("key", ""))
			if req_k == "warmth" or req_k == "warmth_per_pop":
				warmth_target = maxi(warmth_target, int(ceil(float(st.get("required", 4)))))
	var pwr_prod := int(era_sys.get("power_produced", 0))
	var pwr_dem := int(era_sys.get("power_demand", 0))
	var ai_cmp := int(era_sys.get("compute", 0))
	var ai_aln := int(era_sys.get("alignment", 0))
	var prof_st := get_era_resource_profile()
	var food_ret := bool(prof_st.get("food_retired", false))
	return {
		"current_age": current_age,
		"food_retired": food_ret,
		"food_net": food_net,
		"food_stored": int(resources.get("food", 0)),
		"starving": (not food_ret) and (horizon.starvation_turns > 0 or (int(resources.get("food", 0)) + food_net < 0)),
		"warmth": warmth_now,
		"warmth_target": warmth_target,
		"power_gap": maxi(0, pwr_dem - pwr_prod),
		"align_gap": maxi(0, ai_cmp - ai_aln),
	}


func auto_staff_idle() -> int:
	if in_shop_phase:
		return 0
	var count := population.auto_staff_idle(hex_map, _build_staff_priority_context())
	if count > 0:
		state_changed.emit()
	return count


func rebalance_workers() -> int:
	if in_shop_phase or not run_active or awaiting_reformation:
		return 0
	var had_any := false
	for c in hex_map.tiles:
		var t: Dictionary = hex_map.tiles[c]
		if int(t["staffed_normals"]) > 0 or int(t["staffed_specialists"]) > 0:
			had_any = true
			t["staffed_normals"] = 0
			t["staffed_specialists"] = 0
	if not had_any and population.get_idle_normals(hex_map) <= 0 and population.get_idle_specialists(hex_map) <= 0:
		return 0
	var count := population.auto_staff_idle(hex_map, _build_staff_priority_context())
	enforce_hand_limit("workers rebalanced")
	state_changed.emit()
	return count


func select_active_tech(tech_id: String) -> bool:
	if not tech_tree.set_active_tech(tech_id, current_age):
		return false
	if int(resources["insight"]) > 0:
		_apply_accumulated_insight()
	state_changed.emit()
	return true


func spend_genius_on_tech(genius_id: String, tech_id: String) -> Dictionary:
	if not run_active or awaiting_reformation:
		return {"ok": false, "reason": "Cannot spend a Genius right now"}
	var wall_chk := tech_tree.can_spend_genius_on_wall(tech_id, current_age)
	if not bool(wall_chk["ok"]):
		return wall_chk
	var g_obj := {}
	for g in population.geniuses:
		if String(g["id"]) == genius_id:
			g_obj = g
			break
	if g_obj.is_empty():
		return {"ok": false, "reason": "Genius not found"}

	var t := data.get_tech(tech_id)
	var gdisc := String(g_obj.get("discipline", ""))
	var is_match := gdisc == String(t.get("discipline", ""))
	var doc_mods := soul.get_doctrine_modifiers()
	var ticks := (2 + int(doc_mods["eureka_extra_tick"])) if is_match else 1
	var mods := genome.get_modifiers()
	var cons := population.consume_genius(genius_id, float(mods["genius_keep_chance"]))
	var gname := String(g_obj["name"])
	var gquote := CivilizationSoul.get_genius_quote(gname, gdisc)
	var kept := bool(cons.get("kept", false))

	var strike := tech_tree.strike_breakthrough_wall(tech_id, gname, ticks, is_match, current_age)
	var wp := int(strike["wall_progress"])
	var wt := int(strike["wall_total"])
	var inspired_now := bool(strike["inspired_now"])
	var kept_txt := " (Survived via Collective Genius!)" if kept else ""
	var home_c := hex_map.globe_home_coord if hex_map.is_globe else Vector2i.ZERO

	if inspired_now:
		ap += 1
		tech_tree.progress[tech_id] = float(tech_tree.progress.get(tech_id, 0.0)) + 4.0
		tech_tree.set_active_tech(tech_id, current_age)
		var eureka_tag := " ⚡EUREKA!" if is_match else ""
		var msg := "%s struck +%d%s — shattered %s's Breakthrough Wall (%d/%d)! +1 AP & +4 Insight%s" % [
			gname, int(strike["ticks"]), eureka_tag, String(t["name"]), wp, wt, kept_txt
		]
		_log("★ INSPIRATION HIT! %s — %s" % [msg, gquote], "gold")
		soul.add_chronicle(turn_number, current_age, "genius", "%s Shattered %s" % [gname, String(t["name"])],
			"%s — %s" % [gquote, msg])
		harvest_popup.emit(home_c, "★ INSPIRATION: %s! +1 AP" % String(t["name"]), Color(1.0, 0.88, 0.36))
		vfx_event_triggered.emit(home_c, "genius_inspire")
		tile_event_triggered.emit("INSPIRATION HIT: %s!" % String(t["name"]), "%s\n%s" % [msg, gquote], "gold")
		add_golden_age_momentum(15, "Genius Inspiration")
		if int(resources["insight"]) > 0:
			_apply_accumulated_insight()
		check_milestones()
	else:
		var msg := "%s chipped +%d off %s's Breakthrough Wall (%d/%d — %d more needed for Inspiration)%s" % [
			gname, int(strike["ticks"]), String(t["name"]), wp, wt, wt - wp, kept_txt
		]
		_log("★ %s — %s" % [msg, gquote], "info")
		soul.add_chronicle(turn_number, current_age, "genius", "%s's Legacy on %s" % [gname, String(t["name"])],
			"%s — %s" % [gquote, msg])
		tile_event_triggered.emit("BREAKTHROUGH WALL (%d/%d)" % [wp, wt], "%s\n%s" % [msg, gquote], "good")

	state_changed.emit()
	return {
		"ok": true,
		"wall_progress": wp,
		"wall_total": wt,
		"ticks": int(strike["ticks"]),
		"inspired_now": inspired_now,
		"eureka": is_match,
		"kept": kept,
		"quote": gquote,
	}


func buy_shop_card(slot_idx: int) -> Dictionary:
	if not in_shop_phase:
		return {"ok": false, "reason": "Shop is closed until the start of next turn"}
	if slot_idx < 0 or slot_idx >= deck.shop_offers.size():
		return {"ok": false, "reason": "Invalid shop slot"}
	var offer: Dictionary = deck.shop_offers[slot_idx]
	if bool(offer["sold"]):
		return {"ok": false, "reason": "Already sold"}
	var cost: Dictionary = offer["cost"]
	var prof := get_era_resource_profile()
	if not can_afford(cost):
		return {"ok": false, "reason": "Need %s" % DeckManager.format_cost(cost, prof)}
	for rk in cost:
		resources[rk] = int(resources.get(rk, 0)) - int(cost[rk])
	offer["sold"] = true
	offer["frozen"] = false
	var card_id := String(offer["card_id"])
	deck.add_card_to_draw_pile_random(card_id)
	var card := data.get_card(card_id)
	_log("Drafted %s and shuffled it into your Draw pile (-%s)." % [String(card["name"]), DeckManager.format_cost(cost, prof)], "info")
	mark_run_dirty()
	state_changed.emit()
	return {"ok": true, "to_draw": true}


func reroll_shop() -> Dictionary:
	if not in_shop_phase:
		return {"ok": false, "reason": "Shop is closed until the start of next turn"}
	var util := get_shop_utility_currency()
	var ukey := String(util["key"])
	var ulbl := String(util["label"])
	if int(resources.get(ukey, 0)) < deck.reroll_cost:
		return {"ok": false, "reason": "Need %d %s to reroll" % [deck.reroll_cost, ulbl]}
	resources[ukey] = int(resources.get(ukey, 0)) - deck.reroll_cost
	deck.reroll_cost += 1
	_roll_dawn_shop(false)
	mark_run_dirty()
	state_changed.emit()
	return {"ok": true}


func is_card_protected_from_prune(card_id: String) -> bool:
	var c := data.get_card(card_id)
	var mp_id := String(c.get("megaproject_id", ""))
	if mp_id.is_empty():
		return false
	var mp_state: Dictionary = get_era_systems_status().get("megaprojects", {})
	if bool(mp_state.get(mp_id, false)):
		return false
	var copies := 0
	for cid in deck.get_all_deck_cards():
		if cid == card_id:
			copies += 1
	return copies <= 1


func prune_deck_card(card_id: String, use_free_purge: bool = false) -> Dictionary:
	if is_card_protected_from_prune(card_id):
		return {"ok": false, "reason": "Cannot prune your only blueprint of an unbuilt Age 12 Transcendence Megaproject!"}
	if use_free_purge:
		if deck.free_purges_remaining <= 0:
			return {"ok": false, "reason": "No free purges remaining"}
		if deck.remove_card_from_deck(card_id):
			deck.free_purges_remaining -= 1
			_log("Purged %s during Age Reformation." % String(data.get_card(card_id).get("name", card_id)), "info")
			mark_run_dirty()
			state_changed.emit()
			return {"ok": true}
		return {"ok": false, "reason": "Card not in deck"}

	if not in_shop_phase:
		return {"ok": false, "reason": "Shop is closed until the start of next turn"}
	var mods := genome.get_modifiers()
	var cost := deck.get_prune_cost(float(mods["prune_discount"]))
	var util := get_shop_utility_currency()
	var ukey := String(util["key"])
	var ulbl := String(util["label"])
	if int(resources.get(ukey, 0)) < cost:
		return {"ok": false, "reason": "Need %d %s to prune" % [cost, ulbl]}
	if not deck.remove_card_from_deck(card_id):
		return {"ok": false, "reason": "Card not found in deck"}
	resources[ukey] = int(resources.get(ukey, 0)) - cost
	deck.prunes_this_age += 1
	_log("Pruned %s from deck (-%d %s)." % [String(data.get_card(card_id).get("name", card_id)), cost, ulbl], "info")
	mark_run_dirty()
	state_changed.emit()
	return {"ok": true}


func freeze_shop_slot(slot_idx: int) -> bool:
	if not in_shop_phase:
		return false
	var mods := genome.get_modifiers()
	if int(mods["shop_freeze"]) <= 0:
		return false
	if slot_idx < 0 or slot_idx >= deck.shop_offers.size():
		return false
	deck.shop_offers[slot_idx]["frozen"] = not bool(deck.shop_offers[slot_idx]["frozen"])
	state_changed.emit()
	return true


func end_turn() -> void:
	if not run_active or awaiting_reformation or in_shop_phase:
		return

	var mods := genome.get_modifiers()
	var tech_eff := tech_tree.get_aggregate_effects()

	# 1. Harvest staffed hex yields (already includes Active Cataclysm yield slashes!)
	var yields := get_projected_yields()
	var demo := get_projected_demographics(yields)
	var cat_food_drain := int(yields.get("cataclysm_food_drain", 0))
	var cat_mat_drain := int(yields.get("cataclysm_mat_drain", 0))

	var prof := get_era_resource_profile()
	var warmth_rel := bool(prof["warmth_active"])
	resources["food"] += int(yields["food"])
	resources["materials"] = maxi(0, int(resources["materials"]) + int(yields["materials"]) - cat_mat_drain)
	resources["insight"] += int(yields["insight"])
	if warmth_rel:
		resources["warmth"] = maxi(0, int(yields["warmth"]) + (2 if int(mods["cold_adaptation"]) > 0 else 0) + turn_bonus_warmth)
	else:
		resources["warmth"] = 0
	turn_bonus_warmth = 0
	turn_bonus_clarity = 0.0

	# Emit floating 3D harvest popups above each producing hex!
	var per_tile: Dictionary = yields.get("per_tile", {})
	for pt_coord in per_tile:
		var pt: Dictionary = per_tile[pt_coord]
		var chunks: Array[String] = []
		var pcol := Color(0.54, 0.98, 0.64)
		if int(pt.get("food", 0)) > 0 and not bool(prof["food_retired"]):
			chunks.append("+%d %s" % [int(pt["food"]), String(prof["food_short"])])
		if int(pt.get("materials", 0)) > 0:
			chunks.append("+%d %s" % [int(pt["materials"]), String(prof["mat_short"])])
			if chunks.size() == 1:
				pcol = Color(0.98, 0.86, 0.54)
		if int(pt.get("insight", 0)) > 0:
			chunks.append("+%d %s" % [int(pt["insight"]), String(prof["ins_short"])])
			if chunks.size() == 1:
				pcol = Color(0.54, 0.90, 1.0)
		if warmth_rel and int(pt.get("warmth", 0)) > 0:
			chunks.append("+%d Warm" % int(pt["warmth"]))
			if chunks.size() == 1:
				pcol = Color(1.0, 0.72, 0.36)
		if not chunks.is_empty():
			harvest_popup.emit(pt_coord, " · ".join(chunks), pcol)

	# 1b. Building-driven Specialist conversion (-1 idle Normal -> +1 Specialist/turn!)
	var spec_converts := int(yields.get("specialist_convert", 0))
	if spec_converts > 0:
		var trained_count := 0
		var waived_count := 0
		var keep_chance := float(mods["specialist_keep_normal_chance"])
		var hcap_sp := population.get_housing_cap(hex_map, current_age)
		for _i in range(spec_converts):
			if population.get_idle_normals(hex_map) <= 0:
				break
			if keep_chance > 0.0 and population.get_total_tokens() < hcap_sp and rng.randf() < keep_chance:
				population.specialist_total += 1
				waived_count += 1
			else:
				population.train_specialist(hex_map)
			trained_count += 1
		if trained_count > 0:
			var lost_n := trained_count - waived_count
			_log("Training buildings converted -%s idle Normal → +%s Specialist!" % [population.format_units(lost_n), population.format_units(trained_count)], "gold")

	# 2. Spend Food upkeep + Active Cataclysm food depletion (all humans including Dependents eat!)
	var upkeep := int(yields["food_upkeep"])
	resources["food"] -= (upkeep + cat_food_drain)
	var starved_this_turn := false
	var spoiled_this_turn := 0
	if int(resources["food"]) < 0:
		starved_this_turn = true
		resources["food"] = 0
		_log("STARVATION! Food exhausted — Mortality spikes sharply & Famine Panic added to deck!", "danger")
		deck.inject_burden("burden_famine_panic")
	elif is_agrarian_mechanics_active():
		# Ages 2-8 Granary Storage Cap & Seasonal Spoilage (retired on Planet Earth Age 9+!)
		spoiled_this_turn = calculate_projected_spoilage(int(resources["food"]))
		if spoiled_this_turn > 0:
			var sname := String(get_season_info()["name"])
			resources["food"] = maxi(0, int(resources["food"]) - spoiled_this_turn)
			_log("%s Spoilage: -%d Food lost above Storage Cap (%d)! Build Granaries or Pottery." % [sname, spoiled_this_turn, get_food_storage_cap()], "warn")
	horizon.update_starvation(int(resources["food"]), starved_this_turn)

	# 3. Apply accumulated Insight to active Historical Achievement
	_apply_accumulated_insight()

	# 3b. Age 7+ Carbon Climate Heat accumulation (Clean Nuclear/Solar/Fusion/Scrubbers cool Earth!)
	var era_sys: Dictionary = yields.get("era_systems", get_era_systems_status())
	if current_age >= 7:
		var net_c := int(era_sys.get("net_carbon", 0))
		if net_c != 0:
			climate_heat = clampi(climate_heat + net_c, 0, 20)
			if climate_heat > 6 and net_c > 0:
				_log("⚠ Climate Heat rose to %d/6 (+%d/t Carbon) — Runaway Climate Tipping accelerates!" % [climate_heat, net_c], "warn")
			elif net_c < 0:
				_log("Atmospheric cooling reduced Climate Heat to %d (%d/t)." % [climate_heat, net_c], "good")

	# 4. Population Births minus Mortality (visible per-turn demographics — mortality can go negative!)
	var doc_mods := soul.get_doctrine_modifiers()
	var genius_bonus := _compute_total_genius_bonus(mods, tech_eff, doc_mods)
	var dep_reduce := float(mods["dependent_reduction"]) + float(tech_eff["dependent_rate_reduction"])
	for c in hex_map.tiles:
		var t: Dictionary = hex_map.tiles[c]
		var bid := String(t["building_id"])
		if bid.is_empty():
			continue
		var card := data.get_card(bid)
		if _is_tile_staffed(t, card):
			var era_eff := HexMap.get_building_era_efficiency(int(card.get("age", 1)), current_age)
			dep_reduce += float(card.get("dependent_reduction", 0.0)) * era_eff

	var can_emerge_genius := (not starved_this_turn) or bool(prof["food_retired"])
	var pref_disc := _get_needed_walled_discipline()
	var demo_res := population.process_demographics(demo, hex_map, dep_reduce, genius_bonus, current_age, can_emerge_genius, pref_disc)
	var home_c := hex_map.globe_home_coord if hex_map.is_globe else Vector2i.ZERO
	if int(demo_res["born_normal"]) > 0:
		var bn := int(demo_res["born_normal"])
		var bn_str := population.format_units(bn)
		_log("Population grew! +%s %s ready to allocate." % [bn_str, population.get_unit_noun(bn)], "good")
		harvest_popup.emit(home_c, "+%s Born!" % bn_str, Color(0.58, 1.0, 0.72))
	if int(demo_res["born_dependent"]) > 0:
		var bd := int(demo_res["born_dependent"])
		var reasons: Array = demo_res.get("born_dependent_reasons", [])
		var r_names: Array[String] = []
		for rk in reasons:
			var lbl := PopulationManager.get_dependent_label(String(rk), population.cohort_scale)
			if not (lbl in r_names):
				r_names.append(lbl)
		var r_tag := (" — %s" % ", ".join(r_names)) if not r_names.is_empty() else ""
		_log("+%s Dependent joined%s (consumes Food; hover Dependents for breakdown)." % [population.format_units(bd), r_tag], "info")
		if not save.seen_dependent_tutorial:
			save.seen_dependent_tutorial = true
			save.save_to_disk()
			first_dependent_born.emit()
	var new_g: Dictionary = demo_res["born_genius"]
	if not new_g.is_empty():
		var gn := String(new_g["name"])
		var gd := String(new_g["discipline"])
		_log("A Named Genius was born: %s (%s)!" % [gn, gd], "gold")
		soul.add_chronicle(turn_number, current_age, "genius", "Genius Born: %s (%s)" % [gn, gd],
			"%s — %s" % [CivilizationSoul.get_genius_quote(gn, gd), PopulationManager.get_genius_aura_text(gd)])
		harvest_popup.emit(home_c, "★ GENIUS BORN: %s!" % gn, Color(1.0, 0.88, 0.36))
	var dawn_incidents: Array = []
	if int(demo_res["died_mortality"]) > 0:
		var dm := int(demo_res["died_mortality"])
		var dm_str := population.format_units(dm)
		var rate_str := PopulationManager.format_pop_rate(float(demo["net"]), population.cohort_scale)
		var mort_noun := population.get_unit_noun(dm).to_lower()
		_log("MORTALITY! -%s %s perished (net Pop rate %s/turn — build Food, Shelters, or Medicine)!" % [dm_str, mort_noun, rate_str], "danger")
		harvest_popup.emit(home_c, "-%s (Mortality)" % dm_str, Color(1.0, 0.42, 0.38))
		dawn_incidents.append({
			"kind": "death",
			"title": "Mortality",
			"detail": "-%s %s perished (net Pop rate %s/turn — starvation, exposure, or lack of shelter)" % [dm_str, mort_noun, rate_str],
		})
		if population.is_extinct():
			var active_cats := horizon.get_active_cataclysms()
			var fatal_cause: Dictionary = active_cats[0] if not active_cats.is_empty() else (data.get_threat("starvation_cascade") if starved_this_turn else data.get_threat("genetic_bottleneck"))
			_trigger_extinction(fatal_cause)
			return

	# 5. Tick Extinction Horizon threats & Active Multi-Turn Cataclysms!
	var ctx := _build_threat_context(mods, tech_eff)
	var events := horizon.tick_dawn(current_age, ctx)
	var dawn_highlights: Array[String] = []
	for ev in events:
		var outcome := String(ev["outcome"])
		var th: Dictionary = ev["threat"]
		var th_name := String(th.get("name", "Crisis"))
		if outcome == "averted" or outcome == "cataclysm_survived":
			_log(String(ev["message"]), "gold")
			dawn_highlights.append("Survived %s" % th_name)
			soul.add_chronicle(turn_number, current_age, "filter", "Defied %s" % th_name, String(ev["message"]))
			var hdr := "★ STORM ENDURED: %s ★" % th_name if outcome == "cataclysm_survived" else ("★ GREAT FILTER AVERTED: %s ★" % th_name if bool(th.get("is_great_filter", false)) else "★ CRISIS AVERTED: %s ★" % th_name)
			dramatic_event_triggered.emit("filter_averted", hdr, "+20%% Golden Age Momentum  ·  %s" % String(ev["message"]))
			add_golden_age_momentum(20, "Survived " + th_name)
		elif outcome == "cataclysm_started":
			_log(String(ev["message"]), "danger")
			dawn_highlights.append("%s Erupted!" % th_name)
			var dur_c := int(ev.get("duration", 3))
			var ae_sum := String(th.get("active_event", {}).get("summary", "Severe multi-turn depletion!"))
			dramatic_event_triggered.emit("cataclysm_erupted", "⚠ CATACLYSM ERUPTED: %s! ⚠" % th_name.to_upper(), "%d TURNS  ·  %s" % [dur_c, ae_sum])
		elif outcome == "cataclysm_tick_hold":
			_log(String(ev["message"]), "warn")
		elif outcome == "cataclysm_tick_fail":
			var lost_c := population.apply_casualties(float(ev.get("casualty_ratio", 0.35)), hex_map, 0)
			var lost_c_str := population.format_units(lost_c)
			var lost_c_noun := population.get_unit_noun(lost_c).to_lower()
			deck.inject_burden("burden_famine_panic")
			_log("%s (-%s %s!)" % [String(ev["message"]), lost_c_str, lost_c_noun], "danger")
			dawn_highlights.append("%s (-%s pop)" % [th_name, lost_c_str])
			if lost_c > 0:
				harvest_popup.emit(home_c, "-%s (%s)" % [lost_c_str, th_name], Color(1.0, 0.34, 0.30))
				dawn_incidents.append({
					"kind": "death",
					"title": th_name,
					"detail": "%s killed -%s %s during the storm!" % [th_name, lost_c_str, lost_c_noun],
				})
			if population.is_extinct():
				_trigger_extinction(th)
				return
		elif outcome == "stage_up":
			_log(String(ev["message"]), "danger")
		elif outcome == "survived":
			var lost := population.apply_casualties(float(ev.get("casualty_ratio", 0.55)), hex_map, 0)
			var lost_str := population.format_units(lost)
			var lost_noun := population.get_unit_noun(lost).to_lower()
			var drain := int(ev.get("food_drain", 0))
			if drain > 0:
				resources["food"] = maxi(0, int(resources["food"]) - drain)
			var razed_name := ""
			var razed_lv := 1
			var razed_coord := Vector2i.ZERO
			if bool(ev.get("destroys_building", false)):
				var built := hex_map.get_built_tiles()
				var razeable: Array = []
				for bt in built:
					var bcard := data.get_card(String((bt as Dictionary).get("building_id", "")))
					if String(bcard.get("megaproject_id", "")).is_empty():
						razeable.append(bt)
				if not razeable.is_empty():
					var victim: Dictionary = razeable[rng.randi_range(0, razeable.size() - 1)]
					razed_name = String(data.get_card(String(victim["building_id"])).get("name", "Building"))
					razed_lv = maxi(1, int(victim.get("level", 1)))
					razed_coord = victim.get("coord", Vector2i.ZERO) as Vector2i
					victim["building_id"] = ""
					victim["level"] = 0
					victim["staffed_normals"] = 0
					victim["staffed_specialists"] = 0
					hex_map.invalidate_irrigation_cache()
					harvest_popup.emit(razed_coord, "✕ RAZED: %s!" % razed_name, Color(1.0, 0.32, 0.26))
					enforce_hand_limit("building destroyed")
			deck.inject_burden("burden_famine_panic")
			var extra := (" · Razed %s at (%d,%d)!" % [razed_name, razed_coord.x, razed_coord.y]) if not razed_name.is_empty() else ""
			_log("%s (-%s %s%s)" % [String(ev["message"]), lost_str, lost_noun, extra], "danger")
			dawn_highlights.append("%s (-%s pop%s)" % [th_name, lost_str, (", Razed %s" % razed_name) if not razed_name.is_empty() else ""])
			if not razed_name.is_empty():
				var lv_tag := " (Lv %d)" % razed_lv if razed_lv > 1 else ""
				dawn_incidents.append({
					"kind": "destruction",
					"title": "Structure Destroyed",
					"detail": "%s DESTROYED %s%s at (%d, %d)!" % [th_name, razed_name, lv_tag, razed_coord.x, razed_coord.y],
					"building_name": razed_name,
					"coord": razed_coord,
				})
			if lost > 0:
				harvest_popup.emit(home_c, "-%s (%s)" % [lost_str, th_name], Color(1.0, 0.34, 0.30))
				dawn_incidents.append({
					"kind": "death",
					"title": th_name,
					"detail": "%s killed -%s %s%s!" % [th_name, lost_str, lost_noun, (" & drained -%d Food" % drain) if drain > 0 else ""],
				})
			if population.is_extinct():
				_trigger_extinction(th)
				return
		elif outcome == "extinction":
			population.wipe_all(hex_map)
			var fatal_th: Dictionary = th
			if String(th.get("id", "")) == "starvation_cascade":
				var active_cats := horizon.get_active_cataclysms()
				if not active_cats.is_empty():
					fatal_th = active_cats[0]
			_trigger_extinction(fatal_th)
			return

	# 6. Prepare next Turn — Discard unplayed cards (except Retain) and draw a fresh hand!
	var finished_turn := turn_number
	turn_number += 1
	var next_season_name := ""
	if is_agrarian_mechanics_active():
		var soil_res := hex_map.update_soil_fertility(int(tech_eff.get("soil_recovery_bonus", 0)))
		var dep_list: Array = soil_res.get("depleted", [])
		if not dep_list.is_empty():
			_log("Soil depleted on %d dryland farm%s! Rotate fallow or build an Irrigation Canal." % [dep_list.size(), "" if dep_list.size() == 1 else "s"], "warn")
		season_index = (season_index + 1) % 4
		var next_s := get_season_info()
		next_season_name = String(next_s["name"])
		_log("Season turned to %s (%s)." % [next_season_name, String(next_s["effect_short"])], "info")

	last_dawn_summary = {
		"turn": finished_turn,
		"cohort_scale": population.cohort_scale,
		"food_gain": int(yields["food"]),
		"mat_gain": int(yields["materials"]),
		"ins_gain": int(yields["insight"]),
		"upkeep": upkeep,
		"cat_food_drain": cat_food_drain,
		"spoiled": spoiled_this_turn,
		"starved": starved_this_turn,
		"climate_heat": climate_heat,
		"born_normal": int(demo_res["born_normal"]),
		"born_dependent": int(demo_res["born_dependent"]),
		"born_genius": String(new_g.get("name", "")),
		"died_mortality": int(demo_res["died_mortality"]),
		"season_name": next_season_name,
		"highlights": dawn_highlights,
		"incidents": dawn_incidents,
	}

	if not dawn_incidents.is_empty():
		var parts: Array[String] = []
		for inc in dawn_incidents:
			parts.append(String(inc.get("detail", "")))
		tile_event_triggered.emit("LOSSES & DESTRUCTION (T%d)" % finished_turn, "  ·  ".join(parts), "danger")

	# Golden Age Momentum: thriving surplus turns advance your civilization toward a Golden Age!
	if golden_age_turns > 0:
		golden_age_turns -= 1
		if golden_age_turns == 0:
			_log("The Golden Age concludes — its legacy lives on!", "info")
	elif not starved_this_turn and int(resources["food"]) > 0 and int(demo_res["died_mortality"]) == 0:
		add_golden_age_momentum(12, "Prosperous Turn")

	_evo_leap_used_this_turn = false
	_safeguard_delay_used_this_turn = false
	turn_bonus_predator_def = 0
	max_ap = get_effective_max_ap()
	ap = max_ap
	var max_h := get_max_hand_size()
	var dropped_ret := deck.end_turn_discard(max_h)
	if not dropped_ret.is_empty():
		_log("Hand limit %d — discarded %d excess Retained card%s to Discard pile." % [
			max_h, dropped_ret.size(), "s" if dropped_ret.size() != 1 else ""
		], "warn")
	var turn_draw := get_turn_draw_count()
	if turn_draw > 0:
		var drawn := deck.draw_cards(turn_draw, max_h)
		if drawn < turn_draw and deck.hand.size() >= max_h:
			_log("Hand full (%d/%d) — skipped %d card draw%s!" % [deck.hand.size(), max_h, turn_draw - drawn, "s" if (turn_draw - drawn) != 1 else ""], "warn")
	enforce_hand_limit()
	_roll_dawn_shop(true)
	hex_map.update_frost_overlay(get_effective_frost_intensity())
	in_shop_phase = true

	_maybe_trigger_dilemma(false)
	check_milestones()
	_check_age_ready()
	save_active_run()
	state_changed.emit()


func get_age_advance_status() -> Dictionary:
	var age_data := data.get_age(current_age)
	var is_final := bool(age_data.get("final_age", false))
	var era_sys := get_era_systems_status()
	var mp: Dictionary = era_sys["megaprojects"]
	if is_final:
		return {
			"can_advance": false,
			"next_age_ready": false,
			"is_final_age": true,
			"can_transcend": bool(mp["ready_to_transcend"]),
			"megaprojects": mp,
			"keystones_have": int(mp["count"]),
			"keystones_need": 3,
			"threats_have": horizon.filters_averted + horizon.crises_survived,
			"threats_need": 1,
		}
	var next_age := data.get_age(current_age + 1)
	var next_ready := (not next_age.is_empty()) and bool(next_age.get("implemented", true))
	var k_have := tech_tree.count_keystones_for_age(current_age)
	var k_need := int(age_data.get("keystones_required", 3))
	var t_have := (horizon.filters_averted + horizon.crises_survived) if current_age <= 1 else horizon.threats_survived_this_age
	var t_need := int(age_data.get("min_threats_survived", 1)) if current_age <= 1 else 1
	var ok := next_ready and k_have >= k_need and t_have >= t_need
	return {
		"can_advance": ok,
		"next_age_ready": next_ready,
		"is_final_age": false,
		"can_transcend": false,
		"megaprojects": mp,
		"keystones_have": k_have,
		"keystones_need": k_need,
		"threats_have": t_have,
		"threats_need": t_need,
	}


func can_advance_current_age() -> bool:
	return bool(get_age_advance_status()["can_advance"])


func can_transcend_victory() -> bool:
	if not run_active:
		return false
	var age_data := data.get_age(current_age)
	if not bool(age_data.get("final_age", false)):
		return false
	var mp: Dictionary = get_era_systems_status()["megaprojects"]
	return bool(mp.get("ready_to_transcend", false))


func trigger_transcendence_victory() -> Dictionary:
	if not can_transcend_victory():
		return {"ok": false, "reason": "Requires Age 12 (Post-Human) & all 3 Transcendence Megaprojects (Dyson Swarm, Matrioshka Brain, Transcendence Conduit)"}
	run_active = false
	victory_achieved = true
	genome.run_in_progress = false
	save.active_run.clear()
	var victory_cause := {
		"id": "post_human_transcendence",
		"name": "Post-Human Transcendence",
		"epitaph": "Having mastered fire, soil, bronze, iron, steam, the atom, aligned intelligence, and the star itself, humanity stepped cleanly beyond three-dimensional spacetime.",
		"archive_ep": 200,
	}
	last_run_summary = RunScorer.score_and_commit_run(self, victory_cause, save, steam, true)
	var home_c := hex_map.globe_home_coord if hex_map.is_globe else Vector2i.ZERO
	_log("★★★ POST-HUMAN TRANSCENDENCE VICTORY! Humanity ascended beyond 3D spacetime! ★★★", "gold")
	vfx_event_triggered.emit(home_c, "transcendence")
	dramatic_event_triggered.emit("transcendence", "★★★ POST-HUMAN TRANSCENDENCE ACHIEVED! ★★★", "%s stepped cleanly beyond three-dimensional spacetime!" % get_civilization_title())
	run_ended.emit(last_run_summary)
	state_changed.emit()
	return last_run_summary


func begin_age_advance() -> bool:
	if in_shop_phase or not can_advance_current_age():
		return false
	awaiting_reformation = true
	reformation_modernized = false
	deck.prepare_age_reformation(current_age + 1)
	state_changed.emit()
	return true


func modernize_deck_in_reformation() -> Dictionary:
	if not awaiting_reformation:
		return {"ok": false, "reason": "Only available during Age Reformation"}
	if reformation_modernized:
		return {"ok": false, "reason": "Already modernized ancient cards for this Age"}
	var target_age := current_age + 1
	var upgraded := deck.modernize_ancient_cards(target_age, tech_tree.discovered)
	if upgraded.is_empty():
		return {"ok": false, "reason": "No obsolete cards to modernize"}
	reformation_modernized = true
	var parts: Array[String] = []
	for u in upgraded:
		parts.append("%s → %s" % [String(u["from_name"]), String(u["to_name"])])
	_log("★ DECK MODERNIZED (Age %d): %s!" % [target_age, ", ".join(parts)], "gold")
	state_changed.emit()
	return {"ok": true, "upgraded": upgraded}


func complete_reformation(chosen_relic_id: String) -> void:
	if not awaiting_reformation:
		return
	if not chosen_relic_id.is_empty():
		var to_hand := deck.add_card_to_hand(chosen_relic_id, get_max_hand_size())
		var card := data.get_card(chosen_relic_id)
		_log("Drafted Age Relic into your %s: %s!" % ["hand" if to_hand else "Discard pile (hand full)", String(card.get("name", chosen_relic_id))], "gold")

	current_age += 1
	season_index = 0
	horizon.threats_survived_this_age = 0
	awaiting_reformation = false
	reformation_modernized = false
	var age_data := data.get_age(current_age)
	var new_radius := int(age_data.get("map_radius", 3))
	var new_scale := int(age_data.get("cohort_scale", 10))

	# Powers-of-Ten Map Zoom-Out, Smart Tile Consolidation, & Age 9 3D Planet Earth Globe Transition!
	var cap_bonuses: Dictionary = hex_map.origin_capital_bonuses.duplicate()
	if bool(age_data.get("planet_globe", false)) and not hex_map.is_globe:
		# Collect existing built structures to consolidate onto the Home Continent of 3D Planet Earth!
		var carried: Array = []
		for c in hex_map.tiles:
			var bid := String(hex_map.tiles[c].get("building_id", ""))
			if not bid.is_empty():
				var card := data.get_card(bid)
				carried.append({
					"building_id": bid,
					"level": int(hex_map.tiles[c].get("level", 1)),
					"age": int(card.get("age", 1)),
				})
		population.clear_all_assignments(hex_map)
		var gres := hex_map.generate_planet_globe(rng, carried, current_age, data)
		population.auto_staff_idle(hex_map, _build_staff_priority_context())
		cap_bonuses = hex_map.origin_capital_bonuses.duplicate()
		_log("PLANETARY SCALE ACHIEVED! Zoomed out to Full 3D Planet Earth (%d geodesic tiles) — %d key districts anchored on your home continent & %d older settlements consolidated into Capital Legacy yields!" % [
			int(gres.get("globe_tiles", 92)), int(gres.get("placed_preserved", 0)), int(gres.get("absorbed_preserved", 0))
		], "gold")
	elif hex_map.is_globe:
		# Already on the 3D Planet Earth Globe (Ages 10-12): preserve all global cities & seed new Era resources!
		var open_land: Array[Vector2i] = []
		for c in hex_map.tiles:
			var b := String(hex_map.tiles[c]["biome"])
			if b != "ocean" and b != "lake" and String(hex_map.tiles[c]["building_id"]).is_empty() and String(hex_map.tiles[c]["feature"]).is_empty():
				open_land.append(c)
		if not open_land.is_empty():
			hex_map._populate_frontier_features(open_land, rng, current_age)
	else:
		if bool(age_data.get("consolidate_tiles", false)):
			var cres := hex_map.consolidate_tiles_for_new_age(current_age, data)
			if int(cres.get("freed_tiles", 0)) > 0:
				_log("Regional Tile Consolidation: Merged %d outdated cluster(s) & folded %d legacy tile(s) into permanent Capital Yields!" % [
					int(cres["merged_count"]), int(cres["freed_tiles"])
				], "gold")
		if new_radius > hex_map.radius:
			cap_bonuses = hex_map.zoom_out_for_new_age(new_radius, current_region, rng, data, current_age)
		else:
			# Same map radius (e.g., Age 3 Bronze, Age 5 Medieval, Age 7 Industrial, Age 8 Atomic): seed new Era resources on open hexes!
			var open_coords: Array[Vector2i] = []
			for c in hex_map.tiles:
				if String(hex_map.tiles[c]["building_id"]).is_empty() and String(hex_map.tiles[c]["feature"]).is_empty():
					open_coords.append(c)
			if not open_coords.is_empty():
				hex_map._populate_frontier_features(open_coords, rng, current_age)
	population.promote_cohort_scale(new_scale)

	# Seed new Age threats & refresh shop (top up hand to opening hand size for the new Age!)
	horizon.seed_age_threats(current_age)
	hex_map.update_frost_overlay(get_effective_frost_intensity())
	var mods := genome.get_modifiers()
	var tech_eff := tech_tree.get_aggregate_effects()
	if int(mods.get("age_golden_burst", 0)) > 0:
		add_golden_age_momentum(int(mods["age_golden_burst"]), "Renaissance Spirit")
	max_ap = get_effective_max_ap()
	# Era Dawn Blueprint Floor: if burned Structures shrank the deck below 6 cards, seed up to 2 unlocked blueprints!
	var cur_deck_size := deck.get_all_deck_cards().size()
	if cur_deck_size < 6:
		var need_bp := mini(2, 6 - cur_deck_size)
		var bp_pool: Array[String] = []
		var bp_fallback: Array[String] = []
		var bp_prev_pool: Array[String] = []
		for c in data.cards:
			var cage := int(c.get("age", 1))
			if cage != current_age and cage != current_age - 1:
				continue
			var ctype := String(c.get("type", ""))
			if ctype != "STRUCTURE" and ctype != "POLICY":
				continue
			var rar := String(c.get("rarity", "common")).to_lower()
			if rar != "common" and rar != "uncommon":
				continue
			var ut := String(c.get("unlock_tech", ""))
			if ut.is_empty() or tech_tree.is_discovered(ut):
				if cage == current_age:
					if ctype == "STRUCTURE":
						bp_pool.append(String(c["id"]))
					else:
						bp_fallback.append(String(c["id"]))
				elif ctype == "STRUCTURE":
					bp_prev_pool.append(String(c["id"]))
		var added_bp_names: Array[String] = []
		var src_pool := bp_pool if not bp_pool.is_empty() else (bp_fallback if not bp_fallback.is_empty() else bp_prev_pool)
		for _bi in range(need_bp):
			if src_pool.is_empty():
				break
			var pick_cid: String = src_pool[rng.randi_range(0, src_pool.size() - 1)]
			deck.add_card_to_draw_pile_random(pick_cid)
			added_bp_names.append(String(data.get_card(pick_cid).get("name", pick_cid)))
		if not added_bp_names.is_empty():
			_log("★ Era Dawn Blueprints (Deck Floor): Added %s into your Draw pile!" % ", ".join(added_bp_names), "gold")
	deck.draw_hand(int(tech_eff["hand_size_bonus"]), true, get_max_hand_size())
	enforce_hand_limit()
	var dawn_prof := get_era_resource_profile()
	_roll_dawn_shop(true)
	tech_tree.ensure_active_tech(current_age)
	# Era Dawn Provision: ensures entering a new Age feels like an exciting launchpad instead of a 35%-output stall!
	var dawn_mat := 4 * current_age
	resources["materials"] = int(resources["materials"]) + dawn_mat
	if not bool(dawn_prof["food_retired"]):
		var dawn_food := 3 * current_age
		resources["food"] = int(resources["food"]) + dawn_food
	if not tech_tree.active_tech_id.is_empty():
		var act_t := data.get_tech(tech_tree.active_tech_id)
		if int(act_t.get("age", 1)) == current_age:
			var icost := float(act_t.get("insight_cost", 12))
			var cur_p := float(tech_tree.progress.get(tech_tree.active_tech_id, 0.0))
			tech_tree.progress[tech_tree.active_tech_id] = maxf(cur_p, floor(icost * 0.35))

	_log("Entered Age %d — %s! Population scaled to %s (%s people, ±%s per increment) · %d tiles." % [
		current_age,
		String(age_data["name"]),
		String(age_data.get("cohort_label", "10x")),
		PopulationManager.format_pop(population.get_scaled_population()),
		PopulationManager.format_pop(population.cohort_scale),
		hex_map.tiles.size(),
	], "gold")
	match current_age:
		2:
			_log("AGE 2 MECHANICS: 4-Turn Seasons, Granary Storage Cap (%d Food), & Soil Fertility / Irrigation Chaining!" % get_food_storage_cap(), "gold")
		3:
			_log("AGE 3 MECHANICS: Bronze Smelters, Ziggurats, Cuneiform Scribes, & River Barge Trade Nodes!", "gold")
		4:
			_log("AGE 4 MECHANICS: Tile Consolidation, Iron Metallurgy (unlocks Mountains!), Seafaring (unlocks Oceans!), Aqueducts & Great Libraries!", "gold")
		5:
			_log("AGE 5 MECHANICS: Three-Field Manors (zero soil exhaustion!), Windmills, Fortified Keeps, Guildhalls & Cathedral Universities!", "gold")
		6:
			_log("AGE 6 MECHANICS: Continental Expansion + Consolidation, Printing Press (Stage 1 Dependent Accommodation), Telescopes & Central Banking!", "gold")
		7:
			_log("AGE 7 MECHANICS: Electrical Power Grid (150% Powered / 50% Brownout) & Carbon Climate Heat! Keep Heat <= 6 or face Climate Tipping!", "gold")
		8:
			_log("AGE 8 MECHANICS: Nuclear Fission, Orbital Rockets, & Assistive Technology (Stage 2 Dependent Accommodation)!", "gold")
		9:
			_log("AGE 9 MECHANICS: FULL 3D ROTATING PLANET EARTH! Orbit all 360° of the globe, wire the Global Internet, & scale Compute vs. AI Alignment!", "gold")
		10:
			_log("AGE 10 MECHANICS: AGI Alignment Race, Nuclear Fusion Grids, Nanofabrication, & Neural Accessibility (Stage 3 Dependent Accommodation)!", "gold")
		11:
			_log("AGE 11 MECHANICS: Geostationary Orbital Ring & Space Elevators online around Earth! Deflect Relativistic Impactors & Kessler Cascades!", "gold")
		12:
			_log("FINAL AGE 12: Multi-Ring Dyson Swarm Halo online! Survive False Vacuum Decay and construct all 3 Transcendence Megaprojects to WIN!", "gold")
	check_milestones()
	var vig := get_current_era_vignette()
	soul.add_chronicle(turn_number, current_age, "era", "%s — %s" % [String(vig["epoch"]), String(vig["headline"])], String(vig["prose"]))
	age_zoomed_out.emit(current_age, cap_bonuses)
	dramatic_event_triggered.emit("age_advanced", "★ ENTERED AGE %d: %s ★" % [current_age, String(age_data["name"]).to_upper()], "%s  ·  Population Scale: %s" % [String(age_data.get("subtitle", "")), String(age_data.get("cohort_label", ""))])
	era_vignette_ready.emit(vig)
	save_active_run()
	state_changed.emit()


func advance_until_extinction(max_turns: int = 80) -> Dictionary:
	# Fast-forward a doomed/cooked run hands-off until real Extinction occurs, scoring the run & unlocking DNA!
	if not run_active:
		return {"ok": false, "reason": "No active run"}
	awaiting_reformation = false
	active_dilemma.clear()
	in_shop_phase = false
	var turns_simulated := 0
	while run_active and turns_simulated < max_turns:
		turns_simulated += 1
		in_shop_phase = false
		active_dilemma.clear()
		end_turn()
	if run_active:
		# Fallback if a super-stable civilization somehow survived max_turns hands-off
		var fatal_th: Dictionary = {}
		if not horizon.active_threats.is_empty():
			fatal_th = horizon.active_threats[0]
		else:
			fatal_th = data.get_threat("genetic_bottleneck")
		if fatal_th.is_empty():
			fatal_th = {"id": "stagnation", "name": "Civilization Stagnation", "epitaph": "Left unguided across the ages, humanity slowly faded into silence.", "archive_ep": 0}
		_log("Unguided across %d turns, humanity finally succumbed to %s." % [turns_simulated, String(fatal_th.get("name", "Extinction"))], "danger")
		population.wipe_all(hex_map)
		_trigger_extinction(fatal_th)
	return {"ok": true, "turns_simulated": turns_simulated, "summary": last_run_summary}


func force_trigger_extinction_for_test(threat_id: String = "glacial_snap") -> Dictionary:
	var th := data.get_threat(threat_id)
	if th.is_empty():
		th = {"id": threat_id, "name": "Test Extinction", "epitaph": "Humanity perished.", "archive_ep": 20}
	population.wipe_all(hex_map)
	return _trigger_extinction(th)


func debug_jump_to_age(target_age: int) -> bool:
	var age_data := data.get_age(target_age)
	if age_data.is_empty() or not bool(age_data.get("implemented", true)):
		return false

	var prev_age := current_age
	run_active = true
	victory_achieved = false
	awaiting_reformation = false
	in_shop_phase = false
	current_age = target_age
	season_index = 0
	horizon.threats_survived_this_age = 0
	if target_age < 7:
		climate_heat = 0

	# Sync age-appropriate tech prerequisites: unlock all prior-Age techs cleanly & strip future-Age techs!
	var to_remove: Array[String] = []
	for tid in tech_tree.discovered:
		var t := data.get_tech(String(tid))
		if int(t.get("age", 1)) > target_age:
			to_remove.append(String(tid))
	for tid in to_remove:
		tech_tree.discovered.erase(tid)
	if not to_remove.is_empty():
		tech_tree.invalidate_effects_cache()
	for t in data.techs:
		var t_age := int(t.get("age", 1))
		if t_age < target_age and not tech_tree.is_discovered(String(t["id"])):
			tech_tree.force_unlock(String(t["id"]), turn_number)

	var new_radius := int(age_data.get("map_radius", 2))
	var new_scale := int(age_data.get("cohort_scale", 1))
	var wants_globe := bool(age_data.get("planet_globe", false))
	if wants_globe:
		if not hex_map.is_globe:
			population.clear_all_assignments(hex_map)
			hex_map.generate_planet_globe(rng, [], target_age, data)
	else:
		if hex_map.is_globe:
			population.clear_all_assignments(hex_map)
			hex_map.generate(new_radius, current_region, rng, target_age > 1, target_age)
		elif target_age > prev_age and new_radius > hex_map.radius:
			hex_map.zoom_out_for_new_age(new_radius, current_region, rng, data, target_age)
		elif target_age <= prev_age or hex_map.radius != new_radius:
			population.clear_all_assignments(hex_map)
			hex_map.generate(new_radius, current_region, rng, target_age > 1, target_age)

	population.cohort_scale = new_scale
	population._update_peak()

	# Age-appropriate starter resources, population, specialists, and 2 signature Era cards!
	var sig_cards: Array[String] = []
	match target_age:
		2:
			population.normal_total = maxi(population.normal_total, 5)
			resources["food"] = maxi(int(resources["food"]), 12)
			resources["materials"] = maxi(int(resources["materials"]), 12)
			sig_cards = ["river_farmstead", "elder_hall"]
		3:
			population.normal_total = maxi(population.normal_total, 6)
			population.specialist_total = maxi(population.specialist_total, 1)
			resources["food"] = maxi(int(resources["food"]), 18)
			resources["materials"] = maxi(int(resources["materials"]), 18)
			sig_cards = ["bronze_smelter", "ziggurat_temple"]
		4:
			population.normal_total = maxi(population.normal_total, 7)
			population.specialist_total = maxi(population.specialist_total, 2)
			resources["food"] = maxi(int(resources["food"]), 24)
			resources["materials"] = maxi(int(resources["materials"]), 24)
			sig_cards = ["iron_foundry", "trade_port"]
		5:
			population.normal_total = maxi(population.normal_total, 8)
			population.specialist_total = maxi(population.specialist_total, 3)
			resources["food"] = maxi(int(resources["food"]), 30)
			resources["materials"] = maxi(int(resources["materials"]), 32)
			sig_cards = ["castle_keep", "cathedral_university"]
		6:
			population.normal_total = maxi(population.normal_total, 9)
			population.specialist_total = maxi(population.specialist_total, 3)
			resources["food"] = maxi(int(resources["food"]), 36)
			resources["materials"] = maxi(int(resources["materials"]), 38)
			sig_cards = ["printing_house", "observatory"]
		7:
			population.normal_total = maxi(population.normal_total, 10)
			population.specialist_total = maxi(population.specialist_total, 4)
			resources["food"] = maxi(int(resources["food"]), 42)
			resources["materials"] = maxi(int(resources["materials"]), 46)
			sig_cards = ["coal_plant", "steel_factory"]
		8:
			population.normal_total = maxi(population.normal_total, 11)
			population.specialist_total = maxi(population.specialist_total, 4)
			resources["food"] = maxi(int(resources["food"]), 50)
			resources["materials"] = maxi(int(resources["materials"]), 55)
			sig_cards = ["nuclear_plant", "orbital_radar"]
		9:
			population.normal_total = maxi(population.normal_total, 12)
			population.specialist_total = maxi(population.specialist_total, 5)
			resources["food"] = maxi(int(resources["food"]), 58)
			resources["materials"] = maxi(int(resources["materials"]), 62)
			sig_cards = ["solar_farm", "fiber_exchange"]
		10:
			population.normal_total = maxi(population.normal_total, 13)
			population.specialist_total = maxi(population.specialist_total, 6)
			resources["food"] = maxi(int(resources["food"]), 68)
			resources["materials"] = maxi(int(resources["materials"]), 75)
			sig_cards = ["compute_cluster", "ai_safety_core"]
		11:
			population.normal_total = maxi(population.normal_total, 14)
			population.specialist_total = maxi(population.specialist_total, 7)
			resources["food"] = maxi(int(resources["food"]), 80)
			resources["materials"] = maxi(int(resources["materials"]), 90)
			sig_cards = ["space_elevator_anchor", "planetary_laser"]
		12:
			population.normal_total = maxi(population.normal_total, 16)
			population.specialist_total = maxi(population.specialist_total, 8)
			resources["food"] = maxi(int(resources["food"]), 100)
			resources["materials"] = maxi(int(resources["materials"]), 120)
			sig_cards = ["dyson_collector", "matrioshka_brain"]

	var max_h := get_max_hand_size()
	for bonus_cid in sig_cards:
		if not (bonus_cid in deck.hand):
			if deck.hand.size() >= max_h and not deck.hand.is_empty():
				deck.discard_pile.append(deck.hand.pop_back())
			deck.add_card_to_hand(bonus_cid, max_h)
	enforce_hand_limit("age change")

	horizon.reset(current_region)
	horizon.seed_age_threats(current_age)
	hex_map.update_frost_overlay(get_effective_frost_intensity())

	_roll_dawn_shop(true)
	tech_tree.ensure_active_tech(current_age)
	max_ap = get_effective_max_ap()
	ap = max_ap

	_log("[DEV] Hopped to Age %d: %s (%d %s · %s)!" % [
		current_age, String(age_data["name"]), hex_map.tiles.size(),
		"Earth globe tiles" if hex_map.is_globe else "hexes",
		String(age_data["cohort_label"])
	], "gold")
	check_milestones()
	age_zoomed_out.emit(current_age, hex_map.origin_capital_bonuses)
	save_active_run()
	state_changed.emit()
	return true


func debug_grant_test_resources() -> void:
	resources["food"] = int(resources["food"]) + 20
	resources["materials"] = int(resources["materials"]) + 20
	resources["insight"] = int(resources["insight"]) + 15
	_apply_accumulated_insight()
	_log("[DEV] Granted +20 Food, +20 Materials, +15 Insight.", "gold")
	save_active_run()
	state_changed.emit()


func debug_spawn_genius() -> Dictionary:
	var g := population.spawn_genius("", current_age)
	_log("[DEV] Spawned Named Genius: %s (%s)!" % [String(g["name"]), String(g["discipline"])], "gold")
	save_active_run()
	state_changed.emit()
	return g


func debug_unlock_irrigation() -> void:
	for tid in ["foraging_lore", "agriculture", "irrigation"]:
		if not tech_tree.is_discovered(tid):
			tech_tree.force_unlock(tid, turn_number)
	_log("[DEV] Unlocked Irrigation — Desert hexes are now buildable!", "gold")
	save_active_run()
	state_changed.emit()


func debug_cycle_season() -> void:
	if current_age < 2:
		return
	season_index = (season_index + 1) % 4
	hex_map.update_frost_overlay(get_effective_frost_intensity())
	var sinfo := get_season_info()
	_log("[DEV] Cycled Season to %s (%s)." % [String(sinfo["name"]), String(sinfo["effect_short"])], "gold")
	save_active_run()
	state_changed.emit()


func debug_trigger_dilemma() -> bool:
	active_dilemma.clear()
	var ok := _maybe_trigger_dilemma(true)
	if ok:
		_log("[DEV] Triggered Tribal Dilemma: %s!" % String(active_dilemma.get("title", "")), "gold")
		state_changed.emit()
	return ok


func _apply_accumulated_insight() -> void:
	var avail := float(resources["insight"])
	if avail <= 0.0:
		return
	tech_tree.ensure_active_tech(current_age)
	if tech_tree.active_tech_id.is_empty():
		return

	var guard := 0
	while avail > 0.0 and not tech_tree.active_tech_id.is_empty() and guard < 2:
		guard += 1
		var active := data.get_tech(tech_tree.active_tech_id)
		var cur_prog := float(tech_tree.progress.get(tech_tree.active_tech_id, 0.0))
		var needed: float = maxf(0.0, float(active.get("insight_cost", 10)) - cur_prog)
		var spend: float = minf(avail, needed)
		if spend <= 0.0:
			break
		avail -= spend
		resources["insight"] = maxi(0, int(floor(avail)))
		var res := tech_tree.add_insight(spend, current_age, turn_number)
		if res.has("completed_tech"):
			var t: Dictionary = res["completed_tech"]
			var eureka := bool(res.get("eureka", false))
			var by_name := String(res.get("discovered_by", ""))
			var msg := "Discovered %s!" % String(t["name"])
			if not by_name.is_empty():
				msg += " (Inspired by %s)" % by_name
			if eureka:
				resources["food"] += 3
				resources["materials"] += 2
				ap += 1
				msg += " ★ EUREKA! (+3 Food, +2 Mat, +1 AP)"
			_log(msg, "gold")
			harvest_popup.emit(Vector2i.ZERO, "★ DISCOVERED: %s!" % String(t["name"]), Color(0.56, 0.94, 1.0))
			# Grant Age 12 Transcendence Megaproject Blueprints immediately to hand, and queue 1 Prototype Blueprint
			# of any newly invented Age 2+ primary Structure onto the top of your Draw Pile (zero Shop RNG drought!)
			var proto_granted := false
			for uc_id in t.get("unlocks_cards", []):
				var uc_s := String(uc_id)
				var uc := data.get_card(uc_s)
				if not String(uc.get("megaproject_id", "")).is_empty():
					var to_hand := false
					if deck.hand.size() < get_max_hand_size():
						deck.hand.append(uc_s)
						to_hand = true
					else:
						deck.draw_pile.push_front(uc_s)
					_log("★ MEGAPROJECT BLUEPRINT READY: %s added to %s!" % [String(uc["name"]), "your hand" if to_hand else "top of Draw Pile (ready next Dawn!)"], "gold")
					tile_event_triggered.emit("MEGAPROJECT BLUEPRINT!", "%s unlocked and added to %s!" % [String(uc["name"]), "your hand" if to_hand else "top of your Draw Pile"], "gold")
				elif not proto_granted and int(t.get("age", 1)) >= 2 and String(uc.get("type", "")) == "STRUCTURE":
					deck.draw_pile.push_front(uc_s)
					proto_granted = true
					_log("★ PROTOTYPE BLUEPRINT: %s placed on top of Draw Pile (ready next turn)!" % String(uc["name"]), "good")
			add_golden_age_momentum(18, String(t["name"]))
			max_ap = get_effective_max_ap()
			tech_discovered.emit(t, eureka, by_name)
			check_milestones()
			_check_age_ready()
			tech_tree.ensure_active_tech(current_age)
		else:
			break


func _build_threat_context(mods: Dictionary, tech_eff: Dictionary, era_sys_override: Dictionary = {}) -> Dictionary:
	var plague_tech := int(tech_eff.get("plague_defense", 0))
	var ast_tech := int(tech_eff.get("asteroid_defense", 0))
	var nuc_tech := int(tech_eff.get("nuclear_defense", 0))
	var agi_tech := int(tech_eff.get("agi_defense", 0))
	var nan_tech := int(tech_eff.get("nanite_defense", 0))
	var cos_tech := int(tech_eff.get("cosmic_defense", 0))
	var defenses: Dictionary = {
		"predator_surge": int(tech_eff["predator_defense"]) + turn_bonus_predator_def,
		"zoonotic_plague": plague_tech,
		"antonine_plague": plague_tech,
		"black_death": plague_tech,
		"columbian_plague": plague_tech,
		"spanish_flu": plague_tech,
		"bioweapon": plague_tech,
		"mirror_plague": plague_tech,
		"near_asteroid": ast_tech,
		"chicxulub_impact": ast_tech,
		"relativistic_impactor": ast_tech + cos_tech,
		"nuclear_winter": nuc_tech,
		"cyber_blackout": agi_tech,
		"unaligned_agi": agi_tech,
		"grey_goo": nan_tech,
		"kessler_cascade": cos_tech + ast_tech,
		"false_vacuum": cos_tech,
		"dark_forest_grb": cos_tech,
	}
	var check_pred_syn := current_age <= 2
	for c in hex_map.tiles:
		var t: Dictionary = hex_map.tiles[c]
		var bid := String(t["building_id"])
		if bid.is_empty():
			continue
		var card := data.get_card(bid)
		if not _is_tile_staffed(t, card):
			continue
		var era_eff := HexMap.get_building_era_efficiency(int(card.get("age", 1)), current_age)
		for def_field in ["threat_defense", "defense_bonus", "defends"]:
			var td: Dictionary = card.get(def_field, {})
			for dk in td:
				var raw_d := int(td[dk]) * int(t["level"])
				var scaled_d := int(floor(float(raw_d) * era_eff))
				if era_eff < 1.0 and raw_d > 0 and scaled_d == 0:
					scaled_d = 1
				defenses[dk] = int(defenses.get(dk, 0)) + scaled_d
		if check_pred_syn and era_eff >= 1.0:
			var syn := hex_map.get_adjacency_synergies(c, bid, data)
			if int(syn.get("predator_def", 0)) > 0:
				defenses["predator_surge"] = int(defenses.get("predator_surge", 0)) + int(syn["predator_def"])

	var reg_eff := get_region_trait_effects()
	var era_sys: Dictionary = era_sys_override if not era_sys_override.is_empty() else get_era_systems_status()
	var doc_mods := soul.get_doctrine_modifiers()
	return {
		"food": int(resources["food"]),
		"materials": int(resources["materials"]),
		"warmth": int(resources["warmth"]),
		"climate_heat": climate_heat,
		"compute": int(era_sys["compute"]),
		"ai_alignment": int(era_sys["ai_alignment"]),
		"power_gen": int(era_sys["power_gen"]),
		"power_demand": int(era_sys["power_demand"]),
		"total_tokens": population.get_total_tokens(),
		"cohort_scale": population.cohort_scale,
		"built_biomes": hex_map.get_distinct_built_biomes(),
		"discovered_techs": tech_tree.discovered,
		"defenses": defenses,
		"cold_resistance": float(tech_eff["cold_resistance"]) + (0.30 if int(mods["cold_adaptation"]) > 0 else 0.0) + float(reg_eff.get("cold_resistance", 0.0)),
		"disaster_resistance": float(tech_eff["disaster_resistance"]) + (0.25 if int(mods["physical_fortitude"]) > 0 else 0.0) + float(mods.get("disaster_resistance", 0.0)) + float(doc_mods["disaster_resistance"]),
		"bio_resistance": float(mods["bio_resistance"]),
	}


func get_projected_threat_context() -> Dictionary:
	var mods := genome.get_modifiers()
	var tech_eff := tech_tree.get_aggregate_effects()
	var proj := get_projected_yields()
	var ctx := _build_threat_context(mods, tech_eff, proj.get("era_systems", {}))
	ctx["warmth"] = maxi(0, int(proj["warmth"]) + (2 if int(mods["cold_adaptation"]) > 0 else 0) + turn_bonus_warmth)
	ctx["food"] = maxi(0, int(resources["food"]) + int(proj["food"]) - int(proj["food_upkeep"]) - int(proj.get("cataclysm_food_drain", 0)))
	ctx["materials"] = maxi(0, int(resources["materials"]) + int(proj["materials"]) - int(proj.get("cataclysm_mat_drain", 0)))
	return ctx


func get_threat_relevant_hexes(threat_inst: Dictionary) -> Dictionary:
	var hexes: Dictionary = {} # Vector2i -> "helper" | "unstaffed_helper" | "hazard"
	var active_helpers := 0
	var unstaffed_helpers := 0
	var hazards := 0
	if threat_inst.is_empty():
		return {"hexes": hexes, "active_helpers": 0, "unstaffed_helpers": 0, "hazards": 0, "summary": ""}

	var tid := String(threat_inst.get("id", ""))
	var thresh: Dictionary = threat_inst.get("threshold", {})
	var ttype := "resource" if tid == "starvation_cascade" else String(thresh.get("type", ""))
	var tkey := "food" if tid == "starvation_cascade" else String(thresh.get("key", ""))

	for c in hex_map.tiles:
		var t: Dictionary = hex_map.tiles[c]
		var bid := String(t.get("building_id", ""))
		if bid.is_empty():
			continue
		var card := data.get_card(bid)
		if card.is_empty():
			continue
		var staffed := _is_tile_staffed(t, card)
		var is_helper := false
		var is_hazard := false
		var yields: Dictionary = card.get("yields", {})

		if ttype == "resource":
			if int(yields.get(tkey, 0)) > 0:
				is_helper = true
			if tkey == "warmth" and (int(card.get("warmth_bonus", 0)) > 0 or int(card.get("warmth_passive", 0)) > 0):
				is_helper = true
		elif ttype == "defense":
			for df in ["threat_defense", "defense_bonus", "defends"]:
				var td: Dictionary = card.get(df, {})
				if int(td.get(tkey, 0)) > 0:
					is_helper = true
					break
			if not is_helper and tkey == "predator_surge":
				var syn := hex_map.get_adjacency_synergies(c, bid, data)
				if int(syn.get("predator_def", 0)) > 0:
					is_helper = true
		elif ttype == "climate_max":
			var ch_val := int(card.get("carbon_per_turn", 0))
			if ch_val < 0:
				is_helper = true
			elif ch_val > 0 and staffed:
				is_hazard = true
			else:
				for df in ["threat_defense", "defense_bonus", "defends"]:
					var td2: Dictionary = card.get(df, {})
					if int(td2.get("climate_tipping", 0)) > 0 or int(td2.get("coal_smog", 0)) > 0 or int(td2.get("ozone_collapse", 0)) > 0:
						is_helper = true
						break
		elif ttype == "ai_aligned":
			var a_val := int(card.get("alignment_output", 0))
			var c_val := int(card.get("compute_output", 0))
			if a_val > 0:
				is_helper = true
			elif c_val > 0 and a_val <= 0 and staffed:
				is_hazard = true
		elif ttype == "population":
			if int(card.get("housing", card.get("housing_cap", 0))) > 0 or int(yields.get("food", 0)) > 0:
				is_helper = true
		elif ttype == "biome_diversity":
			is_helper = true
		elif ttype == "tech":
			if int(yields.get("insight", 0)) > 0:
				is_helper = true

		if is_hazard:
			hexes[c] = "hazard"
			hazards += 1
		elif is_helper:
			if staffed:
				hexes[c] = "helper"
				active_helpers += 1
			else:
				hexes[c] = "unstaffed_helper"
				unstaffed_helpers += 1

	var parts: Array[String] = []
	if active_helpers > 0:
		parts.append("%d active counter-structure%s" % [active_helpers, "" if active_helpers == 1 else "s"])
	if unstaffed_helpers > 0:
		parts.append("%d UNSTAFFED counter%s (staff now!)" % [unstaffed_helpers, "" if unstaffed_helpers == 1 else "s"])
	if hazards > 0:
		parts.append("%d hazard tile%s worsening threat" % [hazards, "" if hazards == 1 else "s"])
	var summary := ("Map Scan: " + " · ".join(parts)) if not parts.is_empty() else "Map Scan: No built counter-structures on the map yet."
	return {
		"hexes": hexes,
		"active_helpers": active_helpers,
		"unstaffed_helpers": unstaffed_helpers,
		"hazards": hazards,
		"summary": summary,
	}


func get_era_system_relevant_hexes(system_key: String) -> Dictionary:
	## Scans the 3D Diorama or Planet Earth Globe for tiles driving an Era System (Cohesion, Trade, Power, CO2, AI, Megaprojects).
	var hexes: Dictionary = {}
	var active_helpers := 0
	var unstaffed_helpers := 0
	var hazards := 0
	var era_sys := get_era_systems_status()
	const CIVIC_COHESION_CARDS := [
		"ziggurat_temple", "grand_amphitheater", "civic_bathhouse", "great_library",
		"cathedral_university", "plague_sanctuary", "royal_infirmary", "guildhall",
		"printing_house", "royal_academy", "elder_hall", "storyteller_circle",
		"clay_archive", "central_bank", "observatory", "botanical_gardens", "agora_forum",
	]
	var labels := {
		"cohesion": "Civic Cohesion",
		"trade": "Maritime Trade Network",
		"power": "Electrical Power Grid",
		"climate": "Planetary Climate Heat",
		"ai": "Global Compute & AI Alignment",
		"megaprojects": "Post-Human Megaprojects",
	}
	var sys_label := String(labels.get(system_key, "Era System"))

	for c in hex_map.tiles:
		var t: Dictionary = hex_map.tiles[c]
		var bid := String(t.get("building_id", ""))
		if bid.is_empty():
			continue
		var card := data.get_card(bid)
		if card.is_empty():
			continue
		var staffed := _is_tile_staffed(t, card)
		var is_helper := false
		var is_hazard := false

		match system_key:
			"cohesion":
				if card.has("cohesion_output") or (bid in CIVIC_COHESION_CARDS) or float(card.get("mortality_reduction", 0.0)) > 0.0 or float(card.get("genius_chance_bonus", 0.0)) > 0.0:
					is_helper = true
			"trade":
				if bool(card.get("trade_node", false)):
					is_helper = true
			"power":
				if int(card.get("power_output", 0)) > 0:
					is_helper = true
				elif int(card.get("power_demand", 0)) > 0 and staffed:
					if not bool(era_sys.get("grid_powered", true)):
						is_hazard = true
					else:
						is_helper = true
			"climate":
				var c_val := int(card.get("carbon_per_turn", 0))
				if c_val < 0:
					is_helper = true
				elif c_val > 0 and staffed:
					is_hazard = true
			"ai":
				var a_val := int(card.get("alignment_output", 0))
				var c_val2 := int(card.get("compute_output", 0))
				if a_val > 0:
					is_helper = true
				elif c_val2 > 0 and a_val <= 0 and staffed:
					if not bool(era_sys.get("ai_aligned", true)):
						is_hazard = true
					else:
						is_helper = true
			"megaprojects":
				if not String(card.get("megaproject_id", "")).is_empty():
					is_helper = true

		if is_hazard:
			hexes[c] = "hazard"
			hazards += 1
		elif is_helper:
			if staffed:
				hexes[c] = "helper"
				active_helpers += 1
			else:
				hexes[c] = "unstaffed_helper"
				unstaffed_helpers += 1

	var parts: Array[String] = []
	if active_helpers > 0:
		parts.append("%d active" % active_helpers)
	if unstaffed_helpers > 0:
		parts.append("%d unstaffed" % unstaffed_helpers)
	if hazards > 0:
		parts.append("%d straining/emitting" % hazards)
	var summary := ("%s Scan: " % sys_label + " · ".join(parts)) if not parts.is_empty() else ("%s Scan: No matching structures built yet." % sys_label)
	return {
		"hexes": hexes,
		"active_helpers": active_helpers,
		"unstaffed_helpers": unstaffed_helpers,
		"hazards": hazards,
		"label": sys_label,
		"summary": summary,
	}


func get_draw_pile_forecast() -> Dictionary:
	## Computes Next-Dawn hand draw preview, pile composition, and exact hypergeometric probability of drawing an AT-RISK Threat Counter!
	var next_draw := mini(get_turn_draw_count(), get_max_hand_size())
	var pool: Array[String] = []
	var will_reshuffle := false
	for cid in deck.draw_pile:
		pool.append(String(cid))
	if pool.size() < next_draw and not deck.discard_pile.is_empty():
		will_reshuffle = true
		for cid in deck.discard_pile:
			pool.append(String(cid))
	var pool_n := pool.size()
	var structures := 0
	var actions := 0
	var relics := 0
	var outdated := 0
	var burdens := 0
	var counter_cards := 0
	var proj_ctx := get_projected_threat_context()

	for cid in pool:
		var card := data.get_card(cid)
		if card.is_empty():
			continue
		var ctype := String(card.get("type", "STRUCTURE"))
		var cage := int(card.get("age", 1))
		if ctype == "BURDEN":
			burdens += 1
		elif ctype == "RELIC":
			relics += 1
		elif ctype == "STRUCTURE":
			structures += 1
		else:
			actions += 1
		if ctype != "RELIC" and ctype != "BURDEN" and cage < current_age:
			outdated += 1
		if not get_card_threat_counter_tags(card, proj_ctx).is_empty():
			counter_cards += 1

	var draw_k := mini(next_draw, pool_n)
	var counter_pct := 0
	if counter_cards > 0 and draw_k > 0 and pool_n > 0:
		if counter_cards >= pool_n or draw_k > (pool_n - counter_cards):
			counter_pct = 100
		else:
			# P(at least 1 counter) = 1 - C(N - M, k) / C(N, k)
			var p_miss := 1.0
			for i in range(draw_k):
				p_miss *= float(pool_n - counter_cards - i) / float(pool_n - i)
			counter_pct = clampi(int(round((1.0 - p_miss) * 100.0)), 1, 100)

	return {
		"next_draw": next_draw,
		"max_hand": get_max_hand_size(),
		"draw_pile_size": deck.draw_pile.size(),
		"pool_size": pool_n,
		"will_reshuffle": will_reshuffle,
		"structures": structures,
		"actions": actions,
		"relics": relics,
		"outdated": outdated,
		"burdens": burdens,
		"counter_cards": counter_cards,
		"counter_draw_pct": counter_pct,
	}


func get_building_evolutions(building_id: String) -> Array[Dictionary]:
	## Returns any later-Age structures whose evolves_from list includes building_id (sorted by Age).
	var out: Array[Dictionary] = []
	if building_id.is_empty():
		return out
	for c in data.cards:
		var ev_raw: Variant = c.get("evolves_from", "")
		var matches := (ev_raw is String and String(ev_raw) == building_id) or (ev_raw is Array and building_id in (ev_raw as Array))
		if matches:
			var req_tech := String(c.get("requires_tech", ""))
			var ev_age := int(c.get("age", 1))
			var unlocked: bool = (ev_age <= current_age) and (req_tech.is_empty() or tech_tree.is_discovered(req_tech))
			out.append({
				"id": String(c.get("id", "")),
				"name": String(c.get("name", "")),
				"age": ev_age,
				"unlocked": unlocked,
			})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["age"]) < int(b["age"])
	)
	return out


func get_decommission_refund(coord: Vector2i) -> Dictionary:
	if not hex_map.has_tile(coord):
		return {"ok": false, "reason": "Invalid hex"}
	var t := hex_map.get_tile(coord)
	var bid := String(t.get("building_id", ""))
	if bid.is_empty():
		return {"ok": false, "reason": "No structure on tile"}
	var card := data.get_card(bid)
	if card.is_empty():
		return {"ok": false, "reason": "Unknown structure"}
	if not String(card.get("megaproject_id", "")).is_empty():
		return {"ok": false, "reason": "Post-Human Megaprojects cannot be dismantled!", "is_megaproject": true}
	var lvl := maxi(1, int(t.get("level", 1)))
	var rcost: Dictionary = card.get("resource_cost", {})
	var base_mat := int(rcost.get("materials", 0))
	var mat_refund := maxi(2 * lvl, int(ceil(float(base_mat) * 0.35)) * lvl)
	var is_polluter := int(card.get("carbon_per_turn", 0)) > 0
	return {
		"ok": true,
		"card_id": bid,
		"card_name": String(card.get("name", bid)),
		"level": lvl,
		"materials": mat_refund,
		"is_polluter": is_polluter,
		"is_megaproject": false,
	}


func decommission_tile(coord: Vector2i) -> Dictionary:
	## Permanently dismantles a built structure for 0 AP, safely freeing all staffed workers and salvaging Materials!
	if not run_active or in_shop_phase or awaiting_reformation:
		return {"ok": false, "reason": "Cannot salvage structures during Shop or Reformation"}
	var info := get_decommission_refund(coord)
	if not bool(info.get("ok", false)):
		return info
	var t := hex_map.get_tile(coord)
	var freed_n := int(t.get("staffed_normals", 0))
	var freed_s := int(t.get("staffed_specialists", 0))
	t["building_id"] = ""
	t["level"] = 0
	t["staffed_normals"] = 0
	t["staffed_specialists"] = 0
	hex_map.invalidate_irrigation_cache()
	var mat_gain := int(info["materials"])
	resources["materials"] = int(resources.get("materials", 0)) + mat_gain
	var cname := String(info["card_name"])
	var extra_note := ""
	if bool(info.get("is_polluter", false)):
		if climate_heat > 0:
			climate_heat = maxi(0, climate_heat - 1)
			extra_note = " · -1 CO2 Heat"
		soul.shift(1, 0, 0, "Decommissioned " + cname, turn_number, current_age)
		extra_note += " · +1 Earth Stewards"
	var prof := get_era_resource_profile()
	var freed_tot := freed_n + freed_s
	var worker_txt := (" (freed %s)" % population.format_units(freed_tot)) if freed_tot > 0 else ""
	_log("Salvaged %s Lv%d -> +%d %s%s%s" % [cname, int(info["level"]), mat_gain, String(prof["mat_short"]), worker_txt, extra_note], "info")
	harvest_popup.emit(coord, "+%d %s (Salvaged)" % [mat_gain, String(prof["mat_short"])], Color(0.96, 0.80, 0.44))
	mark_run_dirty()
	state_changed.emit()
	return {
		"ok": true,
		"materials": mat_gain,
		"freed_workers": freed_tot,
		"card_name": cname,
		"cooled": bool(info.get("is_polluter", false)),
	}


func does_card_counter_threat(card: Dictionary, inst: Dictionary, include_generic_delay: bool = true) -> bool:
	## Canonical check: returns true if `card` directly counters or neutralizes `inst` (an Extinction Horizon threat).
	if card.is_empty() or inst.is_empty():
		return false
	if String(card.get("type", "")) == "BURDEN":
		return false
	var yields: Dictionary = card.get("yields", {})
	var eff: Dictionary = card.get("effect", card.get("effects", {}))
	var c_targets: Array = card.get("counter_targets", [])
	var warmth_ok := is_warmth_relevant()

	var tid := String(inst.get("id", ""))
	if tid in c_targets:
		return true

	var thresh: Dictionary = inst.get("threshold", {})
	var ttype := "resource" if tid == "starvation_cascade" else String(thresh.get("type", ""))
	var tkey := "food" if tid == "starvation_cascade" else String(thresh.get("key", ""))

	if ttype == "defense":
		for df in ["threat_defense", "defense_bonus", "defends"]:
			var td: Dictionary = card.get(df, {})
			if int(td.get(tkey, 0)) > 0 or int(td.get(tid, 0)) > 0:
				return true
	elif ttype == "resource":
		if tkey == "warmth":
			if warmth_ok and (int(yields.get("warmth", 0)) > 0 or int(card.get("warmth_bonus", 0)) > 0 or int(card.get("warmth_passive", 0)) > 0 or int(eff.get("turn_warmth", 0)) > 0 or int(eff.get("warmth", 0)) > 0):
				return true
		elif tkey == "food":
			if int(yields.get("food", 0)) > 0 or int(eff.get("food", 0)) > 0:
				return true
		elif tkey == "materials":
			if int(yields.get("materials", 0)) > 0 or int(eff.get("materials", 0)) > 0:
				return true
	elif ttype == "climate_max":
		if int(card.get("carbon_per_turn", 0)) < 0 or int(eff.get("climate_cool", 0)) > 0:
			return true
		for df in ["threat_defense", "defense_bonus", "defends"]:
			var td2: Dictionary = card.get(df, {})
			if int(td2.get("climate_tipping", 0)) > 0 or int(td2.get("coal_smog", 0)) > 0 or int(td2.get("ozone_collapse", 0)) > 0:
				return true
	elif ttype == "ai_aligned":
		if int(card.get("alignment_output", 0)) > 0 or int(eff.get("alignment_boost", 0)) > 0:
			return true
	elif ttype == "population":
		if int(card.get("housing", card.get("housing_cap", 0))) > 0 or int(yields.get("food", 0)) > 0 or int(eff.get("spawn_normal", 0)) > 0:
			return true

	if include_generic_delay and int(eff.get("delay_all_threats", 0)) > 0:
		return true
	return false


func get_card_threat_counter_tags(card: Dictionary, proj_ctx_override: Dictionary = {}) -> Array[String]:
	## Returns names of visible, currently AT-RISK or ACTIVE Horizon Threats that `card` directly helps counter!
	var matched: Array[String] = []
	if card.is_empty() or horizon == null:
		return matched
	if String(card.get("type", "")) == "BURDEN":
		return matched

	var ctx: Dictionary = proj_ctx_override if not proj_ctx_override.is_empty() else get_projected_threat_context()
	var clarity := get_horizon_clarity()
	var eff: Dictionary = card.get("effect", card.get("effects", {}))
	var generic_matched: Array[String] = []
	var has_delay_all := int(eff.get("delay_all_threats", 0)) > 0

	for inst in horizon.active_threats:
		var disp := horizon.get_display_window(inst, clarity)
		if bool(disp.get("hidden", false)):
			continue
		var is_active := bool(inst.get("active", false))
		var st := horizon.get_threshold_status(inst, ctx)
		var at_risk := is_active or (bool(st.get("has_check", false)) and not bool(st.get("passed", true)))
		if not at_risk:
			continue

		var tid := String(inst.get("id", ""))
		var tname := String(inst.get("name", tid))
		if does_card_counter_threat(card, inst, false):
			if not (tname in matched):
				matched.append(tname)
		elif has_delay_all:
			if not (tname in generic_matched):
				generic_matched.append(tname)

	for gn in generic_matched:
		if not (gn in matched):
			matched.append(gn)

	return matched


func get_deck_health_summary() -> Dictionary:
	## Computes live deck era modernity & per-card ownership counts for Shop, DeckModal, and Reformation.
	var all_cards := deck.get_all_deck_cards()
	var total := all_cards.size()
	var modern := 0
	var outdated := 0
	var burdens := 0
	var counts: Dictionary = {}
	for cid in all_cards:
		counts[cid] = int(counts.get(cid, 0)) + 1
		var c := data.get_card(cid)
		var ctype := String(c.get("type", ""))
		if ctype == "BURDEN":
			burdens += 1
		elif ctype == "STRUCTURE" and int(c.get("age", 1)) <= current_age - 2:
			outdated += 1
		else:
			modern += 1
	var health_pct := int(round((float(modern) / float(maxi(1, total))) * 100.0))
	return {
		"total": total,
		"modern": modern,
		"outdated": outdated,
		"burdens": burdens,
		"health_pct": health_pct,
		"counts": counts,
	}


func get_card_map_synergy_info(card: Dictionary, built_counts_override: Dictionary = {}) -> Dictionary:
	## Detects whether a Structure card evolves a building currently on the map OR has Hex Adjacency Synergies with built structures!
	var built_counts: Dictionary = built_counts_override
	if built_counts.is_empty():
		built_counts = {}
		for c in hex_map.tiles:
			var bid := String(hex_map.tiles[c].get("building_id", ""))
			if not bid.is_empty():
				built_counts[bid] = int(built_counts.get(bid, 0)) + 1
	var out := {
		"built_counts": built_counts,
		"evolves_from_id": "",
		"evolves_from_name": "",
		"evolves_built_count": 0,
		"synergies": [],
	}
	if card.is_empty() or String(card.get("type", "")) != "STRUCTURE":
		return out
	var cid := String(card.get("id", ""))
	var ev_from := String(card.get("evolves_from", ""))
	if not ev_from.is_empty():
		out["evolves_from_id"] = ev_from
		out["evolves_from_name"] = String(data.get_card(ev_from).get("name", ev_from))
		out["evolves_built_count"] = int(built_counts.get(ev_from, 0))
	var syns: Array = []
	for built_id in built_counts:
		var bid_s := String(built_id)
		var bname := String(data.get_card(bid_s).get("name", bid_s))
		var bcnt := int(built_counts[built_id])
		var s_self := HexMap._evaluate_pair_synergy(cid, bid_s)
		if not s_self.is_empty():
			syns.append({"partner_id": bid_s, "partner_name": bname, "built_count": bcnt, "text": String(s_self["text"]), "direction": "self"})
		var s_grant := HexMap._evaluate_pair_synergy(bid_s, cid)
		if not s_grant.is_empty():
			syns.append({"partner_id": bid_s, "partner_name": bname, "built_count": bcnt, "text": "%s to %s" % [String(s_grant["text"]), bname], "direction": "grants"})
	out["synergies"] = syns
	return out


func get_assignable_idle_worker_count() -> int:
	if not run_active or in_shop_phase or awaiting_reformation:
		return 0
	var idle_n := population.get_idle_normals(hex_map)
	var idle_s := population.get_idle_specialists(hex_map)
	if idle_n <= 0 and idle_s <= 0:
		return 0
	var open_normal_slots := 0
	var open_spec_slots := 0
	for c in hex_map.tiles:
		var t: Dictionary = hex_map.tiles[c]
		var bid := String(t.get("building_id", ""))
		if bid.is_empty():
			continue
		var card := data.get_card(bid)
		var max_slots := population.get_max_slots_for_tile(t, card)
		var cur_slots := int(t.get("staffed_normals", 0)) + int(t.get("staffed_specialists", 0))
		var open_here := maxi(0, max_slots - cur_slots)
		if open_here <= 0:
			continue
		if String(card.get("slot_type", "normal")) == "specialist":
			open_spec_slots += open_here
		else:
			open_normal_slots += open_here
	return mini(idle_n, open_normal_slots) + mini(idle_s, open_spec_slots)


func get_hand_upgrades_for_tile(coord: Vector2i) -> Array[Dictionary]:
	## Returns deduplicated in-hand Structure cards that can Evolve or Level-Up (stack) onto coord.
	var out: Array[Dictionary] = []
	if not run_active or in_shop_phase or awaiting_reformation or not hex_map.has_tile(coord):
		return out
	var tile := hex_map.get_tile(coord)
	if String(tile.get("building_id", "")).is_empty():
		return out
	var seen: Dictionary = {}
	for hi in range(deck.hand.size()):
		var cid := deck.hand[hi]
		if seen.has(cid):
			continue
		var card := data.get_card(cid)
		if String(card.get("type", "")) != "STRUCTURE":
			continue
		var pchk := hex_map.can_place_structure(coord, card, tech_tree.discovered, data)
		if not bool(pchk.get("ok", false)):
			continue
		var mode := String(pchk.get("mode", ""))
		if mode != "evolve" and mode != "stack":
			continue
		seen[cid] = true
		var play_chk := can_play_card(hi, coord)
		var refund_ratio := float(play_chk.get("refund_ratio", 0.50 if mode == "evolve" else 0.0))
		if not bool(play_chk.get("ok", false)):
			# Mirror play_card build discount even when AP/resources are short so tooltip shows exact cost
			var tech_eff := tech_tree.get_aggregate_effects()
			var doc_mods := soul.get_doctrine_modifiers()
			var g_auras := population.get_living_genius_auras()
			var build_disc := clampf(float(tech_eff.get("build_cost_discount", 0.0)) + float(doc_mods["build_cost_discount"]) + float(g_auras["build_cost_discount"]), 0.0, 0.50)
			var base_ref := 0.50 if mode == "evolve" else 0.0
			refund_ratio = clampf(1.0 - (1.0 - base_ref) * (1.0 - build_disc), 0.0, 0.75)
		var eff_cost: Dictionary = {}
		var rcost: Dictionary = card.get("resource_cost", {})
		for rk in rcost:
			eff_cost[rk] = int(ceil(float(rcost[rk]) * (1.0 - refund_ratio)))
		out.append({
			"hand_index": hi,
			"card_id": cid,
			"name": String(card.get("name", cid)),
			"mode": mode,
			"ap_cost": int(card.get("ap_cost", 1)),
			"effective_cost": eff_cost,
			"can_play": bool(play_chk.get("ok", false)),
			"reason": String(play_chk.get("reason", "")),
			"target_level": mini(3, int(tile.get("level", 1)) + 1) if mode == "stack" else 1,
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if String(a["mode"]) != String(b["mode"]):
			return String(a["mode"]) == "evolve"
		return String(a["name"]) < String(b["name"])
	)
	return out


func get_end_turn_warnings() -> Array[String]:
	var warns: Array[String] = []
	if not run_active or in_shop_phase or awaiting_reformation:
		return warns
	if can_transcend_victory():
		warns.append("★ TRANSCEND REALITY! is ready — click the golden victory button to ascend!")
	elif can_advance_current_age():
		warns.append("Age %d Advancement is ready — click Advance Age before ending turn!" % (current_age + 1))
	if not population.geniuses.is_empty():
		var wall_ready := false
		for t in data.techs:
			if bool(tech_tree.can_spend_genius_on_wall(String(t["id"]), current_age).get("ok", false)):
				wall_ready = true
				break
		if wall_ready:
			var gc := population.geniuses.size()
			warns.append("%d Living Genius%s can shatter a Tech Breakthrough Wall (open Tech Tree [T]!)" % [gc, "" if gc == 1 else "es"])
	var assignable := get_assignable_idle_worker_count()
	if assignable > 0:
		warns.append("%d idle worker%s can still staff open building slots (click Auto-Staff!)" % [assignable, "" if assignable == 1 else "s"])
	if ap > 0:
		var proj_ctx := get_projected_threat_context()
		for inst in horizon.active_threats:
			if bool(inst.get("active", false)):
				continue
			if int(inst.get("true_eta", 99)) <= 1:
				var st := horizon.get_threshold_status(inst, proj_ctx)
				if bool(st.get("has_check", false)) and not bool(st.get("passed", true)):
					warns.append("%s strikes NEXT TURN (AT RISK: %s) with %d AP left!" % [String(inst.get("name", "Threat")), String(st.get("summary", "")), ap])
					break
	return warns


func _is_tile_staffed(tile: Dictionary, card: Dictionary) -> bool:
	var slots := population.get_max_slots_for_tile(tile, card)
	if slots <= 0:
		return true
	var filled := int(tile["staffed_normals"]) + int(tile["staffed_specialists"])
	return filled > 0


func _check_age_ready() -> void:
	if can_advance_current_age():
		age_transition_ready.emit(current_age + 1)


func _trigger_extinction(fatal_threat: Dictionary) -> Dictionary:
	run_active = false
	genome.run_in_progress = false
	save.active_run.clear()
	last_run_summary = RunScorer.score_and_commit_run(self, fatal_threat, save, steam)
	_log("EXTINCTION: %s" % String(fatal_threat.get("epitaph", "Humanity perished.")), "danger")
	run_ended.emit(last_run_summary)
	state_changed.emit()
	return last_run_summary


func _compute_total_genius_bonus(mods: Dictionary, tech_eff: Dictionary, doc_mods: Dictionary) -> float:
	var genius_bonus := float(mods["genius_chance_bonus"]) + float(tech_eff["genius_chance"]) + float(doc_mods["genius_chance"]) + (0.25 if golden_age_turns > 0 else 0.0)
	if bool(tech_eff.get("dependent_empowered", false)) and population.dependent_total > 0:
		genius_bonus += 0.20
	for c in hex_map.tiles:
		var t: Dictionary = hex_map.tiles[c]
		var bid := String(t["building_id"])
		if bid.is_empty():
			continue
		var card := data.get_card(bid)
		if _is_tile_staffed(t, card):
			var era_eff := HexMap.get_building_era_efficiency(int(card.get("age", 1)), current_age)
			genius_bonus += float(card.get("genius_chance_bonus", 0.0)) * era_eff
	return genius_bonus


func _get_needed_walled_discipline() -> String:
	var fallback := ""
	for t in data.techs:
		var tid := String(t["id"])
		if int(t.get("age", 1)) > current_age or tech_tree.is_discovered(tid):
			continue
		var st := tech_tree.can_research_status(tid, current_age)
		if bool(st.get("needs_genius", false)):
			var disc := String(t.get("discipline", ""))
			if bool(t.get("keystone", false)) and int(t.get("age", 1)) == current_age:
				return disc
			if fallback.is_empty():
				fallback = disc
	return fallback


func get_genius_emergence_info() -> Dictionary:
	var mods := genome.get_modifiers()
	var tech_eff := tech_tree.get_aggregate_effects()
	var doc_mods := soul.get_doctrine_modifiers()
	var g_bonus := _compute_total_genius_bonus(mods, tech_eff, doc_mods)
	var rate := population.get_genius_spark_rate(g_bonus, current_age)
	var at_cap := population.geniuses.size() >= 3
	var pct := clampi(int(round(population.genius_spark)), 0, 100)
	var turns_est := 0 if at_cap else maxi(1, int(ceil(maxf(1.0, 100.0 - population.genius_spark) / maxf(1.0, rate))))
	return {
		"spark": population.genius_spark,
		"pct": pct,
		"rate": rate,
		"rate_pct": int(round(rate)),
		"turns_est": turns_est,
		"at_cap": at_cap,
		"needed_discipline": _get_needed_walled_discipline(),
	}


func save_active_run() -> void:
	if not run_active:
		return
	var tiles_arr: Array = []
	for c in hex_map.tiles:
		var t: Dictionary = hex_map.tiles[c]
		tiles_arr.append({
			"q": int(c.x),
			"r": int(c.y),
			"biome": String(t["biome"]),
			"elevation": float(t["elevation"]),
			"has_river": bool(t.get("has_river", false)),
			"feature": String(t.get("feature", "")),
			"feature_claimed": bool(t.get("feature_claimed", false)),
			"building_id": String(t["building_id"]),
			"level": int(t["level"]),
			"staffed_normals": int(t["staffed_normals"]),
			"staffed_specialists": int(t["staffed_specialists"]),
			"staffed_genius_id": String(t.get("staffed_genius_id", "")),
			"is_capital": bool(t["is_capital"]),
			"frost": float(t["frost"]),
			"soil": int(t.get("soil", 3)),
			"damaged": bool(t.get("damaged", false)),
		})

	var river_edges_arr: Array = []
	for re in hex_map.river_edges:
		var a: Vector2i = re[0]
		var b: Vector2i = re[1]
		river_edges_arr.append([int(a.x), int(a.y), int(b.x), int(b.y)])

	var geniuses_arr: Array = []
	for g in population.geniuses:
		var ah: Vector2i = g.get("assigned_hex", Vector2i(999, 999))
		geniuses_arr.append({
			"id": String(g["id"]),
			"name": String(g["name"]),
			"discipline": String(g["discipline"]),
			"q": int(ah.x),
			"r": int(ah.y),
		})

	save.active_run = {
		"run_active": true,
		"awaiting_reformation": awaiting_reformation,
		"in_shop_phase": in_shop_phase,
		"turn_number": turn_number,
		"current_age": current_age,
		"ascension_tier": ascension_tier,
		"run_seed": run_seed,
		"run_seed_label": run_seed_label,
		"is_daily_run": is_daily_run,
		"rng_state_lo": int(rng.state & 0xFFFFFFFF),
		"rng_state_hi": int((rng.state >> 32) & 0xFFFFFFFF),
		"season_index": season_index,
		"climate_heat": climate_heat,
		"current_region_id": String(current_region.get("id", "")),
		"current_region_name": String(current_region.get("name", "Earth")),
		"resources": resources.duplicate(true),
		"ap": ap,
		"max_ap": max_ap,
		"turn_bonus_warmth": turn_bonus_warmth,
		"turn_bonus_predator_def": turn_bonus_predator_def,
		"turn_bonus_clarity": turn_bonus_clarity,
		"golden_age_meter": golden_age_meter,
		"golden_age_turns": golden_age_turns,
		"golden_ages_triggered": golden_ages_triggered,
		"bonus_ai_alignment": bonus_ai_alignment,
		"evo_leap_used_this_turn": _evo_leap_used_this_turn,
		"safeguard_delay_used_this_turn": _safeguard_delay_used_this_turn,
		"reformation_modernized": reformation_modernized,
		"last_dawn_summary": last_dawn_summary.duplicate(true),
		"active_dilemma": active_dilemma.duplicate(true),
		"seen_dilemmas": Array(seen_dilemmas),
		"next_dilemma_turn": next_dilemma_turn,
		"claimed_milestones": Array(claimed_milestones),
		"milestone_ep_earned": milestone_ep_earned,
		"danger_tiles_conquered": danger_tiles_conquered,
		"event_log": event_log.duplicate(true),
		"hex_map": {
			"radius": hex_map.radius,
			"is_globe": hex_map.is_globe,
			"globe_home_q": int(hex_map.globe_home_coord.x),
			"globe_home_r": int(hex_map.globe_home_coord.y),
			"region_id": hex_map.region_id,
			"origin_capital_name": hex_map.origin_capital_name,
			"origin_capital_bonuses": hex_map.origin_capital_bonuses.duplicate(true),
			"tiles": tiles_arr,
			"river_edges": river_edges_arr,
		},
		"population": {
			"normal_total": population.normal_total,
			"specialist_total": population.specialist_total,
			"dependent_total": population.dependent_total,
			"dependent_breakdown": population.get_dependent_breakdown(),
			"cohort_scale": population.cohort_scale,
			"peak_population_actual": population.peak_population_actual,
			"pop_bank": population.pop_bank,
			"genius_spark": population.genius_spark,
			"specialist_downgrades_this_run": population.specialist_downgrades_this_run,
			"genius_counter": population._genius_counter,
			"geniuses": geniuses_arr,
		},
		"deck": {
			"draw_pile": Array(deck.draw_pile),
			"hand": Array(deck.hand),
			"discard_pile": Array(deck.discard_pile),
			"exhaust_pile": Array(deck.exhaust_pile),
			"shop_offers": deck.shop_offers.duplicate(true),
			"reroll_cost": deck.reroll_cost,
			"prunes_this_age": deck.prunes_this_age,
			"hand_size_base": deck.hand_size_base,
			"max_hand_size": deck.max_hand_size,
			"reformation_choices": Array(deck.reformation_choices),
			"free_purges_remaining": deck.free_purges_remaining,
		},
		"tech_tree": {
			"discovered": tech_tree.discovered.duplicate(true),
			"progress": tech_tree.progress.duplicate(true),
			"active_tech_id": tech_tree.active_tech_id,
			"wall_progress": tech_tree.wall_progress.duplicate(true),
			"wall_contributors": tech_tree.wall_contributors.duplicate(true),
			"wall_eureka": tech_tree.wall_eureka.duplicate(true),
			"breakthrough_count": tech_tree.breakthrough_count,
			"eureka_count": tech_tree.eureka_count,
		},
		"horizon": {
			"risk_vectors": horizon.risk_vectors.duplicate(true),
			"active_threats": horizon.active_threats.duplicate(true),
			"recent_threat_cooldowns": horizon.recent_threat_cooldowns.duplicate(true),
			"crises_survived": horizon.crises_survived,
			"filters_averted": horizon.filters_averted,
			"threats_survived_this_age": horizon.threats_survived_this_age,
			"survived_threat_ids": horizon.survived_threat_ids.duplicate(),
			"starvation_turns": horizon.starvation_turns,
		},
		"soul": soul.serialize(),
	}
	save.save_to_disk()
	run_save_dirty = false


func restore_active_run() -> bool:
	if not save.has_active_run():
		return false
	var snap: Dictionary = save.active_run

	run_active = true
	victory_achieved = false
	genome.run_in_progress = true
	awaiting_reformation = bool(snap.get("awaiting_reformation", false))
	in_shop_phase = bool(snap.get("in_shop_phase", false))
	turn_number = int(snap.get("turn_number", 1))
	current_age = int(snap.get("current_age", 1))
	run_seed = int(snap.get("run_seed", 0))
	run_seed_label = String(snap.get("run_seed_label", "#%d" % run_seed if run_seed > 0 else ""))
	is_daily_run = bool(snap.get("is_daily_run", false))
	if run_seed > 0:
		rng.seed = run_seed
	if snap.has("rng_state_lo") and snap.has("rng_state_hi"):
		var lo: int = int(snap["rng_state_lo"]) & 0xFFFFFFFF
		var hi: int = int(snap["rng_state_hi"]) & 0xFFFFFFFF
		rng.state = (hi << 32) | lo
	season_index = int(snap.get("season_index", 0)) % 4
	climate_heat = int(snap.get("climate_heat", 0))
	var reg_id := String(snap.get("current_region_id", ""))
	current_region = data.get_region(reg_id)
	if current_region.is_empty() and not data.regions.is_empty():
		current_region = data.regions[0]

	var res_raw: Dictionary = snap.get("resources", {})
	resources = {
		"food": int(res_raw.get("food", 5)),
		"materials": int(res_raw.get("materials", 4)),
		"insight": int(res_raw.get("insight", 0)),
		"warmth": int(res_raw.get("warmth", 0)),
	}
	ap = int(snap.get("ap", 3))
	max_ap = int(snap.get("max_ap", 3))
	turn_bonus_warmth = int(snap.get("turn_bonus_warmth", 0))
	turn_bonus_predator_def = int(snap.get("turn_bonus_predator_def", 0))
	turn_bonus_clarity = float(snap.get("turn_bonus_clarity", 0.0))
	golden_age_meter = int(snap.get("golden_age_meter", 0))
	golden_age_turns = int(snap.get("golden_age_turns", 0))
	golden_ages_triggered = int(snap.get("golden_ages_triggered", 0))
	bonus_ai_alignment = int(snap.get("bonus_ai_alignment", 0))
	_evo_leap_used_this_turn = bool(snap.get("evo_leap_used_this_turn", false))
	_safeguard_delay_used_this_turn = bool(snap.get("safeguard_delay_used_this_turn", false))
	reformation_modernized = bool(snap.get("reformation_modernized", false))
	last_dawn_summary = snap.get("last_dawn_summary", {}).duplicate(true)
	active_dilemma = snap.get("active_dilemma", {}).duplicate(true)
	seen_dilemmas = _to_string_array(snap.get("seen_dilemmas", []))
	next_dilemma_turn = int(snap.get("next_dilemma_turn", 3))
	claimed_milestones = _to_string_array(snap.get("claimed_milestones", []))
	milestone_ep_earned = int(snap.get("milestone_ep_earned", 0))
	danger_tiles_conquered = int(snap.get("danger_tiles_conquered", 0))
	event_log = snap.get("event_log", []).duplicate(true)
	last_run_summary.clear()
	soul.deserialize(snap.get("soul", {}))

	# Restore HexMap (reconstructing exact G(3,0) globe geometry when is_globe is true!)
	var hm: Dictionary = snap.get("hex_map", {})
	hex_map.radius = int(hm.get("radius", 2))
	hex_map.is_globe = bool(hm.get("is_globe", false))
	hex_map.globe_home_coord = Vector2i(int(hm.get("globe_home_q", 0)), int(hm.get("globe_home_r", 0)))
	if hex_map.is_globe:
		hex_map.init_globe_geometry()
	else:
		hex_map.globe_neighbors.clear()
		hex_map.globe_normals.clear()
		hex_map.globe_corners_unit.clear()
	hex_map.region_id = String(hm.get("region_id", reg_id))
	hex_map.origin_capital_name = String(hm.get("origin_capital_name", "Cradle Hearth"))
	var ocb_raw: Dictionary = hm.get("origin_capital_bonuses", {})
	hex_map.origin_capital_bonuses = {
		"food": int(ocb_raw.get("food", 0)),
		"materials": int(ocb_raw.get("materials", 0)),
		"insight": int(ocb_raw.get("insight", 0)),
		"warmth": int(ocb_raw.get("warmth", 0)),
	}
	hex_map.tiles.clear()
	hex_map.river_edges.clear()
	hex_map._river_edge_keys.clear()
	for td in hm.get("tiles", []):
		var coord := Vector2i(int(td["q"]), int(td["r"]))
		var b_str := String(td["biome"])
		hex_map.tiles[coord] = {
			"coord": coord,
			"biome": b_str,
			"elevation": float(td["elevation"]),
			"has_river": bool(td.get("has_river", false)),
			"feature": String(td.get("feature", "")),
			"feature_claimed": bool(td.get("feature_claimed", false)),
			"building_id": String(td.get("building_id", "")),
			"level": int(td.get("level", 0)),
			"staffed_normals": int(td.get("staffed_normals", 0)),
			"staffed_specialists": int(td.get("staffed_specialists", 0)),
			"staffed_genius_id": String(td.get("staffed_genius_id", "")),
			"is_capital": bool(td.get("is_capital", false)),
			"frost": float(td.get("frost", 0.0)),
			"soil": int(td.get("soil", 1 if b_str == "desert" else 3)),
			"damaged": bool(td.get("damaged", false)),
		}
	for re in hm.get("river_edges", []):
		if re is Array and re.size() >= 4:
			hex_map.register_river_edge(Vector2i(int(re[0]), int(re[1])), Vector2i(int(re[2]), int(re[3])))
	hex_map.invalidate_irrigation_cache()

	# Restore Population
	var pm: Dictionary = snap.get("population", {})
	population.normal_total = int(pm.get("normal_total", 2))
	population.specialist_total = int(pm.get("specialist_total", 0))
	population.dependent_total = int(pm.get("dependent_total", 0))
	population.dependent_breakdown = pm.get("dependent_breakdown", {}).duplicate(true)
	population.sync_dependent_breakdown()
	population.cohort_scale = int(pm.get("cohort_scale", 1))
	population.peak_population_actual = int(pm.get("peak_population_actual", 2))
	population.pop_bank = float(pm.get("pop_bank", 0.0))
	population.genius_spark = float(pm.get("genius_spark", 0.0))
	population.specialist_downgrades_this_run = int(pm.get("specialist_downgrades_this_run", 0))
	population._genius_counter = int(pm.get("genius_counter", 0))
	population.geniuses.clear()
	for gd in pm.get("geniuses", []):
		population.geniuses.append({
			"id": String(gd["id"]),
			"name": String(gd["name"]),
			"discipline": String(gd["discipline"]),
			"assigned_hex": Vector2i(int(gd.get("q", 999)), int(gd.get("r", 999))),
		})

	# Restore Deck
	var dm: Dictionary = snap.get("deck", {})
	deck.draw_pile = _to_string_array(dm.get("draw_pile", []))
	deck.hand = _to_string_array(dm.get("hand", []))
	deck.discard_pile = _to_string_array(dm.get("discard_pile", []))
	deck.exhaust_pile = _to_string_array(dm.get("exhaust_pile", []))
	deck.shop_offers = dm.get("shop_offers", []).duplicate(true)
	deck.reroll_cost = int(dm.get("reroll_cost", 2))
	deck.prunes_this_age = int(dm.get("prunes_this_age", 0))
	deck.hand_size_base = int(dm.get("hand_size_base", 3))
	deck.max_hand_size = int(dm.get("max_hand_size", DeckManager.BASE_MAX_HAND_SIZE + maxi(0, deck.hand_size_base - 3)))
	deck.reformation_choices = _to_string_array(dm.get("reformation_choices", []))
	deck.free_purges_remaining = int(dm.get("free_purges_remaining", 0))

	# Restore TechTree
	var tt: Dictionary = snap.get("tech_tree", {})
	tech_tree.discovered = tt.get("discovered", {}).duplicate(true)
	tech_tree.invalidate_effects_cache()
	tech_tree.progress = tt.get("progress", {}).duplicate(true)
	tech_tree.active_tech_id = String(tt.get("active_tech_id", ""))
	tech_tree.wall_progress = tt.get("wall_progress", {}).duplicate(true)
	tech_tree.wall_contributors = tt.get("wall_contributors", {}).duplicate(true)
	tech_tree.wall_eureka = tt.get("wall_eureka", {}).duplicate(true)
	tech_tree.breakthrough_count = int(tt.get("breakthrough_count", 0))
	tech_tree.eureka_count = int(tt.get("eureka_count", 0))

	# Restore ExtinctionHorizon
	var hz: Dictionary = snap.get("horizon", {})
	var rv_raw: Dictionary = hz.get("risk_vectors", {})
	horizon.risk_vectors = {
		"eco": int(rv_raw.get("eco", 0)),
		"bio": int(rv_raw.get("bio", 0)),
		"soc": int(rv_raw.get("soc", 0)),
		"hub": int(rv_raw.get("hub", 0)),
		"geo": int(rv_raw.get("geo", 0)),
		"cos": int(rv_raw.get("cos", 0)),
		"ai": int(rv_raw.get("ai", 0)),
	}
	horizon.active_threats = hz.get("active_threats", []).duplicate(true)
	horizon.recent_threat_cooldowns = hz.get("recent_threat_cooldowns", {}).duplicate(true)
	horizon.crises_survived = int(hz.get("crises_survived", 0))
	horizon.filters_averted = int(hz.get("filters_averted", 0))
	horizon.threats_survived_this_age = int(hz.get("threats_survived_this_age", 0))
	horizon.survived_threat_ids = hz.get("survived_threat_ids", []).duplicate()
	ascension_tier = clampi(int(snap.get("ascension_tier", 0)), 0, 3)
	horizon.ascension_tier = ascension_tier
	horizon.starvation_turns = int(hz.get("starvation_turns", 0))
	hex_map.update_frost_overlay(get_effective_frost_intensity())
	enforce_hand_limit("save restored")

	state_changed.emit()
	return true


func _to_string_array(raw: Array) -> Array[String]:
	var out: Array[String] = []
	for item in raw:
		out.append(String(item))
	return out


func _log(msg: String, severity: String = "info") -> void:
	event_log.append({"turn": turn_number, "text": msg, "severity": severity})
	if event_log.size() > 60:
		event_log.pop_front()
	log_added.emit(msg, severity)
