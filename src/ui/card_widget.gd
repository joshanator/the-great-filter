class_name CardWidget
extends PanelContainer

## Tasteful, high-craft TCG CardWidget for The Great Filter.
## Features: layered card stock with soft drop shadow, circular AP medallion,
## framed procedural vector diorama artwork (CardArt), scannable color-coded
## stat pills, crisp Biome/Staffing tags, and smooth hover lift + glow.

const GameIconsScript := preload("res://src/ui/game_icons.gd")

signal card_clicked(hand_index: int)
signal card_hovered(hand_index: int, is_hovered: bool)
signal card_inspect_requested(card_data: Dictionary, hand_index: int)

var hand_index: int = -1
var card_data: Dictionary = {}
var is_selected: bool = false
var hand_managed: bool = false
var inspect_mode: bool = false
var threat_highlighted: bool = false
var _is_playable: bool = true
var _cohort_scale: int = 1
var _current_age: int = 1
var _base_border: Color = Color(0.84, 0.66, 0.32)
var _card_bg: Color = Color(0.14, 0.12, 0.10, 0.98)
var _inspect_btn: Button
var _art_node: Control


func setup(
	p_hand_index: int,
	p_card: Dictionary,
	selected: bool,
	playable: bool,
	player_ap: int = 99,
	player_resources: Dictionary = {},
	data_loader: DataLoader = null,
	cohort_scale: int = 1,
	current_age: int = 1
) -> void:
	hand_index = p_hand_index
	card_data = p_card
	is_selected = selected
	_is_playable = playable
	_cohort_scale = maxi(1, cohort_scale)
	_current_age = maxi(1, current_age)

	custom_minimum_size = Vector2(206, 238)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var ctype := String(card_data.get("type", "STRUCTURE"))
	match ctype:
		"STRUCTURE":
			_base_border = Color(0.86, 0.68, 0.34)
			_card_bg = Color(0.14, 0.12, 0.10, 0.98)
		"POLICY":
			_base_border = Color(0.36, 0.76, 0.96)
			_card_bg = Color(0.09, 0.14, 0.21, 0.98)
		"COUNTERMEASURE":
			_base_border = Color(0.96, 0.44, 0.26)
			_card_bg = Color(0.19, 0.10, 0.10, 0.98)
		"RELIC":
			_base_border = Color(1.0, 0.86, 0.34)
			_card_bg = Color(0.20, 0.16, 0.08, 0.98)
		"BURDEN":
			_base_border = Color(0.68, 0.30, 0.66)
			_card_bg = Color(0.16, 0.09, 0.16, 0.98)

	_apply_card_frame(false)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	add_child(v)

	# 1. HEADER: Circular AP Medallion + Title + Material Cost Pill
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 5)
	v.add_child(header)

	var ap_need := int(card_data.get("ap_cost", 1))
	var ap_ok := player_ap >= ap_need
	var ap_orb := PanelContainer.new()
	ap_orb.custom_minimum_size = Vector2(24, 24)
	var orb_sb := StyleBoxFlat.new()
	orb_sb.bg_color = Color(0.24, 0.18, 0.08, 1.0) if ap_ok else Color(0.36, 0.10, 0.10, 1.0)
	orb_sb.border_color = Color(1.0, 0.86, 0.38, 1.0) if ap_ok else Color(1.0, 0.36, 0.32, 1.0)
	orb_sb.set_border_width_all(2)
	orb_sb.set_corner_radius_all(12)
	orb_sb.content_margin_left = 0
	orb_sb.content_margin_right = 0
	orb_sb.content_margin_top = 0
	orb_sb.content_margin_bottom = 0
	ap_orb.add_theme_stylebox_override("panel", orb_sb)
	header.add_child(ap_orb)

	var ap_lbl := Label.new()
	ap_lbl.text = "%d" % ap_need
	ap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ap_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ThemeFactory.apply_bold_font(ap_lbl, 12, Color(1.0, 0.94, 0.62) if ap_ok else Color(1.0, 0.54, 0.50))
	ap_orb.add_child(ap_lbl)

	var cname := String(card_data.get("name", "Card"))
	var name_lbl := Label.new()
	name_lbl.text = cname
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ThemeFactory.apply_bold_font(name_lbl, 11 if cname.length() >= 15 else 13, Color(0.99, 0.96, 0.88))
	header.add_child(name_lbl)

	var rcost: Dictionary = card_data.get("resource_cost", {})
	if rcost.is_empty():
		if ctype == "STRUCTURE":
			header.add_child(_make_pill("FREE", Color(0.10, 0.24, 0.16), Color(0.42, 0.92, 0.62)))
	else:
		for k in rcost:
			var need := int(rcost[k])
			var res_ok := player_resources.is_empty() or int(player_resources.get(k, 0)) >= need
			var p_bg := Color(0.24, 0.18, 0.12) if res_ok else Color(0.36, 0.10, 0.10)
			var p_fg := Color(0.98, 0.86, 0.62) if res_ok else Color(1.0, 0.45, 0.42)
			var k_str := String(k)
			var icon_id := k_str if k_str in ["food", "materials", "warmth", "insight"] else ""
			var tag := "%d" % need if not icon_id.is_empty() else ("%d %s" % [need, k_str.left(4).to_upper()])
			header.add_child(_make_pill(tag, p_bg, p_fg, 10, icon_id))

	# 2. BESPOKE FRAMED PAINTED ART WINDOW (border tinted by card rarity!)
	var rarity_key := String(card_data.get("rarity", "common")).to_lower()
	var rmeta: Dictionary = DeckManager.get_rarity_meta(rarity_key)
	var r_border: Color = rmeta["border"]
	var art_frame := PanelContainer.new()
	var af_sb := StyleBoxFlat.new()
	af_sb.bg_color = Color(0.05, 0.05, 0.06, 1.0)
	af_sb.border_color = r_border
	af_sb.set_border_width_all(2 if (rarity_key == "rare" or rarity_key == "relic") else 1)
	af_sb.set_corner_radius_all(5)
	af_sb.content_margin_left = 1
	af_sb.content_margin_right = 1
	af_sb.content_margin_top = 1
	af_sb.content_margin_bottom = 1
	art_frame.add_theme_stylebox_override("panel", af_sb)
	v.add_child(art_frame)

	var art := CardArt.new()
	art.setup(card_data, r_border)
	art_frame.add_child(art)
	_art_node = art

	if not inspect_mode:
		_inspect_btn = Button.new()
		_inspect_btn.name = "InspectCardBtn"
		_inspect_btn.text = "⊕"
		_inspect_btn.tooltip_text = "Click to enlarge & inspect card details (or Right-Click card)"
		_inspect_btn.anchor_left = 1.0
		_inspect_btn.anchor_right = 1.0
		_inspect_btn.anchor_top = 0.0
		_inspect_btn.anchor_bottom = 0.0
		_inspect_btn.offset_left = -24
		_inspect_btn.offset_right = -3
		_inspect_btn.offset_top = 3
		_inspect_btn.offset_bottom = 24
		_inspect_btn.focus_mode = Control.FOCUS_NONE
		_inspect_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_inspect_btn.add_theme_font_size_override("font_size", 12)
		var ib_n := StyleBoxFlat.new()
		ib_n.bg_color = Color(0.06, 0.06, 0.08, 0.72)
		ib_n.border_color = Color(0.95, 0.84, 0.48, 0.70)
		ib_n.set_border_width_all(1)
		ib_n.set_corner_radius_all(5)
		var ib_h := ib_n.duplicate() as StyleBoxFlat
		ib_h.bg_color = Color(0.24, 0.19, 0.09, 0.96)
		ib_h.border_color = Color(1.0, 0.92, 0.56, 1.0)
		_inspect_btn.add_theme_stylebox_override("normal", ib_n)
		_inspect_btn.add_theme_stylebox_override("hover", ib_h)
		_inspect_btn.add_theme_stylebox_override("pressed", ib_h)
		_inspect_btn.add_theme_color_override("font_color", Color(0.98, 0.92, 0.70))
		_inspect_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.82))
		_inspect_btn.pressed.connect(func():
			card_inspect_requested.emit(card_data, hand_index)
		)
		_inspect_btn.mouse_entered.connect(_on_mouse_entered)
		_inspect_btn.mouse_exited.connect(_on_mouse_exited)
		art.add_child(_inspect_btn)

		if hand_index >= 0:
			var card_age_top := int(card_data.get("age", 1))
			if ctype == "BURDEN":
				var b_tag := _make_pill("✕ PURGE (1 AP)", Color(0.42, 0.08, 0.14, 0.94), Color(1.0, 0.72, 0.76), 9)
				b_tag.position = Vector2(4, 3)
				art.add_child(b_tag)
				tooltip_text = "Burden card — Right-Click or click ⊕ to Purge permanently (1 AP)."
			elif card_age_top < _current_age and ctype != "RELIC":
				var mat_g := 2 + (_current_age - card_age_top)
				var r_tag := _make_pill("↻ OLD +%dM" % mat_g, Color(0.06, 0.28, 0.18, 0.94), Color(0.58, 1.0, 0.76), 9)
				r_tag.position = Vector2(4, 3)
				art.add_child(r_tag)
				tooltip_text = "Outdated Age %d card — Right-Click or click ⊕ to RECYCLE for +%d Materials & +5%% GA (0 AP)!" % [card_age_top, mat_g]
			if hand_index < 9:
				var kc := PanelContainer.new()
				kc.name = "HotkeyKeycap"
				kc.anchor_left = 0.0
				kc.anchor_right = 0.0
				kc.anchor_top = 1.0
				kc.anchor_bottom = 1.0
				kc.offset_left = 4
				kc.offset_right = 22
				kc.offset_top = -20
				kc.offset_bottom = -3
				var k_sb := StyleBoxFlat.new()
				k_sb.bg_color = Color(0.24, 0.19, 0.07, 0.94) if is_selected else Color(0.05, 0.06, 0.09, 0.84)
				k_sb.border_color = Color(1.0, 0.90, 0.44, 0.98) if is_selected else Color(0.72, 0.66, 0.50, 0.66)
				k_sb.set_border_width_all(1)
				k_sb.set_corner_radius_all(4)
				k_sb.content_margin_left = 2
				k_sb.content_margin_right = 2
				k_sb.content_margin_top = 0
				k_sb.content_margin_bottom = 0
				kc.add_theme_stylebox_override("panel", k_sb)
				var kl := Label.new()
				kl.text = "%d" % (hand_index + 1)
				kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				ThemeFactory.apply_bold_font(kl, 10, Color(1.0, 0.94, 0.62) if is_selected else Color(0.90, 0.88, 0.82))
				kc.add_child(kl)
				art.add_child(kc)

	# 3. REFINED TYPE, RARITY & BURN RIBBON
	var ribbon := HBoxContainer.new()
	ribbon.add_theme_constant_override("separation", 3)
	v.add_child(ribbon)

	var kws: Array = card_data.get("keywords", [])
	var type_lbl := Label.new()
	type_lbl.text = "COUNTER" if ctype == "COUNTERMEASURE" else ctype
	type_lbl.add_theme_font_size_override("font_size", 8)
	type_lbl.add_theme_color_override("font_color", _base_border.lightened(0.12))
	ribbon.add_child(type_lbl)

	ribbon.add_child(_make_pill("%s %s" % [String(rmeta["gem"]), String(rmeta["short"])], rmeta["bg"] as Color, rmeta["color"] as Color, 8))

	var rsp := Control.new()
	rsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ribbon.add_child(rsp)

	if "retain" in kws:
		ribbon.add_child(_make_pill("RETAIN", Color(0.14, 0.20, 0.28), Color(0.68, 0.88, 1.0), 8))
	if "innate" in kws:
		ribbon.add_child(_make_pill("INNATE", Color(0.28, 0.22, 0.08), Color(1.0, 0.88, 0.42), 8))
	if "exhaust" in kws:
		ribbon.add_child(_make_pill("BURNS", Color(0.32, 0.13, 0.10), Color(1.0, 0.56, 0.36), 8))
	elif ctype == "STRUCTURE":
		ribbon.add_child(_make_pill("REPEAT", Color(0.10, 0.22, 0.20), Color(0.50, 0.92, 0.78), 8))

	# 4. SCANNABLE COLOR-CODED YIELD / EFFECT CHIPS
	var stat_flow := HFlowContainer.new()
	stat_flow.add_theme_constant_override("h_separation", 4)
	stat_flow.add_theme_constant_override("v_separation", 3)
	v.add_child(stat_flow)
	_populate_stat_chips(stat_flow)

	# 5. COMPACT RULES & PLACEMENT WELL
	var body_panel := PanelContainer.new()
	body_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bp_sb := StyleBoxFlat.new()
	bp_sb.bg_color = Color(0.07, 0.07, 0.08, 0.72)
	bp_sb.border_color = Color(_base_border.r, _base_border.g, _base_border.b, 0.26)
	bp_sb.set_border_width_all(1)
	bp_sb.set_corner_radius_all(6)
	bp_sb.content_margin_left = 7
	bp_sb.content_margin_right = 7
	bp_sb.content_margin_top = 5
	bp_sb.content_margin_bottom = 5
	body_panel.add_theme_stylebox_override("panel", bp_sb)
	v.add_child(body_panel)

	var body_v := VBoxContainer.new()
	body_v.add_theme_constant_override("separation", 3)
	body_panel.add_child(body_v)

	if ctype == "STRUCTURE":
		var biomes: Array = card_data.get("biomes", [])
		var b_pretty: Array[String] = []
		for b in biomes:
			b_pretty.append(String(b).capitalize())
		var biome_lbl := Label.new()
		var fw_suffix := " · ~Water/Canal" if bool(card_data.get("requires_freshwater", false)) else ""
		biome_lbl.text = "Land: " + ("Any" if b_pretty.is_empty() else " · ".join(b_pretty)) + fw_suffix
		biome_lbl.custom_minimum_size = Vector2(174, 0)
		biome_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		biome_lbl.add_theme_font_size_override("font_size", 10)
		biome_lbl.add_theme_color_override("font_color", Color(0.56, 0.92, 0.96) if bool(card_data.get("requires_freshwater", false)) else Color(0.64, 0.92, 0.72))
		body_v.add_child(biome_lbl)

		var slots := int(card_data.get("slots", 0))
		var slot_type := String(card_data.get("slot_type", "none"))
		var staff_lbl := Label.new()
		if slots <= 0 or slot_type == "none":
			staff_lbl.text = "Passive · No worker needed"
			staff_lbl.add_theme_color_override("font_color", Color(0.76, 0.90, 0.80))
		else:
			var scaled_slots := PopulationManager.format_pop(slots * _cohort_scale)
			staff_lbl.text = "Staff: %s %s%s" % [scaled_slots, slot_type.capitalize(), "/Lv (max Lv3)" if bool(card_data.get("stackable", false)) else ""]
			staff_lbl.add_theme_color_override("font_color", Color(0.56, 0.88, 1.0) if slot_type == "specialist" else Color(0.94, 0.86, 0.68))
		staff_lbl.add_theme_font_size_override("font_size", 10)
		body_v.add_child(staff_lbl)

		var ev_from := String(card_data.get("evolves_from", ""))
		if not ev_from.is_empty():
			var prev_name := ev_from.replace("_", " ").capitalize()
			if data_loader != null and not data_loader.get_card(ev_from).is_empty():
				prev_name = String(data_loader.get_card(ev_from)["name"])
			var ev_lbl := Label.new()
			ev_lbl.text = "Evolves %s (-50%% Mat)" % prev_name
			ev_lbl.add_theme_font_size_override("font_size", 10)
			ev_lbl.add_theme_color_override("font_color", Color(0.45, 0.94, 1.0))
			body_v.add_child(ev_lbl)

		var td: Dictionary = card_data.get("threat_defense", card_data.get("defense_bonus", {}))
		if not td.is_empty():
			var dparts: Array[String] = []
			for dk in td:
				var dk_s := String(dk)
				var dlabel := _pretty_threat_name(dk_s, data_loader)
				dparts.append("+%d vs %s" % [int(td[dk]), dlabel])
			var dlbl := Label.new()
			dlbl.text = ", ".join(dparts)
			dlbl.custom_minimum_size = Vector2(174, 0)
			dlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dlbl.add_theme_font_size_override("font_size", 10)
			dlbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.44))
			body_v.add_child(dlbl)
	else:
		if ctype == "COUNTERMEASURE":
			var tnames: Array[String] = []
			for tid in card_data.get("counter_targets", []):
				tnames.append(_pretty_threat_name(String(tid), data_loader))
			var cm_lbl := Label.new()
			cm_lbl.text = "Targets: " + (", ".join(tnames) if not tnames.is_empty() else "Active Threat")
			cm_lbl.custom_minimum_size = Vector2(174, 0)
			cm_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cm_lbl.add_theme_font_size_override("font_size", 10)
			cm_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.45))
			body_v.add_child(cm_lbl)

		var desc := Label.new()
		desc.text = _clean_short_desc(String(card_data.get("description", "")))
		desc.custom_minimum_size = Vector2(174, 0)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 10)
		desc.add_theme_color_override("font_color", Color(0.88, 0.86, 0.80))
		body_v.add_child(desc)

	# Risk Footprint tag (only if non-zero!)
	var risk: Dictionary = card_data.get("risk", {})
	if not risk.is_empty():
		var risk_row := HBoxContainer.new()
		risk_row.alignment = BoxContainer.ALIGNMENT_END
		v.add_child(risk_row)
		for rk in risk:
			var val := int(risk[rk])
			var rtxt := "%s%d %s" % ["▲+" if val > 0 else "▼", val, String(rk).to_upper()]
			var rbg := Color(0.32, 0.12, 0.10) if val > 0 else Color(0.10, 0.24, 0.18)
			var rfg := Color(1.0, 0.56, 0.38) if val > 0 else Color(0.48, 0.94, 0.68)
			risk_row.add_child(_make_pill(rtxt, rbg, rfg, 9))

	modulate = Color(1.0, 1.0, 1.0, 1.0) if (playable or inspect_mode) else Color(0.76, 0.72, 0.72, 0.92)
	mouse_filter = Control.MOUSE_FILTER_IGNORE if inspect_mode else Control.MOUSE_FILTER_STOP
	_set_children_mouse_ignore(self)
	pivot_offset = Vector2.ZERO if inspect_mode else Vector2(custom_minimum_size.x * 0.5, custom_minimum_size.y)
	if is_selected and not hand_managed and not inspect_mode:
		scale = Vector2(1.05, 1.05)
		z_index = 15
	if not inspect_mode:
		mouse_entered.connect(_on_mouse_entered)
		mouse_exited.connect(_on_mouse_exited)


