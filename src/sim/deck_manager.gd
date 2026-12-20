class_name DeckManager
extends RefCounted

## Manages Civilization Deck, Draw/Hand/Discard/Exhaust piles,
## per-turn Wealth Shop (Buy, Reroll, Prune, Freeze), and Age-Transition Reformation.

signal discard_reshuffled(card_count: int)

var draw_pile: Array[String] = []
var hand: Array[String] = []
var discard_pile: Array[String] = []
var exhaust_pile: Array[String] = []

var shop_offers: Array = []          # Array of {card_id: String, cost: Dictionary, frozen: bool, sold: bool}
var reroll_cost: int = 2
var prunes_this_age: int = 0
var hand_size_base: int = 3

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

	for cid in starter_cards:
		draw_pile.append(String(cid))
	_shuffle_array(draw_pile)


func draw_opening_hand() -> void:
	# Ensure Turn 1 at 0 Food / 0 Materials always starts with playable bare-hands gatherers!
	for req_id in ["stone_gatherer", "forager_camp"]:
		var idx := draw_pile.find(req_id)
		if idx > 0:
			draw_pile.remove_at(idx)
			draw_pile.push_front(req_id)
	draw_hand(0, true)


func draw_hand(extra_hand_size: int = 0, prioritize_innate: bool = false) -> void:
	var target := hand_size_base + extra_hand_size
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
	while hand.size() < target:
		if not draw_one():
			break


func draw_cards(count: int) -> int:
	var drawn := 0
	for _i in range(count):
		if hand.size() >= 9:
			break
		if draw_one():
			drawn += 1
		else:
			break
	return drawn


func draw_one() -> bool:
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
	if "exhaust" in keywords:
		exhaust_pile.append(cid)
	else:
		# Repeatable cards & cycling policies go to discard!
		discard_pile.append(cid)
	return cid


func burn_from_hand(hand_index: int) -> String:
	if hand_index < 0 or hand_index >= hand.size():
		return ""
	var cid: String = hand[hand_index]
	hand.remove_at(hand_index)
	exhaust_pile.append(cid)
	return cid


func end_turn_discard() -> void:
	# Kept only for explicit Age transition reset; normal turns do NOT discard or replenish hand!
	var retained: Array[String] = []
	for cid in hand:
		var card := data.get_card(cid)
		if "retain" in card.get("keywords", []):
			retained.append(cid)
		else:
			discard_pile.append(cid)
	hand = retained


func add_card_to_hand(card_id: String) -> void:
	if hand.size() < 9:
		hand.append(card_id)
	else:
		discard_pile.append(card_id)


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


func roll_shop(current_age: int, discovered_techs: Dictionary, urgent_threats: Array, extra_slot: bool = false, reset_reroll: bool = true) -> void:
	if reset_reroll:
		reroll_cost = 2

	var preserved_frozen: Array = []
	for offer in shop_offers:
		if bool(offer.get("frozen", false)) and not bool(offer.get("sold", false)):
			preserved_frozen.append(offer)

	shop_offers = preserved_frozen
	var slot_count := 4 + (1 if extra_slot else 0)

	var structures: Array[String] = []
	var policies: Array[String] = []
	var countermeasures: Array[String] = []

	for c in data.cards:
		var ctype := String(c.get("type", ""))
		if ctype == "BURDEN" or ctype == "RELIC":
			continue
		if int(c.get("age", 1)) > current_age:
			continue
		var req_tech := String(c.get("unlock_tech", ""))
		if not req_tech.is_empty() and not discovered_techs.has(req_tech):
			continue
		var cid := String(c["id"])
		if ctype == "STRUCTURE":
			structures.append(cid)
		elif ctype == "POLICY":
			policies.append(cid)
		elif ctype == "COUNTERMEASURE":
			countermeasures.append(cid)

	# Adaptive Crisis Slot: if an urgent threat is <= 5 turns away, try to stock a matching Countermeasure!
	if not urgent_threats.is_empty() and shop_offers.size() < slot_count and not countermeasures.is_empty():
		var picked_cm := ""
		for cm_id in countermeasures:
			var cm := data.get_card(cm_id)
			var targets: Array = cm.get("counter_targets", [])
			for ut in urgent_threats:
				if String(ut["id"]) in targets:
					picked_cm = cm_id
					break
			if not picked_cm.is_empty():
				break
		if picked_cm.is_empty():
			picked_cm = countermeasures[rng.randi_range(0, countermeasures.size() - 1)]
		_append_shop_offer(picked_cm)

	# Fill remaining slots (favoring Structures & Policies of current Age)
	var combined: Array[String] = []
	combined.append_array(structures)
	combined.append_array(policies)
	combined.append_array(countermeasures)

	var guard := 0
	while shop_offers.size() < slot_count and not combined.is_empty() and guard < 30:
		guard += 1
		var candidate: String = combined[rng.randi_range(0, combined.size() - 1)]
		# Slight bias toward newer-Age cards
		var cdata := data.get_card(candidate)
		if current_age >= 2 and int(cdata.get("age", 1)) < current_age and rng.randf() < 0.45:
			continue
		if not _shop_has_card(candidate):
			_append_shop_offer(candidate)


func prepare_age_reformation(new_age: int) -> void:
	prunes_this_age = 0
	free_purges_remaining = 2
	reformation_choices.clear()
	var relics: Array[String] = []
	for c in data.cards:
		if String(c.get("type", "")) == "RELIC" and int(c.get("age", 2)) <= new_age:
			relics.append(String(c["id"]))
	_shuffle_array(relics)
	for i in range(min(3, relics.size())):
		reformation_choices.append(relics[i])


static func format_cost(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for k in ["food", "materials", "insight"]:
		var rk := String(k)
		if cost.has(rk) and int(cost[rk]) > 0:
			var label: String = "Food" if rk == "food" else ("Mat" if rk == "materials" else rk.capitalize())
			parts.append("%d %s" % [int(cost[rk]), label])
	return ", ".join(parts) if not parts.is_empty() else "Free"


func _append_shop_offer(card_id: String) -> void:
	var card := data.get_card(card_id)
	var raw_cost = card.get("shop_cost", {"food": 3})
	var cost_dict: Dictionary = {}
	if typeof(raw_cost) == TYPE_DICTIONARY:
		cost_dict = raw_cost.duplicate(true)
	else:
		cost_dict = {"food": int(raw_cost)}
	shop_offers.append({
		"card_id": card_id,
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
