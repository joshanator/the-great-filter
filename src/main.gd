extends Node

## Top-level entry point for The Great Filter (Milestone 1 — Ages 1–2 Vertical Slice).
## Owns ONE shared WorldEnvironment and cleanly switches environments, lights, cameras,
## and full-screen UIs between the 3D Earth Diorama and the 3D Human Genome Helix!

var data: DataLoader
var save: SaveManager
var steam: SteamBridge
var state: GameState

var shared_world_env: WorldEnvironment
var diorama_env: Environment
var cosmic_env: Environment

var diorama_world: DioramaWorld
var genome_helix: GenomeHelix3D
var ui_layer: CanvasLayer
var main_hud: MainHUD
var genome_ui: GenomeUI


func _ready() -> void:
	data = DataLoader.new()
	if not data.load_all("res://data"):
		push_error("Failed to load game data catalogs!")
		return

	save = SaveManager.new()
	save.load_save()
	steam = SteamBridge.new()
	steam.initialize()

	state = GameState.new(data, save, steam)

	_build_environments()

	# 3D Earth Hex Diorama Scene
	diorama_world = DioramaWorld.new()
	diorama_world.name = "DioramaWorld"
	add_child(diorama_world)

	# 3D Interactive Human Genome Double Helix Scene
	genome_helix = GenomeHelix3D.new()
	genome_helix.name = "GenomeHelix3D"
	add_child(genome_helix)
	genome_helix.bind_genome(state.genome, data)

	# UI Layer
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	main_hud = MainHUD.new()
	ui_layer.add_child(main_hud)

	genome_ui = GenomeUI.new()
	genome_ui.visible = false
	ui_layer.add_child(genome_ui)
	genome_ui.bind(state.genome, data, save, genome_helix)

	# Wire transitions
	main_hud.open_genome_requested.connect(_show_genome_screen)
	main_hud.card_selected_for_preview.connect(diorama_world.set_preview_card)
	genome_ui.next_run_requested.connect(_start_run_from_genome)
	genome_ui.return_to_game_requested.connect(_show_diorama_screen)

	# Start Run 1 immediately on the live 3D Earth Diorama!
	state.start_new_run()
	diorama_world.bind_state(state)
	main_hud.bind(state, diorama_world)
	_show_diorama_screen()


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

	# 2. Deep Dark Cosmic Space for the Glowing 3D Human Genome Helix!
	cosmic_env = Environment.new()
	cosmic_env.background_mode = Environment.BG_COLOR
	cosmic_env.background_color = Color(0.025, 0.04, 0.08)
	cosmic_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cosmic_env.ambient_light_color = Color(0.14, 0.22, 0.36)
	cosmic_env.ambient_light_energy = 0.55
	cosmic_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	cosmic_env.tonemap_exposure = 1.05
	cosmic_env.glow_enabled = true
	cosmic_env.glow_intensity = 0.95
	cosmic_env.glow_bloom = 0.30
	cosmic_env.glow_hdr_threshold = 0.85


func _show_diorama_screen() -> void:
	shared_world_env.environment = diorama_env
	genome_helix.set_active(false)
	diorama_world.set_active(true)
	main_hud.visible = true
	genome_ui.visible = false
	main_hud.refresh()


func _show_genome_screen() -> void:
	shared_world_env.environment = cosmic_env
	diorama_world.set_active(false)
	genome_helix.set_active(true)
	main_hud.visible = false
	genome_ui.visible = true
	genome_ui.set_run_active(state.run_active)
	genome_helix.refresh_node_states()
	genome_ui.refresh()


func _start_run_from_genome(region_id: String) -> void:
	state.start_new_run(region_id)
	diorama_world.rebuild_map(true)
	_show_diorama_screen()
