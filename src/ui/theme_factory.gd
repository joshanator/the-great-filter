class_name ThemeFactory
extends RefCounted

## Stylized Carved Stone & Gold UI styling helpers (zero generic grey web UI!).

static func stone_panel(bg: Color = Color(0.16, 0.13, 0.11, 0.92), border: Color = Color(0.76, 0.58, 0.28, 0.95), radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 6
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func gold_button(bg: Color = Color(0.56, 0.39, 0.14, 0.96), border: Color = Color(0.96, 0.80, 0.38, 1.0)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb


static func apply_button_style(btn: Button, accent: String = "stone") -> void:
	match accent:
		"gold":
			btn.add_theme_stylebox_override("normal", gold_button(Color(0.58, 0.40, 0.13, 0.95), Color(0.98, 0.84, 0.42)))
			btn.add_theme_stylebox_override("hover", gold_button(Color(0.70, 0.50, 0.18, 0.98), Color(1.0, 0.92, 0.58)))
			btn.add_theme_stylebox_override("pressed", gold_button(Color(0.42, 0.28, 0.09, 1.0), Color(0.90, 0.72, 0.32)))
			btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
		"danger":
			btn.add_theme_stylebox_override("normal", gold_button(Color(0.54, 0.16, 0.14, 0.95), Color(0.96, 0.45, 0.38)))
			btn.add_theme_stylebox_override("hover", gold_button(Color(0.68, 0.20, 0.16, 0.98), Color(1.0, 0.62, 0.54)))
			btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.90))
		"emerald":
			btn.add_theme_stylebox_override("normal", gold_button(Color(0.14, 0.44, 0.28, 0.95), Color(0.45, 0.92, 0.66)))
			btn.add_theme_stylebox_override("hover", gold_button(Color(0.18, 0.54, 0.35, 0.98), Color(0.62, 1.0, 0.78)))
			btn.add_theme_color_override("font_color", Color(0.92, 1.0, 0.94))
		_:
			btn.add_theme_stylebox_override("normal", gold_button(Color(0.22, 0.18, 0.15, 0.94), Color(0.66, 0.52, 0.32)))
			btn.add_theme_stylebox_override("hover", gold_button(Color(0.30, 0.24, 0.19, 0.98), Color(0.92, 0.76, 0.42)))
			btn.add_theme_stylebox_override("pressed", gold_button(Color(0.15, 0.12, 0.10, 1.0), Color(0.75, 0.60, 0.35)))
			btn.add_theme_color_override("font_color", Color(0.95, 0.90, 0.80))
