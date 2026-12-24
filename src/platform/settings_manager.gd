class_name SettingsManager
extends RefCounted

## Persistent Steam PC User Preferences for The Great Filter (stored in user://settings.json).
## Controls SFX Volume, Audio Mute, Screen Shake (Accessibility), Camera Speed, and Auto-Staff QoL.

signal settings_changed()

var settings_path: String = "user://settings.json"
var sfx_muted: bool = false
var sfx_volume: float = 0.75       # 0.0 .. 1.0
var ambience_enabled: bool = true
var ambience_volume: float = 0.45  # 0.0 .. 1.0
var screen_shake: bool = true
var camera_speed: float = 1.0      # 0.5 .. 2.0
var auto_staff_on_build: bool = false
var fullscreen: bool = false


func _init(path: String = "user://settings.json") -> void:
	settings_path = path


func load_settings() -> void:
	var d := SaveManager.read_json_dict_with_backup(settings_path)
	if d.is_empty():
		return
	sfx_muted = bool(d.get("sfx_muted", false))
	sfx_volume = clampf(float(d.get("sfx_volume", 0.75)), 0.0, 1.0)
	ambience_enabled = bool(d.get("ambience_enabled", true))
	ambience_volume = clampf(float(d.get("ambience_volume", 0.45)), 0.0, 1.0)
	screen_shake = bool(d.get("screen_shake", true))
	camera_speed = clampf(float(d.get("camera_speed", 1.0)), 0.5, 2.0)
	auto_staff_on_build = bool(d.get("auto_staff_on_build", false))
	fullscreen = bool(d.get("fullscreen", false))


func save_settings() -> void:
	var payload := {
		"sfx_muted": sfx_muted,
		"sfx_volume": sfx_volume,
		"ambience_enabled": ambience_enabled,
		"ambience_volume": ambience_volume,
		"screen_shake": screen_shake,
		"camera_speed": camera_speed,
		"auto_staff_on_build": auto_staff_on_build,
		"fullscreen": fullscreen,
	}
	SaveManager.write_json_atomic(settings_path, JSON.stringify(payload, "\t"), true)
	settings_changed.emit()


func reset_defaults() -> void:
	sfx_muted = false
	sfx_volume = 0.75
	ambience_enabled = true
	ambience_volume = 0.45
	screen_shake = true
	camera_speed = 1.0
	auto_staff_on_build = false
	fullscreen = false
	save_settings()
