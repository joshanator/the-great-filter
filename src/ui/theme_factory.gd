class_name ThemeFactory
extends RefCounted

## Stylized Carved Stone, Obsidian Glass & Gold UI styling helpers (zero generic grey Godot UI!).

const GameIconsScript := preload("res://src/ui/game_icons.gd")


static func stone_panel(bg: Color = Color(0.13, 0.11, 0.10, 0.94), border: Color = Color(0.76, 0.58, 0.28, 0.92), radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	sb.shadow_size = 8
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func inset_panel(bg: Color = Color(0.08, 0.07, 0.07, 0.86), border: Color = Color(0.45, 0.36, 0.24, 0.50), radius: int = 6, pad_x: int = 10, pad_y: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func pill_box(bg: Color, border: Color, radius: int = 6, pad_x: int = 8, pad_y: int = 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func make_chip(text: String, bg: Color, border: Color, fg: Color, font_size: int = 11, pad_x: int = 8, pad_y: int = 3) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_theme_stylebox_override("panel", pill_box(bg, border, 6, pad_x, pad_y))
	var lbl := Label.new()
	lbl.name = "Label"
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", fg)
	p.add_child(lbl)
	return p


static func make_icon_chip(icon_id: String, text: String, bg: Color, border: Color, fg: Color, font_size: int = 12, icon_px: int = 16, pad_x: int = 7, pad_y: int = 2) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_theme_stylebox_override("panel", pill_box(bg, border, 7, pad_x, pad_y))
	var hb := HBoxContainer.new()
	hb.name = "Row"
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 5)
	p.add_child(hb)
	hb.add_child(GameIconsScript.make_icon_rect(icon_id, icon_px))
	var lbl := Label.new()
	lbl.name = "Label"
	lbl.text = text
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", fg)
	hb.add_child(lbl)
	return p


static func apply_icon_to_button(btn: Button, icon_id: String, icon_px: int = 18) -> void:
	btn.icon = GameIconsScript.get_icon(icon_id)
	btn.expand_icon = false
	btn.add_theme_constant_override("icon_max_width", icon_px)
	btn.add_theme_constant_override("h_separation", 5)


static func style_progress_bar(bar: ProgressBar, fill_col: Color, bg_col: Color = Color(0.08, 0.08, 0.10, 0.92), border_col: Color = Color(0.32, 0.30, 0.28, 0.55), radius: int = 4) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_col
	bg.border_color = border_col
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(radius)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(maxi(1, radius - 1))
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)


static func gold_button(bg: Color = Color(0.56, 0.39, 0.14, 0.96), border: Color = Color(0.96, 0.80, 0.38, 1.0), border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


static func apply_button_style(btn: Button, accent: String = "stone") -> void:
	var disabled_sb := gold_button(Color(0.14, 0.13, 0.13, 0.82), Color(0.34, 0.32, 0.30, 0.55), 1)
	var focus_sb := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("disabled", disabled_sb)
	btn.add_theme_stylebox_override("focus", focus_sb)
	btn.add_theme_color_override("font_disabled_color", Color(0.54, 0.52, 0.48, 0.88))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	match accent:
		"gold":
			btn.add_theme_stylebox_override("normal", gold_button(Color(0.54, 0.37, 0.12, 0.96), Color(0.98, 0.84, 0.42)))
			btn.add_theme_stylebox_override("hover", gold_button(Color(0.68, 0.48, 0.16, 0.98), Color(1.0, 0.92, 0.58)))
			btn.add_theme_stylebox_override("pressed", gold_button(Color(0.40, 0.27, 0.08, 1.0), Color(0.90, 0.72, 0.32)))
			btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 0.99, 0.92))
		"danger":
			btn.add_theme_stylebox_override("normal", gold_button(Color(0.46, 0.14, 0.14, 0.95), Color(0.94, 0.42, 0.36)))
			btn.add_theme_stylebox_override("hover", gold_button(Color(0.60, 0.18, 0.17, 0.98), Color(1.0, 0.60, 0.52)))
			btn.add_theme_stylebox_override("pressed", gold_button(Color(0.34, 0.10, 0.10, 1.0), Color(0.84, 0.34, 0.30)))
			btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.90))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.96))
		"emerald":
			btn.add_theme_stylebox_override("normal", gold_button(Color(0.12, 0.40, 0.26, 0.96), Color(0.42, 0.92, 0.64)))
			btn.add_theme_stylebox_override("hover", gold_button(Color(0.16, 0.52, 0.34, 0.98), Color(0.60, 1.0, 0.76)))
			btn.add_theme_stylebox_override("pressed", gold_button(Color(0.08, 0.30, 0.20, 1.0), Color(0.36, 0.82, 0.56)))
			btn.add_theme_color_override("font_color", Color(0.92, 1.0, 0.94))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
		"cyan":
			btn.add_theme_stylebox_override("normal", gold_button(Color(0.09, 0.30, 0.40, 0.95), Color(0.38, 0.88, 1.0)))
			btn.add_theme_stylebox_override("hover", gold_button(Color(0.13, 0.40, 0.52, 0.98), Color(0.58, 0.95, 1.0)))
			btn.add_theme_stylebox_override("pressed", gold_button(Color(0.06, 0.22, 0.30, 1.0), Color(0.30, 0.76, 0.92)))
			btn.add_theme_color_override("font_color", Color(0.90, 0.98, 1.0))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
		"violet":
			btn.add_theme_stylebox_override("normal", gold_button(Color(0.24, 0.14, 0.38, 0.95), Color(0.76, 0.54, 1.0)))
			btn.add_theme_stylebox_override("hover", gold_button(Color(0.32, 0.19, 0.48, 0.98), Color(0.88, 0.70, 1.0)))
			btn.add_theme_stylebox_override("pressed", gold_button(Color(0.18, 0.10, 0.28, 1.0), Color(0.66, 0.44, 0.90)))
			btn.add_theme_color_override("font_color", Color(0.96, 0.90, 1.0))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 1.0))
		_:
			btn.add_theme_stylebox_override("normal", gold_button(Color(0.19, 0.16, 0.14, 0.94), Color(0.64, 0.52, 0.34)))
			btn.add_theme_stylebox_override("hover", gold_button(Color(0.27, 0.22, 0.18, 0.98), Color(0.92, 0.76, 0.42)))
			btn.add_theme_stylebox_override("pressed", gold_button(Color(0.13, 0.11, 0.10, 1.0), Color(0.75, 0.60, 0.35)))
			btn.add_theme_color_override("font_color", Color(0.94, 0.90, 0.82))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.86))
