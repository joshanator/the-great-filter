class_name DeckManager
extends RefCounted

## Manages Civilization Deck, Draw/Hand/Discard/Exhaust piles,
## per-turn Wealth Shop (Buy, Reroll, Prune, Freeze), and Age-Transition Reformation.

signal discard_reshuffled(card_count: int)

var draw_pile: Array[String] = []
var hand: Array[String] = []
var discard_pile: Array[String] = []
var exhaust_pile: Array[String] = []

const BASE_MAX_HAND_SIZE: int = 5

var shop_offers: Array = []          # Array of {card_id: String, cost: Dictionary, frozen: bool, sold: bool}
var reroll_cost: int = 2
var prunes_this_age: int = 0
var hand_size_base: int = 3
var max_hand_size: int = BASE_MAX_HAND_SIZE

var reformation_choices: Array[String] = []
var free_purges_remaining: int = 0

var data: DataLoader
var rng: RandomNumberGenerator


func _init(loader: DataLoader, random_gen: RandomNumberGenerator) -> void:
	data = loader
	rng = random_gen


func reset(starter_cards: Array, bonus_hand_size: int = 0) -> void:
	draw_pile.clear()
	hand.clear()
	discard_pile.clear()
	exhaust_pile.clear()
	shop_offers.clear()
	reformation_choices.clear()
	free_purges_remaining = 0
	prunes_this_age = 0
	reroll_cost = 2
	hand_size_base = 3 + bonus_hand_size
	max_hand_size = BASE_MAX_HAND_SIZE + bonus_hand_size

	for cid in starter_cards:
		draw_pile.append(String(cid))
	_shuffle_array(draw_pile)


func get_max_hand_size(extra_bonus: int = 0) -> int:
	return maxi(hand_size_base, max_hand_size + extra_bonus)


func draw_opening_hand() -> void:
	# Ensure Turn 1 at 0 Food / 0 Materials always starts with playable bare-hands gatherers!
	for req_id in ["stone_gatherer", "forager_camp"]:
		var idx := draw_pile.find(req_id)
		if idx > 0:
			draw_pile.remove_at(idx)
			draw_pile.push_front(req_id)
	draw_hand(0, true)


func draw_hand(extra_hand_size: int = 0, prioritize_innate: bool = false, max_cap: int = -1) -> void:
	var cap := max_cap if max_cap > 0 else get_max_hand_size(extra_hand_size)
	enforce_max_hand_size(cap)
	var target := mini(cap, hand_size_base + extra_hand_size)
	if prioritize_innate:
		# Move Innate cards to the front of draw_pile
		var innate_list: Array[String] = []
		var rest: Array[String] = []
		for cid in draw_pile:
			var card := data.get_card(cid)
			if "innate" in card.get("keywords", []):
				innate_list.append(cid)
			else:
				rest.append(cid)
		draw_pile = innate_list + rest
	while hand.size() < target and hand.size() < cap:
		if not draw_one(cap):
			break


func draw_cards(count: int, max_cap: int = -1) -> int:
	var cap := max_cap if max_cap > 0 else max_hand_size
	var drawn := 0
	for _i in range(count):
		if hand.size() >= cap:
			break
		if draw_one(cap):
			drawn += 1
		else:
			break
	return drawn


func draw_one(max_cap: int = -1) -> bool:
	var cap := max_cap if max_cap > 0 else max_hand_size
	if hand.size() >= cap:
		return false
	if draw_pile.is_empty():
		if not _reshuffle_discard_into_draw():
			return false
	var cid: String = draw_pile.pop_front()
	hand.append(cid)
	if draw_pile.is_empty() and not discard_pile.is_empty():
		_reshuffle_discard_into_draw()
	return true


func _reshuffle_discard_into_draw() -> bool:
	if discard_pile.is_empty():
		return false
	var reshuffled_count := discard_pile.size()
	draw_pile = discard_pile.duplicate()
	discard_pile.clear()
	_shuffle_array(draw_pile)
	discard_reshuffled.emit(reshuffled_count)
	return true


