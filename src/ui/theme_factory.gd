class_name ThemeFactory
extends RefCounted

## Cohesive Obsidian Glass & Brushed Antique Brass UI Design System for The Great Filter.
## Designed for calm, editorial Steam strategy legibility:
## - 90% deep translucent obsidian slate with whisper-quiet 1px bevels & soft ambient shadows
## - Crisp open-source Serif display headers + clean Sans UI typography
## - Color reserved strictly for semantic icons, alerts, and primary CTAs (zero neon clutter)

const GameIconsScript := preload("res://src/ui/game_icons.gd")

static var _display_font: Font = null
static var _ui_font: Font = null
static var _ui_bold_font: Font = null
static var _global_theme: Theme = null


static func _load_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Font:
			return res as Font
	var ff := FontFile.new()
	var abs_p := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_p):
		if ff.load_dynamic_font(abs_p) == OK:
			return ff
	return null


static func get_display_font() -> Font:
	if _display_font == null:
		_display_font = _load_font("res://assets/fonts/LiberationSerif-Bold.ttf")
	return _display_font


static func get_ui_font() -> Font:
	if _ui_font == null:
		_ui_font = _load_font("res://assets/fonts/LiberationSans-Regular.ttf")
	return _ui_font


static func get_ui_bold_font() -> Font:
	if _ui_bold_font == null:
		_ui_bold_font = _load_font("res://assets/fonts/LiberationSans-Bold.ttf")
	return _ui_bold_font


static func apply_display_font(ctrl: Control, font_size: int = 18, col: Color = Color(0.97, 0.90, 0.70)) -> void:
	var f := get_display_font()
	if f != null:
		ctrl.add_theme_font_override("font", f)
	ctrl.add_theme_font_size_override("font_size", font_size)
	ctrl.add_theme_color_override("font_color", col)


static func apply_bold_font(ctrl: Control, font_size: int = 12, col: Color = Color(-1.0, -1.0, -1.0, -1.0)) -> void:
	var f := get_ui_bold_font()
	if f != null:
		ctrl.add_theme_font_override("font", f)
	ctrl.add_theme_font_size_override("font_size", font_size)
	if col.r >= 0.0:
		ctrl.add_theme_color_override("font_color", col)


static func build_global_theme() -> Theme:
	if _global_theme != null:
		return _global_theme
	var th := Theme.new()
	var ui_f := get_ui_font()
	var bold_f := get_ui_bold_font()
	if ui_f != null:
		th.default_font = ui_f
	th.default_font_size = 13

	if bold_f != null:
		th.set_font("font", "Button", bold_f)

	# Sleek obsidian glass tooltips (zero default grey boxes!)
	var tt_sb := StyleBoxFlat.new()
	tt_sb.bg_color = Color(0.055, 0.062, 0.078, 0.97)
	tt_sb.border_color = Color(0.76, 0.62, 0.34, 0.65)
	tt_sb.border_width_left = 1
	tt_sb.border_width_right = 1
	tt_sb.border_width_bottom = 1
	tt_sb.border_width_top = 2
	tt_sb.set_corner_radius_all(8)
	tt_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	tt_sb.shadow_size = 16
	tt_sb.shadow_offset = Vector2(0, 5)
	tt_sb.content_margin_left = 12
	tt_sb.content_margin_right = 12
	tt_sb.content_margin_top = 8
	tt_sb.content_margin_bottom = 8
	th.set_stylebox("panel", "TooltipPanel", tt_sb)
	th.set_color("font_color", "TooltipLabel", Color(0.92, 0.90, 0.85))
	th.set_font_size("font_size", "TooltipLabel", 12)

	# Refined subtle separators
	var hsep := StyleBoxFlat.new()
	hsep.bg_color = Color(0.76, 0.64, 0.40, 0.22)
	hsep.content_margin_top = 1
	hsep.content_margin_bottom = 0
	th.set_stylebox("separator", "HSeparator", hsep)

	var vsep := StyleBoxFlat.new()
	vsep.bg_color = Color(0.76, 0.64, 0.40, 0.20)
	vsep.content_margin_left = 1
	vsep.content_margin_right = 0
	th.set_stylebox("separator", "VSeparator", vsep)

	# Quiet dark scrollbars
	var sb_track := StyleBoxFlat.new()
	sb_track.bg_color = Color(0.04, 0.045, 0.06, 0.50)
	sb_track.set_corner_radius_all(4)
	var sb_grab := StyleBoxFlat.new()
	sb_grab.bg_color = Color(0.54, 0.46, 0.30, 0.55)
	sb_grab.set_corner_radius_all(4)
	var sb_grab_h := StyleBoxFlat.new()
	sb_grab_h.bg_color = Color(0.82, 0.68, 0.38, 0.85)
	sb_grab_h.set_corner_radius_all(4)
	for cls_name in ["VScrollBar", "HScrollBar"]:
		th.set_stylebox("scroll", cls_name, sb_track)
		th.set_stylebox("grabber", cls_name, sb_grab)
		th.set_stylebox("grabber_highlight", cls_name, sb_grab_h)
		th.set_stylebox("grabber_pressed", cls_name, sb_grab_h)

	_global_theme = th
	return _global_theme


