class_name CodexModal
extends Control

## Interactive Extinction Archive, Hall of Civilizations & Historical Chronicle Codex!
## Reusable full-screen dimmed modal mounted on both HomeScreen and GenomeUI.

signal replay_seed_requested(region_id: String, ascension_tier: int, custom_seed: int, seed_label: String, is_daily: bool)

var data: DataLoader
var save: SaveManager
var sfx: Node = null

var _panel: PanelContainer
var _tab_archive_btn: Button
var _tab_hall_btn: Button
var _tab_tech_btn: Button
var _tab_ach_btn: Button
var _mastery_lbl: Label
var _mastery_bar: ProgressBar
var _summary_lbl: Label
var _filter_row: HBoxContainer
var _content_box: VBoxContainer
var _scroll: ScrollContainer

var _active_tab: String = "archive" # "archive" | "hall" | "techs" | "achievements"
var _age_filter: int = 0            # 0 = All Ages, 1..12 = specific Age


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	z_index = 95
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func bind(loader: DataLoader, save_mgr: SaveManager) -> void:
	data = loader
	save = save_mgr


func open(tab: String = "archive") -> void:
	_active_tab = tab
	_age_filter = 0
	visible = true
	if sfx != null:
		sfx.play("click", 0.03)
	refresh()


func close() -> void:
	if visible and sfx != null:
		sfx.play("click", -0.05)
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.keycode == KEY_F11:
			return
		if ke.pressed and not ke.echo:
			if ke.keycode == KEY_ESCAPE:
				close()
			elif ke.keycode == KEY_1:
				switch_tab("archive")
			elif ke.keycode == KEY_2:
				switch_tab("hall")
			elif ke.keycode == KEY_3:
				switch_tab("techs")
			elif ke.keycode == KEY_4:
				switch_tab("achievements")
		get_viewport().set_input_as_handled()


func switch_tab(tab: String) -> void:
	if _active_tab == tab:
		return
	_active_tab = tab
	_age_filter = 0
	if sfx != null:
		sfx.play("click", 0.03)
	refresh()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.020, 0.038, 0.84)
	add_child(dim)

	_panel = PanelContainer.new()
	_panel.name = "CodexPanel"
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -560
	_panel.offset_right = 560
	_panel.offset_top = -345
	_panel.offset_bottom = 345
	var sb := ThemeFactory.modal_panel(14)
	sb.bg_color = Color(0.052, 0.062, 0.088, 0.97)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	_panel.add_child(root_v)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root_v.add_child(hdr)

	var title := Label.new()
	title.text = "EXTINCTION ARCHIVE & LINEAGE CODEX"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeFactory.apply_display_font(title, 22, Color(0.98, 0.88, 0.56))
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "✕ Close (ESC)"
	close_btn.custom_minimum_size = Vector2(114, 32)
	ThemeFactory.apply_button_style(close_btn, "ghost")
	close_btn.pressed.connect(close)
	hdr.add_child(close_btn)

	# 4 Primary Tabs
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	root_v.add_child(tabs)

	_tab_archive_btn = Button.new()
	_tab_archive_btn.text = "EXTINCTION ARCHIVE"
	_tab_archive_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_archive_btn.custom_minimum_size = Vector2(0, 36)
	_tab_archive_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("click", 0.03)
		_active_tab = "archive"
		_age_filter = 0
		refresh()
	)
	tabs.add_child(_tab_archive_btn)

	_tab_hall_btn = Button.new()
	_tab_hall_btn.text = "HALL OF CIVILIZATIONS"
	_tab_hall_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_hall_btn.custom_minimum_size = Vector2(0, 36)
	_tab_hall_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("click", 0.03)
		_active_tab = "hall"
		refresh()
	)
	tabs.add_child(_tab_hall_btn)

	_tab_tech_btn = Button.new()
	_tab_tech_btn.text = "CHRONICLE OF SCIENCE"
	_tab_tech_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_tech_btn.custom_minimum_size = Vector2(0, 36)
	_tab_tech_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("click", 0.03)
		_active_tab = "techs"
		_age_filter = 0
		refresh()
	)
	tabs.add_child(_tab_tech_btn)

	_tab_ach_btn = Button.new()
	_tab_ach_btn.text = "ACHIEVEMENTS"
	_tab_ach_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_ach_btn.custom_minimum_size = Vector2(0, 36)
	_tab_ach_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("click", 0.03)
		_active_tab = "achievements"
		refresh()
	)
	tabs.add_child(_tab_ach_btn)

	# Lineage Mastery Completion Strip (Filters + Techs + Achievements)
	var mast_row := HBoxContainer.new()
	mast_row.add_theme_constant_override("separation", 10)
	root_v.add_child(mast_row)

	_mastery_lbl = Label.new()
	_mastery_lbl.name = "CodexMasteryLabel"
	ThemeFactory.apply_bold_font(_mastery_lbl, 11, Color(0.98, 0.88, 0.56))
	mast_row.add_child(_mastery_lbl)

	_mastery_bar = ProgressBar.new()
	_mastery_bar.name = "CodexMasteryBar"
	_mastery_bar.show_percentage = false
	_mastery_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mastery_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mastery_bar.custom_minimum_size = Vector2(0, 8)
	_mastery_bar.min_value = 0.0
	_mastery_bar.max_value = 100.0
	ThemeFactory.style_progress_bar(_mastery_bar, Color(0.96, 0.80, 0.36, 0.96), Color(0.04, 0.05, 0.08, 0.95), Color(0.56, 0.48, 0.28, 0.45), 4)
	mast_row.add_child(_mastery_bar)

	# Summary strip + Age filter pills
	_summary_lbl = Label.new()
	_summary_lbl.add_theme_font_size_override("font_size", 12)
	_summary_lbl.add_theme_color_override("font_color", Color(0.80, 0.86, 0.94))
	root_v.add_child(_summary_lbl)

	_filter_row = HBoxContainer.new()
	_filter_row.add_theme_constant_override("separation", 4)
	root_v.add_child(_filter_row)

	# Scrollable content area
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(_scroll)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 8)
	_scroll.add_child(_content_box)


