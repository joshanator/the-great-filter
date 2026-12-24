class_name HomeScreen
extends Control

## Atmospheric Title & Multi-Profile Save Manager Screen for The Great Filter.
## Renders cleanly over the live rotating 3D Human Genome Helix in cosmic space.

signal continue_run_requested()
signal new_run_requested(region_id: String, ascension_tier: int, custom_seed: int, seed_label: String, is_daily: bool)
signal open_genome_requested()
signal open_codex_requested(tab: String)
signal open_settings_requested()
signal profile_changed(profile_id: String)
signal quit_requested()

var profile_mgr: ProfileManager
var data: DataLoader
var save: SaveManager
var sfx: Node = null

var active_name_lbl: Label
var active_status_lbl: Label
var active_stats_lbl: Label
var cradle_picker: OptionButton
var cradle_trait_lbl: Label
var ascension_picker: OptionButton
var ascension_info_lbl: Label
var seed_input: LineEdit
var daily_seed_btn: Button
var seed_info_lbl: Label
var _daily_mode_active: bool = false
var _daily_config: Dictionary = {}
var _suppress_seed_signals: bool = false
var continue_btn: Button
var new_run_btn: Button
var genome_btn: Button
var codex_btn: Button
var profiles_list_box: VBoxContainer
var new_profile_input: LineEdit
var create_btn: Button
var lineage_highlights_panel: PanelContainer
var lineage_highlights_lbl: Label
var hall_record_panel: PanelContainer
var hall_record_lbl: Label
var delete_confirm_modal: ColorRect
var delete_confirm_summary: Label
var _pending_delete_id: String = ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = ThemeFactory.build_global_theme()
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		if delete_confirm_modal != null and delete_confirm_modal.visible:
			if ke.keycode == KEY_ESCAPE:
				_close_delete_modal(true)
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
				_confirm_delete_profile()
				get_viewport().set_input_as_handled()
			return
		# Don't steal typing keys while a LineEdit has focus!
		var focused := get_viewport().gui_get_focus_owner()
		if focused is LineEdit or focused is TextEdit:
			if ke.keycode == KEY_ESCAPE:
				focused.release_focus()
				get_viewport().set_input_as_handled()
			return
		if ke.keycode == KEY_G:
			if sfx != null:
				sfx.play("dna", 0.02)
			open_genome_requested.emit()
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_V:
			if sfx != null:
				sfx.play("click", 0.03)
			open_codex_requested.emit("archive")
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_D:
			if sfx != null:
				sfx.play("click", 0.03)
			_toggle_daily_earth()
			get_viewport().set_input_as_handled()
		elif ke.keycode >= KEY_0 and ke.keycode <= KEY_5:
			if select_cradle_index(int(ke.keycode) - int(KEY_0)):
				get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER or ke.keycode == KEY_SPACE:
			if not trigger_primary_launch().is_empty():
				get_viewport().set_input_as_handled()


func select_cradle_index(idx: int) -> bool:
	if cradle_picker == null or idx < 0 or idx >= cradle_picker.item_count:
		return false
	if _daily_mode_active:
		_daily_mode_active = false
		_update_seed_info_label()
		_refresh_start_button_label()
	cradle_picker.select(idx)
	_update_cradle_trait_label()
	if sfx != null:
		sfx.play("click", 0.03)
	return true


func trigger_primary_launch() -> String:
	if continue_btn != null and continue_btn.visible:
		if sfx != null:
			sfx.play("era", 0.02)
		continue_run_requested.emit()
		return "continue"
	if new_run_btn != null and new_run_btn.visible:
		if sfx != null:
			sfx.play("era", 0.02)
		_emit_start_new_run()
		return "new_run"
	return ""


func open_delete_profile_modal(pid: String, pname: String) -> void:
	_pending_delete_id = pid
	if sfx != null:
		sfx.play("warn", 0.02)
	if delete_confirm_summary != null:
		delete_confirm_summary.text = "Permanently delete profile \"%s\" and all of its save data (Evolution Points, 3D Genome Helix, Extinction Archive, and any active run)?\n\nThis action cannot be undone." % pname
	if delete_confirm_modal != null:
		delete_confirm_modal.visible = true


