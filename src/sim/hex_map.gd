class_name HexMap
extends RefCounted

## Axial-coordinate hex grid for Earth regional dioramas with Age Zoom-Out inheritance,
## building stacking (Lv 1-3), and Era evolution upgrades.

const AXIAL_DIRS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(1, -1),
	Vector2i(0, -1),
	Vector2i(-1, 0),
	Vector2i(-1, 1),
	Vector2i(0, 1),
]

var radius: int = 2
var region_id: String = "east_african_rift"
var tiles: Dictionary = {} # Vector2i -> Dictionary tile state
var origin_capital_bonuses: Dictionary = {"food": 0, "materials": 0, "wealth": 0, "insight": 0, "warmth": 0}
var origin_capital_name: String = "Cradle Hearth"


func generate(map_radius: int, region: Dictionary, rng: RandomNumberGenerator, preserve_capital: bool = false) -> void:
	radius = map_radius
	region_id = String(region.get("id", "east_african_rift"))
	if not preserve_capital:
		origin_capital_bonuses = {"food": 0, "materials": 0, "wealth": 0, "insight": 0, "warmth": 0}
		origin_capital_name = String(region.get("name", "Cradle Hearth"))

	tiles.clear()
	var coords: Array[Vector2i] = []
	for q in range(-radius, radius + 1):
		var r1: int = maxi(-radius, -q - radius)
		var r2: int = mini(radius, -q + radius)
		for r in range(r1, r2 + 1):
			coords.append(Vector2i(q, r))

	# Carve a scenic winding river path across the valley
	var river_coords := _carve_river(radius, rng)
	var weights: Dictionary = region.get("biome_weights", {
		"plains": 0.35, "forest": 0.25, "river": 0.15, "hills": 0.15, "coast": 0.05, "desert": 0.05
	})

	for c in coords:
		var biome := "plains"
		if c == Vector2i.ZERO:
			biome = "plains"
		elif c in river_coords:
			biome = "river"
		elif hex_distance(c, Vector2i.ZERO) == radius and float(weights.get("coast", 0.0)) >= 0.15 and rng.randf() < 0.45:
			biome = "coast"
		else:
			biome = _pick_weighted_biome(weights, rng)

		var elev := _biome_elevation(biome, rng)
		tiles[c] = {
			"coord": c,
			"biome": biome,
			"elevation": elev,
			"building_id": "",
			"level": 0,
			"staffed_normals": 0,
			"staffed_specialists": 0,
			"staffed_genius_id": "",
			"is_capital": c == Vector2i.ZERO,
			"frost": 0.0,
			"damaged": false,
		}

	# Ensure at least 1 forest, 1 hills, and 1 river adjacent to center so Turn 1 always plays smoothly
	var neighbors := get_neighbors(Vector2i.ZERO)
	if neighbors.size() >= 3:
		tiles[neighbors[0]]["biome"] = "river"
		tiles[neighbors[0]]["elevation"] = 0.05
		tiles[neighbors[1]]["biome"] = "forest"
		tiles[neighbors[1]]["elevation"] = 0.22
		tiles[neighbors[2]]["biome"] = "hills"
		tiles[neighbors[2]]["elevation"] = 0.52


func zoom_out_for_new_age(new_radius: int, region: Dictionary, rng: RandomNumberGenerator, data: DataLoader) -> Dictionary:
	# Condense top yields from the previous valley into permanent Origin Capital bonuses!
	var totals := {"food": 0, "materials": 0, "wealth": 0, "insight": 0, "warmth": 0}
	var built_count := 0
	for coord in tiles:
		var t: Dictionary = tiles[coord]
		var bid := String(t["building_id"])
		if bid.is_empty():
			continue
		built_count += 1
		var card := data.get_card(bid)
		var lvl := int(t["level"])
		var yields: Dictionary = card.get("yields", {})
		for k in yields:
			if totals.has(k):
				totals[k] += int(yields[k]) * lvl
		if card.has("warmth_passive"):
			totals["warmth"] += int(card["warmth_passive"]) * lvl

	for k in origin_capital_bonuses:
		origin_capital_bonuses[k] += int(ceil(float(totals[k]) * 0.25))
	if built_count > 0:
		origin_capital_bonuses["food"] = max(origin_capital_bonuses["food"], 2)
		origin_capital_bonuses["warmth"] = max(origin_capital_bonuses["warmth"], 2)

	generate(new_radius, region, rng, true)
	return origin_capital_bonuses.duplicate()


func get_tile(coord: Vector2i) -> Dictionary:
	return tiles.get(coord, {})


func has_tile(coord: Vector2i) -> bool:
	return tiles.has(coord)


func get_neighbors(coord: Vector2i) -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	for d in AXIAL_DIRS:
		var n := coord + d
		if tiles.has(n):
			res.append(n)
	return res


static func hex_distance(a: Vector2i, b: Vector2i) -> int:
	var dq := a.x - b.x
	var dr := a.y - b.y
	return (abs(dq) + abs(dq + dr) + abs(dr)) / 2


static func axial_to_world(coord: Vector2i, hex_size: float = 1.00) -> Vector3:
	# Pointy-top axial to 3D XZ coordinates
	var x := hex_size * sqrt(3.0) * (float(coord.x) + float(coord.y) * 0.5)
	var z := hex_size * 1.5 * float(coord.y)
	return Vector3(x, 0.0, z)


