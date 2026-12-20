class_name CardWidget
extends PanelContainer

## Stylized interactive deckbuilder card widget with hover lift, cost badges,
## risk footprint tags, and click-to-arm / click-to-play handling.

signal card_clicked(hand_index: int)
signal card_hovered(hand_index: int, is_hovered: bool)

var hand_index: int = -1
var card_data: Dictionary = {}
var is_selected: bool = false
var _base_border: Color = Color(0.80, 0.64, 0.34)


func setup(p_hand_index: int, p_card: Dictionary, selected: bool, playable: bool) -> void:
	hand_index = p_hand_index
	card_data = p_card
	is_selected = selected

	custom_minimum_size = Vector2(168, 214)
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

	var border := Color(1.0, 0.94, 0.55) if is_selected else (_base_border if playable else _base_border * 0.45)
	var sb := ThemeFactory.stone_panel(bg, border, 9)
	sb.set_border_width_all(3 if is_selected else 2)
	add_theme_stylebox_override("panel", sb)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	add_child(v)

	# Top row: AP cost + Resource cost + Type badge
	var top := HBoxContainer.new()
	v.add_child(top)

	var ap_lbl := Label.new()
	ap_lbl.text = "%d AP" % int(card_data.get("ap_cost", 1))
	ap_lbl.add_theme_font_size_override("font_size", 12)
	ap_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
	top.add_child(ap_lbl)

	var rcost: Dictionary = card_data.get("resource_cost", {})
	if not rcost.is_empty():
		var parts: Array[String] = []
		for k in rcost:
			parts.append("%d %s" % [int(rcost[k]), k.left(3).capitalize()])
		var cost_lbl := Label.new()
		cost_lbl.text = " · " + " ".join(parts)
		cost_lbl.add_theme_font_size_override("font_size", 11)
		cost_lbl.add_theme_color_override("font_color", Color(0.92, 0.78, 0.62))
		top.add_child(cost_lbl)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)

	var type_lbl := Label.new()
	type_lbl.text = ctype.left(6)
	type_lbl.add_theme_font_size_override("font_size", 10)
	type_lbl.add_theme_color_override("font_color", _base_border)
	top.add_child(type_lbl)

	# Stylized emblem banner
	var banner := PanelContainer.new()
	banner.custom_minimum_size = Vector2(0, 42)
	banner.add_theme_stylebox_override("panel", ThemeFactory.stone_panel(bg.lightened(0.08), _base_border * 0.7, 5))
	v.add_child(banner)

	var name_lbl := Label.new()
	name_lbl.text = String(card_data.get("name", "Card"))
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	banner.add_child(name_lbl)

	# Staffing / Evolves tag
	var sub_parts: Array[String] = []
	if ctype == "STRUCTURE":
		var slots := int(card_data.get("slots", 0))
		if slots > 0:
			sub_parts.append("Staff: %d %s" % [slots, String(card_data.get("slot_type", "normal")).capitalize()])
		else:
			sub_parts.append("Unstaffed")
		if card_data.has("evolves_from"):
			sub_parts.append("Evolves")
	if not sub_parts.is_empty():
		var sub := Label.new()
		sub.text = " | ".join(sub_parts)
		sub.add_theme_font_size_override("font_size", 11)
		sub.add_theme_color_override("font_color", Color(0.66, 0.88, 1.0))
		v.add_child(sub)

	# Description
	var desc := Label.new()
	desc.text = String(card_data.get("description", ""))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.add_theme_font_size_override("font_size", 11)
	desc.add_theme_color_override("font_color", Color(0.88, 0.85, 0.78))
	v.add_child(desc)

	# Risk Footprint footer (6-Vector Risk Engine telemetry!)
	var risk: Dictionary = card_data.get("risk", {})
	if not risk.is_empty():
		var rparts: Array[String] = []
		for rk in risk:
			var val := int(risk[rk])
			rparts.append("%s%d %s" % ["▲+" if val > 0 else "▼", val, rk.to_upper()])
		var rlbl := Label.new()
		rlbl.text = "Risk: " + " ".join(rparts)
		rlbl.add_theme_font_size_override("font_size", 10)
		rlbl.add_theme_color_override("font_color", Color(1.0, 0.56, 0.36))
		v.add_child(rlbl)

	modulate = Color(1.0, 1.0, 1.0, 1.0) if playable else Color(0.72, 0.72, 0.75, 0.90)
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