func _close_delete_modal(play_sfx: bool = false) -> void:
	_pending_delete_id = ""
	if play_sfx and sfx != null:
		sfx.play("click", 0.03)
	if delete_confirm_modal != null:
		delete_confirm_modal.visible = false


func _confirm_delete_profile() -> void:
	var del_id := _pending_delete_id
	_close_delete_modal(false)
	if not del_id.is_empty() and profile_mgr != null:
		if sfx != null:
			sfx.play("purge", 0.02)
		profile_mgr.delete_profile(del_id)
		profile_changed.emit(profile_mgr.active_profile_id)
		refresh()


func _sync_viewport_size() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func bind(pm: ProfileManager, loader: DataLoader, save_mgr: SaveManager = null) -> void:
	profile_mgr = pm
	data = loader
	save = save_mgr
	_populate_cradles()
	_populate_ascensions()
	refresh()


func _populate_cradles() -> void:
	if cradle_picker == null or data == null:
		return
	var prev_sel := cradle_picker.selected
	cradle_picker.clear()
	cradle_picker.add_item("Random Earth Cradle", 0)
	for i in range(data.regions.size()):
		var reg: Dictionary = data.regions[i]
		cradle_picker.add_item(String(reg.get("name", "Region")), i + 1)
	if prev_sel >= 0 and prev_sel < cradle_picker.item_count:
		cradle_picker.select(prev_sel)
	else:
		cradle_picker.select(0)
	_update_cradle_trait_label()


func _update_cradle_trait_label() -> void:
	if cradle_trait_lbl == null or cradle_picker == null or data == null:
		return
	if cradle_picker.selected <= 0:
		cradle_trait_lbl.text = "Randomly select one of %d historic Earth cradles (each grants unique biome & starting traits)." % data.regions.size()
		cradle_trait_lbl.add_theme_color_override("font_color", Color(0.72, 0.78, 0.86))
	else:
		var idx := cradle_picker.selected - 1
		if idx >= 0 and idx < data.regions.size():
			var reg: Dictionary = data.regions[idx]
			var tshort := String(reg.get("trait", {}).get("short", ""))
			cradle_trait_lbl.text = "★ " + (tshort if not tshort.is_empty() else String(reg.get("description", "")))
			cradle_trait_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))


func _populate_ascensions() -> void:
	if ascension_picker == null:
		return
	var prev_sel := ascension_picker.selected
	var max_u := save.highest_ascension_unlocked if save != null else 0
	ascension_picker.clear()
	for i in range(GameState.ASCENSION_TIERS.size()):
		var info: Dictionary = GameState.ASCENSION_TIERS[i]
		var unlocked := i <= max_u
		var lbl := String(info["name"])
		if i > 0:
			lbl += " (+%d%% EP)" % int(round((float(info["ep_mult"]) - 1.0) * 100.0))
		if not unlocked:
			lbl += " [LOCKED]"
		ascension_picker.add_item(lbl, i)
		ascension_picker.set_item_disabled(i, not unlocked)
	if prev_sel >= 0 and prev_sel <= max_u and prev_sel < ascension_picker.item_count:
		ascension_picker.select(prev_sel)
	else:
		ascension_picker.select(0)
	_update_ascension_label()


func _update_ascension_label() -> void:
	if ascension_info_lbl == null or ascension_picker == null:
		return
	var tier := clampi(ascension_picker.selected, 0, GameState.ASCENSION_TIERS.size() - 1)
	var info := GameState.get_ascension_info(tier)
	var max_u := save.highest_ascension_unlocked if save != null else 0
	var next_hint := ""
	if max_u == 0:
		next_hint = "  ·  Reach Age 3 to unlock Filter II"
	elif max_u == 1:
		next_hint = "  ·  Reach Age 6 to unlock Filter III"
	elif max_u == 2:
		next_hint = "  ·  Reach Age 10 to unlock Filter IV"
	ascension_info_lbl.text = String(info.get("desc", "")) + next_hint
	ascension_info_lbl.add_theme_color_override("font_color", Color(0.98, 0.72, 0.46) if tier > 0 else Color(0.72, 0.80, 0.88))


