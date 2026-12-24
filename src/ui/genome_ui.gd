class_name GenomeUI
extends Control

## Bioluminescent cosmic glass overlay for the 3D Human Genome Helix screen.

signal next_run_requested(region_id: String, ascension_tier: int)
signal return_to_game_requested()
signal open_home_requested()
signal open_codex_requested(tab: String)

const FILTER_DEFS: Array = [
	["all", "All"],
	["ready", "★ Ready"],
	["physiology", "Phys"],
	["cognition", "Cog"],
	["demographics", "Demo"],
	["epigenetic", "Deck"],
	["keystone", "Gold"],
]

var genome: GenomeTree
var data: DataLoader
var save: SaveManager
var helix_3d: GenomeHelix3D
var sfx: Node = null
var run_is_active: bool = false

var ep_label: Label
var respec_btn: Button
var respec_confirm_modal: ColorRect
var respec_confirm_summary: Label
var respec_confirm_ok_btn: Button
var view_only_chip: PanelContainer
var stats_chips_row: HBoxContainer
var sequenced_count_lbl: Label
var filter_buttons: Dictionary = {} # strand_id -> Button
var strand_scroll: ScrollContainer
var strand_list_box: VBoxContainer
var _row_buttons: Dictionary = {} # node_id -> Button
var _visible_node_ids: Array[String] = []

var active_traits_panel: PanelContainer
var active_traits_count_lbl: Label
var active_traits_flow: HFlowContainer
var right_panel: PanelContainer
var node_strand_chip: PanelContainer
var node_state_chip: PanelContainer
var node_title_label: Label
var node_rank_label: Label
var node_cost_label: Label
var node_desc_label: Label
var node_prereq_chip: PanelContainer
var sequence_btn: Button
var toggle_btn: Button

var region_picker: OptionButton
var region_row: HBoxContainer
var ascension_picker: OptionButton
var ascension_row: HBoxContainer
var return_btn: Button
var next_btn: Button
var selected_node_id: String = ""
var current_filter: String = "all"
var _strand_colors: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = ThemeFactory.build_global_theme()
	_build_layout()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		# When the Respec Confirmation overlay is open, capture ESC / Enter cleanly.
		if respec_confirm_modal != null and respec_confirm_modal.visible:
			if ke.keycode == KEY_ESCAPE:
				_close_respec_modal(true)
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
				_confirm_respec()
				get_viewport().set_input_as_handled()
			return
		if ke.keycode == KEY_ESCAPE:
			if sfx != null:
				sfx.play("click", 0.03)
			if run_is_active:
				return_to_game_requested.emit()
			else:
				open_home_requested.emit()
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_G and run_is_active:
			if sfx != null:
				sfx.play("click", 0.03)
			return_to_game_requested.emit()
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_DOWN or ke.keycode == KEY_S:
			if step_selection(1):
				get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_UP or ke.keycode == KEY_W:
			if step_selection(-1):
				get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER or ke.keycode == KEY_SPACE:
			if _try_sequence_selected():
				get_viewport().set_input_as_handled()


func step_selection(delta: int) -> bool:
	## Steps cleanly through the currently filtered Genome strand list and syncs the 3D Double Helix!
	if _visible_node_ids.is_empty():
		return false
	var cur_idx := _visible_node_ids.find(selected_node_id)
	var next_idx := 0
	if cur_idx < 0:
		next_idx = 0 if delta >= 0 else (_visible_node_ids.size() - 1)
	else:
		next_idx = posmod(cur_idx + delta, _visible_node_ids.size())
	selected_node_id = _visible_node_ids[next_idx]
	if sfx != null:
		sfx.play("click", 0.04)
	if helix_3d != null:
		helix_3d.select_node(selected_node_id)
	refresh()
	call_deferred("_scroll_selected_row_into_view")
	return true


func _scroll_selected_row_into_view() -> void:
	if strand_scroll == null or not _row_buttons.has(selected_node_id):
		return
	var btn: Control = _row_buttons[selected_node_id] as Control
	if is_instance_valid(btn):
		strand_scroll.ensure_control_visible(btn)


func _try_sequence_selected() -> bool:
	if is_view_only() or genome == null or selected_node_id.is_empty():
		return false
	if genome.purchase(selected_node_id):
		if sfx != null:
			sfx.play("dna", 0.03)
		if helix_3d != null:
			helix_3d.trigger_sequence_wave()
			helix_3d.refresh_node_states()
		refresh()
		return true
	return false


func open_respec_modal() -> void:
	if genome == null or not genome.can_refund_all():
		return
	var invested := genome.get_total_invested_ep()
	var ranks := genome.get_total_sequenced_ranks()
	if sfx != null:
		sfx.play("click", 0.03)
	if respec_confirm_summary != null:
		respec_confirm_summary.text = "Refund all %d sequenced Genome ranks and return 100%% of your Evolution Points (+%d EP) with zero penalty?\n\nYou can immediately re-sequence any strand combination before launching your next run." % [ranks, invested]
	if respec_confirm_ok_btn != null:
		respec_confirm_ok_btn.text = "↻  REFUND +%d EP" % invested
	if respec_confirm_modal != null:
		respec_confirm_modal.visible = true


func _close_respec_modal(play_sfx: bool = false) -> void:
	if play_sfx and sfx != null:
		sfx.play("click", 0.03)
	if respec_confirm_modal != null:
		respec_confirm_modal.visible = false


func _confirm_respec() -> void:
	_close_respec_modal(false)
	if genome == null:
		return
	var refunded := genome.refund_all()
	if refunded > 0:
		if sfx != null:
			sfx.play("purge", 0.02)
		if helix_3d != null:
			helix_3d.trigger_sequence_wave()
			helix_3d.refresh_node_states()
		refresh()


func is_view_only() -> bool:
	return run_is_active or (genome != null and genome.is_locked_for_active_run())


func set_run_active(active: bool) -> void:
	run_is_active = active
	if return_btn != null:
		return_btn.visible = active
	if next_btn != null:
		next_btn.text = "NEW RUN (RESTART)" if active else "BEGIN NEXT RUN  ▶"
	if view_only_chip != null:
		view_only_chip.visible = is_view_only()
	if respec_confirm_modal != null and active:
		respec_confirm_modal.visible = false


func _sync_viewport_size() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func bind(genome_tree: GenomeTree, loader: DataLoader, save_mgr: SaveManager, helix: GenomeHelix3D) -> void:
	genome = genome_tree
	data = loader
	save = save_mgr
	helix_3d = helix
	_strand_colors.clear()
	for s in data.genome_strands:
		_strand_colors[String(s["id"])] = Color.from_string(String(s["color"]), Color(0.42, 0.88, 1.0))
	helix_3d.node_selected.connect(_on_3d_node_selected)
	if not data.genome_nodes.is_empty():
		selected_node_id = String(data.genome_nodes[0]["id"])
	_populate_regions()
	_populate_ascensions()
	refresh()


