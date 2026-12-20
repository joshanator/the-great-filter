class_name GenomeUI
extends Control

## Sleek cosmic translucent glass overlay for the 3D Human Genome Helix screen.

signal next_run_requested(region_id: String)
signal return_to_game_requested()
signal open_home_requested()

var genome: GenomeTree
var data: DataLoader
var save: SaveManager
var helix_3d: GenomeHelix3D
var run_is_active: bool = false

var ep_label: Label
var stats_label: Label
var strand_list_box: VBoxContainer
var node_title_label: Label
var node_strand_label: Label
var node_rank_label: Label
var node_desc_label: Label
var node_prereq_label: Label
var sequence_btn: Button
var toggle_btn: Button
var region_picker: OptionButton
var region_row: HBoxContainer
var return_btn: Button
var next_btn: Button
var selected_node_id: String = ""
var current_filter: String = "all"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sync_viewport_size()
	get_viewport().size_changed.connect(_sync_viewport_size)
	_build_layout()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not run_is_active:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
			return_to_game_requested.emit()


func set_run_active(active: bool) -> void:
	run_is_active = active
	if return_btn != null:
		return_btn.visible = active
	if next_btn != null:
		next_btn.text = "NEW RUN (RESTART)" if active else "BEGIN NEXT RUN  ▶"


func _sync_viewport_size() -> void:
	var vp := get_viewport()
	if vp != null:
		position = Vector2.ZERO
		size = vp.get_visible_rect().size


func bind(genome_tree: GenomeTree, loader: DataLoader, save_mgr: SaveManager, helix: GenomeHelix3D) -> void:
	genome = genome_tree
	data = loader
	save = save_mgr
	helix_3d = helix
	helix_3d.node_selected.connect(_on_3d_node_selected)
	if not data.genome_nodes.is_empty():
		selected_node_id = String(data.genome_nodes[0]["id"])
	_populate_regions()
	refresh()


func refresh() -> void:
	if genome == null or data == null:
		return
	ep_label.text = "EVOLUTION POINTS:  %d EP" % save.evolution_points
	stats_label.text = "Runs: %d  |  Best Score: %d  |  Extinctions Archived: %d/%d  |  Chronicle: %d/%d" % [
		save.total_runs,
		save.best_score,
		save.extinction_archive.size(),
		data.threats.size(),
		save.tech_chronicle.size(),
		data.techs.size(),
	]

	# Populate clickable strand node list on left
	for ch in strand_list_box.get_children():
		ch.queue_free()

	for node in data.genome_nodes:
		var strand := String(node["strand"])
		if current_filter != "all" and strand != current_filter:
			continue
		var nid := String(node["id"])
		var rank := genome.get_rank(nid)
		var max_r := int(node.get("max_rank", 1))
		var status := ""
		if rank >= max_r:
			status = " [MAX]"
		elif rank > 0:
			status = " [%d/%d]" % [rank, max_r]
		elif genome.can_purchase(nid):
			status = " (%d EP)" % genome.get_next_cost(nid)
		elif not genome.is_unlocked(nid):
			status = " [LOCKED]"
		else:
			status = " (%d EP)" % genome.get_next_cost(nid)

		var btn := Button.new()
		btn.text = String(node["name"]) + status
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(260, 32)
		if nid == selected_node_id:
			btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.50))
		elif genome.can_purchase(nid):
			btn.add_theme_color_override("font_color", Color(0.45, 0.96, 0.85))
		elif rank > 0:
			btn.add_theme_color_override("font_color", Color(0.95, 0.88, 0.65))
		btn.pressed.connect(func():
			selected_node_id = nid
			if helix_3d != null:
				helix_3d.select_node(nid)
			refresh()
		)
		strand_list_box.add_child(btn)

	# Update right-side Nucleotide Inspector
	var n := data.get_genome_node(selected_node_id)
	if not n.is_empty():
		var rank := genome.get_rank(selected_node_id)
		var max_r := int(n.get("max_rank", 1))
		node_title_label.text = String(n["name"]).to_upper()
		node_strand_label.text = "STRAND: " + String(n["strand"]).to_upper() + "  //  TIER " + str(n.get("tier", 1))
		var pips := ""
		for i in range(max_r):
			pips += "◆ " if i < rank else "◇ "
		node_rank_label.text = "RANK %d / %d   %s" % [rank, max_r, pips]
		node_desc_label.text = String(n["description"])

		var prereqs: Array = n.get("prereqs", [])
		if prereqs.is_empty():
			node_prereq_label.text = "Prerequisites: None"
		else:
			var pnames: Array[String] = []
			for pid in prereqs:
				pnames.append(String(data.get_genome_node(String(pid)).get("name", pid)))
			node_prereq_label.text = "Requires: " + ", ".join(pnames)

		var next_cost := genome.get_next_cost(selected_node_id)
		if next_cost < 0:
			sequence_btn.text = "FULLY SEQUENCED"
			sequence_btn.disabled = true
		elif not genome.is_unlocked(selected_node_id):
			sequence_btn.text = "LOCKED (%d EP)" % next_cost
			sequence_btn.disabled = true
		else:
			sequence_btn.text = "SEQUENCE GENE  (%d EP)" % next_cost
			sequence_btn.disabled = not genome.can_purchase(selected_node_id)

		toggle_btn.visible = rank > 0
		if rank > 0:
			toggle_btn.text = "ACTIVE (Click to Disable)" if genome.is_active(selected_node_id) else "DISABLED (Click to Enable)"

	# Show Birthplace Selector only if Chosen Cradle DNA is active!
	var mods := genome.get_modifiers()
	region_row.visible = int(mods["choose_region"]) > 0


