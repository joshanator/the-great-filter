extends Node

## Top-level entry point for The Great Filter (Milestone 1 — Ages 1–2 Vertical Slice).
## Owns ONE shared WorldEnvironment and cleanly switches environments, lights, cameras,
## and full-screen UIs between the Home Screen, 3D Earth Diorama, and 3D Human Genome Helix!

var data: DataLoader
var profile_mgr: ProfileManager
var save: SaveManager
var settings: SettingsManager
var steam: SteamBridge
var state: GameState

var shared_world_env: WorldEnvironment
var diorama_env: Environment
var cosmic_env: Environment

var diorama_world: DioramaWorld
var genome_helix: GenomeHelix3D
const SfxManagerScript := preload("res://src/audio/sfx_manager.gd")

var ui_layer: CanvasLayer
var sfx: Node
var home_screen: HomeScreen
var main_hud: MainHUD
var genome_ui: GenomeUI
var codex_modal: CodexModal
var settings_modal: SettingsModal


func _ready() -> void:
	data = DataLoader.new()
	if not data.load_all("res://data"):
		push_error("Failed to load game data catalogs!")
		return

	profile_mgr = ProfileManager.new()
	profile_mgr.load_index()
	var active_p := profile_mgr.get_active_profile()

	save = SaveManager.new(profile_mgr.get_save_path(String(active_p["id"])))
	save.load_save()
	settings = SettingsManager.new()
	settings.load_settings()
	steam = SteamBridge.new()
	steam.initialize()
	steam.sync_saved_achievements(save.steam_achievements)

	state = GameState.new(data, save, steam)

	sfx = SfxManagerScript.new()
	sfx.name = "SfxManager"
	add_child(sfx)

	_build_environments()

	# 3D Earth Hex Diorama Scene
	diorama_world = DioramaWorld.new()
	diorama_world.name = "DioramaWorld"
	add_child(diorama_world)
	diorama_world.bind_state(state)

	# 3D Interactive Human Genome Double Helix Scene
	genome_helix = GenomeHelix3D.new()
	genome_helix.name = "GenomeHelix3D"
	add_child(genome_helix)
	genome_helix.bind_genome(state.genome, data)

	# UI Layer
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	main_hud = MainHUD.new()
	main_hud.visible = false
	main_hud.sfx = sfx
	main_hud.settings = settings
	ui_layer.add_child(main_hud)
	main_hud.bind(state, diorama_world)

	genome_ui = GenomeUI.new()
	genome_ui.visible = false
	genome_ui.sfx = sfx
	ui_layer.add_child(genome_ui)
	genome_ui.bind(state.genome, data, save, genome_helix)

	home_screen = HomeScreen.new()
	home_screen.name = "HomeScreen"
	home_screen.sfx = sfx
	ui_layer.add_child(home_screen)
	home_screen.bind(profile_mgr, data, save)

	codex_modal = CodexModal.new()
	codex_modal.name = "CodexModal"
	codex_modal.sfx = sfx
	ui_layer.add_child(codex_modal)
	codex_modal.bind(data, save)

	settings_modal = SettingsModal.new()
	settings_modal.name = "SettingsModal"
	ui_layer.add_child(settings_modal)
	settings_modal.bind(settings, sfx)

	settings.settings_changed.connect(_apply_user_settings)
	_apply_user_settings()

	# Wire procedural SFX to key game simulation milestones & events
	state.tech_discovered.connect(func(_t: Dictionary, eureka: bool, _by: String): sfx.play("eureka" if eureka else "discover"))
	state.milestone_unlocked.connect(func(_title: String, _ep: int): sfx.play("milestone"))
	state.deck_reshuffled.connect(func(_cnt: int): sfx.play("card"))
	state.dilemma_triggered.connect(func(_d: Dictionary): sfx.play("dilemma", 0.02))
	state.vfx_event_triggered.connect(func(_c: Vector2i, kind: String):
		if kind == "defense_beam" or kind == "safeguard" or kind == "countermeasure":
			sfx.play("shield", 0.03)
	)
	state.tile_event_triggered.connect(func(_t: String, _m: String, sev: String): sfx.play("danger" if sev == "danger" else "eureka"))
	state.age_zoomed_out.connect(func(_a: int, _b: Dictionary): sfx.play("era"))
	state.dramatic_event_triggered.connect(func(kind: String, _t: String, _s: String):
		if kind == "golden_age":
			sfx.play("golden")
		elif kind == "transcendence":
			sfx.play("victory")
		elif kind == "filter_averted":
			sfx.play("eureka")
		elif kind == "cataclysm_erupted":
			sfx.play("danger")
			if diorama_world != null:
				diorama_world.add_camera_shake(0.45)
	)
	state.run_ended.connect(func(s: Dictionary): sfx.play("victory" if bool(s.get("victory", false)) else "danger"))

	# Wire transitions
	home_screen.continue_run_requested.connect(_continue_saved_run)
	home_screen.new_run_requested.connect(_start_fresh_run)
	home_screen.open_genome_requested.connect(_show_genome_screen)
	home_screen.open_codex_requested.connect(_open_codex)
	home_screen.open_settings_requested.connect(_open_settings)
	home_screen.profile_changed.connect(_on_profile_changed)
	home_screen.quit_requested.connect(func(): get_tree().quit())

	main_hud.open_genome_requested.connect(_show_genome_screen)
	main_hud.open_home_requested.connect(_show_home_screen)
	main_hud.open_codex_requested.connect(_open_codex)
	main_hud.open_settings_requested.connect(_open_settings)
	main_hud.rematch_run_requested.connect(_start_fresh_run)
	codex_modal.replay_seed_requested.connect(_start_fresh_run)
	main_hud.card_selected_for_preview.connect(diorama_world.set_preview_card)
	diorama_world.globe_mode_changed.connect(_on_globe_mode_changed)
	state.state_changed.connect(_update_era_atmosphere)

	genome_ui.next_run_requested.connect(_start_run_from_genome)
	genome_ui.return_to_game_requested.connect(_show_diorama_screen)
	genome_ui.open_home_requested.connect(_show_home_screen)
	genome_ui.open_codex_requested.connect(_open_codex)

	# Boot onto the atmospheric Home Screen & Profile Manager!
	_show_home_screen()