func _get_selected_region_id() -> String:
	if cradle_picker == null or data == null or cradle_picker.selected <= 0:
		return ""
	var idx := cradle_picker.selected - 1
	if idx >= 0 and idx < data.regions.size():
		return String(data.regions[idx]["id"])
	return ""


func _get_selected_ascension_tier() -> int:
	if ascension_picker == null:
		return 0
	var max_u := save.highest_ascension_unlocked if save != null else 0
	return clampi(ascension_picker.selected, 0, max_u)


func _select_region_by_id(region_id: String) -> void:
	if cradle_picker == null or data == null:
		return
	for i in range(data.regions.size()):
		if String(data.regions[i].get("id", "")) == region_id:
			cradle_picker.select(i + 1)
			_update_cradle_trait_label()
			return


func _toggle_daily_earth() -> void:
	if data == null:
		return
	if _daily_mode_active:
		_daily_mode_active = false
		if sfx != null:
			sfx.play("click", -0.04)
		_suppress_seed_signals = true
		if seed_input != null:
			seed_input.text = ""
		_suppress_seed_signals = false
	else:
		_daily_config = GameState.get_daily_challenge_config(data)
		_daily_mode_active = true
		if sfx != null:
			sfx.play("eureka", 0.02)
		_suppress_seed_signals = true
		_select_region_by_id(String(_daily_config["region_id"]))
		if seed_input != null:
			seed_input.text = String(_daily_config["label"])
		_suppress_seed_signals = false
	_update_seed_info_label()
	_refresh_start_button_label()


func _on_seed_text_changed(_new_text: String) -> void:
	if _suppress_seed_signals:
		return
	if _daily_mode_active:
		_daily_mode_active = false
	_update_seed_info_label()
	_refresh_start_button_label()


func _update_seed_info_label() -> void:
	if seed_info_lbl == null:
		return
	if daily_seed_btn != null:
		ThemeFactory.apply_button_style(daily_seed_btn, "gold" if _daily_mode_active else "cyan")
		daily_seed_btn.text = "★ DAILY ON [D]" if _daily_mode_active else "★ DAILY EARTH [D]"
	if _daily_mode_active and not _daily_config.is_empty():
		seed_info_lbl.text = "★ Global Daily Challenge (%s): %s · Seed #%d" % [
			String(_daily_config["date"]), String(_daily_config["region_name"]), int(_daily_config["seed"])
		]
		seed_info_lbl.add_theme_color_override("font_color", Color(0.56, 0.94, 1.0))
	elif seed_input != null and not seed_input.text.strip_edges().is_empty():
		var parsed := GameState.parse_seed_input(seed_input.text)
		seed_info_lbl.text = "Deterministic Custom Seed: %s (Map, Deck & Horizon locked!)" % [
			"%s · #%d" % [String(parsed["label"]), int(parsed["seed"])] if String(parsed["label"]) != ("#%d" % int(parsed["seed"])) else "#%d" % int(parsed["seed"])
		]
		seed_info_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	else:
		seed_info_lbl.text = "Leave blank for a random Earth seed, enter any code, or try Today's Daily Earth."
		seed_info_lbl.add_theme_color_override("font_color", Color(0.64, 0.70, 0.78))


func _refresh_start_button_label() -> void:
	if new_run_btn == null:
		return
	var has_run := continue_btn != null and continue_btn.visible
	if _daily_mode_active:
		new_run_btn.text = "★  PLAY TODAY'S DAILY EARTH" + ("  (Replaces Active)" if has_run else "  (Enter)")
	elif has_run:
		new_run_btn.text = "✦  START NEW RUN  (Replaces Active Run)"
	else:
		new_run_btn.text = "▶  START NEW RUN  (Enter)"