func _on_3d_node_selected(nid: String) -> void:
	selected_node_id = nid
	refresh()


func _populate_regions() -> void:
	region_picker.clear()
	region_picker.add_item("Random Birthplace", 0)
	for i in range(data.regions.size()):
		region_picker.add_item(String(data.regions[i]["name"]), i + 1)


func _build_layout() -> void:
	# Top Header Bar
	var top_panel := PanelContainer.new()
	top_panel.anchor_left = 0.0
	top_panel.anchor_right = 1.0
	top_panel.offset_left = 20
	top_panel.offset_top = 16
	top_panel.offset_right = -20
	top_panel.offset_bottom = 86
	top_panel.add_theme_stylebox_override("panel", _glass_box(Color(0.06, 0.10, 0.17, 0.82), Color(0.32, 0.72, 0.96, 0.65)))
	add_child(top_panel)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 24)
	top_panel.add_child(top_hbox)

	var left_v := VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_child(left_v)

	var title := Label.new()
	title.text = "HUMAN GENOME SEQUENCING  //  THE GREAT FILTER"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.95, 0.92, 0.78))
	left_v.add_child(title)

	stats_label = Label.new()
	stats_label.add_theme_font_size_override("font_size", 13)
	stats_label.add_theme_color_override("font_color", Color(0.68, 0.80, 0.92))
	left_v.add_child(stats_label)

	ep_label = Label.new()
	ep_label.add_theme_font_size_override("font_size", 24)
	ep_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	ep_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_hbox.add_child(ep_label)

	# Left Strand Filter + Node List Panel
	var left_panel := PanelContainer.new()
	left_panel.anchor_top = 0.0
	left_panel.anchor_bottom = 1.0
	left_panel.offset_left = 20
	left_panel.offset_top = 104
	left_panel.offset_right = 374
	left_panel.offset_bottom = -24
	left_panel.add_theme_stylebox_override("panel", _glass_box(Color(0.05, 0.09, 0.15, 0.82), Color(0.28, 0.56, 0.82, 0.55)))
	add_child(left_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left_panel.add_child(lv)

	var fl_lbl := Label.new()
	fl_lbl.text = "GENETIC STRANDS (Drag 3D Helix to Spin)"
	fl_lbl.add_theme_font_size_override("font_size", 13)
	fl_lbl.add_theme_color_override("font_color", Color(0.65, 0.85, 1.0))
	lv.add_child(fl_lbl)

	var filter_bar := GridContainer.new()
	filter_bar.columns = 3
	lv.add_child(filter_bar)
	for f in [["all", "All"], ["physiology", "Phys"], ["cognition", "Cog"], ["demographics", "Demo"], ["epigenetic", "Deck"], ["keystone", "Gold"]]:
		var fb := Button.new()
		fb.text = f[1]
		fb.pressed.connect(func():
			current_filter = f[0]
			refresh()
		)
		filter_bar.add_child(fb)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(scroll)

	strand_list_box = VBoxContainer.new()
	strand_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strand_list_box.add_theme_constant_override("separation", 5)
	scroll.add_child(strand_list_box)

	# Right Selected Nucleotide Inspector Panel
	var right_panel := PanelContainer.new()
	right_panel.anchor_left = 1.0
	right_panel.anchor_right = 1.0
	right_panel.anchor_top = 0.5
	right_panel.anchor_bottom = 0.5
	right_panel.offset_left = -380
	right_panel.offset_right = -24
	right_panel.offset_top = -190
	right_panel.offset_bottom = 170
	right_panel.add_theme_stylebox_override("panel", _glass_box(Color(0.06, 0.11, 0.19, 0.88), Color(1.0, 0.84, 0.36, 0.72)))
	add_child(right_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 12)
	right_panel.add_child(rv)

	node_strand_label = Label.new()
	node_strand_label.add_theme_font_size_override("font_size", 12)
	node_strand_label.add_theme_color_override("font_color", Color(0.45, 0.85, 1.0))
	rv.add_child(node_strand_label)

	node_title_label = Label.new()
	node_title_label.add_theme_font_size_override("font_size", 22)
	node_title_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.74))
	rv.add_child(node_title_label)

	node_rank_label = Label.new()
	node_rank_label.add_theme_font_size_override("font_size", 15)
	node_rank_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.35))
	rv.add_child(node_rank_label)

	node_desc_label = Label.new()
	node_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node_desc_label.custom_minimum_size = Vector2(320, 70)
	node_desc_label.add_theme_font_size_override("font_size", 15)
	rv.add_child(node_desc_label)

	node_prereq_label = Label.new()
	node_prereq_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node_prereq_label.add_theme_font_size_override("font_size", 13)
	node_prereq_label.add_theme_color_override("font_color", Color(0.75, 0.78, 0.85))
	rv.add_child(node_prereq_label)

	sequence_btn = Button.new()
	sequence_btn.custom_minimum_size = Vector2(0, 46)
	sequence_btn.add_theme_font_size_override("font_size", 17)
	sequence_btn.pressed.connect(func():
		if genome.purchase(selected_node_id):
			if helix_3d != null:
				helix_3d.trigger_sequence_wave()
				helix_3d.refresh_node_states()
			refresh()
	)
	rv.add_child(sequence_btn)

	toggle_btn = Button.new()
	toggle_btn.pressed.connect(func():
		genome.toggle_node(selected_node_id)
		if helix_3d != null:
			helix_3d.refresh_node_states()
		refresh()
	)
	rv.add_child(toggle_btn)

	# Bottom-right Return to Game / Launch Next Run bar
	var launch_box := HBoxContainer.new()
	launch_box.anchor_left = 1.0
	launch_box.anchor_right = 1.0
	launch_box.anchor_top = 1.0
	launch_box.anchor_bottom = 1.0
	launch_box.offset_left = -780
	launch_box.offset_right = -24
	launch_box.offset_top = -78
	launch_box.offset_bottom = -20
	launch_box.alignment = BoxContainer.ALIGNMENT_END
	launch_box.add_theme_constant_override("separation", 12)
	add_child(launch_box)

	region_row = HBoxContainer.new()
	region_row.visible = false
	var rlbl := Label.new()
	rlbl.text = "Cradle:"
	region_row.add_child(rlbl)
	region_picker = OptionButton.new()
	region_picker.custom_minimum_size = Vector2(210, 42)
	region_row.add_child(region_picker)
	launch_box.add_child(region_row)

	var home_btn := Button.new()
	home_btn.name = "GenomeHomeBtn"
	home_btn.text = "HOME / PROFILES"
	home_btn.custom_minimum_size = Vector2(180, 52)
	home_btn.add_theme_font_size_override("font_size", 15)
	home_btn.add_theme_stylebox_override("normal", _glass_box(Color(0.14, 0.16, 0.24, 0.94), Color(0.62, 0.72, 0.88, 0.90)))
	home_btn.pressed.connect(func(): open_home_requested.emit())
	launch_box.add_child(home_btn)

	return_btn = Button.new()
	return_btn.name = "ReturnGameBtn"
	return_btn.text = "◀  RETURN TO GAME (ESC)"
	return_btn.custom_minimum_size = Vector2(250, 52)
	return_btn.add_theme_font_size_override("font_size", 17)
	return_btn.add_theme_stylebox_override("normal", _glass_box(Color(0.10, 0.36, 0.44, 0.94), Color(0.40, 0.92, 1.0, 1.0)))
	return_btn.pressed.connect(func(): return_to_game_requested.emit())
	launch_box.add_child(return_btn)

	next_btn = Button.new()
	next_btn.name = "NextRunBtn"
	next_btn.text = "BEGIN NEXT RUN  ▶"
	next_btn.custom_minimum_size = Vector2(220, 52)
	next_btn.add_theme_font_size_override("font_size", 17)
	next_btn.add_theme_stylebox_override("normal", _glass_box(Color(0.68, 0.48, 0.14, 0.92), Color(1.0, 0.88, 0.45, 1.0)))
	next_btn.pressed.connect(func():
		var rid := ""
		if region_row.visible and region_picker.selected > 0:
			var idx := region_picker.selected - 1
			if idx >= 0 and idx < data.regions.size():
				rid = String(data.regions[idx]["id"])
		next_run_requested.emit(rid)
	)
	launch_box.add_child(next_btn)


func _glass_box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb
