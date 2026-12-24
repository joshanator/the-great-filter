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


static func _parse_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var txt := f.get_as_text()
	f.close()
	if txt.strip_edges().is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed as Dictionary
	return {}


static func read_json_dict_with_backup(path: String) -> Dictionary:
	var primary := _parse_json_dict(path)
	if not primary.is_empty():
		return primary
	return _parse_json_dict(path + ".bak")


static func write_json_atomic(path: String, text: String, keep_backup: bool = true) -> bool:
	var tmp_path := path + ".tmp"
	var tf := FileAccess.open(tmp_path, FileAccess.WRITE)
	if tf == null:
		var df := FileAccess.open(path, FileAccess.WRITE)
		if df == null:
			return false
		df.store_string(text)
		df.close()
		return true
	tf.store_string(text)
	tf.flush()
	tf.close()

	var abs_target := ProjectSettings.globalize_path(path)
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	if keep_backup and FileAccess.file_exists(path):
		var old_f := FileAccess.open(path, FileAccess.READ)
		if old_f != null:
			var old_txt := old_f.get_as_text()
			old_f.close()
			if not old_txt.strip_edges().is_empty():
				var parsed_old: Variant = JSON.parse_string(old_txt)
				if typeof(parsed_old) == TYPE_DICTIONARY and not (parsed_old as Dictionary).is_empty():
					var bf := FileAccess.open(path + ".bak", FileAccess.WRITE)
					if bf != null:
						bf.store_string(old_txt)
						bf.close()

	var err := DirAccess.rename_absolute(abs_tmp, abs_target)
	if err != OK:
		# Fallback if filesystem refuses overwrite-rename directly
		var df2 := FileAccess.open(path, FileAccess.WRITE)
		if df2 == null:
			return false
		df2.store_string(text)
		df2.close()
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(abs_tmp)
	return true


func load_save() -> void:
	_reset_memory_fields()
	var parsed := read_json_dict_with_backup(save_path)
	if parsed.is_empty():
		return
	evolution_points = maxi(0, int(parsed.get("evolution_points", 0)))
	lifetime_ep = maxi(evolution_points, int(parsed.get("lifetime_ep", 0)))
	total_runs = maxi(0, int(parsed.get("total_runs", 0)))
	best_score = maxi(0, int(parsed.get("best_score", 0)))
	highest_age_reached = clampi(int(parsed.get("highest_age_reached", 1)), 1, 12)
	var raw_gr: Variant = parsed.get("genome_ranks", {})
	if typeof(raw_gr) == TYPE_DICTIONARY:
		genome_ranks = (raw_gr as Dictionary).duplicate(true)
	var raw_gd: Variant = parsed.get("genome_disabled", {})
	if typeof(raw_gd) == TYPE_DICTIONARY:
		genome_disabled = (raw_gd as Dictionary).duplicate(true)
	var raw_ext: Variant = parsed.get("extinction_archive", [])
	if typeof(raw_ext) == TYPE_ARRAY:
		extinction_archive = (raw_ext as Array).duplicate()
	var raw_surv: Variant = parsed.get("threats_survived_archive", [])
	if typeof(raw_surv) == TYPE_ARRAY:
		threats_survived_archive = (raw_surv as Array).duplicate()
	var raw_tech: Variant = parsed.get("tech_chronicle", [])
	if typeof(raw_tech) == TYPE_ARRAY:
		tech_chronicle = (raw_tech as Array).duplicate()
	var raw_ach: Variant = parsed.get("steam_achievements", [])
	if typeof(raw_ach) == TYPE_ARRAY:
		steam_achievements = (raw_ach as Array).duplicate()
	var raw_hist: Variant = parsed.get("run_history", [])
	if typeof(raw_hist) == TYPE_ARRAY:
		run_history = (raw_hist as Array).duplicate(true)
	total_runs = maxi(total_runs, run_history.size())
	highest_ascension_unlocked = clampi(int(parsed.get("highest_ascension_unlocked", 0)), 0, 3)
	if highest_age_reached >= 10:
		highest_ascension_unlocked = maxi(highest_ascension_unlocked, 3)
	elif highest_age_reached >= 6:
		highest_ascension_unlocked = maxi(highest_ascension_unlocked, 2)
	elif highest_age_reached >= 3:
		highest_ascension_unlocked = maxi(highest_ascension_unlocked, 1)
	seen_dependent_tutorial = bool(parsed.get("seen_dependent_tutorial", false))
	var raw_run: Variant = parsed.get("active_run", {})
	if typeof(raw_run) == TYPE_DICTIONARY:
		active_run = (raw_run as Dictionary).duplicate(true)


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
	return write_json_atomic(save_path, JSON.stringify(payload), true)


func reset_all() -> void:
	_reset_memory_fields()
	for suf in [".bak", ".tmp"]:
		if FileAccess.file_exists(save_path + suf):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path + suf))
	save_to_disk()