func _get_strand_color(strand_id: String) -> Color:
	if strand_id == "all":
		return Color(0.42, 0.88, 1.0)
	if strand_id == "ready":
		return Color(0.36, 0.96, 0.78)
	return _strand_colors.get(strand_id, Color(0.42, 0.88, 1.0)) as Color


func _style_filter_buttons() -> void:
	for fid: String in filter_buttons:
		var fb: Button = filter_buttons[fid]
		var col := _get_strand_color(fid)
		var is_sel := (fid == current_filter)
		var bg := Color(col.r * 0.24, col.g * 0.24, col.b * 0.28, 0.94) if is_sel else Color(0.06, 0.10, 0.17, 0.82)
		var hover_bg := Color(col.r * 0.30, col.g * 0.30, col.b * 0.34, 0.96) if is_sel else Color(0.10, 0.16, 0.26, 0.92)
		var border := col if is_sel else Color(col.r, col.g, col.b, 0.42)
		fb.add_theme_stylebox_override("normal", _cosmic_btn_box(bg, border, 2 if is_sel else 1, 6, 8, 4))
		fb.add_theme_stylebox_override("hover", _cosmic_btn_box(hover_bg, col, 2 if is_sel else 1, 6, 8, 4))
		fb.add_theme_stylebox_override("pressed", _cosmic_btn_box(bg.darkened(0.2), col, 2, 6, 8, 4))
		fb.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		fb.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92) if is_sel else col.lightened(0.25))
		fb.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))


func _make_codex_chip_btn(label: String, bg: Color, border: Color, fg: Color, tab: String, tip: String) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.tooltip_text = tip
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 11)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_stylebox_override("normal", _cosmic_btn_box(bg, border, 1, 10, 10, 3))
	btn.add_theme_stylebox_override("hover", _cosmic_btn_box(bg.lightened(0.14), border.lightened(0.22), 1, 10, 10, 3))
	btn.add_theme_stylebox_override("pressed", _cosmic_btn_box(bg.darkened(0.12), border, 1, 10, 10, 3))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.pressed.connect(func():
		if sfx != null:
			sfx.play("click", 0.03)
		open_codex_requested.emit(tab)
	)
	return btn