func play_from_hand(hand_index: int) -> String:
	if hand_index < 0 or hand_index >= hand.size():
		return ""
	var cid: String = hand[hand_index]
	hand.remove_at(hand_index)
	var card := data.get_card(cid)
	var keywords: Array = card.get("keywords", [])
	var ctype := String(card.get("type", ""))
	if ("exhaust" in keywords) or (ctype != "STRUCTURE"):
		exhaust_pile.append(cid)
	else:
		# Repeatable starter structures go to discard!
		discard_pile.append(cid)
	return cid


func burn_from_hand(hand_index: int) -> String:
	if hand_index < 0 or hand_index >= hand.size():
		return ""
	var cid: String = hand[hand_index]
	hand.remove_at(hand_index)
	exhaust_pile.append(cid)
	return cid


func enforce_max_hand_size(max_cap: int = -1) -> Array[String]:
	# Hard invariant: hand.size() must NEVER exceed max_cap!
	# Excess cards are discarded (non-Retain first from the right, then excess Retain).
	var cap := maxi(1, max_cap if max_cap > 0 else max_hand_size)
	var discarded: Array[String] = []
	while hand.size() > cap:
		var drop_idx := -1
		for i in range(hand.size() - 1, -1, -1):
			var c := data.get_card(hand[i])
			if not ("retain" in c.get("keywords", [])):
				drop_idx = i
				break
		if drop_idx < 0:
			drop_idx = hand.size() - 1
		var dropped: String = hand[drop_idx]
		hand.remove_at(drop_idx)
		discard_pile.append(dropped)
		discarded.append(dropped)
	return discarded


func end_turn_discard(max_cap: int = -1) -> Array[String]:
	# Discard all unplayed cards at end of turn, keeping Retain cards strictly within max_cap.
	var retained: Array[String] = []
	for cid in hand:
		var card := data.get_card(cid)
		if "retain" in card.get("keywords", []):
			retained.append(cid)
		else:
			discard_pile.append(cid)
	hand = retained
	return enforce_max_hand_size(max_cap)


func add_card_to_hand(card_id: String, max_cap: int = -1) -> bool:
	var cap := max_cap if max_cap > 0 else max_hand_size
	if hand.size() < cap:
		hand.append(card_id)
		return true
	discard_pile.append(card_id)
	return false


func add_card_to_draw_pile_random(card_id: String) -> int:
	var pos := rng.randi_range(0, draw_pile.size())
	draw_pile.insert(pos, card_id)
	return pos


func add_card_to_discard(card_id: String) -> void:
	discard_pile.append(card_id)


func inject_burden(card_id: String = "burden_famine_panic") -> void:
	discard_pile.append(card_id)


func get_all_deck_cards() -> Array[String]:
	var all: Array[String] = []
	all.append_array(draw_pile)
	all.append_array(hand)
	all.append_array(discard_pile)
	return all


func remove_card_from_deck(card_id: String) -> bool:
	var idx := discard_pile.find(card_id)
	if idx >= 0:
		discard_pile.remove_at(idx)
		return true
	idx = draw_pile.find(card_id)
	if idx >= 0:
		draw_pile.remove_at(idx)
		return true
	idx = hand.find(card_id)
	if idx >= 0:
		hand.remove_at(idx)
		return true
	return false


func get_prune_cost(prune_discount: float = 0.0) -> int:
	var raw := 3 + prunes_this_age
	return max(1, int(ceil(float(raw) * (1.0 - prune_discount))))


static func get_rarity_meta(rarity: String) -> Dictionary:
	match rarity.to_lower():
		"uncommon":
			return {
				"label": "UNCOMMON",
				"short": "UNCOMMON",
				"gem": "◆",
				"color": Color(0.38, 0.95, 0.68),
				"bg": Color(0.08, 0.22, 0.16),
				"border": Color(0.30, 0.88, 0.60),
			}
		"rare":
			return {
				"label": "RARE",
				"short": "RARE",
				"gem": "★",
				"color": Color(0.80, 0.64, 1.0),
				"bg": Color(0.18, 0.11, 0.29),
				"border": Color(0.68, 0.48, 0.98),
			}
		"relic":
			return {
				"label": "RELIC",
				"short": "RELIC",
				"gem": "★",
				"color": Color(1.0, 0.88, 0.34),
				"bg": Color(0.28, 0.20, 0.06),
				"border": Color(1.0, 0.82, 0.28),
			}
		"burden":
			return {
				"label": "BURDEN",
				"short": "BURDEN",
				"gem": "✕",
				"color": Color(0.92, 0.46, 0.76),
				"bg": Color(0.24, 0.10, 0.20),
				"border": Color(0.74, 0.32, 0.66),
			}
		_:
			return {
				"label": "COMMON",
				"short": "COMMON",
				"gem": "◆",
				"color": Color(0.78, 0.80, 0.82),
				"bg": Color(0.16, 0.17, 0.19),
				"border": Color(0.54, 0.57, 0.60),
			}


