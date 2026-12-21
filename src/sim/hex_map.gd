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
var river_edges: Array = [] # Array of [Vector2i, Vector2i] canonical adjacent hex pairs with a river between them
var _river_edge_keys: Dictionary = {} # String canonical key -> true
var origin_capital_bonuses: Dictionary = {"food": 0, "materials": 0, "insight": 0, "warmth": 0}
var origin_capital_name: String = "Cradle Hearth"


func generate(map_radius: int, region: Dictionary, rng: RandomNumberGenerator, preserve_capital: bool = false, target_age: int = 1) -> void:
	radius = map_radius
	region_id = String(region.get("id", "east_african_rift"))
	if not preserve_capital:
		origin_capital_bonuses = {"food": 0, "materials": 0, "insight": 0, "warmth": 0}
		origin_capital_name = String(region.get("name", "Cradle Hearth"))

	tiles.clear()
	river_edges.clear()
	_river_edge_keys.clear()

	var coords: Array[Vector2i] = []
	for q in range(-radius, radius + 1):
		var r1: int = maxi(-radius, -q - radius)
		var r2: int = mini(radius, -q + radius)
		for r in range(r1, r2 + 1):
			coords.append(Vector2i(q, r))

	var weights: Dictionary = region.get("biome_weights", {
		"plains": 0.36, "forest": 0.24, "hills": 0.18, "coast": 0.06
	})

	# Initialize all tiles with playable land biomes first
	for c in coords:
		var biome := "plains" if c == Vector2i.ZERO else _pick_land_biome(weights, rng)
		tiles[c] = {
			"coord": c,
			"biome": biome,
			"elevation": _biome_elevation(biome, rng),
			"has_river": false,
			"feature": "",
			"feature_claimed": false,
			"building_id": "",
			"level": 0,
			"staffed_normals": 0,
			"staffed_specialists": 0,
			"staffed_genius_id": "",
			"is_capital": c == Vector2i.ZERO,
			"frost": 0.0,
			"soil": 1 if biome == "desert" else 3,
			"damaged": false,
		}

	# Reserve core inner neighbors around (0,0) so Turn 1 always has Forest, Hills, and Plains ready
	var center_neighbors := get_neighbors(Vector2i.ZERO)
	var reserved: Dictionary = {Vector2i.ZERO: true}
	if center_neighbors.size() >= 3:
		_set_tile_biome(center_neighbors[0], "plains", rng)
		_set_tile_biome(center_neighbors[1], "forest", rng)
		_set_tile_biome(center_neighbors[2], "hills", rng)
		reserved[center_neighbors[0]] = true
		reserved[center_neighbors[1]] = true
		reserved[center_neighbors[2]] = true

	var scale_mult := 1 if radius <= 2 else 2
	var ocean_target: int = int(region.get("ocean_count", 2)) * scale_mult
	var lake_target: int = int(region.get("lake_count", 1)) * scale_mult
	var mountain_target: int = int(region.get("mountain_count", 2)) * scale_mult
	var desert_target: int = int(region.get("desert_count", 1)) * scale_mult

	# 1. Place contiguous Ocean hexes along one outer rim arc
	var outer_ring: Array[Vector2i] = []
	for c in coords:
		if hex_distance(c, Vector2i.ZERO) == radius and not reserved.has(c):
			outer_ring.append(c)
	var ocean_coords: Array[Vector2i] = []
	if not outer_ring.is_empty() and ocean_target > 0:
		var seed_ocean: Vector2i = outer_ring[rng.randi_range(0, outer_ring.size() - 1)]
		ocean_coords.append(seed_ocean)
		_set_tile_biome(seed_ocean, "ocean", rng)
		reserved[seed_ocean] = true
		while ocean_coords.size() < ocean_target:
			var candidates: Array[Vector2i] = []
			for oc in ocean_coords:
				for n in get_neighbors(oc):
					if hex_distance(n, Vector2i.ZERO) == radius and not reserved.has(n) and not (n in candidates):
						candidates.append(n)
			if candidates.is_empty():
				break
			var nxt: Vector2i = candidates[rng.randi_range(0, candidates.size() - 1)]
			ocean_coords.append(nxt)
			_set_tile_biome(nxt, "ocean", rng)
			reserved[nxt] = true
		# Optionally make 1 adjacent land hex a sandy Coast
		for oc in ocean_coords:
			for n in get_neighbors(oc):
				if not reserved.has(n) and rng.randf() < 0.45:
					_set_tile_biome(n, "coast", rng)
					break

	# 2. Place Mountain peaks (preferring outer ring so they dramatically frame the valley)
	var mtn_pool: Array[Vector2i] = []
	for c in coords:
		if not reserved.has(c) and hex_distance(c, Vector2i.ZERO) >= 2:
			mtn_pool.append(c)
	_shuffle_coords(mtn_pool, rng)
	var mtn_placed := 0
	for c in mtn_pool:
		if mtn_placed >= mountain_target:
			break
		_set_tile_biome(c, "mountain", rng)
		reserved[c] = true
		mtn_placed += 1

	# 3. Place Inland Lake hexes (freshwater basins not directly touching ocean)
	var lake_pool: Array[Vector2i] = []
	for c in coords:
		if reserved.has(c):
			continue
		var touches_ocean := false
		for n in get_neighbors(c):
			if String(tiles[n]["biome"]) == "ocean":
				touches_ocean = true
				break
		if not touches_ocean:
			lake_pool.append(c)
	_shuffle_coords(lake_pool, rng)
	var lake_placed := 0
	for c in lake_pool:
		if lake_placed >= lake_target:
			break
		_set_tile_biome(c, "lake", rng)
		reserved[c] = true
		lake_placed += 1

	# 4. Place Arid Desert hexes (unusable until Age 2 Irrigation!)
	var desert_pool: Array[Vector2i] = []
	for c in coords:
		if not reserved.has(c):
			desert_pool.append(c)
	_shuffle_coords(desert_pool, rng)
	var desert_placed := 0
	for c in desert_pool:
		if desert_placed >= desert_target:
			break
		_set_tile_biome(c, "desert", rng)
		reserved[c] = true
		desert_placed += 1

	# 5. Carve continuous Civ-style Rivers BETWEEN hexes (guaranteed to border Origin Capital (0,0)!)
	_carve_river_edges(rng)

	# 6. Populate Bountiful Natural Resources & Age-Specific Map Threats!
	_populate_tile_features(center_neighbors, rng, target_age)


static func get_building_era_efficiency(building_age: int, current_age: int) -> float:
	var gap := current_age - building_age
	if gap <= 0:
		return 1.0
	if gap == 1:
		return 0.35
	return 0.15