func refresh() -> void:
	if genome == null or data == null:
		return

	ep_label.text = "★  %d EP" % save.evolution_points
	if respec_btn != null:
		var invested_ep := genome.get_total_invested_ep()
		var can_respec := (not is_view_only()) and invested_ep > 0
		respec_btn.visible = can_respec
		if can_respec:
			respec_btn.text = "↻ RESPEC (+%d EP)" % invested_ep
			respec_btn.tooltip_text = "Free 100%% DNA Respec: Refund all %d sequenced ranks and reclaim +%d Evolution Points to test new builds!" % [genome.get_total_sequenced_ranks(), invested_ep]
	_populate_ascensions()

	# Top interactive Codex & stats chips (consistent with HomeScreen & CodexModal!)
	if stats_chips_row != null:
		for ch in stats_chips_row.get_children():
			stats_chips_row.remove_child(ch)
			ch.queue_free()
		var display_runs := maxi(save.total_runs, save.run_history.size())
		var seen_filters := {}
		for tid in save.extinction_archive:
			seen_filters[String(tid)] = true
		for sid in save.threats_survived_archive:
			seen_filters[String(sid)] = true
		stats_chips_row.add_child(_make_codex_chip_btn(
			"RUNS  %d ↗" % display_runs,
			Color(0.08, 0.14, 0.24, 0.90), Color(0.36, 0.62, 0.88, 0.65), Color(0.84, 0.92, 1.0),
			"hall", "Open Hall of Civilizations (past runs, epitaphs & scores)"
		))
		stats_chips_row.add_child(ThemeFactory.make_chip(
			"BEST SCORE  %d" % save.best_score,
			Color(0.18, 0.14, 0.06, 0.90), Color(0.92, 0.74, 0.30, 0.72), Color(1.0, 0.90, 0.56), 11, 9, 3
		))
		stats_chips_row.add_child(_make_codex_chip_btn(
			"FILTERS  %d/%d ↗" % [seen_filters.size(), data.threats.size()],
			Color(0.22, 0.08, 0.10, 0.90), Color(0.88, 0.36, 0.34, 0.68), Color(1.0, 0.78, 0.74),
			"archive", "Open Extinction Archive Codex (%d seen · %d survived · %d extinctions logged)" % [seen_filters.size(), save.threats_survived_archive.size(), save.extinction_archive.size()]
		))
		stats_chips_row.add_child(_make_codex_chip_btn(
			"CHRONICLE  %d/%d ↗" % [save.tech_chronicle.size(), data.techs.size()],
			Color(0.07, 0.18, 0.22, 0.90), Color(0.34, 0.82, 0.92, 0.68), Color(0.76, 0.96, 1.0),
			"techs", "Open Chronicle of Science (%d technologies across 12 Ages)" % data.techs.size()
		))

	_style_filter_buttons()

	# Sequenced total, rank completion %, & affordable Ready count badges
	var total_seq := 0
	var total_ranks := 0
	var max_ranks := 0
	var ready_cnt := 0
	for node in data.genome_nodes:
		var nid_c := String(node["id"])
		var rk := genome.get_rank(nid_c)
		var mr := int(node.get("max_rank", 1))
		total_ranks += rk
		max_ranks += mr
		if rk > 0:
			total_seq += 1
		if genome.is_unlocked(nid_c) and genome.can_afford_node(nid_c):
			ready_cnt += 1
	if sequenced_count_lbl != null:
		var pct := int(round((float(total_ranks) / float(maxi(1, max_ranks))) * 100.0))
		sequenced_count_lbl.text = "%d/%d Genes · %d%%" % [total_seq, data.genome_nodes.size(), pct]
		var sp_parent := sequenced_count_lbl.get_parent() as Control
		if sp_parent != null:
			sp_parent.tooltip_text = "Genome Mastery: %d / %d distinct genes unlocked · %d / %d total ranks sequenced (%d%%)" % [
				total_seq, data.genome_nodes.size(), total_ranks, max_ranks, pct
			]
	if filter_buttons.has("ready"):
		var rbtn: Button = filter_buttons["ready"]
		rbtn.text = "★ Ready (%d)" % ready_cnt

	# Populate styled clickable strand node rows on left
	for ch in strand_list_box.get_children():
		strand_list_box.remove_child(ch)
		ch.queue_free()
	_row_buttons.clear()
	_visible_node_ids.clear()

	var shown_rows := 0
	for node in data.genome_nodes:
		var strand := String(node["strand"])
		var nid := String(node["id"])
		var can_buy := genome.can_purchase(nid)
		var affordable_now := genome.is_unlocked(nid) and genome.can_afford_node(nid)
		if current_filter == "ready":
			if not affordable_now:
				continue
		elif current_filter != "all" and strand != current_filter:
			continue
		shown_rows += 1
		_visible_node_ids.append(nid)
		var rank := genome.get_rank(nid)
		var max_r := int(node.get("max_rank", 1))
		var is_unlocked := genome.is_unlocked(nid)
		var is_sel := (nid == selected_node_id)
		var scol := _get_strand_color(strand)

		var badge_txt := ""
		var badge_bg := Color(0.10, 0.13, 0.20, 0.90)
		var badge_border := Color(0.35, 0.42, 0.54, 0.55)
		var badge_fg := Color(0.68, 0.74, 0.82)
		if rank >= max_r:
			badge_txt = "✓ MAX"
			badge_bg = Color(0.08, 0.24, 0.16, 0.94)
			badge_border = Color(0.38, 0.92, 0.62, 0.85)
			badge_fg = Color(0.70, 1.0, 0.82)
		elif rank > 0:
			badge_txt = "★ %d/%d" % [rank, max_r]
			badge_bg = Color(0.24, 0.18, 0.06, 0.94)
			badge_border = Color(0.96, 0.80, 0.36, 0.85)
			badge_fg = Color(1.0, 0.92, 0.58)
		elif can_buy:
			badge_txt = "%d EP" % genome.get_next_cost(nid)
			badge_bg = Color(0.07, 0.24, 0.28, 0.94)
			badge_border = Color(0.36, 0.94, 0.92, 0.88)
			badge_fg = Color(0.72, 1.0, 0.96)
		elif not is_unlocked:
			badge_txt = "LOCKED"
			badge_bg = Color(0.08, 0.09, 0.13, 0.84)
			badge_border = Color(0.26, 0.30, 0.38, 0.45)
			badge_fg = Color(0.50, 0.54, 0.62)
		else:
			badge_txt = "%d EP" % genome.get_next_cost(nid)

		var row_btn := Button.new()
		row_btn.text = ""
		row_btn.focus_mode = Control.FOCUS_NONE
		row_btn.custom_minimum_size = Vector2(316, 40)
		row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

		var row_bg := Color(0.16, 0.14, 0.08, 0.95) if is_sel else (
			Color(0.07, 0.14, 0.22, 0.90) if can_buy else (
				Color(0.06, 0.10, 0.17, 0.84) if is_unlocked else Color(0.05, 0.07, 0.11, 0.72)
			)
		)
		var row_border := Color(1.0, 0.86, 0.42, 0.96) if is_sel else (
			Color(scol.r, scol.g, scol.b, 0.72) if (can_buy or rank > 0) else Color(0.24, 0.34, 0.46, 0.44)
		)
		row_btn.add_theme_stylebox_override("normal", _cosmic_btn_box(row_bg, row_border, 2 if is_sel else 1, 7, 10, 6))
		row_btn.add_theme_stylebox_override("hover", _cosmic_btn_box(row_bg.lightened(0.08), Color(1.0, 0.90, 0.52) if is_sel else scol, 2 if is_sel else 1, 7, 10, 6))
		row_btn.add_theme_stylebox_override("pressed", _cosmic_btn_box(row_bg.darkened(0.12), scol, 2, 7, 10, 6))
		row_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		row_btn.pressed.connect(func():
			selected_node_id = nid
			if sfx != null:
				sfx.play("click", 0.04)
			if helix_3d != null:
				helix_3d.select_node(nid)
			refresh()
		)

		var rh := HBoxContainer.new()
		rh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rh.offset_left = 10
		rh.offset_right = -8
		rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_theme_constant_override("separation", 8)
		row_btn.add_child(rh)

		var dot := Label.new()
		dot.text = "◆" if rank > 0 else "●"
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		dot.add_theme_font_size_override("font_size", 11)
		dot.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42) if is_sel else (scol if is_unlocked else Color(0.36, 0.42, 0.50)))
		rh.add_child(dot)

		var name_lbl := Label.new()
		name_lbl.text = String(node["name"])
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.add_theme_font_size_override("font_size", 13)
		name_lbl.add_theme_color_override("font_color",
			Color(1.0, 0.95, 0.72) if is_sel else (
				Color(0.92, 0.98, 1.0) if (can_buy or rank > 0) else (
					Color(0.76, 0.82, 0.90) if is_unlocked else Color(0.52, 0.58, 0.66)
				)
			)
		)
		rh.add_child(name_lbl)

		var badge := ThemeFactory.make_chip(badge_txt, badge_bg, badge_border, badge_fg, 10, 7, 2)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rh.add_child(badge)

		strand_list_box.add_child(row_btn)
		_row_buttons[nid] = row_btn

	if shown_rows == 0:
		var empty_lbl := Label.new()
		empty_lbl.text = "No genes ready to buy right now.\nComplete a run or switch to 'All' to inspect upcoming strands!"
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_font_size_override("font_size", 12)
		empty_lbl.add_theme_color_override("font_color", Color(0.68, 0.76, 0.86))
		strand_list_box.add_child(empty_lbl)

	var view_only := is_view_only()
	if view_only_chip != null:
		view_only_chip.visible = view_only

	_refresh_active_traits_summary()

	# Update right-side Nucleotide Inspector
	var n := data.get_genome_node(selected_node_id)
	if not n.is_empty():
		var rank := genome.get_rank(selected_node_id)
		var max_r := int(n.get("max_rank", 1))
		var strand := String(n["strand"])
		var scol := _get_strand_color(strand)
		var can_buy := genome.can_purchase(selected_node_id)
		var can_afford := genome.can_afford_node(selected_node_id)
		var is_unlocked := genome.is_unlocked(selected_node_id)
		var next_cost := genome.get_next_cost(selected_node_id)

		if right_panel != null:
			var border_col := Color(1.0, 0.84, 0.36, 0.86) if rank > 0 else Color(scol.r, scol.g, scol.b, 0.78)
			right_panel.add_theme_stylebox_override("panel", _glass_box(Color(0.05, 0.09, 0.16, 0.92), border_col, 10, 16, 14))

		_update_chip(
			node_strand_chip,
			"◆ %s  ·  TIER %d" % [strand.to_upper(), int(n.get("tier", 1))],
			Color(scol.r * 0.22, scol.g * 0.22, scol.b * 0.26, 0.92),
			Color(scol.r, scol.g, scol.b, 0.82),
			scol.lightened(0.32)
		)

		if rank >= max_r:
			_update_chip(node_state_chip, "✓ MAXED", Color(0.08, 0.26, 0.16, 0.94), Color(0.38, 0.92, 0.62, 0.88), Color(0.76, 1.0, 0.86))
		elif rank > 0:
			_update_chip(node_state_chip, "★ SEQUENCED", Color(0.26, 0.19, 0.06, 0.94), Color(0.98, 0.82, 0.36, 0.90), Color(1.0, 0.92, 0.60))
		elif view_only:
			_update_chip(node_state_chip, "VIEW ONLY", Color(0.24, 0.16, 0.06, 0.94), Color(0.96, 0.70, 0.28, 0.88), Color(1.0, 0.88, 0.56))
		elif can_buy:
			_update_chip(node_state_chip, "READY", Color(0.07, 0.24, 0.28, 0.94), Color(0.38, 0.94, 0.94, 0.90), Color(0.76, 1.0, 0.98))
		elif not is_unlocked:
			_update_chip(node_state_chip, "LOCKED", Color(0.14, 0.10, 0.12, 0.90), Color(0.58, 0.34, 0.36, 0.70), Color(0.84, 0.62, 0.64))
		else:
			_update_chip(node_state_chip, "NEED EP", Color(0.12, 0.14, 0.20, 0.90), Color(0.44, 0.52, 0.66, 0.65), Color(0.76, 0.82, 0.90))

		node_title_label.text = String(n["name"]).to_upper()

		var pips := ""
		for i in range(max_r):
			pips += "◆ " if i < rank else "◇ "
		node_rank_label.text = "RANK %d / %d   %s" % [rank, max_r, pips.strip_edges()]
		if node_cost_label != null:
			node_cost_label.text = "MAX RANK" if next_cost < 0 else ("Next: %d EP" % next_cost)
			node_cost_label.add_theme_color_override("font_color",
				Color(0.52, 0.96, 0.68) if next_cost < 0 else (
					Color(1.0, 0.90, 0.44) if can_afford else Color(0.72, 0.78, 0.88)
				)
			)

		node_desc_label.text = String(n["description"])

		var prereqs: Array = n.get("prereqs", [])
		if prereqs.is_empty():
			_update_chip(
				node_prereq_chip,
				"✓ Root Nucleotide — No Prerequisites",
				Color(0.08, 0.20, 0.16, 0.88), Color(0.34, 0.78, 0.56, 0.72), Color(0.72, 0.96, 0.82)
			)
		else:
			var pnames: Array[String] = []
			for pid in prereqs:
				pnames.append(String(data.get_genome_node(String(pid)).get("name", pid)))
			if is_unlocked:
				_update_chip(
					node_prereq_chip,
					"✓ Unlocked via: " + ", ".join(pnames),
					Color(0.08, 0.20, 0.16, 0.88), Color(0.34, 0.78, 0.56, 0.72), Color(0.72, 0.96, 0.82)
				)
			else:
				_update_chip(
					node_prereq_chip,
					"⚠ Requires: " + ", ".join(pnames),
					Color(0.24, 0.11, 0.10, 0.90), Color(0.92, 0.44, 0.36, 0.78), Color(1.0, 0.80, 0.74)
				)

		if next_cost < 0:
			sequence_btn.text = "✓  FULLY SEQUENCED"
			sequence_btn.disabled = true
			sequence_btn.tooltip_text = "This gene has already reached its maximum rank."
			ThemeFactory.apply_button_style(sequence_btn, "emerald")
		elif view_only:
			sequence_btn.text = "BUY BETWEEN RUNS  ·  %d EP" % next_cost
			sequence_btn.disabled = true
			sequence_btn.tooltip_text = "You can inspect the 3D Genome Helix mid-run, but DNA upgrades can only be purchased between runs (after Extinction)."
			ThemeFactory.apply_button_style(sequence_btn, "stone")
		elif not is_unlocked:
			sequence_btn.text = "LOCKED  (%d EP)" % next_cost
			sequence_btn.disabled = true
			sequence_btn.tooltip_text = "Sequence prerequisite nucleotides first."
			ThemeFactory.apply_button_style(sequence_btn, "stone")
		else:
			sequence_btn.text = "★  SEQUENCE GENE  ·  %d EP" % next_cost
			sequence_btn.disabled = not can_buy
			sequence_btn.tooltip_text = "Spend %d EP to permanently upgrade humanity's genome for future runs." % next_cost
			ThemeFactory.apply_button_style(sequence_btn, "gold")

		toggle_btn.visible = rank > 0
		if rank > 0:
			var active_now := genome.is_active(selected_node_id)
			toggle_btn.disabled = view_only
			if view_only:
				toggle_btn.text = ("● GENE ACTIVE" if active_now else "○ GENE DISABLED") + "  (Locked Mid-Run)"
				ThemeFactory.apply_button_style(toggle_btn, "stone")
			else:
				toggle_btn.text = "● GENE ACTIVE  (Click to Disable)" if active_now else "○ GENE DISABLED  (Click to Enable)"
				ThemeFactory.apply_button_style(toggle_btn, "emerald" if active_now else "stone")

	# Show Birthplace Selector only if Chosen Cradle DNA is active!
	var mods := genome.get_modifiers()
	region_row.visible = int(mods["choose_region"]) > 0


