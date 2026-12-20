class_name SaveManager
extends RefCounted

## Persistent meta-progression save/load (Genome Helix, EP, Extinction Archive, Chronicle).

var save_path: String = "user://the_great_filter_save.json"

var evolution_points: int = 0
var lifetime_ep: int = 0
var total_runs: int = 0
var best_score: int = 0
var highest_age_reached: int = 1
var genome_ranks: Dictionary = {}        # node_id -> int rank
var genome_disabled: Dictionary = {}     # node_id -> bool (toggleable challenge mode)
var extinction_archive: Array = []       # threat_ids humanity has died to
var tech_chronicle: Array = []           # tech_ids ever discovered
var steam_achievements: Array = []       # unlocked achievement IDs
var seen_dependent_tutorial: bool = false


func _init(custom_path: String = "") -> void:
	if not custom_path.is_empty():
		save_path = custom_path


func load_save() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	evolution_points = int(parsed.get("evolution_points", 0))
	lifetime_ep = int(parsed.get("lifetime_ep", 0))
	total_runs = int(parsed.get("total_runs", 0))
	best_score = int(parsed.get("best_score", 0))
	highest_age_reached = int(parsed.get("highest_age_reached", 1))
	genome_ranks = parsed.get("genome_ranks", {}).duplicate(true)
	genome_disabled = parsed.get("genome_disabled", {}).duplicate(true)
	extinction_archive = parsed.get("extinction_archive", []).duplicate()
	tech_chronicle = parsed.get("tech_chronicle", []).duplicate()
	steam_achievements = parsed.get("steam_achievements", []).duplicate()
	seen_dependent_tutorial = bool(parsed.get("seen_dependent_tutorial", false))


func save_to_disk() -> bool:
	var payload := {
		"version": 1,
		"evolution_points": evolution_points,
		"lifetime_ep": lifetime_ep,
		"total_runs": total_runs,
		"best_score": best_score,
		"highest_age_reached": highest_age_reached,
		"genome_ranks": genome_ranks,
		"genome_disabled": genome_disabled,
		"extinction_archive": extinction_archive,
		"tech_chronicle": tech_chronicle,
		"steam_achievements": steam_achievements,
		"seen_dependent_tutorial": seen_dependent_tutorial,
	}
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "  "))
	f.close()
	return true


func reset_all() -> void:
	evolution_points = 0
	lifetime_ep = 0
	total_runs = 0
	best_score = 0
	highest_age_reached = 1
	genome_ranks.clear()
	genome_disabled.clear()
	extinction_archive.clear()
	tech_chronicle.clear()
	steam_achievements.clear()
	seen_dependent_tutorial = false
	save_to_disk()