func _populate_stat_chips(flow: HFlowContainer) -> void:
	if not String(card_data.get("megaproject_id", "")).is_empty():
		flow.add_child(_make_pill("★ MEGAPROJECT", Color(0.34, 0.24, 0.06), Color(1.0, 0.90, 0.36), 10))
	var card_age := int(card_data.get("age", 1))
	var show_warmth := _current_age < 7 and card_age < 7
	var yields: Dictionary = card_data.get("yields", {})
	if yields.has("food"):
		flow.add_child(_make_pill("+%d" % int(yields["food"]), Color(0.11, 0.26, 0.15), Color(0.48, 0.96, 0.62), 10, "food"))
	if yields.has("materials"):
		flow.add_child(_make_pill("+%d" % int(yields["materials"]), Color(0.24, 0.20, 0.13), Color(0.96, 0.84, 0.56), 10, "materials"))
	if show_warmth and yields.has("warmth"):
		flow.add_child(_make_pill("+%d" % int(yields["warmth"]), Color(0.32, 0.17, 0.08), Color(1.0, 0.72, 0.34), 10, "warmth"))
	if yields.has("insight"):
		flow.add_child(_make_pill("+%d" % int(yields["insight"]), Color(0.10, 0.20, 0.32), Color(0.54, 0.88, 1.0), 10, "insight"))

	if int(card_data.get("power_output", 0)) > 0:
		flow.add_child(_make_pill("+%d⚡" % int(card_data["power_output"]), Color(0.26, 0.22, 0.06), Color(1.0, 0.92, 0.36), 10))
	if int(card_data.get("power_demand", 0)) > 0:
		flow.add_child(_make_pill("-%d⚡" % int(card_data["power_demand"]), Color(0.24, 0.14, 0.08), Color(1.0, 0.72, 0.38), 10))
	if card_data.has("carbon_per_turn") and int(card_data["carbon_per_turn"]) != 0:
		var cb := int(card_data["carbon_per_turn"])
		flow.add_child(_make_pill("%+d CO2" % cb, Color(0.32, 0.12, 0.08) if cb > 0 else Color(0.08, 0.24, 0.22), Color(1.0, 0.56, 0.36) if cb > 0 else Color(0.44, 0.96, 0.86), 10))
	if int(card_data.get("compute_output", 0)) > 0:
		flow.add_child(_make_pill("+%d Comp" % int(card_data["compute_output"]), Color(0.10, 0.18, 0.34), Color(0.46, 0.90, 1.0), 10))
	if int(card_data.get("alignment_output", 0)) > 0:
		flow.add_child(_make_pill("+%d Align" % int(card_data["alignment_output"]), Color(0.10, 0.26, 0.20), Color(0.48, 0.98, 0.74), 10))
	if bool(card_data.get("trade_node", false)):
		flow.add_child(_make_pill("◆ Trade Net", Color(0.14, 0.22, 0.30), Color(0.68, 0.92, 1.0), 10))

	var adj: Dictionary = card_data.get("adjacency_bonus", {})
	if not adj.is_empty():
		flow.add_child(_make_pill("+%d %s" % [int(adj["amount"]), String(adj["biome"]).capitalize()], Color(0.10, 0.22, 0.26), Color(0.54, 0.94, 0.96)))

	if card_data.has("housing") or card_data.has("housing_cap"):
		var h_amt := int(card_data.get("housing", card_data.get("housing_cap", 0)))
		var h_str := PopulationManager.format_pop(h_amt * _cohort_scale)
		flow.add_child(_make_pill("+%s Cap" % h_str, Color(0.24, 0.20, 0.10), Color(1.0, 0.88, 0.44), 10, "population"))
	var fs_amt := int(card_data.get("food_storage_cap", card_data.get("food_storage", 0)))
	if fs_amt > 0:
		flow.add_child(_make_pill("+%d Store" % fs_amt, Color(0.20, 0.22, 0.08), Color(0.96, 0.90, 0.44), 10, "food"))
	var hs_amt := int(card_data.get("max_hand_size_bonus", card_data.get("hand_size_bonus", 0)))
	if hs_amt > 0:
		flow.add_child(_make_pill("+%d Max" % hs_amt, Color(0.10, 0.18, 0.28), Color(0.58, 0.90, 1.0), 10, "hand"))
	if bool(card_data.get("irrigates_neighbors", false)) or bool(card_data.get("chains_freshwater", false)):
		flow.add_child(_make_pill("~Chains Water", Color(0.08, 0.22, 0.28), Color(0.46, 0.94, 1.0)))
	if show_warmth and card_data.has("warmth_passive"):
		flow.add_child(_make_pill("+%d" % int(card_data["warmth_passive"]), Color(0.32, 0.17, 0.08), Color(1.0, 0.74, 0.38), 10, "warmth"))
	if card_data.has("mortality_reduction"):
		flow.add_child(_make_pill("-%.2f Mort" % float(card_data["mortality_reduction"]), Color(0.10, 0.26, 0.22), Color(0.46, 0.96, 0.82)))
	if card_data.has("draw_per_turn"):
		flow.add_child(_make_pill("+%d/t" % int(card_data["draw_per_turn"]), Color(0.14, 0.20, 0.34), Color(0.64, 0.86, 1.0), 10, "draw_pile"))
	if card_data.has("horizon_clarity") or card_data.has("clarity_bonus"):
		var cb_v := float(card_data.get("horizon_clarity", card_data.get("clarity_bonus", 0.0)))
		flow.add_child(_make_pill("+%d%%" % int(round(cb_v * 100.0)), Color(0.20, 0.16, 0.32), Color(0.78, 0.68, 1.0), 10, "clarity"))
	if card_data.has("specialist_convert_per_turn"):
		var sc_str := PopulationManager.format_pop(int(card_data["specialist_convert_per_turn"]) * _cohort_scale)
		flow.add_child(_make_pill("-%s N → +%s Spec/t" % [sc_str, sc_str], Color(0.26, 0.20, 0.08), Color(1.0, 0.86, 0.42)))
	if card_data.has("genius_chance_bonus"):
		flow.add_child(_make_pill("+%d%%" % int(round(float(card_data["genius_chance_bonus"]) * 100.0)), Color(0.26, 0.20, 0.10), Color(1.0, 0.90, 0.46), 10, "genius"))

	# Instant Policy / Countermeasure / Relic effects
	var eff: Dictionary = card_data.get("effect", {})
	if eff.has("food"):
		var fv := int(eff["food"])
		flow.add_child(_make_pill("%s%d" % ["+" if fv > 0 else "", fv], Color(0.11, 0.26, 0.15) if fv > 0 else Color(0.34, 0.12, 0.12), Color(0.48, 0.96, 0.62) if fv > 0 else Color(1.0, 0.46, 0.44), 10, "food"))
	if eff.has("materials"):
		flow.add_child(_make_pill("+%d" % int(eff["materials"]), Color(0.24, 0.20, 0.13), Color(0.96, 0.84, 0.56), 10, "materials"))
	if show_warmth and eff.has("warmth"):
		flow.add_child(_make_pill("+%d" % int(eff["warmth"]), Color(0.32, 0.17, 0.08), Color(1.0, 0.72, 0.34), 10, "warmth"))
	if eff.has("insight"):
		flow.add_child(_make_pill("+%d" % int(eff["insight"]), Color(0.10, 0.20, 0.32), Color(0.54, 0.88, 1.0), 10, "insight"))
	if eff.has("draw"):
		flow.add_child(_make_pill("+%d" % int(eff["draw"]), Color(0.14, 0.22, 0.36), Color(0.64, 0.88, 1.0), 10, "draw_pile"))
	if eff.has("spawn_normal"):
		var sp_str := PopulationManager.format_pop(int(eff["spawn_normal"]) * _cohort_scale)
		flow.add_child(_make_pill("+%s" % sp_str, Color(0.24, 0.20, 0.10), Color(1.0, 0.88, 0.44), 10, "population"))
	if eff.has("spawn_specialist"):
		var ss_str := PopulationManager.format_pop(int(eff["spawn_specialist"]) * _cohort_scale)
		flow.add_child(_make_pill("+%s Spec" % ss_str, Color(0.26, 0.20, 0.08), Color(1.0, 0.86, 0.42)))
	if eff.has("spawn_genius"):
		flow.add_child(_make_pill("+★ Genius", Color(0.28, 0.22, 0.06), Color(1.0, 0.92, 0.42), 10, "genius"))
	if eff.has("ap_gain"):
		flow.add_child(_make_pill("+%d AP" % int(eff["ap_gain"]), Color(0.08, 0.20, 0.30), Color(0.56, 0.94, 1.0), 10, "ap"))
	if eff.has("golden_age_boost"):
		flow.add_child(_make_pill("+%d%% GA" % int(eff["golden_age_boost"]), Color(0.30, 0.22, 0.05), Color(1.0, 0.90, 0.36)))
	if eff.has("climate_cool"):
		flow.add_child(_make_pill("-%d Heat" % int(eff["climate_cool"]), Color(0.08, 0.24, 0.28), Color(0.46, 0.94, 0.92)))
	if eff.has("alignment_boost"):
		flow.add_child(_make_pill("+%d Align" % int(eff["alignment_boost"]), Color(0.14, 0.16, 0.34), Color(0.70, 0.82, 1.0)))
	if eff.has("delay_all_threats"):
		flow.add_child(_make_pill("All +%dt" % int(eff["delay_all_threats"]), Color(0.32, 0.16, 0.10), Color(1.0, 0.74, 0.44)))
	if String(card_data.get("counter_mode", "")) == "neutralize":
		flow.add_child(_make_pill("NEUTRALIZE", Color(0.36, 0.14, 0.10), Color(1.0, 0.64, 0.40)))
	elif String(card_data.get("counter_mode", "")) == "delay":
		flow.add_child(_make_pill("Delay %dt / -2t" % int(card_data.get("delay_turns", 3)), Color(0.36, 0.16, 0.10), Color(1.0, 0.72, 0.42)))