func _emit_start_new_run() -> void:
	var tier := _get_selected_ascension_tier()
	if _daily_mode_active and not _daily_config.is_empty():
		new_run_requested.emit(
			String(_daily_config["region_id"]),
			tier,
			int(_daily_config["seed"]),
			String(_daily_config["label"]),
			true
		)
		return
	var raw_seed := seed_input.text if seed_input != null else ""
	var parsed := GameState.parse_seed_input(raw_seed)
	new_run_requested.emit(
		_get_selected_region_id(),
		tier,
		int(parsed["seed"]),
		String(parsed["label"]),
		false
	)


func refresh() -> void:
	if profile_mgr == null:
		return
	_populate_ascensions()
	_update_cradle_trait_label()
	_update_seed_info_label()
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
		continue_btn.text = "▶  CONTINUE RUN  (Age %d · T%d · Enter)" % [int(summ["active_run_age"]), int(summ["active_run_turn"])]
	else:
		active_status_lbl.text = "○ Ready to begin a new lineage across the Ages"
		active_status_lbl.add_theme_color_override("font_color", Color(0.76, 0.74, 0.68))
		continue_btn.visible = false
	_refresh_start_button_label()

	var total_threats := data.threats.size() if data != null else 53
	var total_techs := data.techs.size() if data != null else 170
	var surv_cnt := save.threats_survived_archive.size() if save != null else 0
	var tech_cnt := save.tech_chronicle.size() if save != null else 0
	var hist_cnt := save.run_history.size() if save != null else 0
	var display_runs := maxi(int(summ["total_runs"]), hist_cnt)
	active_stats_lbl.text = "Evolution Points: %d EP   ·   DNA Ranks: %d\nRuns Played: %d   ·   Best Score: %d   ·   Highest Age: %d\nArchive: %d/%d Filters Seen (%d Survived)   ·   Techs: %d/%d" % [
		int(summ["evolution_points"]),
		int(summ["dna_ranks"]),
		display_runs,
		int(summ["best_score"]),
		int(summ["highest_age_reached"]),
		int(summ["extinctions_archived"]),
		total_threats,
		surv_cnt,
		tech_cnt,
		total_techs,
	]
	if codex_btn != null:
		codex_btn.text = "CODEX (V)  ·  %d/%d · %d Runs" % [
			int(summ["extinctions_archived"]), total_threats, hist_cnt
		]
	if lineage_highlights_lbl != null:
		var ach_have := save.steam_achievements.size() if save != null else 0
		var ach_tot := RunScorer.ACHIEVEMENT_CATALOG.size()
		var ep_now := int(summ["evolution_points"])
		var ready_dna := 0
		if data != null and save != null:
			var gt := GenomeTree.new(data, save)
			ready_dna = gt.get_affordable_unlocks(99).size()
		var dna_line := ""
		if ready_dna > 0:
			if has_run:
				dna_line = "✦ %d DNA Upgrade%s Banked (%d EP · spend between runs)" % [ready_dna, "" if ready_dna == 1 else "s", ep_now]
			else:
				dna_line = "✦ %d DNA Upgrade%s Ready in 3D Helix! (%d EP banked)" % [ready_dna, "" if ready_dna == 1 else "s", ep_now]
		else:
			dna_line = "○ %d EP banked — earn more EP to evolve DNA traits" % ep_now
		lineage_highlights_lbl.text = "%s\n★ Steam Achievements: %d / %d Unlocked   ·   Filter Tier Unlocked: %s" % [
			dna_line,
			ach_have,
			ach_tot,
			String(GameState.get_ascension_info(save.highest_ascension_unlocked if save != null else 0).get("short", "Filter I")),
		]
		lineage_highlights_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56) if (ready_dna > 0 and has_run) else (Color(0.76, 0.98, 0.86) if ready_dna > 0 else Color(0.76, 0.82, 0.90)))
	if hall_record_lbl != null:
		var best_run: Dictionary = {}
		if save != null:
			for r in save.run_history:
				var r_sc := int(r.get("total_score", r.get("score", 0)))
				var b_sc := int(best_run.get("total_score", best_run.get("score", -1)))
				if best_run.is_empty() or r_sc > b_sc:
					best_run = r
		if not best_run.is_empty():
			var b_title := String(best_run.get("civ_title", "First Lineage"))
			var b_age := int(best_run.get("age_reached", best_run.get("age", 1)))
			var b_score := int(best_run.get("total_score", best_run.get("score", 0)))
			var b_cause := String(best_run.get("fatal_threat_name", best_run.get("cause_name", "Great Filter")))
			var b_win := bool(best_run.get("victory", false))
			var b_seed := String(best_run.get("run_seed_label", best_run.get("seed_label", "")))
			hall_record_lbl.text = "★ GREATEST CIVILIZATION RECORD\n%s — %s\nAge %d  ·  Score %d  ·  %s%s" % [
				b_title,
				"TRANSCENDED THE GREAT FILTER!" if b_win else ("Fell to " + b_cause),
				b_age, b_score,
				String(best_run.get("region_name", "Earth")),
				("  ·  Seed " + b_seed) if not b_seed.is_empty() else "",
			]
			hall_record_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62) if b_win else Color(0.86, 0.88, 0.94))
		else:
			var dcfg := GameState.get_daily_challenge_config(data) if data != null else {}
			hall_record_lbl.text = "★ HALL OF CIVILIZATIONS\nComplete your first run to immortalize your lineage's Epitaph & Score.\nToday's Global Daily Earth: %s (%s)" % [
				String(dcfg.get("region_name", "Earth")), String(dcfg.get("label", "DAILY"))
			]
			hall_record_lbl.add_theme_color_override("font_color", Color(0.72, 0.80, 0.90))

	# Rebuild Save Profiles list
	for ch in profiles_list_box.get_children():
		profiles_list_box.remove_child(ch)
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
					if sfx != null:
						sfx.play("click", 0.03)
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
		del_btn.pressed.connect(func(): open_delete_profile_modal(pid, pname))
		hb.add_child(del_btn)