var _autosave_accum: float = 0.0


func _process(delta: float) -> void:
	if state != null and state.run_active and state.run_save_dirty:
		_autosave_accum += delta
		if _autosave_accum >= 1.5:
			_autosave_accum = 0.0
			state.save_active_run()
	else:
		_autosave_accum = 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if state != null and state.run_active and state.run_save_dirty:
			state.save_active_run()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_F1:
			if settings_modal != null:
				if settings_modal.visible:
					settings_modal.close()
				else:
					_open_settings()
				get_viewport().set_input_as_handled()
		elif ke.pressed and not ke.echo and ke.keycode == KEY_F11:
			if settings != null:
				settings.fullscreen = not settings.fullscreen
				settings.save_settings()
				if settings_modal != null and settings_modal.visible:
					settings_modal.refresh()
				get_viewport().set_input_as_handled()


func _apply_user_settings() -> void:
	if settings == null:
		return
	if sfx != null and sfx.has_method("apply_settings"):
		sfx.apply_settings(settings)
	if diorama_world != null:
		diorama_world.apply_settings(settings)
	if state != null:
		state.auto_staff_on_build = settings.auto_staff_on_build
	if main_hud != null and main_hud.has_method("sync_audio_button"):
		main_hud.sync_audio_button()
	if DisplayServer.get_name() != "headless":
		var want_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want_mode:
			DisplayServer.window_set_mode(want_mode)


func _open_settings() -> void:
	if settings_modal != null:
		settings_modal.open()


func _on_globe_mode_changed(_is_globe: bool) -> void:
	if diorama_world != null and diorama_world.visible:
		_apply_diorama_environment()


func _apply_diorama_environment() -> void:
	if shared_world_env == null:
		return
	_update_era_atmosphere()
	if state != null and state.hex_map != null and state.hex_map.is_globe:
		shared_world_env.environment = cosmic_env
	else:
		shared_world_env.environment = diorama_env


