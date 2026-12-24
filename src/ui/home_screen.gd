class_name HomeScreen
extends Control

## Atmospheric Title & Multi-Profile Save Manager Screen for The Great Filter.
## Renders cleanly over the live rotating 3D Human Genome Helix in cosmic space.

signal continue_run_requested()
signal new_run_requested()
signal open_genome_requested()
signal profile_changed(profile_id: String)
signal quit_requested()

var profile_mgr: ProfileManager
var data: DataLoader

var active_name_lbl: Label
var active_status_lbl: Label
var active_stats_lbl: Label
var continue_btn: Button
var new_run_btn: Button
var genome_btn: Button
var profiles_list_box: VBoxContainer
var new_profile_input: LineEdit
var create_btn: Button
var delete_confirm_dialog: ConfirmationDialog
var _pending_delete_id: String = ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = ThemeFactory.build_global_theme()
	_sync_viewport_size()
	get_viewport().size_changed.connect(_sync_viewport_size)
	_build_ui()


func _sync_viewport_size() -> void:
	var vp := get_viewport()
	if vp != null:
		position = Vector2.ZERO
		size = vp.get_visible_rect().size


func bind(pm: ProfileManager, loader: DataLoader) -> void:
	profile_mgr = pm
	data = loader
	refresh()


func refresh() -> void:
	if profile_mgr == null:
		return
	var active := profile_mgr.get_active_profile()
	var active_id := String(active.get("id", ""))
	var summ := profile_mgr.get_profile_summary(active_id)

	active_name_lbl.text = String(active.get("name", "Lineage 1")).to_upper()
	var has_run := bool(summ.get("has_active_run", false))
	if has_run:
		var reg := String(summ.get("active_run_region", "Earth"))
		active_status_lbl.text = "● Active Run Saved: Age %d · Turn %d (%s)" % [
			int(summ["active_run_age"]), int(summ["active_run_turn"]), reg
		]
		active_status_lbl.add_theme_color_override("font_color", Color(0.45, 0.92, 0.68))
		continue_btn.visible = true
		continue_btn.text = "▶  CONTINUE RUN  (Age %d · Turn %d)" % [int(summ["active_run_age"]), int(summ["active_run_turn"])]
		new_run_btn.text = "✦  START NEW RUN  (Replaces Active Run)"
	else:
		active_status_lbl.text = "○ Ready to begin a new lineage across the Ages"
		active_status_lbl.add_theme_color_override("font_color", Color(0.76, 0.74, 0.68))
		continue_btn.visible = false
		new_run_btn.text = "▶  START NEW RUN"

	var total_threats := data.threats.size() if data != null else 12
	active_stats_lbl.text = "Evolution Points: %d EP   ·   DNA Ranks: %d\nRuns Played: %d   ·   Best Score: %d\nHighest Age: %d   ·   Extinctions Archived: %d / %d" % [
		int(summ["evolution_points"]),
		int(summ["dna_ranks"]),
		int(summ["total_runs"]),
		int(summ["best_score"]),
		int(summ["highest_age_reached"]),
		int(summ["extinctions_archived"]),
		total_threats,
	]

	# Rebuild Save Profiles list
	for ch in profiles_list_box.get_children():
		ch.queue_free()

	for p in profile_mgr.profiles:
		var pid := String(p["id"])
		var pname := String(p["name"])
		var is_cur := (pid == active_id)
		var ps := profile_mgr.get_profile_summary(pid)

		var row := PanelContainer.new()
		var accent := Color(0.86, 0.70, 0.34, 0.90) if is_cur else Color(0.32, 0.38, 0.48, 0.45)
		var bg := Color(0.11, 0.10, 0.08, 0.92) if is_cur else Color(0.06, 0.07, 0.10, 0.84)
		row.add_theme_stylebox_override("panel", ThemeFactory.accent_card(bg, accent, true, 7, 12, 8))
		profiles_list_box.add_child(row)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		row.add_child(hb)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		hb.add_child(info)

		var nl := Label.new()
		nl.text = ("★ " if is_cur else "") + pname
		ThemeFactory.apply_bold_font(nl, 14, Color(0.98, 0.90, 0.58) if is_cur else Color(0.90, 0.92, 0.96))
		info.add_child(nl)

		var run_tag := "Active: Age %d T%d" % [int(ps["active_run_age"]), int(ps["active_run_turn"])] if bool(ps["has_active_run"]) else "No active run"
		var sl := Label.new()
		sl.text = "%d EP · %d DNA · %d Runs · Best %d · %s" % [
			int(ps["evolution_points"]), int(ps["dna_ranks"]), int(ps["total_runs"]), int(ps["best_score"]), run_tag
		]
		sl.add_theme_font_size_override("font_size", 11)
		sl.add_theme_color_override("font_color", Color(0.68, 0.72, 0.80))
		info.add_child(sl)

		if is_cur:
			var act_lbl := Label.new()
			act_lbl.text = "ACTIVE"
			act_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			ThemeFactory.apply_bold_font(act_lbl, 11, Color(0.45, 0.92, 0.68))
			hb.add_child(act_lbl)
		else:
			var sel_btn := Button.new()
			sel_btn.name = "SelectProfile_" + pid
			sel_btn.text = "Load"
			sel_btn.custom_minimum_size = Vector2(64, 30)
			ThemeFactory.apply_button_style(sel_btn, "stone")
			sel_btn.pressed.connect(func():
				if profile_mgr.select_profile(pid):
					profile_changed.emit(pid)
					refresh()
			)
			hb.add_child(sel_btn)

		var del_btn := Button.new()
		del_btn.name = "DeleteProfile_" + pid
		del_btn.text = "✕"
		del_btn.tooltip_text = "Delete Profile"
		del_btn.custom_minimum_size = Vector2(30, 30)
		ThemeFactory.apply_button_style(del_btn, "ghost")
		del_btn.pressed.connect(func():
			_pending_delete_id = pid
			delete_confirm_dialog.dialog_text = "Permanently delete profile \"%s\" and all its save data (EP, DNA Helix, active run)?\n\nThis cannot be undone." % pname
			delete_confirm_dialog.popup_centered()
		)
		hb.add_child(del_btn)


