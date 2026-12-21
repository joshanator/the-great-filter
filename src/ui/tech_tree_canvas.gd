class_name TechTreeCanvas
extends Control

## Interactive visual branching Tech Tree for The Great Filter.
## Draws glowing prerequisite connector lines between left-to-right Tier columns,
## lets players click any available node to set Active Research, and shows live
## Insight progress + Living Lead-Researcher Genius synergy!

signal tech_selected(tech_id: String)

const NODE_W := 196.0
const NODE_H := 82.0
const COL_SPACING := 248.0
const ROW_SPACING := 98.0
const PAD_X := 24.0
const PAD_Y := 44.0

# Hand-tuned clean topological (col, row) layout for zero crossing clutter across Ages 1-2
const NODE_LAYOUT := {
	# Age 1 — Column 0 (Roots)
	"controlled_fire": Vector2i(0, 0),
	"stone_knapping": Vector2i(0, 1),
	"foraging_lore": Vector2i(0, 2),
	"spoken_language": Vector2i(0, 3),
	# Age 1 — Column 1 (Tier 2)
	"tailored_clothing": Vector2i(1, 0),
	"tracking_spears": Vector2i(1, 1),
	"early_herbalism": Vector2i(1, 2),
	"cave_art": Vector2i(1, 3),
	"counting_tally": Vector2i(1, 4),
	# Age 2 — Column 2 (Tier 3 / Agrarian Roots)
	"pottery_storage": Vector2i(2, 0),
	"animal_domestication": Vector2i(2, 1),
	"agriculture": Vector2i(2, 2),
	"village_governance": Vector2i(2, 3),
	"masonry_shelter": Vector2i(2, 4),
	# Age 2 — Column 3 (Tier 4 / Agrarian Advances)
	"copper_smelting": Vector2i(3, 0),
	"weaving_looms": Vector2i(3, 1),
	"irrigation": Vector2i(3, 2),
	"early_calendar": Vector2i(3, 4),
}

var state: GameState
var inspected_tech_id: String = ""
var _node_rects: Dictionary = {} # tech_id -> Rect2