func zoom_out_for_new_age(new_radius: int, region: Dictionary, rng: RandomNumberGenerator, data: DataLoader, target_age: int = 2) -> Dictionary:
	# Preserve the existing inner valley and EVERY built structure intact, then expand a new outer frontier ring!
	var built_count := 0
	for coord in tiles:
		if not String(tiles[coord].get("building_id", "")).is_empty():
			built_count += 1
	if built_count > 0:
		origin_capital_bonuses["food"] = maxi(int(origin_capital_bonuses.get("food", 0)), 1)
		origin_capital_bonuses["warmth"] = maxi(int(origin_capital_bonuses.get("warmth", 0)), 1)

	if tiles.is_empty() or new_radius <= radius:
		generate(new_radius, region, rng, true)
		return origin_capital_bonuses.duplicate()

	var old_radius := radius
	radius = new_radius
	var weights: Dictionary = region.get("biome_weights", {
		"plains": 0.36, "forest": 0.24, "hills": 0.18, "coast": 0.06
	})

	var new_coords: Array[Vector2i] = []
	for q in range(-radius, radius + 1):
		var r1: int = maxi(-radius, -q - radius)
		var r2: int = mini(radius, -q + radius)
		for r in range(r1, r2 + 1):
			var c := Vector2i(q, r)
			if tiles.has(c):
				continue
			var biome := _pick_land_biome(weights, rng)
			tiles[c] = {
				"coord": c,
				"biome": biome,
				"elevation": _biome_elevation(biome, rng),
				"has_river": false,
				"feature": "",
				"feature_claimed": false,
				"building_id": "",
				"level": 0,
				"staffed_normals": 0,
				"staffed_specialists": 0,
				"staffed_genius_id": "",
				"is_capital": false,
				"frost": 0.0,
				"soil": 1 if biome == "desert" else 3,
				"damaged": false,
			}
			new_coords.append(c)

	var reserved: Dictionary = {}
	var ocean_target: int = int(region.get("ocean_count", 2))
	var lake_target: int = int(region.get("lake_count", 1))
	var mountain_target: int = int(region.get("mountain_count", 2))
	var desert_target: int = int(region.get("desert_count", 1))

	# 1. Expand Oceans along the outer rim (preferring hexes adjacent to existing inner Ocean tiles!)
	var rim_pool: Array[Vector2i] = []
	for c in new_coords:
		if hex_distance(c, Vector2i.ZERO) == radius:
			rim_pool.append(c)
	var ocean_coords: Array[Vector2i] = []
	if not rim_pool.is_empty() and ocean_target > 0:
		var seed_ocean := Vector2i(999, 999)
		for c in rim_pool:
			for n in get_neighbors(c):
				if hex_distance(n, Vector2i.ZERO) <= old_radius and String(tiles[n]["biome"]) == "ocean":
					seed_ocean = c
					break
			if seed_ocean != Vector2i(999, 999):
				break
		if seed_ocean == Vector2i(999, 999):
			seed_ocean = rim_pool[rng.randi_range(0, rim_pool.size() - 1)]
		ocean_coords.append(seed_ocean)
		_set_tile_biome(seed_ocean, "ocean", rng)
		reserved[seed_ocean] = true
		while ocean_coords.size() < ocean_target:
			var candidates: Array[Vector2i] = []
			for oc in ocean_coords:
				for n in get_neighbors(oc):
					if (n in rim_pool) and not reserved.has(n) and not (n in candidates):
						candidates.append(n)
			if candidates.is_empty():
				break
			var nxt: Vector2i = candidates[rng.randi_range(0, candidates.size() - 1)]
			ocean_coords.append(nxt)
			_set_tile_biome(nxt, "ocean", rng)
			reserved[nxt] = true
		for oc in ocean_coords:
			for n in get_neighbors(oc):
				if (n in new_coords) and not reserved.has(n) and rng.randf() < 0.45:
					_set_tile_biome(n, "coast", rng)
					break

	# 2. Place frontier Mountain peaks
	var mtn_pool: Array[Vector2i] = []
	for c in new_coords:
		if not reserved.has(c):
			mtn_pool.append(c)
	_shuffle_coords(mtn_pool, rng)
	var mtn_placed := 0
	for c in mtn_pool:
		if mtn_placed >= mountain_target:
			break
		_set_tile_biome(c, "mountain", rng)
		reserved[c] = true
		mtn_placed += 1

	# 3. Place frontier Lakes (freshwater basins not touching ocean)
	var lake_pool: Array[Vector2i] = []
	for c in new_coords:
		if reserved.has(c):
			continue
		var touches_ocean := false
		for n in get_neighbors(c):
			if String(tiles[n]["biome"]) == "ocean":
				touches_ocean = true
				break
		if not touches_ocean:
			lake_pool.append(c)
	_shuffle_coords(lake_pool, rng)
	var lake_placed := 0
	for c in lake_pool:
		if lake_placed >= lake_target:
			break
		_set_tile_biome(c, "lake", rng)
		reserved[c] = true
		lake_placed += 1

	# 4. Place frontier Deserts (unlockable via Age 2 Irrigation!)
	var desert_pool: Array[Vector2i] = []
	for c in new_coords:
		if not reserved.has(c):
			desert_pool.append(c)
	_shuffle_coords(desert_pool, rng)
	var desert_placed := 0
	for c in desert_pool:
		if desert_placed >= desert_target:
			break
		_set_tile_biome(c, "desert", rng)
		reserved[c] = true
		desert_placed += 1

	# 5. Extend a freshwater tributary edge into the newly discovered frontier ring
	_extend_river_into_ring(new_coords, rng)

	# 6. Populate Age-specific Frontier Resources & Map Threats ONLY on the newly discovered outer ring
	_populate_frontier_features(new_coords, rng, target_age)
	sync_irrigation_soil()
	return origin_capital_bonuses.duplicate()


func _extend_river_into_ring(new_coords: Array[Vector2i], rng: RandomNumberGenerator) -> void:
	# Find an inner land hex that already borders a river and extend 2-3 edge segments outward into new_coords
	var new_set: Dictionary = {}
	for c in new_coords:
		new_set[c] = true
	var start_edges: Array = []
	for c in new_coords:
		if _is_water_biome(String(tiles[c]["biome"])):
			continue
		for n in get_neighbors(c):
			if not new_set.has(n) and bool(tiles[n].get("has_river", false)) and not _is_water_biome(String(tiles[n]["biome"])):
				start_edges.append([c, n])
	if start_edges.is_empty():
		# Fallback: register 2 adjacent land edges inside the new ring
		for c in new_coords:
			if _is_water_biome(String(tiles[c]["biome"])):
				continue
			for n in get_neighbors(c):
				if new_set.has(n) and not _is_water_biome(String(tiles[n]["biome"])):
					start_edges.append([c, n])
					break
			if start_edges.size() >= 2:
				break
	if start_edges.is_empty():
		return
	var first_pair: Array = start_edges[rng.randi_range(0, start_edges.size() - 1)]
	register_river_edge(first_pair[0] as Vector2i, first_pair[1] as Vector2i)
	var cur: Vector2i = first_pair[0] as Vector2i
	var added := 1
	for _step in range(3):
		if added >= 3:
			break
		var next_cands: Array[Vector2i] = []
		for n in get_neighbors(cur):
			if new_set.has(n) and not _is_water_biome(String(tiles[n]["biome"])) and not has_river_between(cur, n):
				next_cands.append(n)
		if next_cands.is_empty():
			break
		var nxt: Vector2i = next_cands[rng.randi_range(0, next_cands.size() - 1)]
		register_river_edge(cur, nxt)
		cur = nxt
		added += 1


func _populate_frontier_features(new_coords: Array[Vector2i], rng: RandomNumberGenerator, target_age: int = 2) -> void:
	var usable_land: Array[Vector2i] = []
	for c in new_coords:
		var b := String(tiles[c]["biome"])
		if b == "plains" or b == "forest" or b == "hills" or b == "coast" or (target_age >= 3 and (b == "mountain" or b == "desert")):
			usable_land.append(c)
	_shuffle_coords(usable_land, rng)

	var age_sets := get_age_feature_ids(target_age)
	var resource_order: Array = age_sets["resources"]
	var danger_order: Array = age_sets["hazards"]

	for raw_fid in resource_order:
		var fid := String(raw_fid)
		var chosen := Vector2i(999, 999)
		for c in usable_land:
			if not String(tiles[c]["feature"]).is_empty() or not String(tiles[c]["building_id"]).is_empty():
				continue
			var b := String(tiles[c]["biome"])
			var fresh := is_natural_freshwater(c)
			var ok := false
			match fid:
				"wild_game", "wild_livestock":
					ok = (b == "plains" or b == "forest")
				"wild_berries", "medicinal_herbs":
					ok = (b == "forest" or b == "plains")
				"flint_deposit", "copper_ore":
					ok = (b == "hills" or b == "coast")
				"fertile_silt":
					ok = fresh or b == "plains" or b == "coast"
				"clay_banks":
					ok = fresh or b == "coast" or b == "plains"
				"iron_vein", "coal_seam":
					ok = (b == "hills" or b == "mountain")
				"marble_quarry", "uranium_deposit":
					ok = (b == "hills" or b == "mountain" or b == "desert")
				"silicon_flats":
					ok = (b == "desert" or b == "plains" or b == "coast")
				"geothermal_vent":
					ok = (b == "mountain" or b == "hills" or b == "coast")
				_:
					ok = true
			if ok:
				chosen = c
				break
		if chosen == Vector2i(999, 999):
			for c in usable_land:
				if String(tiles[c]["feature"]).is_empty() and String(tiles[c]["building_id"]).is_empty():
					chosen = c
					break
		if chosen != Vector2i(999, 999):
			tiles[chosen]["feature"] = fid

	for raw_dfid in danger_order:
		var dfid := String(raw_dfid)
		var chosen := Vector2i(999, 999)
		for c in usable_land:
			if not String(tiles[c]["feature"]).is_empty() or not String(tiles[c]["building_id"]).is_empty():
				continue
			var b := String(tiles[c]["biome"])
			var fresh := is_natural_freshwater(c)
			var ok := false
			match dfid:
				"raider_encampment", "mammoth_herd", "bandit_pass":
					ok = (b == "plains" or b == "hills" or b == "mountain")
				"blight_marsh", "venomous_wilds", "toxic_smog_basin":
					ok = (b == "forest" or b == "coast" or b == "hills")
				"floodplain_rapids":
					ok = fresh or b == "coast" or b == "plains"
				"cyber_deadzone":
					ok = (b == "desert" or b == "plains" or b == "hills")
				_:
					ok = true
			if ok:
				chosen = c
				break
		if chosen == Vector2i(999, 999):
			for c in usable_land:
				if String(tiles[c]["feature"]).is_empty() and String(tiles[c]["building_id"]).is_empty():
					chosen = c
					break
		if chosen != Vector2i(999, 999):
			tiles[chosen]["feature"] = dfid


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
	return (absi(dq) + absi(dq + dr) + absi(dr)) / 2


static func axial_to_world(coord: Vector2i, hex_size: float = 1.00) -> Vector3:
	# Pointy-top axial to 3D XZ coordinates
	var x := hex_size * sqrt(3.0) * (float(coord.x) + float(coord.y) * 0.5)
	var z := hex_size * 1.5 * float(coord.y)
	return Vector3(x, 0.0, z)