func _make_pill(txt: String, bg: Color, fg: Color, font_sz: int = 10, icon_id: String = "") -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(fg.r, fg.g, fg.b, 0.50)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	if not icon_id.is_empty():
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 3)
		p.add_child(hb)
		hb.add_child(GameIconsScript.make_icon_rect(icon_id, maxi(12, font_sz + 3)))
		var li := Label.new()
		li.text = txt
		li.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		li.add_theme_font_size_override("font_size", font_sz)
		li.add_theme_color_override("font_color", fg)
		hb.add_child(li)
		return p
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", font_sz)
	l.add_theme_color_override("font_color", fg)
	p.add_child(l)
	return p


func _clean_short_desc(raw: String) -> String:
	var s := raw
	for prefix in ["0 AP. Retain. ", "0 AP. ", "Retain. Burns on play. ", "Retain. ", "Burns on build. ", "Free (0 Mat). Repeatable. ", "Repeatable. "]:
		if s.begins_with(prefix):
			s = s.substr(prefix.length())
	return s


func set_threat_highlight(active: bool) -> void:
	if threat_highlighted == active:
		return
	threat_highlighted = active
	_apply_card_frame(_is_hovered)


func set_counter_tags(tags: Array[String]) -> void:
	if tags.is_empty() or _art_node == null or inspect_mode:
		return
	var existing := _art_node.get_node_or_null("HorizonCounterPill")
	if existing != null:
		existing.queue_free()
	var pill := _make_pill("★ COUNTER", Color(0.06, 0.24, 0.26, 0.95), Color(0.56, 1.0, 0.94), 8)
	pill.name = "HorizonCounterPill"
	pill.anchor_left = 1.0
	pill.anchor_right = 1.0
	pill.anchor_top = 1.0
	pill.anchor_bottom = 1.0
	pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pill.offset_left = -66
	pill.offset_right = -4
	pill.offset_top = -19
	pill.offset_bottom = -3
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_node.add_child(pill)
	var tag_line := "★ COUNTERS HORIZON: %s" % ", ".join(tags)
	if tooltip_text.is_empty():
		tooltip_text = tag_line
	elif not (tag_line in tooltip_text):
		tooltip_text += "\n" + tag_line


