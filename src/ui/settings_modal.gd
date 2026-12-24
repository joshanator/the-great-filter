class_name SettingsModal
extends Control

## Steam PC Settings & Keyboard Shortcuts Quick Reference Modal (F1 / Settings button).
## Reusable full-screen dimmed modal accessible from both HomeScreen and in-game MainHUD.

var settings: SettingsManager
var sfx: Node

var _mute_check: CheckBox
var _vol_slider: HSlider
var _vol_lbl: Label
var _amb_check: CheckBox
var _amb_slider: HSlider
var _amb_lbl: Label
var _shake_check: CheckBox
var _cam_slider: HSlider
var _cam_lbl: Label
var _autostaff_check: CheckBox
var _fullscreen_check: CheckBox
var _suppress_signals: bool = false
var _cb_tex_off: ImageTexture
var _cb_tex_on: ImageTexture

const HOTKEYS: Array = [
	["1 – 9", "Arm / Play Card 1–9 (or Pick Shop / Dilemma / Relic 1–4)"],
	["Shift + 1 – 4", "Run 1-AP Era Action (Forage / Scout / Observe / Safeguard)"],
	["Space", "End Turn (Smart Guard)  /  Start Turn from Dawn Shop"],
	["F / Shift + F", "Smart Auto-Staff Idle / Rebalance All Workers"],
	["R", "Salvage Obsolete Hand Cards (0 AP)  /  Reroll Dawn Shop"],
	["M", "Toggle 3D Hex Badges  /  Modernize Cards in Reformation"],
	["T", "Toggle Historical Tech Tree"],
	["K", "Toggle Civilization Soul & Chronicle"],
	["V", "Toggle Civilization Deck Viewer"],
	["G", "Inspect 3D Human Genome Helix (↑/↓ Browse · Enter Sequence)"],
	["X", "Toggle 1 AP Era Actions Drawer"],
	["H", "Toggle Extinction Horizon Panel"],
	["L", "Toggle Chronicle Event Log"],
	["C", "Hide / Show Bottom Card Hand"],
	["W A S D / Arrows", "Pan Map / Orbit 3D Earth (Home = Recenter)"],
	["Q / E / Right-Drag", "Rotate 3D Camera Orbit"],
	["Scroll Wheel", "Zoom 3D Diorama / Planet Earth"],
	["Click Horizon Threat", "Fly 3D Camera to Counter / Hazard Tile"],
	["Right-Click Card", "Inspect / Recycle Outdated Card"],
	["F11", "Toggle Fullscreen / Windowed Display"],
	["F1", "Open Settings & Controls"],
	["ESC", "Cancel Arm / Peek Map in Shop / Close Active Modal"],
]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	z_index = 96
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_checkbox_icons()
	_build_ui()


func _build_checkbox_icons() -> void:
	var img_off := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img_off.fill(Color(0.08, 0.11, 0.16, 0.96))
	var b_off := Color(0.54, 0.64, 0.78, 0.95)
	for i in range(16):
		img_off.set_pixel(i, 0, b_off)
		img_off.set_pixel(i, 15, b_off)
		img_off.set_pixel(0, i, b_off)
		img_off.set_pixel(15, i, b_off)
		if i > 0 and i < 15:
			img_off.set_pixel(i, 1, Color(0.32, 0.40, 0.54, 0.70))
			img_off.set_pixel(i, 14, Color(0.32, 0.40, 0.54, 0.70))
			img_off.set_pixel(1, i, Color(0.32, 0.40, 0.54, 0.70))
			img_off.set_pixel(14, i, Color(0.32, 0.40, 0.54, 0.70))
	_cb_tex_off = ImageTexture.create_from_image(img_off)

	var img_on := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img_on.fill(Color(0.18, 0.36, 0.28, 0.98))
	var b_on := Color(0.46, 0.96, 0.68, 1.0)
	for i in range(16):
		img_on.set_pixel(i, 0, b_on)
		img_on.set_pixel(i, 15, b_on)
		img_on.set_pixel(0, i, b_on)
		img_on.set_pixel(15, i, b_on)
	# Crisp white-mint checkmark stroke
	var pts: Array[Vector2i] = [
		Vector2i(3, 8), Vector2i(4, 9), Vector2i(5, 10), Vector2i(6, 11),
		Vector2i(7, 10), Vector2i(8, 9), Vector2i(9, 8), Vector2i(10, 7), Vector2i(11, 6), Vector2i(12, 5),
	]
	for p in pts:
		img_on.set_pixel(p.x, p.y, Color(0.96, 1.0, 0.98, 1.0))
		if p.y - 1 >= 1:
			img_on.set_pixel(p.x, p.y - 1, Color(0.86, 1.0, 0.92, 1.0))
	_cb_tex_on = ImageTexture.create_from_image(img_on)


