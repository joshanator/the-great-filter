class_name DataLoader
extends RefCounted

## Loads and caches all JSON game catalogs for The Great Filter.

var ages: Array = []
var ages_by_id: Dictionary = {}
var regions: Array = []
var regions_by_id: Dictionary = {}
var starter_deck: Array = []
var cards: Array = []
var cards_by_id: Dictionary = {}
var techs: Array = []
var techs_by_id: Dictionary = {}
var genius_names: Dictionary = {}
var era_genius_names: Dictionary = {}
var threats: Array = []
var threats_by_id: Dictionary = {}
var genome_strands: Array = []
var genome_nodes: Array = []
var genome_by_id: Dictionary = {}
var dilemmas: Array = []
var dilemmas_by_id: Dictionary = {}


func load_all(base_path: String = "res://data") -> bool:
	var ages_data := _read_json(base_path + "/ages.json")
	var regions_data := _read_json(base_path + "/regions.json")
	var cards_data := _read_json(base_path + "/cards.json")
	var techs_data := _read_json(base_path + "/techs.json")
	var threats_data := _read_json(base_path + "/threats.json")
	var genome_data := _read_json(base_path + "/genome.json")
	var dilemmas_data := _read_json(base_path + "/dilemmas.json")

	if ages_data.is_empty() or regions_data.is_empty() or cards_data.is_empty() \
		or techs_data.is_empty() or threats_data.is_empty() or genome_data.is_empty():
		push_error("DataLoader: Failed to load one or more JSON catalogs from " + base_path)
		return false

	ages = ages_data.get("ages", [])
	ages_by_id.clear()
	for a in ages:
		ages_by_id[int(a["id"])] = a

	regions = regions_data.get("regions", [])
	regions_by_id.clear()
	for r in regions:
		regions_by_id[String(r["id"])] = r

	starter_deck = cards_data.get("starter_deck", [])
	cards = cards_data.get("cards", [])
	cards_by_id.clear()
	for c in cards:
		cards_by_id[String(c["id"])] = c

	genius_names = techs_data.get("genius_names", {})
	era_genius_names = techs_data.get("era_genius_names", {})
	techs = techs_data.get("techs", [])
	techs_by_id.clear()
	for t in techs:
		techs_by_id[String(t["id"])] = t

	threats = threats_data.get("threats", [])
	threats_by_id.clear()
	for th in threats:
		threats_by_id[String(th["id"])] = th

	genome_strands = genome_data.get("strands", [])
	genome_nodes = genome_data.get("nodes", [])
	genome_by_id.clear()
	for g in genome_nodes:
		genome_by_id[String(g["id"])] = g

	dilemmas = dilemmas_data.get("dilemmas", [])
	dilemmas_by_id.clear()
	for d in dilemmas:
		dilemmas_by_id[String(d["id"])] = d

	return true


func get_card(card_id: String) -> Dictionary:
	return cards_by_id.get(card_id, {})


func get_tech(tech_id: String) -> Dictionary:
	return techs_by_id.get(tech_id, {})


func get_threat(threat_id: String) -> Dictionary:
	return threats_by_id.get(threat_id, {})


func get_age(age_id: int) -> Dictionary:
	return ages_by_id.get(age_id, {})


func get_region(region_id: String) -> Dictionary:
	return regions_by_id.get(region_id, {})


func get_genome_node(node_id: String) -> Dictionary:
	return genome_by_id.get(node_id, {})


func get_dilemma(dilemma_id: String) -> Dictionary:
	return dilemmas_by_id.get(dilemma_id, {})


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("DataLoader: Missing file " + path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("DataLoader: Could not open " + path)
		return {}
	var raw := file.get_as_text()
	file.close()
	var parsed = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DataLoader: Invalid JSON object in " + path)
		return {}
	return parsed
