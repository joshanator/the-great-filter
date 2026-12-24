class_name SteamBridge
extends RefCounted

## Clean abstraction layer for GodotSteam / Steamworks achievements & cloud saves.
## Safely falls back to local tracking when Steamworks runtime is not attached.

var steam_available: bool = false
var unlocked_local: Array[String] = []


func initialize() -> void:
	if Engine.has_singleton("Steam"):
		var steam = Engine.get_singleton("Steam")
		if steam.has_method("steamInitEx"):
			var init_res = steam.steamInitEx()
			steam_available = int(init_res.get("status", 1)) == 0
		elif steam.has_method("steamInit"):
			steam.steamInit()
			steam_available = true


func unlock_achievement(ach_id: String) -> bool:
	if ach_id.is_empty() or ach_id in unlocked_local:
		return false
	unlocked_local.append(ach_id)
	if steam_available and Engine.has_singleton("Steam"):
		var steam = Engine.get_singleton("Steam")
		if steam.has_method("setAchievement"):
			steam.setAchievement(ach_id)
		if steam.has_method("storeStats"):
			steam.storeStats()
	return true


func sync_saved_achievements(saved_ids: Array) -> int:
	var synced := 0
	var steam = Engine.get_singleton("Steam") if (steam_available and Engine.has_singleton("Steam")) else null
	for raw_id in saved_ids:
		var aid := String(raw_id)
		if aid.is_empty() or aid in unlocked_local:
			continue
		unlocked_local.append(aid)
		synced += 1
		if steam != null and steam.has_method("setAchievement"):
			steam.setAchievement(aid)
	if synced > 0 and steam != null and steam.has_method("storeStats"):
		steam.storeStats()
	return synced