func _apply_card_frame(hovered: bool) -> void:
	var rarity_key := String(card_data.get("rarity", "common")).to_lower()
	var is_relic := rarity_key == "relic" or String(card_data.get("type", "")) == "RELIC"
	var is_rare := rarity_key == "rare"
	var base_b := _base_border
	if is_relic:
		base_b = Color(1.0, 0.86, 0.32)
	elif is_rare:
		base_b = Color(0.84, 0.56, 1.0)
	var border := Color(1.0, 0.96, 0.58) if (is_selected or hovered) else (Color(0.32, 0.96, 1.0) if threat_highlighted else (base_b if _is_playable else Color(0.56, 0.28, 0.28)))
	var sb := StyleBoxFlat.new()
	var bg_tint := _card_bg
	if is_relic:
		bg_tint = _card_bg.lerp(Color(0.24, 0.18, 0.06, 0.98), 0.35)
	elif is_rare:
		bg_tint = _card_bg.lerp(Color(0.16, 0.10, 0.24, 0.98), 0.32)
	if threat_highlighted:
		bg_tint = bg_tint.lerp(Color(0.08, 0.24, 0.28, 0.99), 0.36)
	sb.bg_color = bg_tint.lightened(0.06) if hovered else bg_tint
	sb.border_color = border
	sb.set_border_width_all(3 if (is_selected or hovered or threat_highlighted or is_relic) else 2)
	sb.set_corner_radius_all(11)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	if is_selected or hovered:
		sb.shadow_color = Color(border.r, border.g, border.b, 0.42)
		sb.shadow_size = 16
	elif threat_highlighted:
		sb.shadow_color = Color(0.32, 0.96, 1.0, 0.54)
		sb.shadow_size = 18
	elif is_relic:
		sb.shadow_color = Color(1.0, 0.84, 0.26, 0.32)
		sb.shadow_size = 13
	elif is_rare:
		sb.shadow_color = Color(0.76, 0.44, 1.0, 0.28)
		sb.shadow_size = 12
	else:
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.52)
		sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 2) if (hovered or threat_highlighted) else Vector2(0, 5)
	add_theme_stylebox_override("panel", sb)