func _on_3d_node_selected(nid: String) -> void:
	selected_node_id = nid
	if sfx != null:
		sfx.play("click", 0.04)
	refresh()
	call_deferred("_scroll_selected_row_into_view")


func _refresh_active_traits_summary() -> void:
	if active_traits_flow == null or genome == null:
		return
	for ch in active_traits_flow.get_children():
		active_traits_flow.remove_child(ch)
		ch.queue_free()
	var mods := genome.get_modifiers()
	var pills: Array = [] # {txt: String, col: Color}
	if int(mods["extra_starting_human"]) > 0:
		pills.append({"txt": "+%d Start Pop" % int(mods["extra_starting_human"]), "col": Color(0.42, 0.94, 0.68)})
	if int(mods["starting_ap_bonus"]) > 0:
		pills.append({"txt": "+%d Max AP" % int(mods["starting_ap_bonus"]), "col": Color(1.0, 0.88, 0.36)})
	if int(mods["hand_size_bonus"]) > 0:
		pills.append({"txt": "+%d Max Hand" % int(mods["hand_size_bonus"]), "col": Color(0.56, 0.84, 1.0)})
	if absf(float(mods["food_upkeep_mult"])) > 0.001:
		pills.append({"txt": "%+d%% Food Upk" % int(round(float(mods["food_upkeep_mult"]) * 100.0)), "col": Color(0.46, 0.94, 0.62)})
	if int(mods["cold_adaptation"]) > 0:
		pills.append({"txt": "+2 Warmth · -30% Cold", "col": Color(1.0, 0.72, 0.36)})
	if int(mods["physical_fortitude"]) > 0:
		pills.append({"txt": "+1 Cap Mat · -25% Hazard", "col": Color(0.92, 0.78, 0.48)})
	if int(mods["starting_stockpile"]) > 0:
		pills.append({"txt": "+1 Cap Food & Mat", "col": Color(0.76, 0.94, 0.56)})
	if float(mods["insight_mult"]) > 0.001:
		pills.append({"txt": "+%d%% Insight" % int(round(float(mods["insight_mult"]) * 100.0)), "col": Color(0.46, 0.88, 1.0)})
	if float(mods["materials_mult"]) > 0.001:
		pills.append({"txt": "+%d%% Materials" % int(round(float(mods["materials_mult"]) * 100.0)), "col": Color(0.96, 0.82, 0.52)})
	if float(mods["growth_mult"]) > 0.001:
		pills.append({"txt": "+%d%% Growth" % int(round(float(mods["growth_mult"]) * 100.0)), "col": Color(0.50, 0.96, 0.68)})
	if float(mods["genius_chance_bonus"]) > 0.001:
		pills.append({"txt": "+%d%% Genius" % int(round(float(mods["genius_chance_bonus"]) * 100.0)), "col": Color(0.88, 0.64, 1.0)})
	if float(mods["genius_keep_chance"]) > 0.001:
		pills.append({"txt": "%d%% Genius Keep" % int(round(float(mods["genius_keep_chance"]) * 100.0)), "col": Color(0.92, 0.70, 1.0)})
	if float(mods["specialist_keep_normal_chance"]) > 0.001:
		pills.append({"txt": "%d%% Free Spec" % int(round(float(mods["specialist_keep_normal_chance"]) * 100.0)), "col": Color(0.62, 0.92, 1.0)})
	if float(mods["horizon_clarity"]) > 0.001:
		pills.append({"txt": "+%d%% Clarity" % int(round(float(mods["horizon_clarity"]) * 100.0)), "col": Color(0.52, 0.90, 1.0)})
	if float(mods["bio_resistance"]) > 0.001:
		pills.append({"txt": "-%d%% Plague" % int(round(float(mods["bio_resistance"]) * 100.0)), "col": Color(0.48, 0.92, 0.72)})
	if float(mods["disaster_resistance"]) > 0.001:
		pills.append({"txt": "-%d%% Disaster" % int(round(float(mods["disaster_resistance"]) * 100.0)), "col": Color(0.96, 0.74, 0.44)})
	if float(mods["dependent_reduction"]) > 0.001:
		pills.append({"txt": "-%d%% Dependents" % int(round(float(mods["dependent_reduction"]) * 100.0)), "col": Color(0.64, 0.88, 0.96)})
	if float(mods["golden_age_rate"]) > 0.001:
		pills.append({"txt": "+%d%% GA Rate" % int(round(float(mods["golden_age_rate"]) * 100.0)), "col": Color(1.0, 0.88, 0.36)})
	if int(mods["age_golden_burst"]) > 0:
		pills.append({"txt": "★ Era Golden Burst", "col": Color(1.0, 0.90, 0.46)})
	if float(mods["shop_discount"]) > 0.001:
		pills.append({"txt": "-%d%% Shop" % int(round(float(mods["shop_discount"]) * 100.0)), "col": Color(0.98, 0.86, 0.46)})
	if float(mods["prune_discount"]) > 0.001:
		pills.append({"txt": "-%d%% Prune" % int(round(float(mods["prune_discount"]) * 100.0)), "col": Color(0.86, 0.74, 1.0)})
	if float(mods["ep_bonus_mult"]) > 0.001:
		pills.append({"txt": "+%d%% EP" % int(round(float(mods["ep_bonus_mult"]) * 100.0)), "col": Color(1.0, 0.90, 0.42)})
	if int(mods["start_with_fire"]) > 0:
		pills.append({"txt": "★ Start w/ Fire", "col": Color(1.0, 0.76, 0.36)})
	if int(mods["start_with_genius"]) > 0:
		pills.append({"txt": "★ T1 Genius", "col": Color(0.92, 0.70, 1.0)})
	if int(mods["shop_freeze"]) > 0:
		pills.append({"txt": "Shop Freeze", "col": Color(0.50, 0.90, 1.0)})
	if int(mods["choose_region"]) > 0:
		pills.append({"txt": "Choose Cradle", "col": Color(0.60, 0.94, 0.74)})
	if int(mods["planetary_stewardship"]) > 0:
		pills.append({"txt": "Stewardship", "col": Color(0.46, 0.96, 0.84)})

	if active_traits_count_lbl != null:
		active_traits_count_lbl.text = "%d Active" % pills.size()

	if pills.is_empty():
		var none_lbl := Label.new()
		none_lbl.text = "No active DNA modifiers yet — sequence nucleotides to permanently empower every future run!"
		none_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none_lbl.custom_minimum_size = Vector2(330, 0)
		none_lbl.add_theme_font_size_override("font_size", 11)
		none_lbl.add_theme_color_override("font_color", Color(0.64, 0.72, 0.82))
		active_traits_flow.add_child(none_lbl)
	else:
		for p in pills:
			var c: Color = p["col"]
			active_traits_flow.add_child(ThemeFactory.make_chip(
				String(p["txt"]),
				Color(c.r * 0.18, c.g * 0.18, c.b * 0.22, 0.92),
				Color(c.r, c.g, c.b, 0.65),
				c.lightened(0.24),
				10, 7, 2
			))