static func make_edge_key(a: Vector2i, b: Vector2i) -> String:
	if a.x < b.x or (a.x == b.x and a.y < b.y):
		return "%d,%d|%d,%d" % [a.x, a.y, b.x, b.y]
	return "%d,%d|%d,%d" % [b.x, b.y, a.x, a.y]


static func get_shared_edge_world_endpoints(a: Vector2i, b: Vector2i, hex_size: float = 1.00) -> Array[Vector3]:
	var ca := axial_to_world(a, hex_size)
	var cb := axial_to_world(b, hex_size)
	var mid := (ca + cb) * 0.5
	var ab := cb - ca
	var perp := Vector3(-ab.z, 0.0, ab.x).normalized()
	var half_len := hex_size * 0.5
	return [mid - perp * half_len, mid + perp * half_len]


static func get_tile_unlock_info(biome: String, discovered_techs: Dictionary = {}) -> Dictionary:
	match biome:
		"mountain":
			if discovered_techs.has("iron_metallurgy"):
				return {
					"usable": true,
					"title": "Mountain (Mined)",
					"requirement": "Unlocked by Iron Metallurgy",
					"description": "High-altitude alpine peaks opened by Iron Metallurgy — ideal for Foundries, Observatories, & Power Plants.",
					"passive_note": "",
				}
			return {
				"usable": false,
				"title": "Mountain — UNUSABLE",
				"requirement": "Requires Iron Metallurgy (Age 3 Tech)",
				"description": "Impassable alpine peaks. Too steep and rocky to build on until Age 3 Iron Metallurgy.",
				"passive_note": "",
			}
		"desert":
			if discovered_techs.has("irrigation"):
				return {
					"usable": true,
					"title": "Desert (Irrigated)",
					"requirement": "Unlocked by Irrigation",
					"description": "Arid sands reclaimed by Irrigation canals — open for construction.",
					"passive_note": "",
				}
			return {
				"usable": false,
				"title": "Desert — UNUSABLE",
				"requirement": "Requires Irrigation (Age 2 Tech)",
				"description": "Scorching arid dunes. Unusable until you discover Irrigation (Age 2) to channel water here.",
				"passive_note": "",
			}
		"lake":
			return {
				"usable": false,
				"title": "Freshwater Lake — UNUSABLE",
				"requirement": "Natural Freshwater Basin",
				"description": "Inland freshwater basin. Grants Fresh Water (+1 Food) to adjacent hexes and feeds Canals & Aqueducts!",
				"passive_note": "Grants Fresh Water to adjacent hexes",
			}
		"ocean":
			if discovered_techs.has("sailing_compass"):
				return {
					"usable": true,
					"title": "Ocean (Navigable)",
					"requirement": "Unlocked by Compass & Seafaring",
					"description": "Open sea lanes unlocked by Compass & Seafaring — ready for Maritime Trade Ports!",
					"passive_note": "",
				}
			return {
				"usable": false,
				"title": "Ocean — UNUSABLE",
				"requirement": "Requires Compass & Seafaring (Age 3 Tech)",
				"description": "Deep saltwater sea. Impassable until Age 3 Compass & Seafaring enables Maritime Trade Ports.",
				"passive_note": "",
			}
		_:
			return {
				"usable": true,
				"title": biome.capitalize(),
				"requirement": "",
				"description": "",
				"passive_note": "",
			}


func is_natural_freshwater(coord: Vector2i) -> bool:
	if not tiles.has(coord):
		return false
	var t: Dictionary = tiles[coord]
	if bool(t.get("has_river", false)):
		return true
	for n in get_neighbors(coord):
		if String(tiles[n]["biome"]) == "lake":
			return true
	return false


static func _is_water_chain_building(bid: String) -> bool:
	return bid == "irrigation_canal" or bid == "aqueduct"


func get_irrigated_hexes() -> Dictionary:
	# BFS from Irrigation Canals & Grand Aqueducts connected to natural Fresh Water (rivers/lakes):
	# connected canals/aqueducts chain Fresh Water & Rich Soil (3/3) outward to all 6 neighbors!
	var connected_canals: Dictionary = {}
	var queue: Array[Vector2i] = []
	for c in tiles:
		if _is_water_chain_building(String(tiles[c].get("building_id", ""))) and is_natural_freshwater(c):
			connected_canals[c] = true
			queue.append(c)

	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		for n in get_neighbors(cur):
			if not connected_canals.has(n) and _is_water_chain_building(String(tiles[n].get("building_id", ""))):
				connected_canals[n] = true
				queue.append(n)

	var irrigated: Dictionary = {}
	for cc in connected_canals:
		irrigated[cc] = true
		for n in get_neighbors(cc):
			if not _is_water_biome(String(tiles[n]["biome"])):
				irrigated[n] = true
	return irrigated


func is_canal_irrigated(coord: Vector2i) -> bool:
	return get_irrigated_hexes().has(coord)


func is_freshwater(coord: Vector2i) -> bool:
	if not tiles.has(coord):
		return false
	if is_natural_freshwater(coord):
		return true
	return is_canal_irrigated(coord)


static func get_soil_info(soil_level: int) -> Dictionary:
	match clampi(soil_level, 0, 3):
		3:
			return {"level": 3, "label": "Rich", "food_delta": 1, "color": Color(0.46, 0.94, 0.56)}
		2:
			return {"level": 2, "label": "Worked", "food_delta": 0, "color": Color(0.92, 0.84, 0.50)}
		1:
			return {"level": 1, "label": "Depleted", "food_delta": -2, "color": Color(0.98, 0.62, 0.30)}
		_:
			return {"level": 0, "label": "Exhausted", "food_delta": -3, "color": Color(0.96, 0.38, 0.34)}


static func is_soil_farming_building(building_id: String) -> bool:
	return building_id == "river_farmstead" or building_id == "forager_camp"


func sync_irrigation_soil() -> void:
	var irr := get_irrigated_hexes()
	for c in irr:
		if tiles.has(c):
			tiles[c]["soil"] = 3


func update_soil_fertility(soil_recovery_bonus: int = 0) -> Dictionary:
	# Age 2+ Agrarian Soil Cycle:
	# - Canal-irrigated hexes stay Rich (3/3).
	# - Natural River/Lake farms resist full exhaustion (floor 2/3 Worked).
	# - Dryland staffed farms deplete -1/turn down to 0/3 Exhausted.
	# - Fallow (unstaffed or non-farm) hexes recover +(1 + bonus)/turn!
	var irr := get_irrigated_hexes()
	var depleted_coords: Array[Vector2i] = []
	var recovered_coords: Array[Vector2i] = []
	for c in tiles:
		var t: Dictionary = tiles[c]
		var biome := String(t["biome"])
		if biome == "ocean" or biome == "lake" or biome == "mountain":
			continue
		var cur_soil := int(t.get("soil", 1 if biome == "desert" else 3))
		var bid := String(t.get("building_id", ""))
		var staffed := (int(t.get("staffed_normals", 0)) + int(t.get("staffed_specialists", 0))) > 0

		if irr.has(c):
			if cur_soil < 3:
				t["soil"] = 3
				recovered_coords.append(c)
			else:
				t["soil"] = 3
		elif is_soil_farming_building(bid) and staffed:
			var floor_soil := 2 if is_natural_freshwater(c) else 0
			var next_soil := maxi(floor_soil, cur_soil - 1)
			t["soil"] = next_soil
			if next_soil < cur_soil and next_soil <= 1:
				depleted_coords.append(c)
		else:
			var max_soil := 1 if biome == "desert" else 3
			if cur_soil < max_soil:
				t["soil"] = mini(max_soil, cur_soil + 1 + soil_recovery_bonus)
				recovered_coords.append(c)
	return {"depleted": depleted_coords, "recovered": recovered_coords}


func has_river_between(a: Vector2i, b: Vector2i) -> bool:
	return _river_edge_keys.has(make_edge_key(a, b))


func register_river_edge(a: Vector2i, b: Vector2i) -> void:
	var key := make_edge_key(a, b)
	if _river_edge_keys.has(key):
		return
	_river_edge_keys[key] = true
	if a.x < b.x or (a.x == b.x and a.y < b.y):
		river_edges.append([a, b])
	else:
		river_edges.append([b, a])
	if tiles.has(a) and not _is_water_biome(String(tiles[a]["biome"])):
		tiles[a]["has_river"] = true
	if tiles.has(b) and not _is_water_biome(String(tiles[b]["biome"])):
		tiles[b]["has_river"] = true