func _style_checkbox(cb: CheckBox) -> void:
	if _cb_tex_off != null:
		cb.add_theme_icon_override("unchecked", _cb_tex_off)
	if _cb_tex_on != null:
		cb.add_theme_icon_override("checked", _cb_tex_on)
	cb.add_theme_color_override("font_color", Color(0.90, 0.92, 0.96))
	cb.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.84))
	cb.add_theme_color_override("font_pressed_color", Color(0.76, 1.0, 0.86))
	cb.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func bind(settings_mgr: SettingsManager, sfx_mgr: Node = null) -> void:
	settings = settings_mgr
	sfx = sfx_mgr
	refresh()


func open() -> void:
	visible = true
	refresh()


func close() -> void:
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.keycode == KEY_F11:
			return
		if ke.pressed and not ke.echo and (ke.keycode == KEY_ESCAPE or ke.keycode == KEY_F1):
			if sfx != null:
				sfx.play("click", -0.05)
			close()
		get_viewport().set_input_as_handled()


func refresh() -> void:
	if settings == null or _vol_slider == null:
		return
	_suppress_signals = true
	_mute_check.button_pressed = settings.sfx_muted
	_vol_slider.value = settings.sfx_volume
	_vol_lbl.text = "%d%%" % int(round(settings.sfx_volume * 100.0))
	if _amb_check != null:
		_amb_check.button_pressed = settings.ambience_enabled
	if _amb_slider != null:
		_amb_slider.value = settings.ambience_volume
		_amb_lbl.text = "%d%%" % int(round(settings.ambience_volume * 100.0))
	_shake_check.button_pressed = settings.screen_shake
	_cam_slider.value = settings.camera_speed
	_cam_lbl.text = "%.1fx" % settings.camera_speed
	_autostaff_check.button_pressed = settings.auto_staff_on_build
	if _fullscreen_check != null:
		_fullscreen_check.button_pressed = settings.fullscreen
	_suppress_signals = false


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.020, 0.038, 0.84)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.name = "SettingsPanel"
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -520
	panel.offset_right = 520
	panel.offset_top = -310
	panel.offset_bottom = 310
	var sb := ThemeFactory.modal_panel(14)
	sb.bg_color = Color(0.052, 0.062, 0.088, 0.97)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 12)
	panel.add_child(root_v)

	# Header
	var hdr := HBoxContainer.new()
	root_v.add_child(hdr)
	var title := Label.new()
	title.text = "SETTINGS & PC CONTROLS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeFactory.apply_display_font(title, 22, Color(0.98, 0.88, 0.56))
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "✕ Close (ESC)"
	close_btn.custom_minimum_size = Vector2(114, 32)
	ThemeFactory.apply_button_style(close_btn, "ghost")
	close_btn.pressed.connect(close)
	hdr.add_child(close_btn)

	root_v.add_child(ThemeFactory.make_hairline_hsep())

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 24)
	root_v.add_child(cols)

	# --- LEFT COLUMN: Audio, Accessibility & Gameplay QoL ---
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(420, 0)
	left.add_theme_constant_override("separation", 12)
	cols.add_child(left)

	var a_hdr := Label.new()
	a_hdr.text = "AUDIO & ACCESSIBILITY"
	ThemeFactory.apply_bold_font(a_hdr, 12, Color(0.70, 0.84, 0.98))
	left.add_child(a_hdr)

	var audio_well := PanelContainer.new()
	audio_well.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.04, 0.05, 0.08, 0.88), Color(0.42, 0.50, 0.64, 0.32), 8, 14, 12))
	left.add_child(audio_well)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 10)
	audio_well.add_child(av)

	var vol_row := HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 10)
	av.add_child(vol_row)
	var vl := Label.new()
	vl.text = "SFX Volume"
	vl.custom_minimum_size = Vector2(100, 0)
	vl.add_theme_font_size_override("font_size", 13)
	vol_row.add_child(vl)
	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 1.0
	_vol_slider.step = 0.05
	_vol_slider.value = 0.75
	_vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vol_slider.value_changed.connect(func(v: float):
		if _suppress_signals or settings == null:
			return
		settings.sfx_volume = v
		_vol_lbl.text = "%d%%" % int(round(v * 100.0))
		settings.save_settings()
		if sfx != null and sfx.has_method("play"):
			sfx.play("click")
	)
	vol_row.add_child(_vol_slider)
	_vol_lbl = Label.new()
	_vol_lbl.text = "75%"
	_vol_lbl.custom_minimum_size = Vector2(44, 0)
	_vol_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ThemeFactory.apply_bold_font(_vol_lbl, 12, Color(0.98, 0.88, 0.56))
	vol_row.add_child(_vol_lbl)

	_mute_check = CheckBox.new()
	_mute_check.text = "Mute All Audio (SFX & Era Ambience)"
	_mute_check.add_theme_font_size_override("font_size", 13)
	_style_checkbox(_mute_check)
	_mute_check.toggled.connect(func(on: bool):
		if _suppress_signals or settings == null:
			return
		settings.sfx_muted = on
		settings.save_settings()
	)
	av.add_child(_mute_check)

	var amb_row := HBoxContainer.new()
	amb_row.add_theme_constant_override("separation", 10)
	av.add_child(amb_row)
	var al := Label.new()
	al.text = "Ambience"
	al.custom_minimum_size = Vector2(100, 0)
	al.add_theme_font_size_override("font_size", 13)
	amb_row.add_child(al)
	_amb_slider = HSlider.new()
	_amb_slider.min_value = 0.0
	_amb_slider.max_value = 1.0
	_amb_slider.step = 0.05
	_amb_slider.value = 0.45
	_amb_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_amb_slider.value_changed.connect(func(v: float):
		if _suppress_signals or settings == null:
			return
		settings.ambience_volume = v
		_amb_lbl.text = "%d%%" % int(round(v * 100.0))
		settings.save_settings()
	)
	amb_row.add_child(_amb_slider)
	_amb_lbl = Label.new()
	_amb_lbl.text = "45%"
	_amb_lbl.custom_minimum_size = Vector2(44, 0)
	_amb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ThemeFactory.apply_bold_font(_amb_lbl, 12, Color(0.56, 0.92, 1.0))
	amb_row.add_child(_amb_lbl)

	_amb_check = CheckBox.new()
	_amb_check.text = "Enable Evolving Era Ambient Soundscape"
	_amb_check.add_theme_font_size_override("font_size", 13)
	_style_checkbox(_amb_check)
	_amb_check.toggled.connect(func(on: bool):
		if _suppress_signals or settings == null:
			return
		settings.ambience_enabled = on
		settings.save_settings()
	)
	av.add_child(_amb_check)

	_shake_check = CheckBox.new()
	_shake_check.text = "Enable Camera Shake on Danger & Cataclysms"
	_shake_check.add_theme_font_size_override("font_size", 13)
	_style_checkbox(_shake_check)
	_shake_check.toggled.connect(func(on: bool):
		if _suppress_signals or settings == null:
			return
		settings.screen_shake = on
		settings.save_settings()
	)
	av.add_child(_shake_check)

	var g_hdr := Label.new()
	g_hdr.text = "DISPLAY, CAMERA & GAMEPLAY QOL"
	ThemeFactory.apply_bold_font(g_hdr, 12, Color(0.96, 0.82, 0.48))
	left.add_child(g_hdr)

	var game_well := PanelContainer.new()
	game_well.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.04, 0.05, 0.08, 0.88), Color(0.62, 0.52, 0.32, 0.34), 8, 14, 12))
	left.add_child(game_well)
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 10)
	game_well.add_child(gv)

	var cam_row := HBoxContainer.new()
	cam_row.add_theme_constant_override("separation", 10)
	gv.add_child(cam_row)
	var cl := Label.new()
	cl.text = "Camera Speed"
	cl.custom_minimum_size = Vector2(100, 0)
	cl.add_theme_font_size_override("font_size", 13)
	cam_row.add_child(cl)
	_cam_slider = HSlider.new()
	_cam_slider.min_value = 0.5
	_cam_slider.max_value = 2.0
	_cam_slider.step = 0.1
	_cam_slider.value = 1.0
	_cam_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cam_slider.value_changed.connect(func(v: float):
		if _suppress_signals or settings == null:
			return
		settings.camera_speed = v
		_cam_lbl.text = "%.1fx" % v
		settings.save_settings()
	)
	cam_row.add_child(_cam_slider)
	_cam_lbl = Label.new()
	_cam_lbl.text = "1.0x"
	_cam_lbl.custom_minimum_size = Vector2(44, 0)
	_cam_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ThemeFactory.apply_bold_font(_cam_lbl, 12, Color(0.76, 0.94, 1.0))
	cam_row.add_child(_cam_lbl)

	_fullscreen_check = CheckBox.new()
	_fullscreen_check.text = "Fullscreen Display Mode  (Hotkey: F11)"
	_fullscreen_check.tooltip_text = "Switch between Fullscreen and Windowed mode (persisted across sessions; toggle anytime with F11)."
	_fullscreen_check.add_theme_font_size_override("font_size", 12)
	_style_checkbox(_fullscreen_check)
	_fullscreen_check.toggled.connect(func(on: bool):
		if _suppress_signals or settings == null:
			return
		settings.fullscreen = on
		settings.save_settings()
	)
	gv.add_child(_fullscreen_check)

	_autostaff_check = CheckBox.new()
	_autostaff_check.text = "Auto-Staff Newly Built Structures (if matching idle worker)"
	_autostaff_check.tooltip_text = "Automatically assigns 1 matching idle Normal or Specialist when you place a new structure. Never downgrades a Specialist into a Normal slot."
	_autostaff_check.add_theme_font_size_override("font_size", 12)
	_style_checkbox(_autostaff_check)
	_autostaff_check.toggled.connect(func(on: bool):
		if _suppress_signals or settings == null:
			return
		settings.auto_staff_on_build = on
		settings.save_settings()
	)
	gv.add_child(_autostaff_check)

	var l_sp := Control.new()
	l_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(l_sp)

	var reset_btn := Button.new()
	reset_btn.text = "Reset All Settings to Defaults"
	reset_btn.custom_minimum_size = Vector2(0, 34)
	ThemeFactory.apply_button_style(reset_btn, "ghost")
	reset_btn.pressed.connect(func():
		if settings != null:
			settings.reset_defaults()
			refresh()
	)
	left.add_child(reset_btn)

	cols.add_child(VSeparator.new())

	# --- RIGHT COLUMN: PC Keyboard Shortcuts Reference ---
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	cols.add_child(right)

	var k_hdr := Label.new()
	k_hdr.text = "KEYBOARD SHORTCUTS & CONTROLS"
	ThemeFactory.apply_bold_font(k_hdr, 12, Color(0.70, 0.84, 0.98))
	right.add_child(k_hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)

	var klist := VBoxContainer.new()
	klist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	klist.add_theme_constant_override("separation", 5)
	scroll.add_child(klist)

	for hk in HOTKEYS:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.04, 0.052, 0.078, 0.84), Color(0.32, 0.40, 0.54, 0.24), 6, 10, 5))
		klist.add_child(row)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row.add_child(hb)

		var kchip := ThemeFactory.make_chip(String(hk[0]), Color(0.11, 0.14, 0.22, 0.96), Color(0.76, 0.64, 0.36, 0.65), Color(1.0, 0.92, 0.64), 10, 8, 2)
		kchip.custom_minimum_size = Vector2(138, 0)
		hb.add_child(kchip)

		var desc := Label.new()
		desc.text = String(hk[1])
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", Color(0.88, 0.90, 0.94))
		hb.add_child(desc)
