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
var threats_survived_archive: Array = [] # threat_ids humanity has survived/averted
var tech_chronicle: Array = []           # tech_ids ever discovered
var steam_achievements: Array = []       # unlocked achievement IDs
var run_history: Array = []              # Recent completed runs for Hall of Civilizations Codex (max 30)
var highest_ascension_unlocked: int = 0  # 0=Standard, 1=Filter II, 2=Filter III, 3=Filter IV
var seen_dependent_tutorial: bool = false
var active_run: Dictionary = {}          # Mid-run snapshot for Continue Run & profile switching


func _init(custom_path: String = "") -> void:
	if not custom_path.is_empty():
		save_path = custom_path


func switch_path(new_path: String) -> void:
	save_path = new_path
	_reset_memory_fields()
	load_save()


func has_active_run() -> bool:
	return not active_run.is_empty() and bool(active_run.get("run_active", false))


func clear_active_run() -> void:
	if not active_run.is_empty():
		active_run.clear()
		save_to_disk()


func _reset_memory_fields() -> void:
	evolution_points = 0
	lifetime_ep = 0
	total_runs = 0
	best_score = 0
	highest_age_reached = 1
	genome_ranks.clear()
	genome_disabled.clear()
	extinction_archive.clear()
	threats_survived_archive.clear()
	tech_chronicle.clear()
	steam_achievements.clear()
	run_history.clear()
	highest_ascension_unlocked = 0
	seen_dependent_tutorial = false
	active_run.clear()


func load_save() -> void:
	_reset_memory_fields()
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
	threats_survived_archive = parsed.get("threats_survived_archive", []).duplicate()
	tech_chronicle = parsed.get("tech_chronicle", []).duplicate()
	steam_achievements = parsed.get("steam_achievements", []).duplicate()
	var raw_hist = parsed.get("run_history", [])
	if typeof(raw_hist) == TYPE_ARRAY:
		run_history = raw_hist.duplicate(true)
	highest_ascension_unlocked = clampi(int(parsed.get("highest_ascension_unlocked", 0)), 0, 3)
	if highest_age_reached >= 10:
		highest_ascension_unlocked = maxi(highest_ascension_unlocked, 3)
	elif highest_age_reached >= 6:
		highest_ascension_unlocked = maxi(highest_ascension_unlocked, 2)
	elif highest_age_reached >= 3:
		highest_ascension_unlocked = maxi(highest_ascension_unlocked, 1)
	seen_dependent_tutorial = bool(parsed.get("seen_dependent_tutorial", false))
	var raw_run = parsed.get("active_run", {})
	if typeof(raw_run) == TYPE_DICTIONARY:
		active_run = raw_run.duplicate(true)


func save_to_disk() -> bool:
	var payload := {
		"version": 3,
		"evolution_points": evolution_points,
		"lifetime_ep": lifetime_ep,
		"total_runs": total_runs,
		"best_score": best_score,
		"highest_age_reached": highest_age_reached,
		"genome_ranks": genome_ranks,
		"genome_disabled": genome_disabled,
		"extinction_archive": extinction_archive,
		"threats_survived_archive": threats_survived_archive,
		"tech_chronicle": tech_chronicle,
		"steam_achievements": steam_achievements,
		"run_history": run_history,
		"highest_ascension_unlocked": highest_ascension_unlocked,
		"seen_dependent_tutorial": seen_dependent_tutorial,
		"active_run": active_run,
	}
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "  "))
	f.close()
	return true


func reset_all() -> void:
	_reset_memory_fields()
	save_to_disk()