static func top_ribbon_panel() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.062, 0.080, 0.93)
	sb.border_color = Color(0.78, 0.64, 0.36, 0.38)
	sb.border_width_left = 0
	sb.border_width_right = 0
	sb.border_width_top = 0
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(0)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	sb.shadow_size = 16
	sb.shadow_offset = Vector2(0, 4)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


static func stone_panel(
	bg: Color = Color(0.068, 0.075, 0.094, 0.93),
	border: Color = Color(0.68, 0.56, 0.34, 0.46),
	radius: int = 10
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(border.r, border.g, border.b, minf(border.a, 0.62))
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_width_top = 2
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.56)
	sb.shadow_size = 18
	sb.shadow_offset = Vector2(0, 6)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static func modal_panel(radius: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.060, 0.066, 0.084, 0.97)
	sb.border_color = Color(0.80, 0.66, 0.36, 0.62)
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_width_top = 2
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.72)
	sb.shadow_size = 32
	sb.shadow_offset = Vector2(0, 10)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	return sb


static func inset_panel(
	bg: Color = Color(0.045, 0.050, 0.066, 0.86),
	border: Color = Color(0.42, 0.40, 0.38, 0.34),
	radius: int = 8,
	pad_x: int = 10,
	pad_y: int = 7
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(border.r, border.g, border.b, minf(border.a, 0.55))
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func accent_card(
	bg: Color,
	accent: Color,
	left_accent: bool = true,
	radius: int = 8,
	pad_x: int = 10,
	pad_y: int = 8
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = accent
	sb.border_width_left = 3 if left_accent else 1
	sb.border_width_top = 1 if left_accent else 2
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func pill_box(bg: Color, border: Color, radius: int = 6, pad_x: int = 8, pad_y: int = 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(border.r, border.g, border.b, minf(border.a, 0.56))
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func make_hairline_vsep(h: int = 18) -> ColorRect:
	var r := ColorRect.new()
	r.custom_minimum_size = Vector2(1, h)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.color = Color(0.78, 0.66, 0.42, 0.22)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func make_hairline_hsep() -> ColorRect:
	var r := ColorRect.new()
	r.custom_minimum_size = Vector2(0, 1)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.color = Color(0.78, 0.66, 0.42, 0.24)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func make_stat_cell(
	icon_id: String,
	text: String,
	fg: Color = Color(0.94, 0.92, 0.88),
	alert_bg: Color = Color(0, 0, 0, 0),
	alert_border: Color = Color(0, 0, 0, 0),
	font_size: int = 12,
	icon_px: int = 16
) -> PanelContainer:
	# Clean borderless readout by default; subtly tints ONLY when alert_bg has alpha > 0.02!
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	var sb := StyleBoxFlat.new()
	if alert_bg.a > 0.02:
		sb.bg_color = alert_bg
		sb.border_color = alert_border
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 7
		sb.content_margin_right = 7
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
	else:
		sb.bg_color = Color(0, 0, 0, 0)
		sb.set_border_width_all(0)
		sb.content_margin_left = 4
		sb.content_margin_right = 4
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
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
	apply_bold_font(lbl, font_size)
	lbl.add_theme_color_override("font_color", fg)
	hb.add_child(lbl)
	return p


static func make_chip(text: String, bg: Color, border: Color, fg: Color, font_size: int = 11, pad_x: int = 8, pad_y: int = 3) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_theme_stylebox_override("panel", pill_box(bg, border, 6, pad_x, pad_y))
	var lbl := Label.new()
	lbl.name = "Label"
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	apply_bold_font(lbl, font_size)
	lbl.add_theme_color_override("font_color", fg)
	p.add_child(lbl)
	return p


static func make_icon_chip(icon_id: String, text: String, bg: Color, border: Color, fg: Color, font_size: int = 12, icon_px: int = 16, pad_x: int = 7, pad_y: int = 2) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_theme_stylebox_override("panel", pill_box(bg, border, 6, pad_x, pad_y))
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
	apply_bold_font(lbl, font_size)
	lbl.add_theme_color_override("font_color", fg)
	hb.add_child(lbl)
	return p


static func apply_icon_to_button(btn: Button, icon_id: String, icon_px: int = 18) -> void:
	btn.icon = GameIconsScript.get_icon(icon_id)
	btn.expand_icon = false
	btn.add_theme_constant_override("icon_max_width", icon_px)
	btn.add_theme_constant_override("h_separation", 5)


static func style_progress_bar(bar: ProgressBar, fill_col: Color, bg_col: Color = Color(0.05, 0.06, 0.08, 0.92), border_col: Color = Color(0.32, 0.34, 0.38, 0.42), radius: int = 3) -> void:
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


static func gold_button(bg: Color = Color(0.46, 0.32, 0.11, 0.96), border: Color = Color(0.88, 0.72, 0.36, 0.85), border_w: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = border_w
	sb.border_width_top = mini(2, border_w + 1) if border_w > 0 else 0
	sb.set_corner_radius_all(7)
	sb.content_margin_left = 11
	sb.content_margin_right = 11
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb


static func apply_button_style(btn: Button, accent: String = "stone") -> void:
	var disabled_sb := gold_button(Color(0.09, 0.10, 0.12, 0.72), Color(0.26, 0.28, 0.32, 0.35), 1)
	var focus_sb := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("disabled", disabled_sb)
	btn.add_theme_stylebox_override("focus", focus_sb)
	btn.add_theme_color_override("font_disabled_color", Color(0.46, 0.47, 0.50, 0.85))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	match accent:
		"gold":
			var n := gold_button(Color(0.48, 0.33, 0.11, 0.96), Color(0.94, 0.78, 0.38, 0.92), 1)
			n.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
			n.shadow_size = 8
			n.shadow_offset = Vector2(0, 3)
			btn.add_theme_stylebox_override("normal", n)
			btn.add_theme_stylebox_override("hover", gold_button(Color(0.60, 0.42, 0.14, 0.98), Color(1.0, 0.88, 0.52, 1.0), 1))
			btn.add_theme_stylebox_override("pressed", gold_button(Color(0.36, 0.24, 0.08, 1.0), Color(0.84, 0.68, 0.32, 0.90), 1))
			btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 0.99, 0.92))
		"danger":
			btn.add_theme_stylebox_override("normal", gold_button(Color(0.28, 0.11, 0.12, 0.94), Color(0.84, 0.38, 0.34, 0.72), 1))
			btn.add_theme_stylebox_override("hover", gold_button(Color(0.40, 0.14, 0.15, 0.98), Color(0.98, 0.52, 0.46, 0.95), 1))
			btn.add_theme_stylebox_override("pressed", gold_button(Color(0.22, 0.08, 0.09, 1.0), Color(0.76, 0.32, 0.28, 0.82), 1))
			btn.add_theme_color_override("font_color", Color(0.98, 0.86, 0.84))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.95))
		"emerald":
			var en := gold_button(Color(0.09, 0.30, 0.20, 0.95), Color(0.36, 0.82, 0.58, 0.82), 1)
			en.shadow_color = Color(0.0, 0.0, 0.0, 0.36)
			en.shadow_size = 6
			en.shadow_offset = Vector2(0, 2)
			btn.add_theme_stylebox_override("normal", en)
			btn.add_theme_stylebox_override("hover", gold_button(Color(0.13, 0.40, 0.27, 0.98), Color(0.52, 0.94, 0.70, 0.96), 1))
			btn.add_theme_stylebox_override("pressed", gold_button(Color(0.07, 0.23, 0.15, 1.0), Color(0.32, 0.74, 0.52, 0.84), 1))
			btn.add_theme_color_override("font_color", Color(0.90, 0.98, 0.93))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
		"cyan":
			btn.add_theme_stylebox_override("normal", gold_button(Color(0.08, 0.20, 0.28, 0.94), Color(0.36, 0.78, 0.92, 0.74), 1))
			btn.add_theme_stylebox_override("hover", gold_button(Color(0.12, 0.29, 0.39, 0.98), Color(0.54, 0.90, 1.0, 0.95), 1))
			btn.add_theme_stylebox_override("pressed", gold_button(Color(0.06, 0.15, 0.22, 1.0), Color(0.28, 0.68, 0.84, 0.80), 1))
			btn.add_theme_color_override("font_color", Color(0.86, 0.96, 1.0))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
		"violet":
			btn.add_theme_stylebox_override("normal", gold_button(Color(0.16, 0.12, 0.26, 0.94), Color(0.64, 0.48, 0.88, 0.72), 1))
			btn.add_theme_stylebox_override("hover", gold_button(Color(0.23, 0.17, 0.36, 0.98), Color(0.80, 0.66, 0.98, 0.95), 1))
			btn.add_theme_stylebox_override("pressed", gold_button(Color(0.12, 0.09, 0.20, 1.0), Color(0.56, 0.40, 0.80, 0.80), 1))
			btn.add_theme_color_override("font_color", Color(0.92, 0.88, 1.0))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 1.0))
		"active_tab":
			btn.add_theme_stylebox_override("normal", gold_button(Color(0.16, 0.15, 0.14, 0.94), Color(0.82, 0.68, 0.38, 0.75), 1))
			btn.add_theme_stylebox_override("hover", gold_button(Color(0.22, 0.20, 0.17, 0.98), Color(0.96, 0.82, 0.46, 0.95), 1))
			btn.add_theme_stylebox_override("pressed", gold_button(Color(0.12, 0.11, 0.10, 1.0), Color(0.76, 0.62, 0.34, 0.80), 1))
			btn.add_theme_color_override("font_color", Color(0.98, 0.92, 0.74))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 0.97, 0.86))
		"ghost":
			var gn := gold_button(Color(0.08, 0.09, 0.11, 0.55), Color(0.44, 0.44, 0.48, 0.24), 1)
			gn.border_width_top = 1
			btn.add_theme_stylebox_override("normal", gn)
			btn.add_theme_stylebox_override("hover", gold_button(Color(0.15, 0.16, 0.19, 0.92), Color(0.82, 0.68, 0.38, 0.65), 1))
			btn.add_theme_stylebox_override("pressed", gold_button(Color(0.06, 0.07, 0.09, 0.96), Color(0.72, 0.58, 0.32, 0.60), 1))
			btn.add_theme_color_override("font_color", Color(0.84, 0.84, 0.82))
			btn.add_theme_color_override("font_hover_color", Color(0.99, 0.94, 0.80))
		_:
			var sn := gold_button(Color(0.11, 0.125, 0.150, 0.92), Color(0.46, 0.44, 0.40, 0.45), 1)
			sn.border_width_top = 1
			btn.add_theme_stylebox_override("normal", sn)
			btn.add_theme_stylebox_override("hover", gold_button(Color(0.17, 0.185, 0.215, 0.96), Color(0.86, 0.72, 0.38, 0.80), 1))
			btn.add_theme_stylebox_override("pressed", gold_button(Color(0.08, 0.09, 0.11, 1.0), Color(0.70, 0.58, 0.32, 0.72), 1))
			btn.add_theme_color_override("font_color", Color(0.90, 0.89, 0.84))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.86))