func get_shop_rarity_odds(current_age: int) -> Dictionary:
	var age_data: Dictionary = data.get_age(current_age)
	var raw_odds: Dictionary = age_data.get("shop_rarity_odds", {})
	if not raw_odds.is_empty():
		return {
			"common": float(raw_odds.get("common", 0.0)),
			"uncommon": float(raw_odds.get("uncommon", 0.0)),
			"rare": float(raw_odds.get("rare", 0.0)),
			"relic": float(raw_odds.get("relic", 0.0)),
		}
	if current_age <= 1:
		return {"common": 0.74, "uncommon": 0.22, "rare": 0.04, "relic": 0.0}
	elif current_age == 2:
		return {"common": 0.48, "uncommon": 0.37, "rare": 0.12, "relic": 0.03}
	return {"common": 0.35, "uncommon": 0.40, "rare": 0.19, "relic": 0.06}


func _has_card_anywhere(card_id: String) -> bool:
	return (card_id in draw_pile) or (card_id in hand) or (card_id in discard_pile) or (card_id in exhaust_pile)


func roll_shop(current_age: int, discovered_techs: Dictionary, urgent_threats: Array, extra_slot: bool = false, reset_reroll: bool = true, shop_discount: float = 0.0, food_retired: bool = false, guaranteed_cards: Array[String] = []) -> void:
	if reset_reroll:
		reroll_cost = 2

	var preserved_frozen: Array = []
	var has_rare_offer := false
	var has_relic_offer := false
	for offer in shop_offers:
		if bool(offer.get("frozen", false)) and not bool(offer.get("sold", false)):
			if food_retired and offer.has("cost") and int((offer["cost"] as Dictionary).get("food", 0)) > 0:
				var fc: Dictionary = offer["cost"]
				fc["materials"] = int(fc.get("materials", 0)) + int(fc["food"])
				fc.erase("food")
			preserved_frozen.append(offer)
			var fr := String(offer.get("rarity", "common")).to_lower()
			if fr == "rare":
				has_rare_offer = true
			elif fr == "relic":
				has_relic_offer = true

	shop_offers = preserved_frozen
	var slot_count := 4 + (1 if extra_slot else 0)
	for gcid in guaranteed_cards:
		if shop_offers.size() >= slot_count:
			break
		if gcid.is_empty() or _shop_has_card(gcid):
			continue
		if data.get_card(gcid).is_empty():
			continue
		_append_shop_offer(gcid, shop_discount, food_retired)

	var odds: Dictionary = get_shop_rarity_odds(current_age)

	var pools: Dictionary = {
		"common": [] as Array[String],
		"uncommon": [] as Array[String],
		"rare": [] as Array[String],
		"relic": [] as Array[String],
	}
	var urgent_ids: Dictionary = {}
	for ut in urgent_threats:
		urgent_ids[String(ut.get("id", ""))] = true

	for c in data.cards:
		var ctype := String(c.get("type", ""))
		if ctype == "BURDEN":
			continue
		var card_age := int(c.get("age", 1))
		if card_age > current_age:
			continue
		# Era-Windowed Shop: from Age 3 onward, stop polluting shops with obsolete Structures & Policies from 2+ Ages ago!
		if current_age >= 3 and (ctype == "STRUCTURE" or ctype == "POLICY") and card_age <= current_age - 2:
			continue
		if current_age >= 3 and ctype == "COUNTERMEASURE" and card_age <= current_age - 3:
			var matches_urgent := false
			for tid in c.get("counter_targets", []):
				if urgent_ids.has(String(tid)):
					matches_urgent = true
					break
			if not matches_urgent:
				continue
		var req_tech := String(c.get("unlock_tech", ""))
		if not req_tech.is_empty() and not discovered_techs.has(req_tech):
			continue
		var rarity := String(c.get("rarity", "common")).to_lower()
		if ctype == "RELIC":
			rarity = "relic"
		if float(odds.get(rarity, 0.0)) <= 0.0:
			continue
		var cid := String(c["id"])
		if rarity == "relic" and _has_card_anywhere(cid):
			continue
		if pools.has(rarity):
			(pools[rarity] as Array[String]).append(cid)

	# Fill every slot strictly by rolling a rarity tier from the Age's shop_rarity_odds table.
	# Never guarantee a Rare card (even during urgent threats), and cap at most 1 Rare & 1 Relic per shop!
	var guard := 0
	while shop_offers.size() < slot_count and guard < 40:
		guard += 1
		var tier := _roll_rarity_tier(odds, pools, not has_rare_offer, not has_relic_offer)
		if tier.is_empty():
			break
		var candidates: Array[String] = []
		var cur_age_candidates: Array[String] = []
		var urgent_cm_candidates: Array[String] = []
		for cid: String in (pools[tier] as Array[String]):
			if not _shop_has_card(cid):
				candidates.append(cid)
				var card_d := data.get_card(cid)
				if int(card_d.get("age", 1)) == current_age:
					cur_age_candidates.append(cid)
				if not urgent_ids.is_empty() and String(card_d.get("type", "")) == "COUNTERMEASURE":
					for target_id in card_d.get("counter_targets", []):
						if urgent_ids.has(String(target_id)):
							urgent_cm_candidates.append(cid)
							break
		if candidates.is_empty():
			continue
		var chosen := ""
		# Modest bias toward a matching Countermeasure ONLY if its rarity tier rolled naturally!
		if not urgent_cm_candidates.is_empty() and rng.randf() < 0.45:
			chosen = urgent_cm_candidates[rng.randi_range(0, urgent_cm_candidates.size() - 1)]
		elif current_age >= 2 and not cur_age_candidates.is_empty() and rng.randf() < 0.72:
			chosen = cur_age_candidates[rng.randi_range(0, cur_age_candidates.size() - 1)]
		else:
			chosen = candidates[rng.randi_range(0, candidates.size() - 1)]
		_append_shop_offer(chosen, shop_discount, food_retired)
		if tier == "rare":
			has_rare_offer = true
		elif tier == "relic":
			has_relic_offer = true


