extends Node

## Top-level entry point for The Great Filter (Milestone 1 — Ages 1–2 Vertical Slice).
## Switches seamlessly between the stylized 3D Earth Hex Diorama Run and the
## interactive 3D Human Genome Double Helix meta-progression scene!

var data: DataLoader
var save: SaveManager
var steam: SteamBridge
var state: GameState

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

	# 3D Earth Hex Diorama Scene
	diorama_world = DioramaWorld.new()
	diorama_world.name = "DioramaWorld"
	add_child(diorama_world)

	# 3D Interactive Human Genome Double Helix Scene
	genome_helix = GenomeHelix3D.new()
	genome_helix.name = "GenomeHelix3D"
	genome_helix.visible = false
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

	# Start Run 1 immediately on the live 3D Earth Diorama!
	state.start_new_run()
	diorama_world.bind_state(state)
	main_hud.bind(state, diorama_world)
	_show_diorama_screen()


func _show_diorama_screen() -> void:
	diorama_world.visible = true
	if diorama_world.camera != null:
		diorama_world.camera.current = true
	genome_helix.visible = false
	main_hud.visible = true
	genome_ui.visible = false
	main_hud.refresh()


func _show_genome_screen() -> void:
	diorama_world.visible = false
	genome_helix.visible = true
	if genome_helix.camera != null:
		genome_helix.camera.current = true
	main_hud.visible = false
	genome_ui.visible = true
	genome_helix.refresh_node_states()
	genome_ui.refresh()


func _start_run_from_genome(region_id: String) -> void:
	state.start_new_run(region_id)
	diorama_world.rebuild_map(true)
	_show_diorama_screen()