static func compute_mastery_pct(seen_filters: int, total_filters: int, techs_found: int, total_techs: int, achs_unlocked: int, total_achs: int) -> int:
	var f_ratio := float(seen_filters) / float(maxi(1, total_filters))
	var t_ratio := float(techs_found) / float(maxi(1, total_techs))
	var a_ratio := float(achs_unlocked) / float(maxi(1, total_achs))
	return clampi(int(round(((f_ratio + t_ratio + a_ratio) / 3.0) * 100.0)), 0, 100)


func refresh() -> void:
	if data == null or save == null:
		return

	var total_th := data.threats.size()
	var seen_th := {}
	for tid in save.extinction_archive:
		seen_th[String(tid)] = true
	for sid in save.threats_survived_archive:
		seen_th[String(sid)] = true

	var mpct := CodexModal.compute_mastery_pct(
		seen_th.size(), total_th,
		save.tech_chronicle.size(), data.techs.size(),
		save.steam_achievements.size(), RunScorer.ACHIEVEMENT_CATALOG.size()
	)
	if _mastery_lbl != null:
		_mastery_lbl.text = "★ LINEAGE CODEX MASTERY: %d%%" % mpct
	if _mastery_bar != null:
		_mastery_bar.value = float(mpct)

	_tab_archive_btn.text = "1 · ARCHIVE (%d/%d)" % [seen_th.size(), total_th]
	_tab_hall_btn.text = "2 · HALL (%d Runs)" % save.run_history.size()
	_tab_tech_btn.text = "3 · SCIENCE (%d/%d)" % [save.tech_chronicle.size(), data.techs.size()]
	_tab_ach_btn.text = "4 · ACHIEVEMENTS (%d/%d)" % [save.steam_achievements.size(), RunScorer.ACHIEVEMENT_CATALOG.size()]

	ThemeFactory.apply_button_style(_tab_archive_btn, "gold" if _active_tab == "archive" else "ghost")
	ThemeFactory.apply_button_style(_tab_hall_btn, "gold" if _active_tab == "hall" else "ghost")
	ThemeFactory.apply_button_style(_tab_tech_btn, "gold" if _active_tab == "techs" else "ghost")
	ThemeFactory.apply_button_style(_tab_ach_btn, "gold" if _active_tab == "achievements" else "ghost")

	for ch in _filter_row.get_children():
		_filter_row.remove_child(ch)
		ch.queue_free()
	for ch in _content_box.get_children():
		_content_box.remove_child(ch)
		ch.queue_free()
	_scroll.scroll_vertical = 0

	if _active_tab == "archive":
		_build_age_filter_bar()
		_render_extinction_archive(seen_th)
	elif _active_tab == "hall":
		_filter_row.visible = false
		_render_hall_of_civilizations()
	elif _active_tab == "achievements":
		_filter_row.visible = false
		_render_achievements()
	else:
		_build_age_filter_bar()
		_render_tech_chronicle()


