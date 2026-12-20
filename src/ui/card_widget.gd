class_name CardWidget
extends PanelContainer

## Stylized interactive deckbuilder card widget with crystal-clear cost checks
## (red when unaffordable), explicit Biome placement tags, Staffing requirements,
## Evolution links, and Risk Footprint telemetry.

signal card_clicked(hand_index: int)
signal card_hovered(hand_index: int, is_hovered: bool)

var hand_index: int = -1
var card_data: Dictionary = {}
var is_selected: bool = false
var _base_border: Color = Color(0.80, 0.64, 0.34)


func setup(
	p_hand_index: int,
	p_card: Dictionary,
	selected: bool,
	playable: bool,
	player_ap: int = 99,
	player_resources: Dictionary = {},
	data_loader: DataLoader = null
) -> void:
	hand_index = p_hand_index
	card_data = p_card
	is_selected = selected

	custom_minimum_size = Vector2(182, 224)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var ctype := String(card_data.get("type", "STRUCTURE"))
	var bg := Color(0.18, 0.15, 0.12, 0.97)
	match ctype:
		"STRUCTURE":
			_base_border = Color(0.84, 0.66, 0.32)
			bg = Color(0.20, 0.17, 0.13, 0.97)
		"POLICY":
			_base_border = Color(0.36, 0.74, 0.95)
			bg = Color(0.13, 0.18, 0.24, 0.97)
		"COUNTERMEASURE":
			_base_border = Color(0.95, 0.45, 0.28)
			bg = Color(0.24, 0.13, 0.12, 0.97)
		"RELIC":
			_base_border = Color(1.0, 0.86, 0.34)
			bg = Color(0.24, 0.19, 0.10, 0.98)
		"BURDEN":
			_base_border = Color(0.62, 0.26, 0.58)
			bg = Color(0.18, 0.11, 0.18, 0.97)

	var border := Color(1.0, 0.94, 0.55) if is_selected else (_base_border if playable else Color(0.62, 0.32, 0.30))
	var sb := ThemeFactory.stone_panel(bg, border, 9)
	sb.set_border_width_all(3 if is_selected else 2)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	add_theme_stylebox_override("panel", sb)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	add_child(v)

	# 1. Top row: AP cost (red if short!) + Resource cost (red if short!) + Type badge
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	v.add_child(top)

	var ap_need := int(card_data.get("ap_cost", 1))
	var ap_ok := player_ap >= ap_need
	var ap_lbl := Label.new()
	ap_lbl.text = "%d AP" % ap_need
	ap_lbl.add_theme_font_size_override("font_size", 12)
	ap_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38) if ap_ok else Color(1.0, 0.36, 0.32))
	top.add_child(ap_lbl)

	var rcost: Dictionary = card_data.get("resource_cost", {})
	for k in rcost:
		var need := int(rcost[k])
		var res_ok := player_resources.is_empty() or int(player_resources.get(k, 0)) >= need
		var cost_lbl := Label.new()
		cost_lbl.text = "· %d %s" % [need, String(k).left(3).capitalize()]
		cost_lbl.add_theme_font_size_override("font_size", 11)
		cost_lbl.add_theme_color_override("font_color", Color(0.95, 0.84, 0.64) if res_ok else Color(1.0, 0.36, 0.32))
		top.add_child(cost_lbl)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)

	var type_lbl := Label.new()
	type_lbl.text = "COUNTER" if ctype == "COUNTERMEASURE" else ctype.left(6)
	type_lbl.add_theme_font_size_override("font_size", 10)
	type_lbl.add_theme_color_override("font_color", _base_border)
	top.add_child(type_lbl)

	# 2. Title banner
	var banner := PanelContainer.new()
	banner.custom_minimum_size = Vector2(0, 34)
	var bsb := ThemeFactory.stone_panel(bg.lightened(0.08), _base_border * 0.72, 5)
	bsb.content_margin_top = 3
	bsb.content_margin_bottom = 3
	banner.add_theme_stylebox_override("panel", bsb)
	v.add_child(banner)

	var name_lbl := Label.new()
	name_lbl.text = String(card_data.get("name", "Card"))
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	banner.add_child(name_lbl)

	# 3. Explicit Requirements Box (Biomes + Staffing + Evolution OR Immediate Play / Counter Targets!)
	var req_panel := PanelContainer.new()
	var rsb := ThemeFactory.stone_panel(Color(0.09, 0.08, 0.07, 0.78), _base_border * 0.45, 4)
	rsb.content_margin_left = 6
	rsb.content_margin_right = 6
	rsb.content_margin_top = 3
	rsb.content_margin_bottom = 3
	req_panel.add_theme_stylebox_override("panel", rsb)
	v.add_child(req_panel)

	var req_v := VBoxContainer.new()
	req_v.add_theme_constant_override("separation", 1)
	req_panel.add_child(req_v)

	if ctype == "STRUCTURE":
		var biomes: Array = card_data.get("biomes", [])
		var b_pretty: Array[String] = []
		for b in biomes:
			b_pretty.append(String(b).capitalize())
		var biome_lbl := Label.new()
		biome_lbl.text = "Place: " + ("Any Land" if b_pretty.is_empty() else " · ".join(b_pretty))
		biome_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		biome_lbl.add_theme_font_size_override("font_size", 10)
		biome_lbl.add_theme_color_override("font_color", Color(0.56, 0.95, 0.68))
		req_v.add_child(biome_lbl)

		var slots := int(card_data.get("slots", 0))
		var slot_type := String(card_data.get("slot_type", "none"))
		var staff_lbl := Label.new()
		if slots <= 0 or slot_type == "none":
			staff_lbl.text = "Staff: None (Passive)"
			staff_lbl.add_theme_color_override("font_color", Color(0.76, 0.92, 0.78))
		else:
			staff_lbl.text = "Staff: %d %s%s" % [slots, slot_type.capitalize(), "/Lv" if bool(card_data.get("stackable", false)) else ""]
			staff_lbl.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0) if slot_type == "specialist" else Color(0.95, 0.86, 0.66))
		staff_lbl.add_theme_font_size_override("font_size", 10)
		req_v.add_child(staff_lbl)

		var ev_from := String(card_data.get("evolves_from", ""))
		if not ev_from.is_empty():
			var prev_name := ev_from.replace("_", " ").capitalize()
			if data_loader != null and not data_loader.get_card(ev_from).is_empty():
				prev_name = String(data_loader.get_card(ev_from)["name"])
			var ev_lbl := Label.new()
			ev_lbl.text = "Evolves: %s (-50%%)" % prev_name
			ev_lbl.add_theme_font_size_override("font_size", 10)
			ev_lbl.add_theme_color_override("font_color", Color(0.45, 0.94, 1.0))
			req_v.add_child(ev_lbl)
	elif ctype == "COUNTERMEASURE":
		var tnames: Array[String] = []
		for tid in card_data.get("counter_targets", []):
			if data_loader != null and not data_loader.get_threat(String(tid)).is_empty():
				tnames.append(String(data_loader.get_threat(String(tid))["name"]).split("(")[0].strip_edges())
			else:
				tnames.append(String(tid).replace("_", " ").capitalize())
		var cm_lbl := Label.new()
		cm_lbl.text = "Counters: " + (", ".join(tnames) if not tnames.is_empty() else "Active Threat")
		cm_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cm_lbl.add_theme_font_size_override("font_size", 10)
		cm_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.45))
		req_v.add_child(cm_lbl)
	else:
		var inst_lbl := Label.new()
		inst_lbl.text = "Click Card to Play Instantly"
		inst_lbl.add_theme_font_size_override("font_size", 10)
		inst_lbl.add_theme_color_override("font_color", Color(0.58, 0.88, 1.0))
		req_v.add_child(inst_lbl)

	# 4. Description
	var desc := Label.new()
	desc.text = String(card_data.get("description", ""))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.add_theme_font_size_override("font_size", 10)
	desc.add_theme_color_override("font_color", Color(0.88, 0.85, 0.78))
	v.add_child(desc)

	# 5. Burn / Repeatable & Risk Footprint footer
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 4)
	v.add_child(footer)

	var kws: Array = card_data.get("keywords", [])
	var tag_lbl := Label.new()
	if "exhaust" in kws:
		tag_lbl.text = "🔥 BURNS ON PLAY"
		tag_lbl.add_theme_color_override("font_color", Color(1.0, 0.52, 0.30))
	elif ctype == "STRUCTURE":
		tag_lbl.text = "♻ Repeatable"
		tag_lbl.add_theme_color_override("font_color", Color(0.54, 0.90, 0.78))
	else:
		tag_lbl.text = "♻ Cycles"
		tag_lbl.add_theme_color_override("font_color", Color(0.68, 0.76, 0.84))
	tag_lbl.add_theme_font_size_override("font_size", 10)
	footer.add_child(tag_lbl)

	var fsp := Control.new()
	fsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(fsp)

	var risk: Dictionary = card_data.get("risk", {})
	if not risk.is_empty():
		var rparts: Array[String] = []
		for rk in risk:
			var val := int(risk[rk])
			rparts.append("%s%d %s" % ["▲+" if val > 0 else "▼", val, rk.to_upper()])
		var rlbl := Label.new()
		rlbl.text = " ".join(rparts)
		rlbl.add_theme_font_size_override("font_size", 10)
		rlbl.add_theme_color_override("font_color", Color(1.0, 0.56, 0.36))
		footer.add_child(rlbl)

	modulate = Color(1.0, 1.0, 1.0, 1.0) if playable else Color(0.76, 0.72, 0.72, 0.92)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_set_children_mouse_ignore(self)
	pivot_offset = Vector2(custom_minimum_size.x * 0.5, custom_minimum_size.y)
	if is_selected:
		scale = Vector2(1.06, 1.06)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)


func _set_children_mouse_ignore(node: Node) -> void:
	for ch in node.get_children():
		if ch is Control:
			(ch as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_set_children_mouse_ignore(ch)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			accept_event()
			card_clicked.emit(hand_index)


func _on_mouse_entered() -> void:
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.08, 1.08), 0.11).set_ease(Tween.EASE_OUT)
	card_hovered.emit(hand_index, true)


func _on_mouse_exited() -> void:
	var target_s := Vector2(1.06, 1.06) if is_selected else Vector2.ONE
	var tw := create_tween()
	tw.tween_property(self, "scale", target_s, 0.11).set_ease(Tween.EASE_OUT)
	card_hovered.emit(hand_index, false)