func _roll_rarity_tier(odds: Dictionary, pools: Dictionary, allow_rare: bool = true, allow_relic: bool = true) -> String:
	var active_tiers: Array[String] = []
	var weights: Array[float] = []
	var total_w := 0.0
	for tier: String in ["common", "uncommon", "rare", "relic"]:
		if tier == "rare" and not allow_rare:
			continue
		if tier == "relic" and not allow_relic:
			continue
		var w := float(odds.get(tier, 0.0))
		if w <= 0.0:
			continue
		var has_unoffered := false
		for cid: String in (pools.get(tier, []) as Array[String]):
			if not _shop_has_card(cid):
				has_unoffered = true
				break
		if has_unoffered:
			active_tiers.append(tier)
			weights.append(w)
			total_w += w
	if active_tiers.is_empty() or total_w <= 0.0:
		return ""
	var r := rng.randf() * total_w
	var acc := 0.0
	for i in range(active_tiers.size()):
		acc += weights[i]
		if r <= acc:
			return active_tiers[i]
	return active_tiers[active_tiers.size() - 1]


func prepare_age_reformation(new_age: int) -> void:
	prunes_this_age = 0
	free_purges_remaining = 2
	reformation_choices.clear()
	var era_relics: Array[String] = []
	var older_relics: Array[String] = []
	for c in data.cards:
		if String(c.get("type", "")) != "RELIC":
			continue
		var cid := String(c["id"])
		if _has_card_anywhere(cid):
			continue
		var cage := int(c.get("age", 2))
		if cage == new_age:
			era_relics.append(cid)
		elif cage < new_age:
			older_relics.append(cid)
	_shuffle_array(era_relics)
	_shuffle_array(older_relics)
	for rid in era_relics:
		if reformation_choices.size() < 3:
			reformation_choices.append(rid)
	for rid in older_relics:
		if reformation_choices.size() < 3:
			reformation_choices.append(rid)