func _on_create_profile() -> void:
	if profile_mgr == null:
		return
	var pname := new_profile_input.text.strip_edges()
	var entry := profile_mgr.create_profile(pname)
	new_profile_input.text = ""
	if sfx != null:
		sfx.play("buy", 0.02)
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
	title_box.offset_top = 16
	title_box.offset_bottom = 108
	title_box.add_theme_constant_override("separation", 4)
	add_child(title_box)

	var main_title := Label.new()
	main_title.text = "THE GREAT FILTER"
	main_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeFactory.apply_display_font(main_title, 42, Color(0.99, 0.91, 0.62))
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
	card.offset_left = -560
	card.offset_right = 560
	card.offset_top = -276
	card.offset_bottom = 376
	var csb := ThemeFactory.modal_panel(14)
	csb.bg_color = Color(0.055, 0.068, 0.095, 0.92)
	csb.content_margin_left = 24
	csb.content_margin_right = 24
	csb.content_margin_top = 18
	csb.content_margin_bottom = 18
	card.add_theme_stylebox_override("panel", csb)
	add_child(card)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	card.add_child(cols)

	# --- LEFT COLUMN: Active Lineage + Run Setup + Play Buttons ---
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(490, 0)
	left.add_theme_constant_override("separation", 7)
	cols.add_child(left)

	var l_hdr := Label.new()
	l_hdr.text = "ACTIVE LINEAGE"
	ThemeFactory.apply_bold_font(l_hdr, 11, Color(0.66, 0.74, 0.86))
	left.add_child(l_hdr)

	active_name_lbl = Label.new()
	active_name_lbl.text = "LINEAGE 1"
	ThemeFactory.apply_display_font(active_name_lbl, 24, Color(0.98, 0.91, 0.62))
	left.add_child(active_name_lbl)

	active_status_lbl = Label.new()
	active_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	active_status_lbl.add_theme_font_size_override("font_size", 12)
	left.add_child(active_status_lbl)

	var stats_box := PanelContainer.new()
	stats_box.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.04, 0.05, 0.08, 0.86), Color(0.42, 0.46, 0.56, 0.30), 8, 12, 8))
	left.add_child(stats_box)
	active_stats_lbl = Label.new()
	active_stats_lbl.add_theme_font_size_override("font_size", 12)
	active_stats_lbl.add_theme_color_override("font_color", Color(0.88, 0.86, 0.82))
	stats_box.add_child(active_stats_lbl)

	# New Run Setup Well: Earth Starting Cradle, Great Filter Ascension Tier & Shareable/Daily Seed!
	var setup_box := PanelContainer.new()
	setup_box.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.045, 0.058, 0.09, 0.90), Color(0.68, 0.56, 0.30, 0.36), 8, 12, 8))
	left.add_child(setup_box)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 5)
	setup_box.add_child(sv)

	var c_row := HBoxContainer.new()
	c_row.add_theme_constant_override("separation", 8)
	sv.add_child(c_row)
	var c_lbl := Label.new()
	c_lbl.text = "CRADLE"
	c_lbl.custom_minimum_size = Vector2(76, 0)
	ThemeFactory.apply_bold_font(c_lbl, 11, Color(0.86, 0.78, 0.54))
	c_row.add_child(c_lbl)
	cradle_picker = OptionButton.new()
	cradle_picker.name = "HomeCradlePicker"
	cradle_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cradle_picker.custom_minimum_size = Vector2(0, 28)
	ThemeFactory.apply_button_style(cradle_picker, "stone")
	cradle_picker.item_selected.connect(func(_i: int):
		if sfx != null:
			sfx.play("click", 0.03)
		if not _suppress_seed_signals and _daily_mode_active:
			_daily_mode_active = false
			_update_seed_info_label()
			_refresh_start_button_label()
		_update_cradle_trait_label()
	)
	c_row.add_child(cradle_picker)

	cradle_trait_lbl = Label.new()
	cradle_trait_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cradle_trait_lbl.add_theme_font_size_override("font_size", 11)
	sv.add_child(cradle_trait_lbl)

	var a_row := HBoxContainer.new()
	a_row.add_theme_constant_override("separation", 8)
	sv.add_child(a_row)
	var a_lbl := Label.new()
	a_lbl.text = "FILTER TIER"
	a_lbl.custom_minimum_size = Vector2(76, 0)
	ThemeFactory.apply_bold_font(a_lbl, 11, Color(0.96, 0.64, 0.42))
	a_row.add_child(a_lbl)
	ascension_picker = OptionButton.new()
	ascension_picker.name = "HomeAscensionPicker"
	ascension_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ascension_picker.custom_minimum_size = Vector2(0, 28)
	ThemeFactory.apply_button_style(ascension_picker, "stone")
	ascension_picker.item_selected.connect(func(_i: int):
		if sfx != null:
			sfx.play("click", 0.03)
		_update_ascension_label()
	)
	a_row.add_child(ascension_picker)

	ascension_info_lbl = Label.new()
	ascension_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ascension_info_lbl.add_theme_font_size_override("font_size", 10)
	sv.add_child(ascension_info_lbl)

	var s_row := HBoxContainer.new()
	s_row.add_theme_constant_override("separation", 8)
	sv.add_child(s_row)
	var s_lbl := Label.new()
	s_lbl.text = "RUN SEED"
	s_lbl.custom_minimum_size = Vector2(76, 0)
	ThemeFactory.apply_bold_font(s_lbl, 11, Color(0.56, 0.88, 1.0))
	s_row.add_child(s_lbl)
	seed_input = LineEdit.new()
	seed_input.name = "HomeSeedInput"
	seed_input.placeholder_text = "Random (or enter custom seed)..."
	seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_input.custom_minimum_size = Vector2(0, 28)
	seed_input.add_theme_font_size_override("font_size", 12)
	seed_input.text_changed.connect(_on_seed_text_changed)
	s_row.add_child(seed_input)

	daily_seed_btn = Button.new()
	daily_seed_btn.name = "HomeDailyEarthBtn"
	daily_seed_btn.text = "★ DAILY EARTH"
	daily_seed_btn.tooltip_text = "Lock in Today's Global Daily Earth Challenge Seed & Cradle (UTC date)."
	daily_seed_btn.custom_minimum_size = Vector2(126, 28)
	daily_seed_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_button_style(daily_seed_btn, "cyan")
	daily_seed_btn.pressed.connect(_toggle_daily_earth)
	s_row.add_child(daily_seed_btn)

	seed_info_lbl = Label.new()
	seed_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	seed_info_lbl.add_theme_font_size_override("font_size", 10)
	sv.add_child(seed_info_lbl)

	lineage_highlights_panel = PanelContainer.new()
	lineage_highlights_panel.name = "LineageHighlightsPanel"
	lineage_highlights_panel.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.05, 0.09, 0.11, 0.88), Color(0.34, 0.72, 0.66, 0.42), 8, 12, 8))
	left.add_child(lineage_highlights_panel)
	lineage_highlights_lbl = Label.new()
	lineage_highlights_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lineage_highlights_lbl.add_theme_font_size_override("font_size", 11)
	lineage_highlights_panel.add_child(lineage_highlights_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(spacer)

	continue_btn = Button.new()
	continue_btn.name = "ContinueRunBtn"
	continue_btn.focus_mode = Control.FOCUS_NONE
	continue_btn.text = "▶  CONTINUE RUN  (Enter)"
	continue_btn.custom_minimum_size = Vector2(0, 42)
	ThemeFactory.apply_display_font(continue_btn, 15, Color(0.90, 0.98, 0.92))
	ThemeFactory.apply_button_style(continue_btn, "emerald")
	continue_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("era", 0.02)
		continue_run_requested.emit()
	)
	left.add_child(continue_btn)

	new_run_btn = Button.new()
	new_run_btn.name = "NewRunBtn"
	new_run_btn.focus_mode = Control.FOCUS_NONE
	new_run_btn.text = "▶  START NEW RUN  (Enter)"
	new_run_btn.custom_minimum_size = Vector2(0, 42)
	ThemeFactory.apply_display_font(new_run_btn, 15, Color(1.0, 0.95, 0.80))
	ThemeFactory.apply_button_style(new_run_btn, "gold")
	new_run_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("era", 0.02)
		_emit_start_new_run()
	)
	left.add_child(new_run_btn)

	var meta_row := HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 8)
	left.add_child(meta_row)

	genome_btn = Button.new()
	genome_btn.name = "HomeGenomeBtn"
	genome_btn.focus_mode = Control.FOCUS_NONE
	genome_btn.text = "3D GENOME HELIX (G)"
	genome_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	genome_btn.custom_minimum_size = Vector2(0, 38)
	genome_btn.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(genome_btn, "cyan")
	genome_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("dna", 0.02)
		open_genome_requested.emit()
	)
	meta_row.add_child(genome_btn)

	codex_btn = Button.new()
	codex_btn.name = "HomeCodexBtn"
	codex_btn.text = "EXTINCTION ARCHIVE & CODEX"
	codex_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_btn.custom_minimum_size = Vector2(0, 38)
	codex_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_button_style(codex_btn, "stone")
	codex_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("click", 0.03)
		open_codex_requested.emit("archive")
	)
	meta_row.add_child(codex_btn)

	var sys_row := HBoxContainer.new()
	sys_row.add_theme_constant_override("separation", 8)
	left.add_child(sys_row)

	var settings_btn := Button.new()
	settings_btn.name = "HomeSettingsBtn"
	settings_btn.text = "Settings & Controls (F1)"
	settings_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_btn.custom_minimum_size = Vector2(0, 32)
	settings_btn.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(settings_btn, "ghost")
	settings_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("click", 0.03)
		open_settings_requested.emit()
	)
	sys_row.add_child(settings_btn)

	var quit_btn := Button.new()
	quit_btn.name = "QuitBtn"
	quit_btn.text = "Quit to Desktop"
	quit_btn.custom_minimum_size = Vector2(154, 32)
	quit_btn.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(quit_btn, "ghost")
	quit_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("click", -0.04)
		quit_requested.emit()
	)
	sys_row.add_child(quit_btn)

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

	hall_record_panel = PanelContainer.new()
	hall_record_panel.name = "HallRecordPanel"
	hall_record_panel.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.055, 0.062, 0.095, 0.90), Color(0.76, 0.62, 0.30, 0.42), 8, 12, 8))
	right.add_child(hall_record_panel)
	hall_record_lbl = Label.new()
	hall_record_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hall_record_lbl.add_theme_font_size_override("font_size", 11)
	hall_record_panel.add_child(hall_record_lbl)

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

	# Bespoke Crimson-Obsidian Delete Profile Confirmation Overlay (replaces raw OS ConfirmationDialog!)
	delete_confirm_modal = ColorRect.new()
	delete_confirm_modal.name = "DeleteProfileConfirmModal"
	delete_confirm_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	delete_confirm_modal.color = Color(0.01, 0.015, 0.03, 0.78)
	delete_confirm_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	delete_confirm_modal.visible = false
	add_child(delete_confirm_modal)

	var d_center := CenterContainer.new()
	d_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	delete_confirm_modal.add_child(d_center)

	var d_card := PanelContainer.new()
	d_card.custom_minimum_size = Vector2(468, 0)
	var d_sb := ThemeFactory.modal_panel(12)
	d_sb.bg_color = Color(0.065, 0.055, 0.075, 0.97)
	d_sb.border_color = Color(0.92, 0.36, 0.32, 0.86)
	d_sb.content_margin_left = 22
	d_sb.content_margin_right = 22
	d_sb.content_margin_top = 20
	d_sb.content_margin_bottom = 20
	d_card.add_theme_stylebox_override("panel", d_sb)
	d_center.add_child(d_card)

	var d_v := VBoxContainer.new()
	d_v.add_theme_constant_override("separation", 12)
	d_card.add_child(d_v)

	var d_chip := ThemeFactory.make_chip(
		"⚠  PERMANENT ERASURE",
		Color(0.24, 0.08, 0.09, 0.94), Color(0.94, 0.40, 0.36, 0.80), Color(1.0, 0.82, 0.78), 10, 10, 3
	)
	d_chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	d_v.add_child(d_chip)

	var d_title := Label.new()
	d_title.text = "DELETE SAVE PROFILE?"
	ThemeFactory.apply_display_font(d_title, 22, Color(1.0, 0.90, 0.84))
	d_v.add_child(d_title)

	var d_well := PanelContainer.new()
	d_well.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.04, 0.045, 0.07, 0.90), Color(0.56, 0.28, 0.30, 0.42), 8, 14, 12))
	d_v.add_child(d_well)

	delete_confirm_summary = Label.new()
	delete_confirm_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	delete_confirm_summary.custom_minimum_size = Vector2(400, 0)
	delete_confirm_summary.add_theme_font_size_override("font_size", 13)
	delete_confirm_summary.add_theme_color_override("font_color", Color(0.90, 0.88, 0.88))
	d_well.add_child(delete_confirm_summary)

	var d_btns := HBoxContainer.new()
	d_btns.alignment = BoxContainer.ALIGNMENT_END
	d_btns.add_theme_constant_override("separation", 10)
	d_v.add_child(d_btns)

	var d_cancel := Button.new()
	d_cancel.text = "CANCEL (ESC)"
	d_cancel.focus_mode = Control.FOCUS_NONE
	d_cancel.custom_minimum_size = Vector2(138, 42)
	d_cancel.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(d_cancel, "ghost")
	d_cancel.pressed.connect(func(): _close_delete_modal(true))
	d_btns.add_child(d_cancel)

	var d_ok := Button.new()
	d_ok.name = "ConfirmDeleteProfileBtn"
	d_ok.text = "✕  DELETE PROFILE"
	d_ok.focus_mode = Control.FOCUS_NONE
	d_ok.custom_minimum_size = Vector2(174, 42)
	ThemeFactory.apply_display_font(d_ok, 14, Color(1.0, 0.92, 0.90))
	ThemeFactory.apply_button_style(d_ok, "danger")
	d_ok.pressed.connect(_confirm_delete_profile)
	d_btns.add_child(d_ok)
