class_name GenomeTree
extends RefCounted

## Manages the 3D Human Genome meta-progression tree, node unlocking, and run modifiers.

var data: DataLoader
var save: SaveManager
var run_in_progress: bool = false


func _init(loader: DataLoader, save_mgr: SaveManager) -> void:
	data = loader
	save = save_mgr


func is_locked_for_active_run() -> bool:
	return run_in_progress or (save != null and save.has_active_run())


func get_rank(node_id: String) -> int:
	return int(save.genome_ranks.get(node_id, 0))


func is_active(node_id: String) -> bool:
	return get_rank(node_id) > 0 and not bool(save.genome_disabled.get(node_id, false))


func is_unlocked(node_id: String) -> bool:
	var node := data.get_genome_node(node_id)
	if node.is_empty():
		return false
	for req in node.get("prereqs", []):
		if get_rank(String(req)) <= 0:
			return false
	return true


func get_next_cost(node_id: String) -> int:
	var node := data.get_genome_node(node_id)
	if node.is_empty():
		return -1
	var rank := get_rank(node_id)
	var max_rank := int(node.get("max_rank", 1))
	if rank >= max_rank:
		return -1
	var costs: Array = node.get("costs", [])
	if rank < costs.size():
		return int(costs[rank])
	return -1


func can_afford_node(node_id: String) -> bool:
	if not is_unlocked(node_id):
		return false
	var cost := get_next_cost(node_id)
	return cost >= 0 and save.evolution_points >= cost


func can_purchase(node_id: String) -> bool:
	if is_locked_for_active_run():
		return false
	return can_afford_node(node_id)


func get_affordable_unlocks(limit: int = 3) -> Array:
	## Returns unlocked, non-maxed DNA upgrades affordable with current EP, prioritizing new traits & lowest cost!
	var out: Array = []
	if data == null or save == null:
		return out
	for n in data.genome_nodes:
		var nid := String(n["id"])
		if not can_afford_node(nid):
			continue
		var rank := get_rank(nid)
		var max_r := int(n.get("max_rank", 1))
		var cost := get_next_cost(nid)
		out.append({
			"id": nid,
			"name": String(n.get("name", nid)),
			"cost": cost,
			"is_new": rank == 0,
			"next_rank": rank + 1,
			"max_rank": max_r,
			"description": String(n.get("description", "")),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a["is_new"]) != bool(b["is_new"]):
			return bool(a["is_new"])
		return int(a["cost"]) < int(b["cost"])
	)
	if limit > 0 and out.size() > limit:
		return out.slice(0, limit)
	return out


var _mods_cache: Dictionary = {}
var _mods_sig: String = ""


func _compute_mods_sig() -> String:
	if save == null:
		return ""
	return "%s|%s" % [str(save.genome_ranks), str(save.genome_disabled)]


func purchase(node_id: String) -> bool:
	if not can_purchase(node_id):
		return false
	var cost := get_next_cost(node_id)
	save.evolution_points -= cost
	save.genome_ranks[node_id] = get_rank(node_id) + 1
	save.genome_disabled[node_id] = false
	_mods_sig = ""
	save.save_to_disk()
	return true


func toggle_node(node_id: String) -> bool:
	if is_locked_for_active_run():
		return false
	if get_rank(node_id) <= 0:
		return false
	var currently_disabled := bool(save.genome_disabled.get(node_id, false))
	save.genome_disabled[node_id] = not currently_disabled
	_mods_sig = ""
	save.save_to_disk()
	return not currently_disabled


func get_modifiers() -> Dictionary:
	var sig := _compute_mods_sig()
	if sig == _mods_sig and not _mods_cache.is_empty():
		return _mods_cache
	var mods := {
		"food_upkeep_mult": 0.0,
		"cold_adaptation": 0,
		"physical_fortitude": 0,
		"bio_resistance": 0.0,
		"insight_mult": 0.0,
		"genius_chance_bonus": 0.0,
		"horizon_clarity": 0.0,
		"specialist_keep_normal_chance": 0.0,
		"growth_mult": 0.0,
		"dependent_reduction": 0.0,
		"starting_stockpile": 0,
		"genius_keep_chance": 0.0,
		"hand_size_bonus": 0,
		"prune_discount": 0.0,
		"choose_region": 0,
		"shop_freeze": 0,
		"start_with_fire": 0,
		"extra_starting_human": 0,
		# Tier-5 & Late-Era Gold Bridge Genome Modifiers
		"disaster_resistance": 0.0,
		"golden_age_rate": 0.0,
		"shop_discount": 0.0,
		"materials_mult": 0.0,
		"age_golden_burst": 0,
		"planetary_stewardship": 0,
		"starting_ap_bonus": 0,
		"ep_bonus_mult": 0.0,
		"start_with_genius": 0,
	}

	for node in data.genome_nodes:
		var nid := String(node["id"])
		if not is_active(nid):
			continue
		var rank := get_rank(nid)
		var eff := String(node.get("effect_type", ""))
		var values: Array = node.get("values", [])
		if rank <= 0 or values.is_empty() or not mods.has(eff):
			continue
		var val = values[min(rank - 1, values.size() - 1)]
		mods[eff] = mods[eff] + val

	_mods_cache = mods
	_mods_sig = sig
	return mods


func get_total_sequenced_ranks() -> int:
	var total := 0
	for nid in save.genome_ranks:
		total += int(save.genome_ranks[nid])
	return total


func get_total_invested_ep() -> int:
	## Sums the exact Evolution Points spent across all currently sequenced Genome ranks.
	if data == null or save == null:
		return 0
	var total := 0
	for node in data.genome_nodes:
		var nid := String(node["id"])
		var rank := get_rank(nid)
		if rank <= 0:
			continue
		var costs: Array = node.get("costs", [])
		var capped := mini(rank, costs.size())
		for i in range(capped):
			total += int(costs[i])
	return total


func can_refund_all() -> bool:
	return (not is_locked_for_active_run()) and get_total_invested_ep() > 0


func refund_all() -> int:
	## Refunds 100% of spent Evolution Points between runs for free roguelike build experimentation.
	if not can_refund_all():
		return 0
	var refunded := get_total_invested_ep()
	save.evolution_points += refunded
	save.genome_ranks.clear()
	save.genome_disabled.clear()
	_mods_sig = ""
	save.save_to_disk()
	return refunded