func _populate_regions() -> void:
	region_picker.clear()
	region_picker.add_item("Random Birthplace", 0)
	for i in range(data.regions.size()):
		var reg: Dictionary = data.regions[i]
		var tshort := String(reg.get("trait", {}).get("short", ""))
		var label := String(reg["name"]) + (" (%s)" % tshort if not tshort.is_empty() else "")
		region_picker.add_item(label, i + 1)


func _populate_ascensions() -> void:
	if ascension_picker == null or save == null:
		return
	var max_u := save.highest_ascension_unlocked
	if ascension_row != null:
		ascension_row.visible = max_u > 0
	var prev_sel := ascension_picker.selected
	ascension_picker.clear()
	for i in range(GameState.ASCENSION_TIERS.size()):
		var info: Dictionary = GameState.ASCENSION_TIERS[i]
		var unlocked := i <= max_u
		var lbl := String(info["short"]) + (" (+%d%% EP)" % int(round((float(info["ep_mult"]) - 1.0) * 100.0)) if i > 0 else "")
		if not unlocked:
			lbl += " [Locked]"
		ascension_picker.add_item(lbl, i)
		ascension_picker.set_item_disabled(i, not unlocked)
	if prev_sel >= 0 and prev_sel <= max_u and prev_sel < ascension_picker.item_count:
		ascension_picker.select(prev_sel)
	else:
		ascension_picker.select(0)