func _build_age_filter_bar() -> void:
	_filter_row.visible = true
	for aid in range(0, 13):
		var b := Button.new()
		b.text = "All" if aid == 0 else "A%d" % aid
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(42 if aid == 0 else 38, 24)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 10)
		ThemeFactory.apply_button_style(b, "cyan" if _age_filter == aid else "ghost")
		var cap_aid := aid
		b.pressed.connect(func():
			if sfx != null:
				sfx.play("click", 0.04)
			_age_filter = cap_aid
			refresh()
		)
		_filter_row.add_child(b)


func _render_extinction_archive(seen_th: Dictionary) -> void:
	var perished_n := save.extinction_archive.size()
	var survived_n := save.threats_survived_archive.size()
	_summary_lbl.text = "Encountered: %d / %d Great Filters  ·  ★ Survived: %d  ·  ✕ Extinction Epitaphs Logged: %d  (First-time extinctions award bonus EP!)" % [
		seen_th.size(), data.threats.size(), survived_n, perished_n
	]

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	_content_box.add_child(grid)

	for th in data.threats:
		var amin := int(th.get("age_min", 1))
		var amax := int(th.get("age_max", 12))
		if _age_filter > 0 and (_age_filter < amin or _age_filter > amax):
			continue
		var tid := String(th["id"])
		var perished := tid in save.extinction_archive
		var survived := tid in save.threats_survived_archive
		var known := perished or survived
		var sev := String(th.get("severity", "CRISIS"))
		var vec := String(th.get("vector", "geo")).to_upper()

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bd_col := Color(0.36, 0.92, 0.64, 0.72) if (survived and not perished) else (Color(0.96, 0.44, 0.34, 0.78) if perished else Color(0.28, 0.30, 0.36, 0.42))
		var bg_col := Color(0.08, 0.13, 0.12, 0.90) if (survived and not perished) else (Color(0.14, 0.08, 0.09, 0.90) if perished else Color(0.07, 0.08, 0.11, 0.72))
		card.add_theme_stylebox_override("panel", ThemeFactory.accent_card(bg_col, bd_col, false, 8, 12, 9))
		grid.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 6)
		cv.add_child(top)

		var name_l := Label.new()
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if known:
			name_l.text = String(th["name"])
			ThemeFactory.apply_bold_font(name_l, 13, Color(0.98, 0.94, 0.84))
		else:
			name_l.text = "[ ??? · Undiscovered Age %d %s ]" % [amin, sev.capitalize()]
			ThemeFactory.apply_bold_font(name_l, 12, Color(0.54, 0.58, 0.68))
		top.add_child(name_l)

		var badge := Label.new()
		badge.add_theme_font_size_override("font_size", 10)
		if survived and perished:
			badge.text = "★ SURVIVED & ARCHIVED"
			badge.add_theme_color_override("font_color", Color(1.0, 0.88, 0.44))
		elif survived:
			badge.text = "★ SURVIVED"
			badge.add_theme_color_override("font_color", Color(0.46, 0.98, 0.68))
		elif perished:
			badge.text = "✕ EXTINCTION"
			badge.add_theme_color_override("font_color", Color(1.0, 0.54, 0.46))
		else:
			badge.text = "AGE %d · %s · +%d EP" % [amin, vec, int(th.get("archive_ep", 20))]
			badge.add_theme_color_override("font_color", Color(0.56, 0.62, 0.72))
		top.add_child(badge)

		var body := Label.new()
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_font_size_override("font_size", 11)
		if known:
			body.text = "Age %d–%d · %s [%s]\n\"%s\"" % [amin, amax, sev, vec, String(th.get("epitaph", ""))]
			body.add_theme_color_override("font_color", Color(0.84, 0.82, 0.78))
		else:
			body.text = "Encounter this %s in Age %d–%d to log its Archive record and unlock its epitaph." % [sev.to_lower(), amin, amax]
			body.add_theme_color_override("font_color", Color(0.50, 0.54, 0.62))
		cv.add_child(body)


