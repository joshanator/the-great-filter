class_name ProfileManager
extends RefCounted

## Manages multiple player save profiles (each with its own Genome Helix,
## Extinction Archive, Tech Chronicle, and mid-run active save state).

var index_path: String = "user://profiles_index.json"
var profiles_dir: String = "user://profiles"
var legacy_save_path: String = "user://the_great_filter_save.json"

var profiles: Array = [] # Array of {id: String, name: String, created_at: String, last_played: String}
var active_profile_id: String = ""


func _init(custom_index_path: String = "", custom_profiles_dir: String = "", custom_legacy_path: String = "") -> void:
	if not custom_index_path.is_empty():
		index_path = custom_index_path
	if not custom_profiles_dir.is_empty():
		profiles_dir = custom_profiles_dir
	if not custom_legacy_path.is_empty():
		legacy_save_path = custom_legacy_path


func load_index() -> void:
	_ensure_profiles_dir()
	profiles.clear()
	active_profile_id = ""

	if FileAccess.file_exists(index_path):
		var f := FileAccess.open(index_path, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				profiles = parsed.get("profiles", []).duplicate(true)
				active_profile_id = String(parsed.get("active_profile_id", ""))

	# First boot: create default Lineage 1 (and seamlessly migrate any legacy single-file save!)
	if profiles.is_empty():
		var p := _register_profile_entry("Lineage 1", "lineage_1")
		var target_path := get_save_path(String(p["id"]))
		if not legacy_save_path.is_empty() and FileAccess.file_exists(legacy_save_path) and not FileAccess.file_exists(target_path):
			var legacy := SaveManager.new(legacy_save_path)
			legacy.load_save()
			legacy.save_path = target_path
			legacy.save_to_disk()
		else:
			var fresh := SaveManager.new(target_path)
			fresh.save_to_disk()
		active_profile_id = String(p["id"])
		save_index()
	elif get_profile(active_profile_id).is_empty():
		active_profile_id = String(profiles[0]["id"])
		save_index()


func save_index() -> bool:
	_ensure_profiles_dir()
	var payload := {
		"version": 1,
		"active_profile_id": active_profile_id,
		"profiles": profiles,
	}
	var f := FileAccess.open(index_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "  "))
	f.close()
	return true


func get_save_path(profile_id: String) -> String:
	return "%s/%s.json" % [profiles_dir.trim_suffix("/"), profile_id]


func get_profile(profile_id: String) -> Dictionary:
	for p in profiles:
		if String(p["id"]) == profile_id:
			return p
	return {}


func get_active_profile() -> Dictionary:
	var p := get_profile(active_profile_id)
	if not p.is_empty():
		return p
	if not profiles.is_empty():
		active_profile_id = String(profiles[0]["id"])
		return profiles[0]
	return {}


func create_profile(display_name: String) -> Dictionary:
	_ensure_profiles_dir()
	var clean_name := display_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Lineage %d" % (profiles.size() + 1)
	if clean_name.length() > 28:
		clean_name = clean_name.left(28)

	var pid := _generate_unique_id(clean_name)
	var entry := _register_profile_entry(clean_name, pid)
	var sm := SaveManager.new(get_save_path(pid))
	sm.save_to_disk()
	active_profile_id = pid
	save_index()
	return entry


func select_profile(profile_id: String) -> bool:
	var p := get_profile(profile_id)
	if p.is_empty():
		return false
	active_profile_id = profile_id
	p["last_played"] = _now_iso()
	save_index()
	return true


func delete_profile(profile_id: String) -> bool:
	var idx := -1
	for i in range(profiles.size()):
		if String(profiles[i]["id"]) == profile_id:
			idx = i
			break
	if idx < 0:
		return false

	var spath := get_save_path(profile_id)
	if FileAccess.file_exists(spath):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(spath))
	profiles.remove_at(idx)

	if profiles.is_empty():
		var fallback := _register_profile_entry("Lineage 1", "lineage_1")
		var sm := SaveManager.new(get_save_path(String(fallback["id"])))
		sm.save_to_disk()
		active_profile_id = String(fallback["id"])
	elif active_profile_id == profile_id:
		active_profile_id = String(profiles[0]["id"])
	save_index()
	return true


func get_profile_summary(profile_id: String) -> Dictionary:
	var sm := SaveManager.new(get_save_path(profile_id))
	sm.load_save()
	var dna_count := 0
	for k in sm.genome_ranks:
		dna_count += int(sm.genome_ranks[k])
	var has_run := sm.has_active_run()
	return {
		"evolution_points": sm.evolution_points,
		"total_runs": maxi(sm.total_runs, sm.run_history.size()),
		"best_score": sm.best_score,
		"highest_age_reached": sm.highest_age_reached,
		"dna_ranks": dna_count,
		"extinctions_archived": sm.extinction_archive.size(),
		"has_active_run": has_run,
		"active_run_age": int(sm.active_run.get("current_age", 1)) if has_run else 0,
		"active_run_turn": int(sm.active_run.get("turn_number", 1)) if has_run else 0,
		"active_run_region": String(sm.active_run.get("current_region_name", "")) if has_run else "",
	}


func _register_profile_entry(display_name: String, pid: String) -> Dictionary:
	var now := _now_iso()
	var entry := {
		"id": pid,
		"name": display_name,
		"created_at": now,
		"last_played": now,
	}
	profiles.append(entry)
	return entry


func _generate_unique_id(display_name: String) -> String:
	var slug := ""
	var lower := display_name.to_lower()
	for i in range(lower.length()):
		var ch := lower[i]
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			slug += ch
		elif ch == " " or ch == "-" or ch == "_":
			slug += "_"
	slug = slug.strip_edges().trim_prefix("_").trim_suffix("_")
	if slug.is_empty():
		slug = "lineage"
	if slug.length() > 16:
		slug = slug.left(16)
	var candidate := slug
	var suffix := 2
	while not get_profile(candidate).is_empty():
		candidate = "%s_%d" % [slug, suffix]
		suffix += 1
	return candidate


func _ensure_profiles_dir() -> void:
	var abs_dir := ProjectSettings.globalize_path(profiles_dir)
	if not DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.make_dir_recursive_absolute(abs_dir)


func _now_iso() -> String:
	return Time.get_datetime_string_from_system(false, true)