func can_place_structure(coord: Vector2i, card: Dictionary, discovered_techs: Dictionary = {}, data: DataLoader = null) -> Dictionary:
	# Returns {ok: bool, mode: "build"|"stack"|"evolve"|"replace", reason: String, refund_ratio: float}
	if not tiles.has(coord):
		return {"ok": false, "mode": "", "reason": "Invalid hex"}
	var tile: Dictionary = tiles[coord]
	var cur_biome := String(tile["biome"])

	var unlock_info := get_tile_unlock_info(cur_biome, discovered_techs)
	if not bool(unlock_info["usable"]):
		return {"ok": false, "mode": "", "reason": "%s is unusable — %s" % [cur_biome.capitalize(), String(unlock_info["requirement"])]}

	var allowed_biomes: Array = card.get("biomes", [])
	if not allowed_biomes.is_empty() and not (cur_biome in allowed_biomes):
		var pretty: Array[String] = []
		for b in allowed_biomes:
			pretty.append(String(b).capitalize())
		return {"ok": false, "mode": "", "reason": "Wrong biome (%s) — requires: %s" % [cur_biome.capitalize(), ", ".join(pretty)]}

	if bool(card.get("requires_freshwater", false)) and not is_freshwater(coord):
		return {"ok": false, "mode": "", "reason": "Requires Fresh Water (River edge, Lake, or adjacent Irrigation Canal)"}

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

	# Any higher-Age structure can cleanly Replace (overbuild) an outdated earlier-Age building with 25% salvage discount!
	if data != null:
		var existing_card := data.get_card(existing_id)
		var existing_age := int(existing_card.get("age", 1))
		var new_age := int(card.get("age", 1))
		if new_age > existing_age:
			return {"ok": true, "mode": "replace", "reason": "", "refund_ratio": 0.25, "replaced_name": String(existing_card.get("name", existing_id))}

	return {"ok": false, "mode": "", "reason": "Hex occupied by another building (stack matching card, evolve, or overbuild with higher-Age tech)"}


func place_structure(coord: Vector2i, card: Dictionary, discovered_techs: Dictionary = {}, data: DataLoader = null) -> Dictionary:
	var check := can_place_structure(coord, card, discovered_techs, data)
	if not check["ok"]:
		return check

	var tile: Dictionary = tiles[coord]
	var mode := String(check["mode"])
	if mode == "build":
		tile["building_id"] = String(card["id"])
		tile["level"] = 1
	elif mode == "stack":
		tile["level"] = mini(3, int(tile["level"]) + 1)
	elif mode == "evolve":
		var prev_level := int(tile["level"])
		tile["building_id"] = String(card["id"])
		tile["level"] = maxi(1, mini(2, prev_level)) # Lv 3 carries over as Lv 2 evolved!
	elif mode == "replace":
		tile["building_id"] = String(card["id"])
		tile["level"] = 1

	# Clamp/unassign workers if the new or evolved structure has fewer slots or a different slot class
	if mode == "evolve" or mode == "replace":
		var base_slots := int(card.get("slots", 0))
		var max_slots := (base_slots * int(tile["level"])) if bool(card.get("stackable", false)) else base_slots
		var slot_type := String(card.get("slot_type", "none"))
		if max_slots <= 0:
			tile["staffed_normals"] = 0
			tile["staffed_specialists"] = 0
		else:
			if slot_type == "specialist":
				tile["staffed_normals"] = 0
			var cur_tot := int(tile["staffed_normals"]) + int(tile["staffed_specialists"])
			while cur_tot > max_slots:
				if int(tile["staffed_normals"]) > 0:
					tile["staffed_normals"] = int(tile["staffed_normals"]) - 1
				elif int(tile["staffed_specialists"]) > 0:
					tile["staffed_specialists"] = int(tile["staffed_specialists"]) - 1
				cur_tot -= 1

	tile["damaged"] = false
	if _is_water_chain_building(String(card["id"])):
		sync_irrigation_soil()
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
	if target_biome == "river":
		return is_freshwater(coord)
	var tile: Dictionary = tiles.get(coord, {})
	if String(tile.get("biome", "")) == target_biome:
		return true
	for n in get_neighbors(coord):
		if String(tiles[n]["biome"]) == target_biome:
			return true
	return false


static func _evaluate_pair_synergy(bid: String, neighbor_bid: String) -> Dictionary:
	# Directed synergy received by `bid` when adjacent to `neighbor_bid`.
	if bid.is_empty() or neighbor_bid.is_empty():
		return {}
	if (bid == "forager_camp" or bid == "river_farmstead") and (neighbor_bid == "granary" or neighbor_bid == "aqueduct"):
		return {"food": 2, "text": "+2 Food"}
	if (bid == "forager_camp" or bid == "river_farmstead") and neighbor_bid == "irrigation_canal":
		return {"food": 2, "text": "+2 Food"}
	if (bid == "hearth_fire" or bid == "stone_shelter") and (neighbor_bid == "cave_shelter" or neighbor_bid == "stone_shelter"):
		return {"warmth": 1, "text": "+1 Warmth"}
	if (bid == "flint_workshop" or bid == "pottery_kiln") and (neighbor_bid == "stone_gatherer" or neighbor_bid == "flint_workshop"):
		return {"materials": 2, "text": "+2 Mat"}
	if (bid == "storyteller_circle" or bid == "elder_hall" or bid == "clay_archive") and (neighbor_bid == "hearth_fire" or neighbor_bid == "watchtower"):
		return {"insight": 2, "text": "+2 Insight"}
	if bid == "hunting_party" and neighbor_bid == "watchtower":
		return {"food": 1, "predator_def": 1, "text": "+1 Food, +1 Pred Def"}
	if bid == "herb_apothecary" and (neighbor_bid == "cave_shelter" or neighbor_bid == "stone_shelter" or neighbor_bid == "elder_hall"):
		return {"insight": 1, "mortality_reduction": 0.10, "text": "+1 Insight, -0.10 Mort"}
	# Age 3-6 Adjacency Synergies!
	if (bid == "iron_foundry" or bid == "steel_factory") and (neighbor_bid == "coal_plant" or neighbor_bid == "trade_port" or neighbor_bid == "aqueduct"):
		return {"materials": 3, "text": "+3 Mat"}
	if (bid == "great_library" or bid == "research_university") and (neighbor_bid == "observatory" or neighbor_bid == "aqueduct" or neighbor_bid == "orbital_radar"):
		return {"insight": 4, "text": "+4 Insight"}
	if bid == "trade_port" and (neighbor_bid == "trade_port" or neighbor_bid == "aqueduct" or neighbor_bid == "iron_foundry"):
		return {"food": 2, "materials": 2, "text": "+2 Food, +2 Mat"}
	if (bid == "modern_hospital" or bid == "biotech_center") and (neighbor_bid == "research_university" or neighbor_bid == "arcology_dome" or neighbor_bid == "aqueduct"):
		return {"insight": 3, "mortality_reduction": 0.12, "text": "+3 Ins, -0.12 Mort"}
	if bid == "compute_cluster" and (neighbor_bid == "fusion_grid" or neighbor_bid == "nuclear_plant" or neighbor_bid == "ai_safety_core"):
		return {"insight": 8, "text": "+8 Insight"}
	if (bid == "dyson_collector" or bid == "matrioshka_brain" or bid == "transcendence_conduit") and (neighbor_bid == "dyson_collector" or neighbor_bid == "matrioshka_brain" or neighbor_bid == "transcendence_conduit" or neighbor_bid == "fusion_grid"):
		return {"insight": 12, "materials": 6, "text": "+12 Ins, +6 Mat"}
	return {}


func get_adjacency_synergies(coord: Vector2i, candidate_bid: String = "", data: DataLoader = null) -> Dictionary:
	var out := {
		"food": 0,
		"materials": 0,
		"insight": 0,
		"warmth": 0,
		"predator_def": 0,
		"mortality_reduction": 0.0,
		"links": [],
	}
	if not tiles.has(coord):
		return out
	var bid := candidate_bid if not candidate_bid.is_empty() else String(tiles[coord].get("building_id", ""))
	if bid.is_empty():
		return out
	for n in get_neighbors(coord):
		var nbid := String(tiles[n].get("building_id", ""))
		var syn := _evaluate_pair_synergy(bid, nbid)
		if syn.is_empty():
			continue
		out["food"] = int(out["food"]) + int(syn.get("food", 0))
		out["materials"] = int(out["materials"]) + int(syn.get("materials", 0))
		out["insight"] = int(out["insight"]) + int(syn.get("insight", 0))
		out["warmth"] = int(out["warmth"]) + int(syn.get("warmth", 0))
		out["predator_def"] = int(out["predator_def"]) + int(syn.get("predator_def", 0))
		out["mortality_reduction"] = float(out["mortality_reduction"]) + float(syn.get("mortality_reduction", 0.0))
		var nname := String(data.get_card(nbid).get("name", nbid)) if data != null else nbid.replace("_", " ").capitalize()
		out["links"].append({"neighbor": n, "neighbor_name": nname, "text": String(syn["text"]), "direction": "self"})
	return out


func get_placement_synergy_preview(coord: Vector2i, card_id: String, data: DataLoader = null) -> Dictionary:
	# Shows BOTH synergies gained by the placed card AND synergies newly granted to existing neighbors!
	var res := get_adjacency_synergies(coord, card_id, data)
	if not tiles.has(coord) or card_id.is_empty():
		return res
	var already_links: Array = res["links"]
	for n in get_neighbors(coord):
		var nbid := String(tiles[n].get("building_id", ""))
		if nbid.is_empty():
			continue
		var rev := _evaluate_pair_synergy(nbid, card_id)
		if rev.is_empty():
			continue
		var nname := String(data.get_card(nbid).get("name", nbid)) if data != null else nbid.replace("_", " ").capitalize()
		already_links.append({"neighbor": n, "neighbor_name": nname, "text": "%s to %s" % [String(rev["text"]), nname], "direction": "grants"})
	return res


func update_frost_overlay(frost_level: float) -> void:
	# Northernmost tiles (lower r) freeze first as Ice Age approaches!
	for c in tiles:
		var t: Dictionary = tiles[c]
		var north_factor := clampf((float(-c.y) + float(radius)) / maxf(1.0, float(radius * 2)), 0.0, 1.0)
		t["frost"] = clampf(frost_level * (0.45 + 0.85 * north_factor), 0.0, 1.0)


func _carve_river_edges(rng: RandomNumberGenerator) -> void:
	# Build exact vertex graph of interior hex edges so the river meanders continuously vertex-to-vertex
	var adj: Dictionary = {} # Vector2i quantized_vert -> Array of {to: Vector2i, a: Vector2i, b: Vector2i}
	var vert_pos: Dictionary = {} # Vector2i -> Vector3
	var seen_edges: Dictionary = {}
	var origin_edges: Array = []

	for c in tiles:
		for n in get_neighbors(c):
			var ek := make_edge_key(c, n)
			if seen_edges.has(ek):
				continue
			seen_edges[ek] = true
			var ba := String(tiles[c]["biome"])
			var bb := String(tiles[n]["biome"])
			# Skip edges that lie purely between two water tiles
			if _is_water_biome(ba) and _is_water_biome(bb):
				continue
			var pts := get_shared_edge_world_endpoints(c, n, 1.00)
			var v0 := _quantize_vert(pts[0])
			var v1 := _quantize_vert(pts[1])
			vert_pos[v0] = pts[0]
			vert_pos[v1] = pts[1]
			if not adj.has(v0):
				adj[v0] = []
			if not adj.has(v1):
				adj[v1] = []
			adj[v0].append({"to": v1, "a": c, "b": n})
			adj[v1].append({"to": v0, "a": c, "b": n})
			if c == Vector2i.ZERO or n == Vector2i.ZERO:
				origin_edges.append({"v0": v0, "v1": v1, "a": c, "b": n})

	if origin_edges.is_empty():
		return

	# Seed the river along an edge directly bordering Origin Capital (0,0) so Turn 1 always has Fresh Water!
	var seed_edge: Dictionary = origin_edges[rng.randi_range(0, origin_edges.size() - 1)]
	register_river_edge(seed_edge["a"], seed_edge["b"])
	var v_a: Vector2i = seed_edge["v0"]
	var v_b: Vector2i = seed_edge["v1"]
	var visited: Dictionary = {v_a: true, v_b: true}

	var arm_steps := 3 if radius <= 2 else 5
	# Walk outward from v_a (preferring north/west) and from v_b (preferring south/east)
	_walk_river_arm(v_a, -1.0, arm_steps, adj, vert_pos, visited, rng)
	_walk_river_arm(v_b, 1.0, arm_steps, adj, vert_pos, visited, rng)


func _walk_river_arm(start_v: Vector2i, prefer_z_dir: float, max_steps: int, adj: Dictionary, vert_pos: Dictionary, visited: Dictionary, rng: RandomNumberGenerator) -> void:
	var cur := start_v
	for _s in range(max_steps):
		var options: Array = adj.get(cur, [])
		var scored: Array = []
		var cur_p: Vector3 = vert_pos[cur]
		for opt in options:
			var nxt_v: Vector2i = opt["to"]
			if visited.has(nxt_v):
				continue
			var nxt_p: Vector3 = vert_pos[nxt_v]
			var dz := (nxt_p.z - cur_p.z) * prefer_z_dir
			var ba := String(tiles[opt["a"]]["biome"])
			var bb := String(tiles[opt["b"]]["biome"])
			var score := dz + rng.randf_range(-0.35, 0.35)
			# Gently attract rivers toward lakes/oceans/mountains for scenic Earth geography!
			if ba == "lake" or bb == "lake" or ba == "ocean" or bb == "ocean":
				score += 0.45
			elif ba == "mountain" or bb == "mountain":
				score += 0.25 if prefer_z_dir < 0.0 else -0.2
			scored.append({"opt": opt, "score": score})
		if scored.is_empty():
			break
		scored.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["score"]) > float(y["score"]))
		var best: Dictionary = scored[0]["opt"]
		register_river_edge(best["a"], best["b"])
		cur = best["to"]
		visited[cur] = true
		# Stop if this edge just touched a Lake or Ocean (mouth/source of river!)
		var ba_end := String(tiles[best["a"]]["biome"])
		var bb_end := String(tiles[best["b"]]["biome"])
		if _is_water_biome(ba_end) or _is_water_biome(bb_end):
			break


static func _quantize_vert(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x * 100.0), roundi(p.z * 100.0))


static func _is_water_biome(biome: String) -> bool:
	return biome == "lake" or biome == "ocean"


func _set_tile_biome(coord: Vector2i, biome: String, rng: RandomNumberGenerator) -> void:
	if not tiles.has(coord):
		return
	tiles[coord]["biome"] = biome
	tiles[coord]["elevation"] = _biome_elevation(biome, rng)
	tiles[coord]["soil"] = 1 if biome == "desert" else 3