func _render_hall_of_civilizations() -> void:
	_summary_lbl.text = "Total Lineages Played: %d  ·  Best Score: %d  ·  Highest Age Reached: Age %d  ·  Lifetime EP: %d" % [
		save.total_runs, save.best_score, save.highest_age_reached, save.lifetime_ep
	]

	if save.run_history.is_empty():
		var empty := Label.new()
		empty.text = "No completed civilizations archived yet.\nLead humanity through the ages — whether your lineage achieves Post-Human Transcendence or falls to a Great Filter, its title, doctrines, and epitaph will be immortalized here."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_font_size_override("font_size", 13)
		empty.add_theme_color_override("font_color", Color(0.72, 0.76, 0.84))
		_content_box.add_child(empty)
		return

	for entry in save.run_history:
		var vic := bool(entry.get("victory", false))
		var tier := int(entry.get("ascension_tier", 0))
		var asc_short := String(GameState.get_ascension_info(tier)["short"])

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bd := Color(1.0, 0.86, 0.36, 0.88) if vic else Color(0.68, 0.56, 0.36, 0.56)
		var bg := Color(0.14, 0.12, 0.06, 0.92) if vic else Color(0.08, 0.09, 0.12, 0.90)
		card.add_theme_stylebox_override("panel", ThemeFactory.accent_card(bg, bd, true, 10, 14, 10))
		_content_box.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		cv.add_child(top)

		var t_lbl := Label.new()
		t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var is_daily := bool(entry.get("is_daily_run", false))
		var r_seed := int(entry.get("run_seed", 0))
		var r_slabel := String(entry.get("run_seed_label", "#%d" % r_seed if r_seed > 0 else ""))
		var daily_tag := "  [DAILY]" if is_daily else ""
		t_lbl.text = "%s Run #%d — %s%s" % ["★" if vic else "◆", int(entry.get("run_number", 1)), String(entry.get("civ_title", "Humanity")), daily_tag]
		ThemeFactory.apply_bold_font(t_lbl, 14, Color(1.0, 0.92, 0.56) if vic else Color(0.96, 0.92, 0.84))
		top.add_child(t_lbl)

		var sc_lbl := Label.new()
		sc_lbl.text = "%s  ·  Score %d  ·  +%d EP" % [asc_short, int(entry.get("total_score", 0)), int(entry.get("total_ep_earned", 0))]
		ThemeFactory.apply_bold_font(sc_lbl, 12, Color(0.56, 0.96, 0.72) if vic else Color(0.96, 0.82, 0.44))
		top.add_child(sc_lbl)

		if r_seed > 0:
			var rep_btn := Button.new()
			rep_btn.text = "↻ Replay #%d" % r_seed
			rep_btn.tooltip_text = "Launch a fresh rematch on this exact Run Seed, Cradle & Filter Tier!"
			rep_btn.custom_minimum_size = Vector2(118, 24)
			rep_btn.add_theme_font_size_override("font_size", 10)
			ThemeFactory.apply_button_style(rep_btn, "cyan")
			var cap_rid := String(entry.get("region_id", ""))
			var cap_tier := tier
			var cap_seed := r_seed
			var cap_lbl := r_slabel
			var cap_daily := is_daily
			rep_btn.pressed.connect(func():
				if sfx != null:
					sfx.play("era", 0.02)
				visible = false
				replay_seed_requested.emit(cap_rid, cap_tier, cap_seed, cap_lbl, cap_daily)
			)
			top.add_child(rep_btn)

		var meta := Label.new()
		var docs: Array = entry.get("doctrines", [])
		var doc_str := ("  ·  Doctrines: " + ", ".join(docs)) if not docs.is_empty() else ""
		var seed_str := ("  ·  Seed: %s" % r_slabel) if r_seed > 0 else ""
		meta.text = "Cradle: %s  ·  Age %d (Turn %d)  ·  Peak Pop: %s  ·  Techs: %d  ·  Outcome: %s%s%s" % [
			String(entry.get("region_name", "Earth")),
			int(entry.get("age_reached", 1)),
			int(entry.get("turns_survived", 1)),
			PopulationManager.format_pop(int(entry.get("peak_pop", 2))),
			int(entry.get("techs_discovered", 0)),
			"★ TRANSCENDED" if vic else String(entry.get("fatal_threat_name", "Extinction")),
			seed_str,
			doc_str,
		]
		meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		meta.add_theme_font_size_override("font_size", 11)
		meta.add_theme_color_override("font_color", Color(0.76, 0.82, 0.90))
		cv.add_child(meta)

		var ep_l := Label.new()
		ep_l.text = "\"%s\"" % String(entry.get("epitaph", ""))
		ep_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ep_l.add_theme_font_size_override("font_size", 11)
		ep_l.add_theme_color_override("font_color", Color(0.86, 0.82, 0.72))
		cv.add_child(ep_l)