func rebuild(game_state: GameState, inspected_id: String = "") -> void:
	state = game_state
	if not inspected_id.is_empty():
		inspected_tech_id = inspected_id
	elif inspected_tech_id.is_empty():
		inspected_tech_id = state.tech_tree.active_tech_id

	for ch in get_children():
		ch.queue_free()
	_node_rects.clear()

	custom_minimum_size = Vector2(PAD_X * 2.0 + COL_SPACING * 3.0 + NODE_W + 24.0, PAD_Y + ROW_SPACING * 5.0 + 18.0)

	var living_discs: Dictionary = {}
	for g in state.population.geniuses:
		living_discs[String(g.get("discipline", ""))] = true

	for t in state.data.techs:
		var tid := String(t["id"])
		var grid: Vector2i = NODE_LAYOUT.get(tid, Vector2i(0, 0))
		var pos := Vector2(PAD_X + float(grid.x) * COL_SPACING, PAD_Y + float(grid.y) * ROW_SPACING)
		var rect := Rect2(pos, Vector2(NODE_W, NODE_H))
		_node_rects[tid] = rect

		var age_req := int(t.get("age", 1))
		var done := state.tech_tree.is_discovered(tid)
		var status := state.tech_tree.can_research_status(tid, state.current_age)
		var avail := bool(status["ok"])
		var needs_genius := bool(status["needs_genius"])
		var req_genius := bool(t.get("requires_genius", false))
		var wall_total := state.tech_tree.get_genius_wall(tid)
		var wall_prog := state.tech_tree.get_wall_progress(tid)
		var inspired := state.tech_tree.is_inspired(tid)
		var is_active := state.tech_tree.active_tech_id == tid
		var future_age := age_req > state.current_age

		var bg := Color(0.14, 0.12, 0.10, 0.94)
		var border := Color(0.42, 0.36, 0.30, 0.85)
		if done:
			bg = Color(0.12, 0.24, 0.16, 0.96)
			border = Color(0.45, 0.92, 0.62, 1.0)
		elif is_active:
			bg = Color(0.11, 0.21, 0.29, 0.98)
			border = Color(0.32, 0.90, 1.0, 1.0)
		elif needs_genius:
			bg = Color(0.22, 0.12, 0.28, 0.97) if wall_prog > 0 else Color(0.18, 0.10, 0.23, 0.96)
			border = Color(0.96, 0.68, 1.0, 1.0) if wall_prog > 0 else Color(0.80, 0.50, 0.98, 0.96)
		elif avail:
			bg = Color(0.20, 0.17, 0.12, 0.96)
			border = Color(0.95, 0.78, 0.36, 0.95)
		elif future_age:
			bg = Color(0.10, 0.09, 0.10, 0.72)
			border = Color(0.30, 0.28, 0.32, 0.55)

		if tid == inspected_tech_id and not is_active:
			border = border.lightened(0.25)

		var card := PanelContainer.new()
		card.position = pos
		card.size = Vector2(NODE_W, NODE_H)
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var sb := ThemeFactory.stone_panel(bg, border, 7)
		sb.set_border_width_all(3 if (is_active or tid == inspected_tech_id) else 2)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 5
		sb.content_margin_bottom = 5
		card.add_theme_stylebox_override("panel", sb)
		add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 3)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(vb)

		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(top)

		var prefix := ""
		if bool(t.get("keystone", false)):
			prefix += "◆ "
		if req_genius:
			prefix += "★ "
		var title := Label.new()
		title.text = prefix + String(t["name"])
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.clip_text = true
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.add_theme_font_size_override("font_size", 12)
		var title_col := Color(0.64, 0.60, 0.56)
		if done:
			title_col = Color(0.62, 1.0, 0.76)
		elif is_active:
			title_col = Color(0.60, 0.96, 1.0)
		elif needs_genius:
			title_col = Color(0.96, 0.82, 1.0)
		elif avail:
			title_col = Color(1.0, 0.94, 0.80)
		title.add_theme_color_override("font_color", title_col)
		top.add_child(title)

		var meta_row := HBoxContainer.new()
		meta_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(meta_row)

		var disc_lbl := Label.new()
		var disc := String(t.get("discipline", ""))
		var eureka_tag := " ⚡+2" if (req_genius and not inspired and not done and living_discs.has(disc)) else ""
		disc_lbl.text = disc + eureka_tag
		disc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		disc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		disc_lbl.add_theme_font_size_override("font_size", 10)
		disc_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42) if not eureka_tag.is_empty() else Color(0.70, 0.76, 0.82))
		meta_row.add_child(disc_lbl)

		var cost := int(t.get("insight_cost", 10))
		var prog := int(floor(float(state.tech_tree.progress.get(tid, 0.0))))
		var stat := Label.new()
		stat.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stat.add_theme_font_size_override("font_size", 10)
		if done:
			stat.text = "✓ DONE"
			stat.add_theme_color_override("font_color", Color(0.48, 0.96, 0.66))
		elif is_active:
			stat.text = ("★ %d/%d" if req_genius else "ACTIVE %d/%d") % [prog, cost]
			stat.add_theme_color_override("font_color", Color(0.42, 0.94, 1.0))
		elif needs_genius:
			stat.text = "WALL %d/%d" % [wall_prog, wall_total]
			stat.add_theme_color_override("font_color", Color(0.96, 0.72, 1.0))
		elif future_age:
			stat.text = ("★ WALL %d · A%d" % [wall_total, age_req]) if req_genius else ("AGE %d" % age_req)
			stat.add_theme_color_override("font_color", Color(0.74, 0.58, 0.82) if req_genius else Color(0.58, 0.54, 0.62))
		elif req_genius and not inspired:
			stat.text = "WALL %d/%d" % [wall_prog, wall_total]
			stat.add_theme_color_override("font_color", Color(0.78, 0.60, 0.88))
		else:
			stat.text = ("★ INSPIRED %d/%d" if req_genius else "%d/%d Ins") % [prog, cost]
			stat.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42) if (req_genius and avail) else (Color(0.92, 0.82, 0.56) if avail else Color(0.55, 0.52, 0.48)))
		meta_row.add_child(stat)

		# Live Progress Bar: shows Breakthrough Wall chipping while behind wall, then Insight progress once Inspired!
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.custom_minimum_size = Vector2(0, 7)
		if req_genius and not inspired and not done:
			bar.max_value = float(maxi(1, wall_total))
			bar.value = float(wall_prog)
			var wfill := StyleBoxFlat.new()
			wfill.bg_color = Color(0.86, 0.52, 1.0, 1.0)
			wfill.set_corner_radius_all(3)
			bar.add_theme_stylebox_override("fill", wfill)
		else:
			bar.max_value = float(cost)
			bar.value = float(cost) if done else float(prog)
		vb.add_child(bar)

		card.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton:
				var mb := ev as InputEventMouseButton
				if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
					inspected_tech_id = tid
					if avail:
						state.select_active_tech(tid)
					tech_selected.emit(tid)
		)

	queue_redraw()