func can_place_structure(coord: Vector2i, card: Dictionary) -> Dictionary:
	# Returns {ok: bool, mode: "build"|"stack"|"evolve", reason: String, refund_ratio: float}
	if not tiles.has(coord):
		return {"ok": false, "mode": "", "reason": "Invalid hex"}
	var tile: Dictionary = tiles[coord]
	var cur_biome := String(tile["biome"])
	var allowed_biomes: Array = card.get("biomes", [])
	if not allowed_biomes.is_empty() and not (cur_biome in allowed_biomes):
		var pretty: Array[String] = []
		for b in allowed_biomes:
			pretty.append(String(b).capitalize())
		return {"ok": false, "mode": "", "reason": "Wrong biome (%s) — requires: %s" % [cur_biome.capitalize(), ", ".join(pretty)]}

	var existing_id := String(tile["building_id"])
	var card_id := String(card["id"])

	if existing_id.is_empty():
		return {"ok": true, "mode": "build", "reason": "", "refund_ratio": 0.0}

	if existing_id == card_id:
		if bool(card.get("stackable", false)) and int(tile["level"]) < 3:
			return {"ok": true, "mode": "stack", "reason": "", "refund_ratio": 0.0}
		return {"ok": false, "mode": "", "reason": "Already max level (Lv 3 / 3)"}

	var evolves_from := String(card.get("evolves_from", ""))
	if not evolves_from.is_empty() and existing_id == evolves_from:
		return {"ok": true, "mode": "evolve", "reason": "", "refund_ratio": 0.5}

	return {"ok": false, "mode": "", "reason": "Hex occupied by another building (stack matching card or evolve)"}


func place_structure(coord: Vector2i, card: Dictionary) -> Dictionary:
	var check := can_place_structure(coord, card)
	if not check["ok"]:
		return check

	var tile: Dictionary = tiles[coord]
	var mode := String(check["mode"])
	if mode == "build":
		tile["building_id"] = String(card["id"])
		tile["level"] = 1
	elif mode == "stack":
		tile["level"] = min(3, int(tile["level"]) + 1)
	elif mode == "evolve":
		var prev_level := int(tile["level"])
		tile["building_id"] = String(card["id"])
		tile["level"] = max(1, min(2, prev_level)) # Lv 3 carries over as Lv 2 evolved!
	tile["damaged"] = false
	return check


func get_built_tiles() -> Array:
	var res: Array = []
	for c in tiles:
		if not String(tiles[c]["building_id"]).is_empty():
			res.append(tiles[c])
	return res


func get_distinct_built_biomes() -> int:
	var seen: Dictionary = {}
	for c in tiles:
		var t: Dictionary = tiles[c]
		if not String(t["building_id"]).is_empty():
			seen[String(t["biome"])] = true
	return seen.size()


func get_building_multiplier(level: int) -> float:
	match level:
		1: return 1.0
		2: return 1.75
		3: return 2.5
		_: return 1.0


func has_adjacent_biome(coord: Vector2i, target_biome: String) -> bool:
	var tile: Dictionary = tiles.get(coord, {})
	if String(tile.get("biome", "")) == target_biome:
		return true
	for n in get_neighbors(coord):
		if String(tiles[n]["biome"]) == target_biome:
			return true
	return false


func update_frost_overlay(frost_level: float) -> void:
	# Northernmost tiles (lower r) freeze first as Ice Age approaches!
	for c in tiles:
		var t: Dictionary = tiles[c]
		var north_factor := clampf((float(-c.y) + float(radius)) / max(1.0, float(radius * 2)), 0.0, 1.0)
		t["frost"] = clampf(frost_level * (0.45 + 0.85 * north_factor), 0.0, 1.0)


func _carve_river(rad: int, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var river: Array[Vector2i] = []
	var cur := Vector2i(rng.randi_range(-1, 1), -rad)
	river.append(cur)
	var guard := 0
	while cur.y < rad and guard < 20:
		guard += 1
		var step_choices: Array[Vector2i] = [Vector2i(0, 1), Vector2i(-1, 1)]
		var next := cur + step_choices[rng.randi_range(0, step_choices.size() - 1)]
		if hex_distance(next, Vector2i.ZERO) > rad:
			next = cur + Vector2i(0, 1)
			if hex_distance(next, Vector2i.ZERO) > rad:
				next = cur + Vector2i(-1, 1)
		if hex_distance(next, Vector2i.ZERO) <= rad:
			cur = next
			if cur != Vector2i.ZERO:
				river.append(cur)
		else:
			break
	return river


func _pick_weighted_biome(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k in weights:
		if k != "river":
			total += float(weights[k])
	var roll: float = rng.randf() * maxf(0.01, total)
	var acc := 0.0
	for k in weights:
		if k == "river":
			continue
		acc += float(weights[k])
		if roll <= acc:
			return String(k)
	return "plains"


func _biome_elevation(biome: String, rng: RandomNumberGenerator) -> float:
	match biome:
		"coast": return 0.02
		"river": return 0.06
		"plains": return 0.16 + rng.randf_range(0.0, 0.05)
		"desert": return 0.18 + rng.randf_range(0.0, 0.06)
		"forest": return 0.22 + rng.randf_range(0.0, 0.08)
		"hills": return 0.45 + rng.randf_range(0.0, 0.18)
		_: return 0.18