func _update_era_atmosphere() -> void:
	if state == null or diorama_env == null or cosmic_env == null:
		return
	var age := state.current_age
	var is_ga := state.golden_age_turns > 0
	var frost := state.get_effective_frost_intensity()
	var heat_t := clampf(float(state.climate_heat) / 10.0, 0.0, 1.0)

	# 1. Evolving Diorama Sky & Mood (Ages 1-8)
	var sky_mat := diorama_env.sky.sky_material as ProceduralSkyMaterial if diorama_env.sky != null else null
	if sky_mat != null:
		var top_col := Color(0.18, 0.28, 0.42)
		var hor_col := Color(0.64, 0.56, 0.48)
		var amb_col := Color(0.40, 0.43, 0.48)
		if age >= 2 and age <= 4:
			top_col = Color(0.12, 0.30, 0.52)
			hor_col = Color(0.55, 0.66, 0.72)
			amb_col = Color(0.38, 0.46, 0.54)
		elif age >= 5 and age <= 6:
			top_col = Color(0.14, 0.22, 0.40)
			hor_col = Color(0.64, 0.55, 0.46)
			amb_col = Color(0.40, 0.42, 0.48)
		elif age == 7:
			top_col = Color(0.15, 0.22, 0.34).lerp(Color(0.30, 0.22, 0.18), heat_t * 0.65)
			hor_col = Color(0.56, 0.56, 0.58).lerp(Color(0.70, 0.48, 0.32), heat_t * 0.75)
			amb_col = Color(0.38, 0.42, 0.46).lerp(Color(0.50, 0.38, 0.30), heat_t * 0.55)
		elif age >= 8:
			top_col = Color(0.07, 0.17, 0.36)
			hor_col = Color(0.44, 0.54, 0.68).lerp(Color(0.64, 0.46, 0.34), heat_t * 0.45)
			amb_col = Color(0.34, 0.42, 0.54)

		if frost >= 0.45:
			var ft := clampf((frost - 0.35) * 0.9, 0.0, 0.72)
			top_col = top_col.lerp(Color(0.16, 0.28, 0.42), ft)
			hor_col = hor_col.lerp(Color(0.66, 0.78, 0.88), ft)
			amb_col = amb_col.lerp(Color(0.44, 0.56, 0.68), ft)

		if is_ga:
			hor_col = hor_col.lerp(Color(0.88, 0.74, 0.42), 0.42)
			amb_col = amb_col.lerp(Color(0.56, 0.50, 0.36), 0.32)

		sky_mat.sky_top_color = top_col
		sky_mat.sky_horizon_color = hor_col
		sky_mat.ground_horizon_color = hor_col.darkened(0.10)
		diorama_env.ambient_light_color = amb_col
		diorama_env.glow_bloom = 0.14 if is_ga else 0.08
		diorama_env.tonemap_exposure = 0.96 if is_ga else 0.92

	# 2. Evolving Cosmic Backdrop (Ages 9-12 3D Planet Earth)
	var cos_bg := Color(0.016, 0.028, 0.064)
	if age == 11:
		cos_bg = Color(0.022, 0.020, 0.072)
	elif age >= 12:
		cos_bg = Color(0.028, 0.020, 0.086)
	if is_ga:
		cos_bg = cos_bg.lerp(Color(0.060, 0.046, 0.032), 0.38)
	cosmic_env.background_color = cos_bg
	cosmic_env.glow_bloom = 0.12 if (is_ga or age >= 12) else 0.08
	if diorama_world != null and diorama_world.visible:
		_sync_ambient_mood()


func _sync_ambient_mood() -> void:
	if sfx == null or not sfx.has_method("set_ambient_mood"):
		return
	if diorama_world != null and diorama_world.visible and state != null:
		if state.current_age >= 9:
			sfx.set_ambient_mood("orbital")
		elif state.current_age >= 7:
			sfx.set_ambient_mood("industrial")
		elif state.current_age >= 3:
			sfx.set_ambient_mood("classical")
		else:
			sfx.set_ambient_mood("dawn")
	else:
		sfx.set_ambient_mood("cosmic")