func get_modernizable_cards(new_age: int) -> Array[String]:
	# Finds obsolete Structure cards in the deck that are >= 2 Ages behind new_age!
	var res: Array[String] = []
	if new_age < 3:
		return res
	for cid in get_all_deck_cards():
		var card := data.get_card(cid)
		if String(card.get("type", "")) == "STRUCTURE" and int(card.get("age", 1)) <= new_age - 2:
			res.append(cid)
	return res


func modernize_ancient_cards(new_age: int, discovered_techs: Dictionary) -> Array[Dictionary]:
	# Replaces up to 3 obsolete Structure cards (age <= new_age - 2) with fresh current/recent-era cards!
	var upgraded: Array[Dictionary] = []
	if new_age < 3:
		return upgraded
	var replacements: Array[String] = []
	var fallback_replacements: Array[String] = []
	var era_unrestricted: Array[String] = []
	for c in data.cards:
		var ctype := String(c.get("type", ""))
		if ctype != "STRUCTURE" and ctype != "POLICY":
			continue
		var cage := int(c.get("age", 1))
		if cage > new_age or cage < new_age - 2:
			continue
		var req := String(c.get("unlock_tech", ""))
		var unlocked := req.is_empty() or discovered_techs.has(req)
		if unlocked and cage == new_age:
			replacements.append(String(c["id"]))
		elif unlocked and cage == new_age - 1:
			fallback_replacements.append(String(c["id"]))
		elif unlocked and cage == new_age - 2:
			era_unrestricted.append(String(c["id"]))
	var pool: Array[String] = replacements
	if pool.is_empty():
		pool = fallback_replacements
	if pool.is_empty():
		pool = era_unrestricted
	if pool.is_empty():
		return upgraded

	var targets := get_modernizable_cards(new_age)
	var limit := mini(3, targets.size())
	for i in range(limit):
		var old_id: String = targets[i]
		if remove_card_from_deck(old_id):
			var new_id: String = pool[rng.randi_range(0, pool.size() - 1)]
			add_card_to_draw_pile_random(new_id)
			upgraded.append({
				"from_id": old_id,
				"from_name": String(data.get_card(old_id).get("name", old_id)),
				"to_id": new_id,
				"to_name": String(data.get_card(new_id).get("name", new_id)),
			})
	return upgraded


static func format_cost(cost: Dictionary, era_profile: Dictionary = {}) -> String:
	var parts: Array[String] = []
	var f_lbl := String(era_profile.get("food_short", "Food"))
	var m_lbl := String(era_profile.get("mat_short", "Mat"))
	var i_lbl := String(era_profile.get("ins_short", "Insight"))
	for k in ["food", "materials", "insight"]:
		var rk := String(k)
		if cost.has(rk) and int(cost[rk]) > 0:
			var label: String = f_lbl if rk == "food" else (m_lbl if rk == "materials" else i_lbl)
			parts.append("%d %s" % [int(cost[rk]), label])
	return ", ".join(parts) if not parts.is_empty() else "Free"


func _append_shop_offer(card_id: String, shop_discount: float = 0.0, food_retired: bool = false) -> void:
	var card := data.get_card(card_id)
	var raw_cost = card.get("shop_cost", {"food": 3})
	var cost_dict: Dictionary = {}
	if typeof(raw_cost) == TYPE_DICTIONARY:
		cost_dict = raw_cost.duplicate(true)
	else:
		cost_dict = {"food": int(raw_cost)}
	if food_retired and int(cost_dict.get("food", 0)) > 0:
		cost_dict["materials"] = int(cost_dict.get("materials", 0)) + int(cost_dict["food"])
		cost_dict.erase("food")
	if shop_discount > 0.001:
		var mult := clampf(1.0 - shop_discount, 0.45, 1.0)
		for rk in cost_dict:
			cost_dict[rk] = maxi(1, int(floor(float(int(cost_dict[rk])) * mult)))
	shop_offers.append({
		"card_id": card_id,
		"rarity": String(card.get("rarity", "common")).to_lower(),
		"cost": cost_dict,
		"frozen": false,
		"sold": false,
	})


func _shop_has_card(card_id: String) -> bool:
	for offer in shop_offers:
		if String(offer["card_id"]) == card_id:
			return true
	return false


func _shuffle_array(arr: Array[String]) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