func _draw() -> void:
	if state == null:
		return

	# Subtle Age 1 vs Age 2 vertical Era Divider
	var div_x := PAD_X + COL_SPACING * 1.90
	draw_line(Vector2(div_x, 8.0), Vector2(div_x, size.y - 8.0), Color(0.86, 0.72, 0.36, 0.32), 2.0)

	var font := ThemeDB.fallback_font
	if font != null:
		var a1 := state.data.get_age(1)
		var k1 := state.tech_tree.count_keystones_for_age(1)
		var k1_req := int(a1.get("keystones_required", 3))
		var t_surv := state.horizon.filters_averted + state.horizon.crises_survived
		var t1_req := int(a1.get("min_threats_survived", 1))
		draw_string(font, Vector2(PAD_X, 24.0), "AGE 1: DAWN AGE   (◆ Keystones: %d/%d · Threats: %d/%d · ★ Wall)" % [k1, k1_req, mini(t_surv, t1_req), t1_req], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.88, 0.46))
		var age2_col := Color(1.0, 0.88, 0.46) if state.current_age >= 2 else Color(0.62, 0.58, 0.54)
		var a2 := state.data.get_age(2)
		var k2 := state.tech_tree.count_keystones_for_age(2)
		var k2_req := int(a2.get("keystones_required", 2))
		var age2_suffix := ("   (◆ Keystones: %d/%d)" % [k2, k2_req]) if state.current_age >= 2 else "  [LOCKED UNTIL AGE 2]"
		draw_string(font, Vector2(div_x + 16.0, 24.0), "AGE 2: AGRARIAN AGE" + age2_suffix, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, age2_col)

	# Draw crisp stepped prerequisite connector lines between parent & child tech nodes!
	for t in state.data.techs:
		var tid := String(t["id"])
		if not _node_rects.has(tid):
			continue
		var child_rect: Rect2 = _node_rects[tid]
		var to_pt := Vector2(child_rect.position.x, child_rect.position.y + child_rect.size.y * 0.5)
		var child_done := state.tech_tree.is_discovered(tid)
		var cstat := state.tech_tree.can_research_status(tid, state.current_age)
		var child_avail := bool(cstat["ok"])
		var child_needs_g := bool(cstat["needs_genius"])
		var child_active := state.tech_tree.active_tech_id == tid

		for pre in t.get("prereqs", []):
			var pid := String(pre)
			if not _node_rects.has(pid):
				continue
			var parent_rect: Rect2 = _node_rects[pid]
			var from_pt := Vector2(parent_rect.position.x + parent_rect.size.x, parent_rect.position.y + parent_rect.size.y * 0.5)
			var parent_done := state.tech_tree.is_discovered(pid)

			var col := Color(0.36, 0.33, 0.30, 0.55)
			var width := 2.0
			if parent_done and child_done:
				col = Color(0.45, 0.92, 0.62, 0.92)
				width = 3.0
			elif parent_done and child_active:
				col = Color(0.32, 0.92, 1.0, 0.96)
				width = 3.2
			elif parent_done and child_needs_g:
				col = Color(0.84, 0.52, 1.0, 0.88)
				width = 2.6
			elif parent_done and child_avail:
				col = Color(0.95, 0.78, 0.36, 0.85)
				width = 2.6

			var mid_x := (from_pt.x + to_pt.x) * 0.5
			var pts := PackedVector2Array([
				from_pt,
				Vector2(mid_x, from_pt.y),
				Vector2(mid_x, to_pt.y),
				to_pt,
			])
			draw_polyline(pts, col, width, true)
			draw_circle(to_pt, 3.5, col)