func _build_environments() -> void:
	shared_world_env = WorldEnvironment.new()
	shared_world_env.name = "SharedWorldEnvironment"
	add_child(shared_world_env)

	# 1. Warm Golden-Hour Diorama Sky (rich atmospheric contrast, ZERO washout!)
	diorama_env = Environment.new()
	diorama_env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.16, 0.27, 0.42)
	sky_mat.sky_horizon_color = Color(0.56, 0.58, 0.60)
	sky_mat.ground_bottom_color = Color(0.24, 0.30, 0.38)
	sky_mat.ground_horizon_color = Color(0.52, 0.55, 0.58)
	sky_mat.sun_curve = 0.08
	sky.sky_material = sky_mat
	diorama_env.sky = sky
	diorama_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	diorama_env.ambient_light_color = Color(0.38, 0.44, 0.52)
	diorama_env.ambient_light_energy = 0.42
	diorama_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	diorama_env.tonemap_exposure = 0.92
	diorama_env.glow_enabled = true
	diorama_env.glow_intensity = 0.35
	diorama_env.glow_bloom = 0.08
	diorama_env.glow_hdr_threshold = 1.15
	diorama_env.fog_enabled = false

	# 2. Deep Dark Cosmic Space for the 3D Planet Earth Globe, Genome Helix & Home Screen!
	cosmic_env = Environment.new()
	cosmic_env.background_mode = Environment.BG_COLOR
	cosmic_env.background_color = Color(0.018, 0.028, 0.062)
	cosmic_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cosmic_env.ambient_light_color = Color(0.24, 0.34, 0.50)
	cosmic_env.ambient_light_energy = 0.50
	cosmic_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	cosmic_env.tonemap_exposure = 1.00
	cosmic_env.glow_enabled = true
	cosmic_env.glow_intensity = 0.44
	cosmic_env.glow_bloom = 0.08
	cosmic_env.glow_hdr_threshold = 1.24


func _open_codex(tab: String = "archive") -> void:
	if codex_modal != null:
		codex_modal.open(tab)


func _show_home_screen() -> void:
	if codex_modal != null:
		codex_modal.close()
	# Persist active run cleanly before returning to Home!
	if state != null and state.run_active:
		state.save_active_run()
	shared_world_env.environment = cosmic_env
	diorama_world.set_active(false)
	genome_helix.set_active(true)
	genome_helix.refresh_node_states()
	main_hud.visible = false
	genome_ui.visible = false
	home_screen.visible = true
	home_screen.refresh()
	_sync_ambient_mood()


func _show_diorama_screen() -> void:
	if codex_modal != null:
		codex_modal.close()
	_apply_diorama_environment()
	genome_helix.set_active(false)
	diorama_world.set_active(true)
	home_screen.visible = false
	genome_ui.visible = false
	main_hud.visible = true
	main_hud.refresh()
	_sync_ambient_mood()


func _show_genome_screen() -> void:
	if codex_modal != null:
		codex_modal.close()
	if state != null and state.run_active:
		state.save_active_run()
	shared_world_env.environment = cosmic_env
	diorama_world.set_active(false)
	genome_helix.set_active(true)
	home_screen.visible = false
	main_hud.visible = false
	genome_ui.visible = true
	genome_ui.set_run_active(state.run_active)
	genome_helix.refresh_node_states()
	genome_ui.refresh()
	_sync_ambient_mood()


func _on_profile_changed(profile_id: String) -> void:
	save.switch_path(profile_mgr.get_save_path(profile_id))
	steam.sync_saved_achievements(save.steam_achievements)
	state.run_active = false
	state.genome.run_in_progress = false
	genome_helix.refresh_node_states()
	genome_ui.refresh()
	home_screen.refresh()
	if codex_modal != null and codex_modal.visible:
		codex_modal.refresh()


func _continue_saved_run() -> void:
	if state.restore_active_run():
		diorama_world.rebuild_map(true)
		_show_diorama_screen()
	else:
		_start_fresh_run()


func _start_fresh_run(region_id: String = "", ascension_tier: int = 0, custom_seed: int = 0, seed_label: String = "", is_daily: bool = false) -> void:
	if codex_modal != null:
		codex_modal.close()
	state.start_new_run(region_id, ascension_tier, custom_seed, seed_label, is_daily)
	diorama_world.rebuild_map(true)
	_show_diorama_screen()


func _start_run_from_genome(region_id: String, ascension_tier: int = 0) -> void:
	state.start_new_run(region_id, ascension_tier)
	diorama_world.rebuild_map(true)
	_show_diorama_screen()