func _on_create_profile() -> void:
	if profile_mgr == null:
		return
	var pname := new_profile_input.text.strip_edges()
	var entry := profile_mgr.create_profile(pname)
	new_profile_input.text = ""
	profile_changed.emit(String(entry["id"]))
	refresh()


func _build_ui() -> void:
	# Subtle translucent cosmic vignette so the live 3D DNA Helix glows through!
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.56)
	add_child(dim)

	# Centered Title Header
	var title_box := VBoxContainer.new()
	title_box.anchor_left = 0.5
	title_box.anchor_right = 0.5
	title_box.offset_left = -520
	title_box.offset_right = 520
	title_box.offset_top = 42
	title_box.offset_bottom = 148
	title_box.add_theme_constant_override("separation", 4)
	add_child(title_box)

	var main_title := Label.new()
	main_title.text = "THE GREAT FILTER"
	main_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeFactory.apply_display_font(main_title, 48, Color(0.99, 0.91, 0.62))
	main_title.add_theme_color_override("font_shadow_color", Color(0.01, 0.02, 0.05, 0.92))
	main_title.add_theme_constant_override("shadow_offset_x", 0)
	main_title.add_theme_constant_override("shadow_offset_y", 3)
	main_title.add_theme_constant_override("shadow_outline_size", 6)
	title_box.add_child(main_title)

	var sub_wrap := CenterContainer.new()
	title_box.add_child(sub_wrap)
	var sub_pill := PanelContainer.new()
	sub_pill.add_theme_stylebox_override("panel", ThemeFactory.pill_box(Color(0.03, 0.04, 0.08, 0.78), Color(0.66, 0.56, 0.34, 0.36), 12, 16, 4))
	sub_wrap.add_child(sub_pill)
	var subtitle := Label.new()
	subtitle.text = "LEAD HUMANITY THROUGH THE AGES  ·  SURVIVE THE HORIZON  ·  EVOLVE THE GENOME"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98))
	sub_pill.add_child(subtitle)

	# Main Centered Dual-Column Glass Panel
	var card := PanelContainer.new()
	card.name = "HomeMainPanel"
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -530
	card.offset_right = 530
	card.offset_top = -236
	card.offset_bottom = 294
	var csb := ThemeFactory.modal_panel(14)
	csb.bg_color = Color(0.055, 0.068, 0.095, 0.92)
	csb.content_margin_left = 24
	csb.content_margin_right = 24
	csb.content_margin_top = 22
	csb.content_margin_bottom = 22
	card.add_theme_stylebox_override("panel", csb)
	add_child(card)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	card.add_child(cols)

	# --- LEFT COLUMN: Active Lineage + Play Buttons ---
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(440, 0)
	left.add_theme_constant_override("separation", 12)
	cols.add_child(left)

	var l_hdr := Label.new()
	l_hdr.text = "ACTIVE LINEAGE"
	ThemeFactory.apply_bold_font(l_hdr, 11, Color(0.66, 0.74, 0.86))
	left.add_child(l_hdr)

	active_name_lbl = Label.new()
	active_name_lbl.text = "LINEAGE 1"
	ThemeFactory.apply_display_font(active_name_lbl, 28, Color(0.98, 0.91, 0.62))
	left.add_child(active_name_lbl)

	active_status_lbl = Label.new()
	active_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	active_status_lbl.add_theme_font_size_override("font_size", 13)
	left.add_child(active_status_lbl)

	var stats_box := PanelContainer.new()
	stats_box.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.04, 0.05, 0.08, 0.86), Color(0.42, 0.46, 0.56, 0.30), 8, 14, 12))
	left.add_child(stats_box)
	active_stats_lbl = Label.new()
	active_stats_lbl.add_theme_font_size_override("font_size", 13)
	active_stats_lbl.add_theme_color_override("font_color", Color(0.88, 0.86, 0.82))
	stats_box.add_child(active_stats_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(spacer)

	continue_btn = Button.new()
	continue_btn.name = "ContinueRunBtn"
	continue_btn.text = "▶  CONTINUE RUN"
	continue_btn.custom_minimum_size = Vector2(0, 50)
	ThemeFactory.apply_display_font(continue_btn, 16, Color(0.90, 0.98, 0.92))
	ThemeFactory.apply_button_style(continue_btn, "emerald")
	continue_btn.pressed.connect(func(): continue_run_requested.emit())
	left.add_child(continue_btn)

	new_run_btn = Button.new()
	new_run_btn.name = "NewRunBtn"
	new_run_btn.text = "▶  START NEW RUN"
	new_run_btn.custom_minimum_size = Vector2(0, 48)
	ThemeFactory.apply_display_font(new_run_btn, 15, Color(1.0, 0.95, 0.80))
	ThemeFactory.apply_button_style(new_run_btn, "gold")
	new_run_btn.pressed.connect(func(): new_run_requested.emit())
	left.add_child(new_run_btn)

	genome_btn = Button.new()
	genome_btn.name = "HomeGenomeBtn"
	genome_btn.text = "3D HUMAN GENOME HELIX"
	genome_btn.custom_minimum_size = Vector2(0, 42)
	genome_btn.add_theme_font_size_override("font_size", 13)
	ThemeFactory.apply_button_style(genome_btn, "stone")
	genome_btn.pressed.connect(func(): open_genome_requested.emit())
	left.add_child(genome_btn)

	var quit_btn := Button.new()
	quit_btn.name = "QuitBtn"
	quit_btn.text = "Quit to Desktop"
	quit_btn.custom_minimum_size = Vector2(0, 34)
	ThemeFactory.apply_button_style(quit_btn, "ghost")
	quit_btn.pressed.connect(func(): quit_requested.emit())
	left.add_child(quit_btn)

	# Vertical Divider
	cols.add_child(VSeparator.new())

	# --- RIGHT COLUMN: Save Profiles Manager ---
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	cols.add_child(right)

	var r_hdr := Label.new()
	r_hdr.text = "SAVE PROFILES"
	ThemeFactory.apply_display_font(r_hdr, 17, Color(0.96, 0.88, 0.60))
	right.add_child(r_hdr)

	var r_sub := Label.new()
	r_sub.text = "Each profile maintains its own 3D Genome Helix, Extinction Archive, and mid-run save file."
	r_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r_sub.add_theme_font_size_override("font_size", 11)
	r_sub.add_theme_color_override("font_color", Color(0.68, 0.72, 0.80))
	right.add_child(r_sub)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(scroll)

	profiles_list_box = VBoxContainer.new()
	profiles_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	profiles_list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(profiles_list_box)

	# Create New Profile bar
	var create_row := HBoxContainer.new()
	create_row.add_theme_constant_override("separation", 8)
	right.add_child(create_row)

	new_profile_input = LineEdit.new()
	new_profile_input.name = "NewProfileInput"
	new_profile_input.placeholder_text = "New profile name (e.g. Hardcore, Nomads)..."
	new_profile_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_profile_input.custom_minimum_size = Vector2(0, 38)
	new_profile_input.text_submitted.connect(func(_t): _on_create_profile())
	create_row.add_child(new_profile_input)

	create_btn = Button.new()
	create_btn.name = "CreateProfileBtn"
	create_btn.text = "+ Create Profile"
	create_btn.custom_minimum_size = Vector2(142, 38)
	ThemeFactory.apply_button_style(create_btn, "stone")
	create_btn.pressed.connect(_on_create_profile)
	create_row.add_child(create_btn)

	# Delete Profile Confirmation Dialog
	delete_confirm_dialog = ConfirmationDialog.new()
	delete_confirm_dialog.title = "Delete Save Profile"
	delete_confirm_dialog.ok_button_text = "Delete Profile"
	delete_confirm_dialog.confirmed.connect(func():
		if not _pending_delete_id.is_empty():
			var del_id := _pending_delete_id
			_pending_delete_id = ""
			profile_mgr.delete_profile(del_id)
			profile_changed.emit(profile_mgr.active_profile_id)
			refresh()
	)
	add_child(delete_confirm_dialog)