func _shuffle_coords(arr: Array[Vector2i], rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _pick_land_biome(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var land_keys := ["plains", "forest", "hills", "coast"]
	var total := 0.0
	for k in land_keys:
		total += float(weights.get(k, 0.0))
	if total <= 0.001:
		return "plains"
	var roll: float = rng.randf() * total
	var acc := 0.0
	for k in land_keys:
		acc += float(weights.get(k, 0.0))
		if roll <= acc:
			return String(k)
	return "plains"


func _biome_elevation(biome: String, rng: RandomNumberGenerator) -> float:
	match biome:
		"ocean": return -0.14
		"lake": return -0.04
		"coast": return 0.08
		"plains": return 0.17 + rng.randf_range(0.0, 0.04)
		"desert": return 0.19 + rng.randf_range(0.0, 0.05)
		"forest": return 0.22 + rng.randf_range(0.0, 0.07)
		"hills": return 0.44 + rng.randf_range(0.0, 0.14)
		"mountain": return 0.64 + rng.randf_range(0.0, 0.12)
		_: return 0.18


static func get_feature_info(feature_id: String) -> Dictionary:
	match feature_id:
		"wild_game":
			return {
				"id": "wild_game",
				"name": "Wild Herd",
				"short_name": "Herd",
				"icon_id": "food",
				"dangerous": false,
				"short_tag": "+2 Food/t",
				"yields": {"food": 2},
				"immediate_payout": {"food": 2},
				"mortality_reduction": 0.0,
				"compatible_buildings": ["forager_camp", "hunting_party", "river_farmstead", "granary", "irrigation_canal", "storyteller_circle"],
				"compatible_hint": "Food / Hunting / Gathering buildings",
				"summary": "Grazing deer & antelope. +2 Food/t when worked by Food/Hunting buildings (+2 Food immediately; incompatible structures destroy the herd).",
			}
		"wild_berries":
			return {
				"id": "wild_berries",
				"name": "Berry & Fruit Grove",
				"short_name": "Berries",
				"icon_id": "food",
				"dangerous": false,
				"short_tag": "+1 Food, +1 Ins/t",
				"yields": {"food": 1, "insight": 1},
				"immediate_payout": {"food": 2},
				"mortality_reduction": 0.0,
				"compatible_buildings": ["forager_camp", "river_farmstead", "granary", "irrigation_canal", "herb_apothecary", "storyteller_circle"],
				"compatible_hint": "Foraging / Farming / Herbalism buildings",
				"summary": "Lush wild fruit bushes. +1 Food & +1 Insight/t when worked by Foraging/Farming/Herbalism buildings (+2 Food immediately; incompatible structures clear the grove).",
			}
		"flint_deposit":
			return {
				"id": "flint_deposit",
				"name": "Rich Flint Vein",
				"short_name": "Flint",
				"icon_id": "materials",
				"dangerous": false,
				"short_tag": "+2 Mat/t",
				"yields": {"materials": 2},
				"immediate_payout": {"materials": 2},
				"mortality_reduction": 0.0,
				"compatible_buildings": ["stone_gatherer", "flint_workshop", "pottery_kiln", "stone_shelter", "cave_shelter", "elder_hall"],
				"compatible_hint": "Quarrying / Stone / Craft buildings",
				"summary": "Exposed obsidian & flint nodules. +2 Materials/t when worked by Stone/Craft buildings (+2 Mat immediately; incompatible structures bury the vein).",
			}
		"medicinal_herbs":
			return {
				"id": "medicinal_herbs",
				"name": "Wild Herb Glade",
				"short_name": "Herbs",
				"icon_id": "insight",
				"dangerous": false,
				"short_tag": "+1 Ins, -0.15 Mort",
				"yields": {"insight": 1},
				"immediate_payout": {"insight": 2},
				"mortality_reduction": 0.15,
				"compatible_buildings": ["herb_apothecary", "forager_camp", "storyteller_circle", "elder_hall", "clay_archive", "watchtower"],
				"compatible_hint": "Herbalism / Foraging / Knowledge buildings",
				"summary": "Healing botanical glade. +1 Insight/t & -0.15/t Mortality when worked by Herbalism/Knowledge/Foraging buildings (+2 Insight immediately; incompatible structures destroy the glade).",
			}
		"apex_predators":
			return {
				"id": "apex_predators",
				"name": "Apex Predator Den",
				"dangerous": true,
				"short_tag": "⚠ DANGER",
				"base_fail_chance": 0.35,
				"mitigate_tech": "tracking_spears",
				"mitigate_tech_name": "Spears",
				"mitigate_chance": 0.15,
				"hunter_chance": 0.10,
				"immediate_payout": {"food": 5, "materials": 3, "warmth": 2, "insight": 3},
				"summary": "Stalking sabertooths & apex beasts! Building risks Ambush (Card BURNED with no build & -1 Human). Conquering pays +5 Food, +3 Mat, +2 Warmth, +3 Insight!",
			}
		"mammoth_herd":
			return {
				"id": "mammoth_herd",
				"name": "Bull Mammoth Territory",
				"dangerous": true,
				"short_tag": "⚠ DANGER",
				"base_fail_chance": 0.40,
				"mitigate_tech": "tracking_spears",
				"mitigate_tech_name": "Spears",
				"mitigate_chance": 0.15,
				"hunter_chance": 0.10,
				"immediate_payout": {"food": 8, "materials": 4, "warmth": 3},
				"summary": "Towering tusked mammoths! Building risks Stampede (Card BURNED with no build & -1 Human). Conquering pays +8 Food, +4 Mat, +3 Warmth!",
			}
		"venomous_wilds":
			return {
				"id": "venomous_wilds",
				"name": "Venomous Viper Nest",
				"dangerous": true,
				"short_tag": "⚠ DANGER",
				"base_fail_chance": 0.30,
				"mitigate_tech": "early_herbalism",
				"mitigate_tech_name": "Plant Remedies",
				"mitigate_chance": 0.12,
				"hunter_chance": 0.18,
				"mitigate_cards": ["hunting_party", "herb_apothecary"],
				"mitigate_card_hint": "Hunting Party / Herb Apothecary",
				"immediate_payout": {"insight": 6, "food": 3, "materials": 3},
				"summary": "Deadly serpents & toxic spores! Building risks Envenomation (Card BURNED with no build & -1 Human). Conquering pays +6 Insight, +3 Food, +3 Mat!",
			}
		# ── Age 2 (Agrarian Dawn) Frontier Resources ─────────────────────────
		"fertile_silt":
			return {
				"id": "fertile_silt",
				"age": 2,
				"name": "Alluvial Silt Basin",
				"short_name": "Silt",
				"icon_id": "food",
				"dangerous": false,
				"short_tag": "+3 Food/t",
				"yields": {"food": 3},
				"immediate_payout": {"food": 4},
				"mortality_reduction": 0.0,
				"compatible_buildings": ["river_farmstead", "irrigation_canal", "granary", "forager_camp", "pottery_kiln", "herb_apothecary"],
				"compatible_hint": "Farming / Irrigation / Grain / Pottery buildings",
				"summary": "Age 2 mineral-rich floodplain silt. +3 Food/t when worked by Farming/Irrigation/Grain buildings (+4 Food immediately; incompatible buildings ruin the silt bed).",
			}
		"clay_banks":
			return {
				"id": "clay_banks",
				"age": 2,
				"name": "River Clay Beds",
				"short_name": "Clay",
				"icon_id": "materials",
				"dangerous": false,
				"short_tag": "+3 Mat/t",
				"yields": {"materials": 3},
				"immediate_payout": {"materials": 4},
				"mortality_reduction": 0.0,
				"compatible_buildings": ["pottery_kiln", "stone_shelter", "clay_archive", "irrigation_canal", "elder_hall", "stone_gatherer", "flint_workshop"],
				"compatible_hint": "Pottery / Masonry / Archive / Craft buildings",
				"summary": "Age 2 fine potter's clay deposit. +3 Materials/t when worked by Pottery/Masonry/Craft buildings (+4 Mat immediately; incompatible buildings bury the clay beds).",
			}
		"copper_ore":
			return {
				"id": "copper_ore",
				"age": 2,
				"name": "Surface Copper Seam",
				"short_name": "Copper",
				"icon_id": "materials",
				"dangerous": false,
				"short_tag": "+3 Mat, +1 Ins/t",
				"yields": {"materials": 3, "insight": 1},
				"immediate_payout": {"materials": 4, "insight": 2},
				"mortality_reduction": 0.0,
				"compatible_buildings": ["pottery_kiln", "flint_workshop", "stone_shelter", "elder_hall", "stone_gatherer", "clay_archive"],
				"compatible_hint": "Kiln / Smelting / Quarry / Craft buildings",
				"summary": "Age 2 gleaming malachite & native copper seam. +3 Mat & +1 Insight/t when worked by Kiln/Craft/Masonry buildings (+4 Mat, +2 Ins immediately; incompatible buildings destroy the seam).",
			}
		"wild_livestock":
			return {
				"id": "wild_livestock",
				"age": 2,
				"name": "Wild Aurochs & Sheep",
				"short_name": "Aurochs",
				"icon_id": "food",
				"dangerous": false,
				"short_tag": "+2 Food, +1 Wrm/t",
				"yields": {"food": 2, "warmth": 1},
				"immediate_payout": {"food": 3, "warmth": 2},
				"mortality_reduction": 0.0,
				"compatible_buildings": ["river_farmstead", "granary", "forager_camp", "hunting_party", "herb_apothecary", "storyteller_circle"],
				"compatible_hint": "Pastoral / Farming / Granary / Hunting buildings",
				"summary": "Age 2 herds ready for domestication. +2 Food & +1 Warmth/t when worked by Farming/Pastoral/Hunting buildings (+3 Food, +2 Warmth immediately; incompatible buildings scatter the herds).",
			}
		# ── Age 2 (Agrarian Dawn) Frontier Map Threats ───────────────────────
		"raider_encampment":
			return {
				"id": "raider_encampment",
				"age": 2,
				"name": "Rival Raider Camp",
				"dangerous": true,
				"short_tag": "⚠ RAIDERS",
				"base_fail_chance": 0.40,
				"mitigate_tech": "village_governance",
				"mitigate_tech_name": "Tribal Council",
				"mitigate_chance": 0.14,
				"hunter_chance": 0.12,
				"mitigate_cards": ["watchtower", "hunting_party"],
				"mitigate_card_hint": "Watchtower / Hunting Party",
				"immediate_payout": {"food": 6, "materials": 6, "insight": 4},
				"summary": "Hostile Neolithic warband! Building risks Raid Ambush (Card BURNED with no build & population loss). Conquering claims +6 Food, +6 Mat, +4 Insight!",
			}
		"blight_marsh":
			return {
				"id": "blight_marsh",
				"age": 2,
				"name": "Miasma Blight Marsh",
				"dangerous": true,
				"short_tag": "⚠ BLIGHT",
				"base_fail_chance": 0.35,
				"mitigate_tech": "early_herbalism",
				"mitigate_tech_name": "Plant Remedies",
				"mitigate_chance": 0.12,
				"hunter_chance": 0.10,
				"mitigate_cards": ["herb_apothecary"],
				"mitigate_card_hint": "Herb Apothecary",
				"immediate_payout": {"insight": 8, "food": 4, "materials": 3},
				"summary": "Fever-ridden stagnant marsh! Building risks Plague Outbreak (Card BURNED with no build & population loss). Reclaiming yields +8 Insight, +4 Food, +3 Mat!",
			}
		"floodplain_rapids":
			return {
				"id": "floodplain_rapids",
				"age": 2,
				"name": "Violent Flood Basin",
				"dangerous": true,
				"short_tag": "⚠ FLOOD",
				"base_fail_chance": 0.38,
				"mitigate_tech": "irrigation",
				"mitigate_tech_name": "Irrigation",
				"mitigate_chance": 0.14,
				"hunter_chance": 0.12,
				"mitigate_cards": ["irrigation_canal", "stone_shelter"],
				"mitigate_card_hint": "Irrigation Canal / Stone Shelter",
				"immediate_payout": {"food": 7, "materials": 5, "insight": 3},
				"summary": "Uncontrolled raging river basin! Building risks Washout (Card BURNED with no build & population loss). Taming yields +7 Food, +5 Mat, +3 Insight!",
			}
		# ── Age 3 (Classical & Renaissance) Resources & Hazards ──────────────
		"iron_vein":
			return {
				"id": "iron_vein",
				"age": 3,
				"name": "Rich Iron Ore Vein",
				"short_name": "Iron",
				"icon_id": "materials",
				"dangerous": false,
				"short_tag": "+4 Mat/t",
				"yields": {"materials": 4},
				"immediate_payout": {"materials": 5},
				"mortality_reduction": 0.0,
				"compatible_buildings": ["iron_foundry", "steel_factory", "coal_plant", "trade_port", "stone_gatherer", "flint_workshop", "dyson_collector"],
				"compatible_hint": "Foundry / Factory / Mining / Power buildings",
				"summary": "Age 3 magnetite iron deposit. +4 Mat/t when worked by Foundry/Factory/Mining buildings (+5 Mat immediately).",
			}
		"marble_quarry":
			return {
				"id": "marble_quarry",
				"age": 3,
				"name": "White Marble Quarry",
				"short_name": "Marble",
				"icon_id": "insight",
				"dangerous": false,
				"short_tag": "+3 Mat, +2 Ins/t",
				"yields": {"materials": 3, "insight": 2},
				"immediate_payout": {"materials": 4, "insight": 3},
				"mortality_reduction": 0.0,
				"compatible_buildings": ["great_library", "aqueduct", "observatory", "iron_foundry", "research_university", "stone_shelter", "arcology_dome"],
				"compatible_hint": "Library / Aqueduct / Observatory / Civic buildings",
				"summary": "Age 3 gleaming marble beds. +3 Mat & +2 Insight/t when worked by Civic/Knowledge/Masonry buildings (+4 Mat, +3 Ins immediately).",
			}
		"bandit_pass":
			return {
				"id": "bandit_pass",
				"age": 3,
				"name": "Corsair & Bandit Pass",
				"dangerous": true,
				"short_tag": "⚠ BANDITS",
				"base_fail_chance": 0.38,
				"mitigate_tech": "writing_laws",
				"mitigate_tech_name": "Writing & Law",
				"mitigate_chance": 0.14,
				"hunter_chance": 0.10,
				"mitigate_cards": ["iron_foundry", "trade_port", "watchtower"],
				"mitigate_card_hint": "Iron Foundry / Trade Port",
				"immediate_payout": {"food": 8, "materials": 10, "insight": 6},
				"summary": "Age 3 fortified highwaymen! Building risks Ambush (Card BURNED & population loss). Conquering claims +8 Food, +10 Mat, +6 Insight!",
			}
		# ── Age 4 (Industrial & Atomic) Resources & Hazards ──────────────────
		"coal_seam":
			return {
				"id": "coal_seam",
				"age": 4,
				"name": "Deep Anthracite Coal",
				"short_name": "Coal",
				"icon_id": "materials",
				"dangerous": false,
				"short_tag": "+5 Mat/t",
				"yields": {"materials": 5},
				"immediate_payout": {"materials": 6},
				"mortality_reduction": 0.0,
				"compatible_buildings": ["coal_plant", "steel_factory", "iron_foundry", "fusion_grid", "atmospheric_scrubber"],
				"compatible_hint": "Power / Factory / Industrial buildings",
				"summary": "Age 4 dense coal bed. +5 Mat/t when worked by Power/Factory/Industrial buildings (+6 Mat immediately).",
			}
		"uranium_deposit":
			return {
				"id": "uranium_deposit",
				"age": 4,
				"name": "Uranium Pitchblende",
				"short_name": "Uranium",
				"icon_id": "insight",
				"dangerous": false,
				"short_tag": "+4 Mat, +4 Ins/t",
				"yields": {"materials": 4, "insight": 4},
				"immediate_payout": {"materials": 5, "insight": 5},
				"mortality_reduction": 0.0,
				"compatible_buildings": ["nuclear_plant", "fusion_grid", "research_university", "orbital_radar", "dyson_collector"],
				"compatible_hint": "Nuclear / Fusion / Science / Orbital buildings",
				"summary": "Age 4 fissile ore deposit. +4 Mat & +4 Insight/t when worked by Nuclear/Fusion/Science buildings (+5 Mat, +5 Ins immediately).",
			}
		"toxic_smog_basin":
			return {
				"id": "toxic_smog_basin",
				"age": 4,
				"name": "Sulfur Smog Caldera",
				"dangerous": true,
				"short_tag": "⚠ TOXIC",
				"base_fail_chance": 0.36,
				"mitigate_tech": "germ_theory",
				"mitigate_tech_name": "Germ Theory",
				"mitigate_chance": 0.14,
				"hunter_chance": 0.10,
				"mitigate_cards": ["modern_hospital", "atmospheric_scrubber", "arcology_dome"],
				"mitigate_card_hint": "Modern Hospital / Scrubber",
				"immediate_payout": {"materials": 10, "insight": 12},
				"summary": "Age 4 choking industrial caldera! Building risks Poisoning (Card BURNED & casualties). Reclaiming yields +10 Mat, +12 Insight!",
			}
		# ── Age 5-6 (Singularity & Post-Human) Resources & Hazards ───────────
		"silicon_flats":
			return {
				"id": "silicon_flats",
				"age": 5,
				"name": "Ultra-Pure Silicon Flats",
				"short_name": "Silicon",
				"icon_id": "insight",
				"dangerous": false,
				"short_tag": "+8 Ins/t",
				"yields": {"insight": 8},
				"immediate_payout": {"insight": 10},
				"mortality_reduction": 0.0,
				"compatible_buildings": ["compute_cluster", "ai_safety_core", "research_university", "matrioshka_brain", "transcendence_conduit"],
				"compatible_hint": "Compute / AI Safety / Orbital Brain buildings",
				"summary": "Age 5 semiconductor quartz desert. +8 Insight/t when worked by Compute/AI/Orbital buildings (+10 Insight immediately).",
			}
		"geothermal_vent":
			return {
				"id": "geothermal_vent",
				"age": 5,
				"name": "Deep Geothermal Rift",
				"short_name": "Geotherm",
				"icon_id": "materials",
				"dangerous": false,
				"short_tag": "+6 Mat, +4 Ins/t",
				"yields": {"materials": 6, "insight": 4},
				"immediate_payout": {"materials": 8, "insight": 6},
				"mortality_reduction": 0.0,
				"compatible_buildings": ["fusion_grid", "nuclear_plant", "arcology_dome", "atmospheric_scrubber", "dyson_collector", "transcendence_conduit"],
				"compatible_hint": "Fusion / Arcology / Scrubber / Megaproject buildings",
				"summary": "Age 5 planetary magma heat rift. +6 Mat & +4 Insight/t when worked by Fusion/Arcology/Megaprojects (+8 Mat, +6 Ins immediately).",
			}
		"cyber_deadzone":
			return {
				"id": "cyber_deadzone",
				"age": 5,
				"name": "Rogue Drone Deadzone",
				"dangerous": true,
				"short_tag": "⚠ ROGUE AI",
				"base_fail_chance": 0.36,
				"mitigate_tech": "ai_alignment",
				"mitigate_tech_name": "AI Alignment",
				"mitigate_chance": 0.12,
				"hunter_chance": 0.08,
				"mitigate_cards": ["ai_safety_core", "biotech_center", "arcology_dome"],
				"mitigate_card_hint": "AI Safety Core / Arcology",
				"immediate_payout": {"materials": 14, "insight": 18},
				"summary": "Age 5 autonomous drone exclusion zone! Building risks Swarm Ambush (Card BURNED & casualties). Clearing yields +14 Mat, +18 Insight!",
			}
		_:
			return {}


static func get_age_feature_ids(age_id: int) -> Dictionary:
	if age_id >= 5:
		return {
			"resources": ["silicon_flats", "geothermal_vent", "uranium_deposit", "silicon_flats"],
			"hazards": ["cyber_deadzone", "toxic_smog_basin"],
		}
	if age_id == 4:
		return {
			"resources": ["coal_seam", "uranium_deposit", "iron_vein", "coal_seam"],
			"hazards": ["toxic_smog_basin", "bandit_pass"],
		}
	if age_id == 3:
		return {
			"resources": ["iron_vein", "marble_quarry", "copper_ore", "fertile_silt"],
			"hazards": ["bandit_pass", "raider_encampment"],
		}
	if age_id == 2:
		return {
			"resources": ["fertile_silt", "clay_banks", "copper_ore", "wild_livestock"],
			"hazards": ["raider_encampment", "blight_marsh", "floodplain_rapids"],
		}
	return {
		"resources": ["wild_game", "wild_berries", "flint_deposit", "medicinal_herbs"],
		"hazards": ["apex_predators", "mammoth_herd", "venomous_wilds"],
	}


func sculpt_earth_globe_map(rng: RandomNumberGenerator) -> void:
	# Transforms unoccupied tiles across the radius-5 (91-hex) map into a recognizable stylized
	# Full Earth World Map (Americas west, Atlantic rift, Europe/Africa center, Eurasia/Asia east,
	# Australia southeast, Pacific ocean rim, polar peaks) while preserving ALL built structures!
	if tiles.is_empty():
		return
	var max_x := float(maxi(1, radius)) * sqrt(3.0)
	var max_z := float(maxi(1, radius)) * 1.5
	var sculpted_land: Array[Vector2i] = []

	for c in tiles:
		var t: Dictionary = tiles[c]
		# Never overwrite the Origin Capital or any hex with a built structure!
		if bool(t.get("is_capital", false)) or not String(t.get("building_id", "")).is_empty():
			continue
		var wp := axial_to_world(c, 1.0)
		var nx := clampf(wp.x / maxf(1.0, max_x), -1.0, 1.0) # -1 West .. +1 East
		var nz := clampf(wp.z / maxf(1.0, max_z), -1.0, 1.0) # -1 North .. +1 South

		var biome := "ocean"
		# Polar mountain/ice caps at far north & south edges
		if nz <= -0.84 or nz >= 0.84:
			biome = "mountain" if absf(nx) < 0.48 else "ocean"
		# ── AMERICAS (West hemisphere: nx in [-0.88, -0.26]) ─────────────────
		elif nx >= -0.86 and nx <= -0.28 and nz >= -0.78 and nz <= -0.02:
			# North America
			if nx < -0.68:
				biome = "mountain" if nz > -0.42 else "forest" # Rockies / Alaska
			elif nz < -0.35:
				biome = "forest" # Boreal / Canada
			elif nx > -0.38:
				biome = "coast" # Atlantic seaboard
			else:
				biome = "plains" # Great Plains
		elif nx >= -0.58 and nx <= -0.36 and nz > -0.02 and nz <= 0.16:
			# Central America Isthmus
			biome = "coast"
		elif nx >= -0.56 and nx <= -0.24 and nz > 0.16 and nz <= 0.78:
			# South America
			if nx < -0.45:
				biome = "mountain" # Andes
			elif nz < 0.48:
				biome = "forest" # Amazon
			else:
				biome = "plains" # Pampas
		# ── ATLANTIC OCEAN RIFT (nx in (-0.28, -0.08)) ───────────────────────
		elif nx > -0.28 and nx < -0.08:
			biome = "ocean"
		# ── EUROPE & AFRICA (Center: nx in [-0.08, 0.28]) ────────────────────
		elif nx >= -0.08 and nx <= 0.28 and nz >= -0.76 and nz <= -0.18:
			# Europe
			if nz > -0.34 and nx > 0.02 and nx < 0.18:
				biome = "mountain" # Alps
			elif nx < 0.02:
				biome = "coast"
			else:
				biome = "plains" if rng.randf() < 0.55 else "forest"
		elif nx >= -0.06 and nx <= 0.26 and nz > -0.18 and nz <= 0.72:
			# Africa
			if nz < 0.14:
				biome = "desert" # Sahara
			elif nz < 0.42:
				biome = "forest" if nx < 0.12 else "plains" # Congo / Rift
			else:
				biome = "hills" # Southern Africa
		# ── EURASIA / ASIA (East: nx in (0.28, 0.84]) ────────────────────────
		elif nx > 0.28 and nx <= 0.84 and nz >= -0.74 and nz <= 0.22:
			if nx > 0.36 and nx < 0.62 and nz > -0.18 and nz < 0.08:
				biome = "mountain" # Himalayas / Tibetan Plateau
			elif nx < 0.42 and nz >= 0.02:
				biome = "desert" # Arabia / Gobi
			elif nz < -0.36:
				biome = "forest" # Siberia
			elif nx > 0.70:
				biome = "coast" # Pacific Rim / East Asia
			else:
				biome = "plains" if rng.randf() < 0.60 else "hills"
		# ── AUSTRALIA (Southeast island: nx in [0.44, 0.78], nz in [0.34, 0.68]) ─
		elif nx >= 0.44 and nx <= 0.78 and nz >= 0.34 and nz <= 0.68:
			biome = "desert" if (nx > 0.52 and nx < 0.68) else "coast"

		_set_tile_biome(c, biome, rng)
		if biome != "ocean" and biome != "lake":
			sculpted_land.append(c)
		else:
			t["feature"] = ""
			t["has_river"] = false

	# Re-seed Age 5 high-tech resources & hazards on unoccupied sculpted continents!
	_populate_frontier_features(sculpted_land, rng, 5)
	sync_irrigation_soil()


static func is_dangerous_feature(feature_id: String) -> bool:
	var info := get_feature_info(feature_id)
	return bool(info.get("dangerous", false))


static func is_building_compatible_with_feature(feature_id: String, card_id: String) -> bool:
	if feature_id.is_empty():
		return true
	var info := get_feature_info(feature_id)
	if info.is_empty() or bool(info.get("dangerous", false)):
		return true
	var compat: Array = info.get("compatible_buildings", [])
	return card_id in compat


static func get_danger_fail_chance(feature_id: String, discovered_techs: Dictionary = {}, card_id: String = "") -> float:
	var info := get_feature_info(feature_id)
	if not bool(info.get("dangerous", false)):
		return 0.0
	var chance := float(info.get("base_fail_chance", 0.35))
	var mit_tech := String(info.get("mitigate_tech", ""))
	if not mit_tech.is_empty() and discovered_techs.has(mit_tech):
		chance = minf(chance, float(info.get("mitigate_chance", 0.15)))
	var mit_cards: Array = info.get("mitigate_cards", ["hunting_party"])
	if not card_id.is_empty() and (card_id in mit_cards):
		chance = minf(chance, float(info.get("hunter_chance", 0.10)))
	return chance


static func format_payout(payout: Dictionary) -> String:
	var parts: Array[String] = []
	for k: String in ["food", "materials", "warmth", "insight"]:
		if int(payout.get(k, 0)) > 0:
			var label: String = "Mat" if k == "materials" else k.capitalize()
			parts.append("+%d %s" % [int(payout[k]), label])
	return ", ".join(parts)


func _populate_tile_features(center_neighbors: Array[Vector2i], rng: RandomNumberGenerator, target_age: int = 1) -> void:
	# Keep Origin Capital (0,0) clean & safe; keep first 2 Turn-1 neighbors free of dangerous fauna!
	var safe_no_danger: Dictionary = {Vector2i.ZERO: true}
	if center_neighbors.size() >= 2:
		safe_no_danger[center_neighbors[0]] = true
		safe_no_danger[center_neighbors[1]] = true

	var inner_land: Array[Vector2i] = []
	var frontier_ring: Array[Vector2i] = []
	for c in tiles:
		if c == Vector2i.ZERO:
			continue
		var b := String(tiles[c]["biome"])
		if target_age >= 2 and hex_distance(c, Vector2i.ZERO) >= 3:
			frontier_ring.append(c)
		elif b == "plains" or b == "forest" or b == "hills" or b == "coast":
			inner_land.append(c)
	_shuffle_coords(inner_land, rng)

	# 1. Place Age 1 Inner Valley Resources (Animals, Food Groves, Flint Veins, Herb Glades)
	var resource_order: Array[String] = ["wild_game", "wild_berries", "flint_deposit", "medicinal_herbs"]
	if target_age <= 1 and radius >= 3:
		resource_order.append_array(["wild_game", "wild_berries", "flint_deposit"])
	for fid in resource_order:
		var chosen := Vector2i(999, 999)
		for c in inner_land:
			if not String(tiles[c]["feature"]).is_empty():
				continue
			var b := String(tiles[c]["biome"])
			if fid == "wild_game" and (b == "plains" or b == "forest"):
				chosen = c
				break
			elif fid == "wild_berries" and (b == "forest" or b == "plains"):
				chosen = c
				break
			elif fid == "flint_deposit" and (b == "hills" or b == "coast" or b == "plains"):
				chosen = c
				break
			elif fid == "medicinal_herbs" and (b == "forest" or b == "plains"):
				chosen = c
				break
		if chosen != Vector2i(999, 999):
			tiles[chosen]["feature"] = fid

	# 2. Place Age 1 Inner Valley Dangerous Fauna (Apex Predator Den, Bull Mammoth Territory, Venomous Viper Nest)
	var danger_order: Array[String] = ["apex_predators", "mammoth_herd"]
	if rng.randf() < 0.5:
		danger_order = ["apex_predators", "venomous_wilds"]
	if target_age <= 1 and radius >= 3:
		danger_order = ["apex_predators", "mammoth_herd", "venomous_wilds", "apex_predators"]
	for dfid in danger_order:
		var chosen := Vector2i(999, 999)
		for c in inner_land:
			if safe_no_danger.has(c) or not String(tiles[c]["feature"]).is_empty():
				continue
			var b := String(tiles[c]["biome"])
			if dfid == "mammoth_herd" and (b == "plains" or b == "hills"):
				chosen = c
				break
			elif dfid == "venomous_wilds" and (b == "forest" or b == "coast" or b == "plains"):
				chosen = c
				break
			elif dfid == "apex_predators":
				chosen = c
				break
		if chosen == Vector2i(999, 999):
			for c in inner_land:
				if not safe_no_danger.has(c) and String(tiles[c]["feature"]).is_empty():
					chosen = c
					break
		if chosen != Vector2i(999, 999):
			tiles[chosen]["feature"] = dfid

	# 3. If generating directly at Age 2+, populate the outer frontier ring with Age 2 resources & threats!
	if target_age >= 2 and not frontier_ring.is_empty():
		_populate_frontier_features(frontier_ring, rng, target_age)