func _build_layout() -> void:
	# 1. Top Cosmic Header Bar
	var top_panel := PanelContainer.new()
	top_panel.anchor_left = 0.0
	top_panel.anchor_right = 1.0
	top_panel.offset_left = 20
	top_panel.offset_top = 14
	top_panel.offset_right = -20
	top_panel.offset_bottom = 92
	top_panel.add_theme_stylebox_override("panel", _glass_box(Color(0.04, 0.08, 0.14, 0.88), Color(0.32, 0.78, 0.98, 0.72), 10, 18, 10))
	add_child(top_panel)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 18)
	top_panel.add_child(top_hbox)

	var left_v := VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.add_theme_constant_override("separation", 6)
	top_hbox.add_child(left_v)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 12)
	left_v.add_child(title_row)

	var title := Label.new()
	title.text = "HUMAN GENOME SEQUENCING"
	ThemeFactory.apply_display_font(title, 22, Color(0.98, 0.93, 0.78))
	title_row.add_child(title)

	var sub_chip := ThemeFactory.make_chip(
		"DOUBLE HELIX  ·  META-PROGRESSION",
		Color(0.06, 0.12, 0.19, 0.84), Color(0.32, 0.68, 0.88, 0.40), Color(0.72, 0.90, 0.98), 10, 8, 2
	)
	sub_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(sub_chip)

	view_only_chip = ThemeFactory.make_chip(
		"VIEW ONLY  ·  BUY BETWEEN RUNS",
		Color(0.24, 0.14, 0.06, 0.94), Color(0.92, 0.66, 0.28, 0.68), Color(1.0, 0.90, 0.58), 10, 9, 2
	)
	view_only_chip.name = "GenomeViewOnlyChip"
	view_only_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	view_only_chip.visible = false
	title_row.add_child(view_only_chip)

	var drag_hint := Label.new()
	drag_hint.text = "Drag Helix · ↑/↓ Browse · Enter Sequence · Scroll Pan"
	drag_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	drag_hint.add_theme_font_size_override("font_size", 11)
	drag_hint.add_theme_color_override("font_color", Color(0.58, 0.70, 0.84))
	title_row.add_child(drag_hint)

	stats_chips_row = HBoxContainer.new()
	stats_chips_row.add_theme_constant_override("separation", 8)
	left_v.add_child(stats_chips_row)

	# 100% Free DNA Respec Button (between runs whenever EP is invested!)
	respec_btn = Button.new()
	respec_btn.name = "GenomeRespecBtn"
	respec_btn.text = "↻ RESPEC (+0 EP)"
	respec_btn.visible = false
	respec_btn.focus_mode = Control.FOCUS_NONE
	respec_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	respec_btn.custom_minimum_size = Vector2(148, 44)
	respec_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ThemeFactory.apply_bold_font(respec_btn, 11, Color(0.98, 0.84, 0.62))
	respec_btn.add_theme_stylebox_override("normal", _cosmic_btn_box(Color(0.18, 0.10, 0.14, 0.90), Color(0.88, 0.56, 0.34, 0.72), 1, 8, 12, 6))
	respec_btn.add_theme_stylebox_override("hover", _cosmic_btn_box(Color(0.26, 0.14, 0.18, 0.96), Color(1.0, 0.72, 0.42, 0.94), 1, 8, 12, 6))
	respec_btn.add_theme_stylebox_override("pressed", _cosmic_btn_box(Color(0.14, 0.08, 0.10, 0.96), Color(0.96, 0.64, 0.36, 0.90), 2, 8, 12, 6))
	respec_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	respec_btn.pressed.connect(open_respec_modal)
	top_hbox.add_child(respec_btn)

	# Right glowing Evolution Points Medallion
	var ep_card := PanelContainer.new()
	ep_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ep_card.add_theme_stylebox_override("panel", _glass_box(Color(0.14, 0.11, 0.05, 0.92), Color(0.86, 0.70, 0.34, 0.78), 8, 16, 6))
	top_hbox.add_child(ep_card)

	var ep_v := VBoxContainer.new()
	ep_v.add_theme_constant_override("separation", 0)
	ep_card.add_child(ep_v)

	var ep_sub := Label.new()
	ep_sub.text = "EVOLUTION POINTS"
	ep_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeFactory.apply_bold_font(ep_sub, 9, Color(0.88, 0.78, 0.54))
	ep_v.add_child(ep_sub)

	ep_label = Label.new()
	ep_label.text = "★  0 EP"
	ep_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeFactory.apply_display_font(ep_label, 22, Color(1.0, 0.90, 0.48))
	ep_v.add_child(ep_label)

	# 2. Left Strand Filter + Node List Sidebar
	var left_panel := PanelContainer.new()
	left_panel.anchor_top = 0.0
	left_panel.anchor_bottom = 1.0
	left_panel.offset_left = 20
	left_panel.offset_top = 108
	left_panel.offset_right = 382
	left_panel.offset_bottom = -22
	left_panel.add_theme_stylebox_override("panel", _glass_box(Color(0.04, 0.07, 0.12, 0.88), Color(0.32, 0.62, 0.86, 0.45), 10, 14, 12))
	add_child(left_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	left_panel.add_child(lv)

	var lh := HBoxContainer.new()
	lv.add_child(lh)

	var fl_lbl := Label.new()
	fl_lbl.text = "GENETIC STRANDS"
	fl_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeFactory.apply_display_font(fl_lbl, 14, Color(0.76, 0.90, 0.98))
	lh.add_child(fl_lbl)

	var seq_pill := ThemeFactory.make_chip("0 / 0 Sequenced", Color(0.07, 0.12, 0.20, 0.88), Color(0.36, 0.62, 0.86, 0.42), Color(0.82, 0.92, 1.0), 10, 8, 2)
	sequenced_count_lbl = seq_pill.get_node("Label") as Label
	lh.add_child(seq_pill)

	var filter_bar := HFlowContainer.new()
	filter_bar.add_theme_constant_override("h_separation", 6)
	filter_bar.add_theme_constant_override("v_separation", 6)
	lv.add_child(filter_bar)
	for f in FILTER_DEFS:
		var fid := String(f[0])
		var fb := Button.new()
		fb.text = String(f[1])
		fb.focus_mode = Control.FOCUS_NONE
		fb.custom_minimum_size = Vector2(76 if fid != "ready" else 108, 28)
		fb.add_theme_font_size_override("font_size", 11)
		fb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		fb.pressed.connect(func():
			current_filter = fid
			if sfx != null:
				sfx.play("click", 0.04)
			if fid == "ready" and genome != null and data != null:
				if selected_node_id.is_empty() or not (genome.is_unlocked(selected_node_id) and genome.can_afford_node(selected_node_id)):
					for n_it in data.genome_nodes:
						var n_id := String(n_it["id"])
						if genome.is_unlocked(n_id) and genome.can_afford_node(n_id):
							selected_node_id = n_id
							if helix_3d != null:
								helix_3d.select_node(n_id)
							break
			refresh()
		)
		filter_bar.add_child(fb)
		filter_buttons[fid] = fb

	var list_tray := PanelContainer.new()
	list_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_tray.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.03, 0.05, 0.09, 0.80), Color(0.24, 0.44, 0.64, 0.28), 8, 6, 6))
	lv.add_child(list_tray)

	strand_scroll = ScrollContainer.new()
	strand_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	strand_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_tray.add_child(strand_scroll)

	strand_list_box = VBoxContainer.new()
	strand_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strand_list_box.add_theme_constant_override("separation", 5)
	strand_scroll.add_child(strand_list_box)

	# 3. Right Column: Active Genome Traits Summary Card + Selected Nucleotide Inspector Card
	var right_col := VBoxContainer.new()
	right_col.anchor_left = 1.0
	right_col.anchor_right = 1.0
	right_col.anchor_top = 0.0
	right_col.anchor_bottom = 1.0
	right_col.offset_left = -396
	right_col.offset_right = -20
	right_col.offset_top = 108
	right_col.offset_bottom = -94
	right_col.add_theme_constant_override("separation", 10)
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(right_col)

	active_traits_panel = PanelContainer.new()
	active_traits_panel.name = "ActiveGenomeTraitsPanel"
	active_traits_panel.custom_minimum_size = Vector2(0, 98)
	active_traits_panel.add_theme_stylebox_override("panel", _glass_box(Color(0.04, 0.08, 0.14, 0.90), Color(0.38, 0.84, 0.88, 0.62), 10, 14, 10))
	right_col.add_child(active_traits_panel)

	var at_v := VBoxContainer.new()
	at_v.add_theme_constant_override("separation", 6)
	active_traits_panel.add_child(at_v)

	var at_hdr := HBoxContainer.new()
	at_v.add_child(at_hdr)
	var at_title := Label.new()
	at_title.text = "ACTIVE GENOME BONUSES"
	at_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeFactory.apply_display_font(at_title, 12, Color(0.76, 0.94, 0.98))
	at_hdr.add_child(at_title)
	var at_cnt_chip := ThemeFactory.make_chip("0 Active", Color(0.07, 0.16, 0.22, 0.90), Color(0.36, 0.82, 0.88, 0.55), Color(0.76, 0.96, 1.0), 10, 7, 2)
	active_traits_count_lbl = at_cnt_chip.get_node("Label") as Label
	at_hdr.add_child(at_cnt_chip)

	var at_scroll := ScrollContainer.new()
	at_scroll.custom_minimum_size = Vector2(0, 54)
	at_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	at_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	at_v.add_child(at_scroll)

	active_traits_flow = HFlowContainer.new()
	active_traits_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	active_traits_flow.add_theme_constant_override("h_separation", 5)
	active_traits_flow.add_theme_constant_override("v_separation", 5)
	at_scroll.add_child(active_traits_flow)

	right_panel = PanelContainer.new()
	right_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	right_panel.add_theme_stylebox_override("panel", _glass_box(Color(0.05, 0.08, 0.14, 0.92), Color(0.86, 0.70, 0.34, 0.68), 10, 16, 14))
	right_col.add_child(right_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right_panel.add_child(rv)

	var badge_row := HBoxContainer.new()
	badge_row.add_theme_constant_override("separation", 8)
	rv.add_child(badge_row)

	node_strand_chip = ThemeFactory.make_chip("◆ STRAND · TIER 1", Color(0.07, 0.15, 0.24, 0.90), Color(0.38, 0.76, 0.96, 0.55), Color(0.80, 0.94, 1.0), 10, 8, 3)
	badge_row.add_child(node_strand_chip)

	var b_spacer := Control.new()
	b_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	badge_row.add_child(b_spacer)

	node_state_chip = ThemeFactory.make_chip("READY", Color(0.07, 0.20, 0.24, 0.90), Color(0.36, 0.84, 0.84, 0.60), Color(0.76, 0.98, 0.96), 10, 8, 3)
	badge_row.add_child(node_state_chip)

	node_title_label = Label.new()
	node_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeFactory.apply_display_font(node_title_label, 22, Color(0.99, 0.93, 0.72))
	rv.add_child(node_title_label)

	var rank_well := PanelContainer.new()
	rank_well.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.04, 0.06, 0.11, 0.86), Color(0.42, 0.56, 0.76, 0.28), 7, 10, 6))
	rv.add_child(rank_well)

	var rank_h := HBoxContainer.new()
	rank_well.add_child(rank_h)

	node_rank_label = Label.new()
	node_rank_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeFactory.apply_bold_font(node_rank_label, 14, Color(0.98, 0.86, 0.44))
	rank_h.add_child(node_rank_label)

	node_cost_label = Label.new()
	node_cost_label.add_theme_font_size_override("font_size", 12)
	node_cost_label.add_theme_color_override("font_color", Color(0.82, 0.90, 0.98))
	rank_h.add_child(node_cost_label)

	var desc_well := PanelContainer.new()
	desc_well.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	desc_well.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.03, 0.05, 0.10, 0.88), Color(0.28, 0.44, 0.64, 0.28), 7, 12, 10))
	rv.add_child(desc_well)

	node_desc_label = Label.new()
	node_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node_desc_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	node_desc_label.custom_minimum_size = Vector2(316, 76)
	node_desc_label.add_theme_font_size_override("font_size", 13)
	node_desc_label.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
	desc_well.add_child(node_desc_label)

	node_prereq_chip = ThemeFactory.make_chip("✓ Root Nucleotide", Color(0.07, 0.17, 0.14, 0.88), Color(0.32, 0.72, 0.54, 0.52), Color(0.72, 0.94, 0.82), 11, 10, 5)
	var pre_lbl := node_prereq_chip.get_node("Label") as Label
	pre_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(node_prereq_chip)

	sequence_btn = Button.new()
	sequence_btn.name = "SequenceGeneBtn"
	sequence_btn.focus_mode = Control.FOCUS_NONE
	sequence_btn.custom_minimum_size = Vector2(0, 46)
	ThemeFactory.apply_display_font(sequence_btn, 15, Color(1.0, 0.95, 0.80))
	ThemeFactory.apply_button_style(sequence_btn, "gold")
	sequence_btn.pressed.connect(func(): _try_sequence_selected())
	rv.add_child(sequence_btn)

	toggle_btn = Button.new()
	toggle_btn.focus_mode = Control.FOCUS_NONE
	toggle_btn.custom_minimum_size = Vector2(0, 34)
	toggle_btn.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(toggle_btn, "emerald")
	toggle_btn.pressed.connect(func():
		if is_view_only():
			return
		if sfx != null:
			sfx.play("click", 0.04)
		genome.toggle_node(selected_node_id)
		if helix_3d != null:
			helix_3d.refresh_node_states()
		refresh()
	)
	rv.add_child(toggle_btn)

	# 4. Bottom-right Cosmic Action Dock (shrinks cleanly to fit visible buttons)
	var dock_panel := PanelContainer.new()
	dock_panel.anchor_left = 1.0
	dock_panel.anchor_right = 1.0
	dock_panel.anchor_top = 1.0
	dock_panel.anchor_bottom = 1.0
	dock_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	dock_panel.offset_left = -20
	dock_panel.offset_right = -20
	dock_panel.offset_top = -80
	dock_panel.offset_bottom = -16
	dock_panel.add_theme_stylebox_override("panel", _glass_box(Color(0.04, 0.07, 0.12, 0.90), Color(0.32, 0.62, 0.86, 0.45), 10, 12, 8))
	add_child(dock_panel)

	var launch_box := HBoxContainer.new()
	launch_box.alignment = BoxContainer.ALIGNMENT_END
	launch_box.add_theme_constant_override("separation", 10)
	dock_panel.add_child(launch_box)

	region_row = HBoxContainer.new()
	region_row.visible = false
	region_row.add_theme_constant_override("separation", 6)
	var rlbl := Label.new()
	rlbl.text = "Cradle:"
	rlbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rlbl.add_theme_font_size_override("font_size", 12)
	rlbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.96))
	region_row.add_child(rlbl)
	region_picker = OptionButton.new()
	region_picker.focus_mode = Control.FOCUS_NONE
	region_picker.custom_minimum_size = Vector2(180, 42)
	ThemeFactory.apply_button_style(region_picker, "stone")
	region_picker.item_selected.connect(func(_i: int):
		if sfx != null:
			sfx.play("click", 0.03)
	)
	region_row.add_child(region_picker)
	launch_box.add_child(region_row)

	ascension_row = HBoxContainer.new()
	ascension_row.visible = false
	ascension_row.add_theme_constant_override("separation", 6)
	var albl := Label.new()
	albl.text = "Filter:"
	albl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	albl.add_theme_font_size_override("font_size", 12)
	albl.add_theme_color_override("font_color", Color(0.98, 0.72, 0.46))
	ascension_row.add_child(albl)
	ascension_picker = OptionButton.new()
	ascension_picker.focus_mode = Control.FOCUS_NONE
	ascension_picker.custom_minimum_size = Vector2(150, 42)
	ThemeFactory.apply_button_style(ascension_picker, "stone")
	ascension_picker.item_selected.connect(func(_i: int):
		if sfx != null:
			sfx.play("click", 0.03)
	)
	ascension_row.add_child(ascension_picker)
	launch_box.add_child(ascension_row)

	var home_btn := Button.new()
	home_btn.name = "GenomeHomeBtn"
	home_btn.text = "HOME / PROFILES"
	home_btn.focus_mode = Control.FOCUS_NONE
	home_btn.custom_minimum_size = Vector2(158, 44)
	home_btn.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(home_btn, "ghost")
	home_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("click", 0.03)
		open_home_requested.emit()
	)
	launch_box.add_child(home_btn)

	return_btn = Button.new()
	return_btn.name = "ReturnGameBtn"
	return_btn.text = "◀  RETURN TO GAME (ESC)"
	return_btn.focus_mode = Control.FOCUS_NONE
	return_btn.custom_minimum_size = Vector2(226, 44)
	return_btn.add_theme_font_size_override("font_size", 13)
	ThemeFactory.apply_button_style(return_btn, "cyan")
	return_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("click", 0.03)
		return_to_game_requested.emit()
	)
	launch_box.add_child(return_btn)

	next_btn = Button.new()
	next_btn.name = "NextRunBtn"
	next_btn.text = "BEGIN NEXT RUN  ▶"
	next_btn.focus_mode = Control.FOCUS_NONE
	next_btn.custom_minimum_size = Vector2(210, 44)
	ThemeFactory.apply_display_font(next_btn, 14, Color(1.0, 0.95, 0.80))
	ThemeFactory.apply_button_style(next_btn, "gold")
	next_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("era", 0.02)
		var rid := ""
		if region_row.visible and region_picker.selected > 0:
			var idx := region_picker.selected - 1
			if idx >= 0 and idx < data.regions.size():
				rid = String(data.regions[idx]["id"])
		var atier := 0
		if ascension_row.visible and ascension_picker.selected >= 0:
			atier = clampi(ascension_picker.selected, 0, save.highest_ascension_unlocked if save != null else 0)
		next_run_requested.emit(rid, atier)
	)
	launch_box.add_child(next_btn)

	# 5. Cosmic Glass DNA Respec Confirmation Overlay
	respec_confirm_modal = ColorRect.new()
	respec_confirm_modal.name = "GenomeRespecConfirmModal"
	respec_confirm_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	respec_confirm_modal.color = Color(0.01, 0.02, 0.05, 0.72)
	respec_confirm_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	respec_confirm_modal.visible = false
	add_child(respec_confirm_modal)

	var r_center := CenterContainer.new()
	r_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	respec_confirm_modal.add_child(r_center)

	var r_card := PanelContainer.new()
	r_card.custom_minimum_size = Vector2(468, 0)
	r_card.add_theme_stylebox_override("panel", _glass_box(Color(0.05, 0.08, 0.14, 0.96), Color(0.96, 0.68, 0.36, 0.85), 12, 22, 20))
	r_center.add_child(r_card)

	var r_v := VBoxContainer.new()
	r_v.add_theme_constant_override("separation", 12)
	r_card.add_child(r_v)

	var r_chip := ThemeFactory.make_chip(
		"100% FREE REFUND  ·  ZERO PENALTY",
		Color(0.20, 0.13, 0.06, 0.94), Color(0.96, 0.72, 0.36, 0.78), Color(1.0, 0.90, 0.58), 10, 10, 3
	)
	r_chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	r_v.add_child(r_chip)

	var r_title := Label.new()
	r_title.text = "RESPEC HUMAN GENOME?"
	ThemeFactory.apply_display_font(r_title, 22, Color(0.99, 0.93, 0.78))
	r_v.add_child(r_title)

	var r_well := PanelContainer.new()
	r_well.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.03, 0.05, 0.10, 0.88), Color(0.36, 0.50, 0.70, 0.32), 8, 14, 12))
	r_v.add_child(r_well)

	respec_confirm_summary = Label.new()
	respec_confirm_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	respec_confirm_summary.custom_minimum_size = Vector2(400, 0)
	respec_confirm_summary.add_theme_font_size_override("font_size", 13)
	respec_confirm_summary.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
	r_well.add_child(respec_confirm_summary)

	var r_btns := HBoxContainer.new()
	r_btns.alignment = BoxContainer.ALIGNMENT_END
	r_btns.add_theme_constant_override("separation", 10)
	r_v.add_child(r_btns)

	var r_cancel := Button.new()
	r_cancel.text = "CANCEL (ESC)"
	r_cancel.focus_mode = Control.FOCUS_NONE
	r_cancel.custom_minimum_size = Vector2(138, 42)
	r_cancel.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(r_cancel, "ghost")
	r_cancel.pressed.connect(func(): _close_respec_modal(true))
	r_btns.add_child(r_cancel)

	respec_confirm_ok_btn = Button.new()
	respec_confirm_ok_btn.name = "ConfirmRespecBtn"
	respec_confirm_ok_btn.text = "↻  REFUND EP"
	respec_confirm_ok_btn.focus_mode = Control.FOCUS_NONE
	respec_confirm_ok_btn.custom_minimum_size = Vector2(186, 42)
	ThemeFactory.apply_display_font(respec_confirm_ok_btn, 14, Color(1.0, 0.95, 0.82))
	ThemeFactory.apply_button_style(respec_confirm_ok_btn, "gold")
	respec_confirm_ok_btn.pressed.connect(_confirm_respec)
	r_btns.add_child(respec_confirm_ok_btn)


func _update_chip(chip: PanelContainer, text: String, bg: Color, border: Color, fg: Color) -> void:
	if chip == null:
		return
	chip.add_theme_stylebox_override("panel", ThemeFactory.pill_box(bg, border, 6, 8, 3))
	var lbl := chip.get_node_or_null("Label") as Label
	if lbl != null:
		lbl.text = text
		lbl.add_theme_color_override("font_color", fg)


func _cosmic_btn_box(bg: Color, border: Color, border_w: int = 1, radius: int = 6, pad_x: int = 10, pad_y: int = 5) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _glass_box(bg: Color, border: Color, radius: int = 9, pad_x: int = 14, pad_y: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(border.r, border.g, border.b, minf(border.a, 0.55))
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_width_top = 2
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.52)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 4)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb
