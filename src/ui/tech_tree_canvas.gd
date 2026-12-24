class_name TechTreeCanvas
extends Control

## Interactive visual branching Tech Tree for The Great Filter.
## Draws glowing prerequisite connector lines between left-to-right Tier columns,
## lets players click any available node to set Active Research, and shows live
## Insight progress + Living Lead-Researcher Genius synergy!

signal tech_selected(tech_id: String)

const NODE_W := 196.0
const NODE_H := 74.0
const COL_SPACING := 238.0
const ROW_SPACING := 82.0
const PAD_X := 24.0
const PAD_Y := 40.0
const MAX_ROWS_PER_COL := 5

var state: GameState
var inspected_tech_id: String = ""
var search_query: String = ""
var matched_tech_ids: Array[String] = []
var _node_rects: Dictionary = {} # tech_id -> Rect2
var _layout_coords: Dictionary = {} # tech_id -> Vector2i(col, row)
var _age_start_cols: Dictionary = {} # age_id -> int start_col
var _total_cols: int = 24
var _max_rows: int = 5


func get_scroll_x_for_age_id(age_id: int) -> int:
	var col: int = int(_age_start_cols.get(clampi(age_id, 1, 12), (clampi(age_id, 1, 12) - 1) * 2))
	return maxi(0, int(PAD_X + float(col) * COL_SPACING - 36.0))


func get_scroll_x_for_tech_id(tech_id: String) -> int:
	if _layout_coords.has(tech_id):
		var grid: Vector2i = _layout_coords[tech_id]
		return maxi(0, int(PAD_X + float(grid.x) * COL_SPACING - 280.0))
	if state != null:
		var t := state.data.get_tech(tech_id)
		if not t.is_empty():
			return get_scroll_x_for_age_id(int(t.get("age", 1)))
	return 0


static func matches_search(tech: Dictionary, query: String, data_loader: DataLoader = null) -> bool:
	var q := query.strip_edges().to_lower()
	if q.is_empty():
		return true
	if String(tech.get("name", "")).to_lower().contains(q):
		return true
	if String(tech.get("discipline", "")).to_lower().contains(q):
		return true
	if String(tech.get("description", "")).to_lower().contains(q):
		return true
	if q == "keystone" and bool(tech.get("keystone", false)):
		return true
	if (q == "genius" or q == "wall" or q == "breakthrough") and bool(tech.get("requires_genius", false)):
		return true
	var eff: Dictionary = tech.get("effects", {})
	for ek in eff:
		if String(ek).to_lower().replace("_", " ").contains(q) or String(ek).to_lower().contains(q):
			return true
	if data_loader != null:
		for cid in tech.get("unlocks_cards", []):
			var card := data_loader.get_card(String(cid))
			if String(card.get("name", "")).to_lower().contains(q):
				return true
	return false


static func get_scroll_x_for_age(age_id: int) -> int:
	var col: int = (clampi(age_id, 1, 12) - 1) * 2
	return maxi(0, int(PAD_X + float(col) * COL_SPACING - 36.0))


func _compute_topological_layout() -> void:
	_layout_coords.clear()
	_age_start_cols.clear()
	_max_rows = MAX_ROWS_PER_COL
	if state == null:
		return

	# Group techs by Age and compute strict intra-Age prerequisite depth so arrows always flow left-to-right,
	# wrapping dense depths cleanly across sub-columns (<= MAX_ROWS_PER_COL rows tall) for all 170+ techs!
	var by_age: Dictionary = {}
	for t in state.data.techs:
		var a := int(t.get("age", 1))
		if not by_age.has(a):
			by_age[a] = []
		by_age[a].append(t)

	var cur_col := 0
	var max_age := maxi(12, state.data.ages.size())
	for a in range(1, max_age + 1):
		_age_start_cols[a] = cur_col
		var list: Array = by_age.get(a, [])
		if list.is_empty():
			continue
		var depth_map: Dictionary = {}
		for t in list:
			depth_map[String(t["id"])] = 0
		# Relax intra-Age dependency depths (DAG)
		for _pass in range(8):
			var changed := false
			for t in list:
				var tid := String(t["id"])
				var d := int(depth_map[tid])
				for pre in t.get("prereqs", []):
					var pid := String(pre)
					if depth_map.has(pid):
						var cand := int(depth_map[pid]) + 1
						if cand > d:
							d = cand
							changed = true
				depth_map[tid] = d
			if not changed:
				break
		var max_d := 0
		var col_buckets: Dictionary = {} # local_depth -> Array[Dictionary]
		for t in list:
			var d := int(depth_map[String(t["id"])])
			max_d = maxi(max_d, d)
			if not col_buckets.has(d):
				col_buckets[d] = []
			col_buckets[d].append(t)
		var local_col := 0
		for d in range(max_d + 1):
			var bucket: Array = col_buckets.get(d, [])
			if bucket.is_empty():
				continue
			# Sort within depth by discipline for visual grouping
			bucket.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
				var dx := String(x.get("discipline", ""))
				var dy := String(y.get("discipline", ""))
				if dx != dy:
					return dx < dy
				return String(x.get("name", "")) < String(y.get("name", ""))
			)
			var sub_cols := maxi(1, int(ceil(float(bucket.size()) / float(MAX_ROWS_PER_COL))))
			var rows_this_sub := int(ceil(float(bucket.size()) / float(sub_cols)))
			for idx in range(bucket.size()):
				var sc := idx / rows_this_sub
				var rw := idx % rows_this_sub
				var tid := String(bucket[idx]["id"])
				_layout_coords[tid] = Vector2i(cur_col + local_col + sc, rw)
				_max_rows = maxi(_max_rows, rw + 1)
			local_col += sub_cols
		cur_col += maxi(2, local_col)
	_total_cols = maxi(2, cur_col)


func rebuild(game_state: GameState, inspected_id: String = "", p_search_query: String = "") -> void:
	state = game_state
	search_query = p_search_query.strip_edges()
	matched_tech_ids.clear()
	if not inspected_id.is_empty():
		inspected_tech_id = inspected_id
	elif inspected_tech_id.is_empty():
		inspected_tech_id = state.tech_tree.active_tech_id

	for ch in get_children():
		ch.queue_free()
	_node_rects.clear()
	_compute_topological_layout()

	custom_minimum_size = Vector2(PAD_X * 2.0 + COL_SPACING * float(_total_cols - 1) + NODE_W + 48.0, PAD_Y + ROW_SPACING * float(_max_rows) + 22.0)

	var living_discs: Dictionary = {}
	for g in state.population.geniuses:
		living_discs[String(g.get("discipline", ""))] = true

	var has_search := not search_query.is_empty()
	for t in state.data.techs:
		var tid := String(t["id"])
		var grid: Vector2i = _layout_coords.get(tid, Vector2i(0, 0))
		var pos := Vector2(PAD_X + float(grid.x) * COL_SPACING, PAD_Y + float(grid.y) * ROW_SPACING)
		var rect := Rect2(pos, Vector2(NODE_W, NODE_H))
		_node_rects[tid] = rect

		var is_match := (not has_search) or TechTreeCanvas.matches_search(t, search_query, state.data)
		if has_search and is_match:
			matched_tech_ids.append(tid)

		var age_req := int(t.get("age", 1))
		var done := state.tech_tree.is_discovered(tid)
		var status := state.tech_tree.can_research_status(tid, state.current_age)
		var avail := bool(status["ok"])
		var needs_genius := bool(status["needs_genius"])
		var req_genius := bool(t.get("requires_genius", false))
		var wall_total := state.tech_tree.get_genius_wall(tid, state.current_age)
		var wall_prog := state.tech_tree.get_wall_progress(tid)
		var inspired := state.tech_tree.is_inspired(tid, state.current_age)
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

		if has_search and is_match:
			border = Color(1.0, 0.92, 0.44, 1.0)
		elif tid == inspected_tech_id and not is_active:
			border = border.lightened(0.25)

		var card := PanelContainer.new()
		card.position = pos
		card.size = Vector2(NODE_W, NODE_H)
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if has_search and not is_match:
			card.modulate = Color(0.38, 0.38, 0.44, 0.55)
		var sb := ThemeFactory.stone_panel(bg, border, 7)
		sb.set_border_width_all(3 if (is_active or tid == inspected_tech_id or (has_search and is_match)) else 2)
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
		var disc_col := Color(0.70, 0.76, 0.82)
		match disc:
			"Biology": disc_col = Color(0.46, 0.92, 0.64)
			"Engineering": disc_col = Color(0.96, 0.76, 0.42)
			"Physics": disc_col = Color(0.46, 0.88, 1.0)
			"Math": disc_col = Color(0.84, 0.64, 1.0)
			"Society": disc_col = Color(1.0, 0.86, 0.56)
			"Compute": disc_col = Color(0.42, 0.78, 1.0)
		disc_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42) if not eureka_tag.is_empty() else disc_col)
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

	var font := ThemeDB.fallback_font
	for a_data in state.data.ages:
		var a_id := int(a_data["id"])
		if not _age_start_cols.has(a_id):
			continue
		var col_i := int(_age_start_cols[a_id])
		var x_pos := PAD_X + float(col_i) * COL_SPACING
		if a_id > 1:
			var div_x := x_pos - (COL_SPACING - NODE_W) * 0.5
			draw_line(Vector2(div_x, 8.0), Vector2(div_x, size.y - 8.0), Color(0.86, 0.72, 0.36, 0.34), 2.0)
		if font != null:
			var unlocked := state.current_age >= a_id
			var is_final := bool(a_data.get("final_age", false))
			var h_col := Color(1.0, 0.88, 0.46) if unlocked else Color(0.58, 0.54, 0.50)
			if is_final and unlocked:
				h_col = Color(0.46, 0.94, 1.0)
			elif bool(a_data.get("planet_globe", false)) and unlocked:
				h_col = Color(0.56, 0.88, 1.0)
			var k_have := state.tech_tree.count_keystones_for_age(a_id)
			var k_req := int(a_data.get("keystones_required", 2))
			var suffix := ""
			if is_final and unlocked:
				var mp: Dictionary = state.get_era_systems_status()["megaprojects"]
				suffix = "  (★ Megaprojects: %d/3)" % int(mp["count"])
			elif unlocked:
				suffix = "  (◆ Keystones: %d/%d)" % [k_have, k_req]
			else:
				suffix = "  [AGE %d]" % a_id
			var globe_tag := " · 3D EARTH" if bool(a_data.get("planet_globe", false)) else ""
			var title_str := "AGE %d: %s%s%s" % [a_id, String(a_data["name"]).to_upper(), globe_tag, suffix]
			draw_string(font, Vector2(x_pos, 24.0), title_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, h_col)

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