func _set_children_mouse_ignore(node: Node) -> void:
	for ch in node.get_children():
		if ch == _inspect_btn:
			if _inspect_btn != null:
				_inspect_btn.mouse_filter = Control.MOUSE_FILTER_STOP
			continue
		if ch is Control:
			(ch as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_set_children_mouse_ignore(ch)


func _gui_input(event: InputEvent) -> void:
	if inspect_mode:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			accept_event()
			card_clicked.emit(hand_index)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			accept_event()
			card_inspect_requested.emit(card_data, hand_index)


var _is_hovered: bool = false


func _on_mouse_entered() -> void:
	if inspect_mode or _is_hovered:
		return
	_is_hovered = true
	_apply_card_frame(true)
	if hand_managed:
		card_hovered.emit(hand_index, true)
		return
	z_index = 25
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.09, 1.09), 0.11).set_ease(Tween.EASE_OUT)
	card_hovered.emit(hand_index, true)


func _on_mouse_exited() -> void:
	if inspect_mode or not _is_hovered:
		return
	if is_inside_tree() and get_global_rect().has_point(get_global_mouse_position()):
		return
	_is_hovered = false
	_apply_card_frame(false)
	if hand_managed:
		card_hovered.emit(hand_index, false)
		return
	z_index = 15 if is_selected else 0
	var target_s := Vector2(1.05, 1.05) if is_selected else Vector2.ONE
	var tw := create_tween()
	tw.tween_property(self, "scale", target_s, 0.11).set_ease(Tween.EASE_OUT)
	card_hovered.emit(hand_index, false)


static func _pretty_threat_name(tid: String, data_loader: DataLoader) -> String:
	if data_loader != null and not data_loader.get_threat(tid).is_empty():
		return String(data_loader.get_threat(tid)["name"]).split("(")[0].strip_edges()
	var s := tid.replace("_", " ").capitalize()
	s = s.replace(" Agi", " AGI").replace(" Grb", " GRB").replace(" Emp", " EMP").replace(" Ai", " AI").replace(" Co2", " CO2")
	if s.begins_with("Ai "):
		s = "AI " + s.substr(3)
	return s