func _render_tech_chronicle() -> void:
	_summary_lbl.text = "Historical Achievements Discovered Across All Runs: %d / %d  (Each first-time discovery awards +10 EP at Run End!)" % [
		save.tech_chronicle.size(), data.techs.size()
	]

	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	_content_box.add_child(grid)

	for t in data.techs:
		var aid := int(t.get("age", 1))
		if _age_filter > 0 and aid != _age_filter:
			continue
		var tid := String(t["id"])
		var known := tid in save.tech_chronicle

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bd := Color(0.42, 0.86, 0.98, 0.65) if known else Color(0.24, 0.26, 0.32, 0.38)
		var bg := Color(0.08, 0.12, 0.16, 0.90) if known else Color(0.06, 0.07, 0.10, 0.68)
		card.add_theme_stylebox_override("panel", ThemeFactory.accent_card(bg, bd, false, 7, 10, 7))
		grid.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 2)
		card.add_child(cv)

		var nm := Label.new()
		nm.text = ("%s%s" % ["◆ " if bool(t.get("keystone", false)) else "", String(t["name"])]) if known else "[ ??? · Age %d ]" % aid
		ThemeFactory.apply_bold_font(nm, 11, Color(0.96, 0.94, 0.84) if known else Color(0.48, 0.52, 0.60))
		cv.add_child(nm)

		var sub := Label.new()
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.add_theme_font_size_override("font_size", 10)
		if known:
			sub.text = "Age %d · %s — %s" % [aid, String(t.get("discipline", "")), String(t.get("description", ""))]
			sub.add_theme_color_override("font_color", Color(0.76, 0.82, 0.88))
		else:
			sub.text = "Age %d · %s — Undiscovered (+10 EP on 1st discovery)" % [aid, String(t.get("discipline", ""))]
			sub.add_theme_color_override("font_color", Color(0.46, 0.50, 0.58))
		cv.add_child(sub)


func _render_achievements() -> void:
	var total := RunScorer.ACHIEVEMENT_CATALOG.size()
	var unlocked := save.steam_achievements.size()
	var total_ep := 0
	for a in RunScorer.ACHIEVEMENT_CATALOG:
		if String(a["id"]) in save.steam_achievements:
			total_ep += int(a["ep"])
	_summary_lbl.text = "Steam Achievements Unlocked: %d / %d  ·  Achievement EP Claimed: +%d EP  (Unlock across runs to fuel your 3D Genome Helix!)" % [
		unlocked, total, total_ep
	]

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	_content_box.add_child(grid)

	for ach in RunScorer.ACHIEVEMENT_CATALOG:
		var aid := String(ach["id"])
		var is_u := aid in save.steam_achievements
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bd := Color(1.0, 0.84, 0.34, 0.86) if is_u else Color(0.28, 0.32, 0.40, 0.42)
		var bg := Color(0.14, 0.12, 0.06, 0.92) if is_u else Color(0.065, 0.075, 0.105, 0.76)
		card.add_theme_stylebox_override("panel", ThemeFactory.accent_card(bg, bd, true, 8, 12, 9))
		grid.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 3)
		card.add_child(cv)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 6)
		cv.add_child(top)

		var tl := Label.new()
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tl.text = ("%s  %s" % ["★" if is_u else "○", String(ach["title"])])
		ThemeFactory.apply_bold_font(tl, 13, Color(1.0, 0.92, 0.56) if is_u else Color(0.62, 0.68, 0.78))
		top.add_child(tl)

		var ep_l := Label.new()
		ep_l.text = "✓ +%d EP" % int(ach["ep"]) if is_u else "+%d EP" % int(ach["ep"])
		ThemeFactory.apply_bold_font(ep_l, 11, Color(0.46, 0.98, 0.68) if is_u else Color(0.54, 0.60, 0.70))
		top.add_child(ep_l)

		var dl := Label.new()
		dl.text = String(ach["desc"])
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.add_theme_font_size_override("font_size", 11)
		dl.add_theme_color_override("font_color", Color(0.88, 0.86, 0.80) if is_u else Color(0.56, 0.60, 0.68))
		cv.add_child(dl)
