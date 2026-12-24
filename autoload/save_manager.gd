extends Node

## Persistent versioned save manager using atomic temp-file + .bak writes.

const SAVE_PATH := "user://apex_drift_save.json"
const SAVE_VERSION := 1

var data: Dictionary = {}


func _ready() -> void:
	load_data()


func default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"selected_car": "vortex_gt",
		"selected_paint": 0,
		"settings": {
			"graphics_quality": 1,     # 0=Low, 1=Medium, 2=High
			"master_volume": 0.9,
			"music_volume": 0.65,
			"sfx_volume": 0.85,
			"camera_shake": 0.8,
			"steer_sensitivity": 1.0,
			"show_touch_controls": true,
			"tilt_steering": false,
			"default_camera": 0,
		},
		"records": {
			"time_trial_best_time": 0.0,
			"time_trial_best_lap": 0.0,
			"traffic_best_score": 0,
			"traffic_best_distance": 0.0,
			"free_drive_top_speed": 0.0,
			"total_distance": 0.0,
		},
	}


func load_data() -> void:
	var loaded := _load_file(SAVE_PATH)
	if loaded.is_empty():
		data = default_data()
		return
	var v: int = int(loaded.get("version", 1))
	if v > SAVE_VERSION:
		push_warning("Save version %d is newer than supported %d; using defaults." % [v, SAVE_VERSION])
		data = default_data()
		return
	data = _merge_defaults(default_data(), loaded)
	data["version"] = SAVE_VERSION


func save_data() -> Error:
	data["version"] = SAVE_VERSION
	return save_atomic(SAVE_PATH, data)


func save_atomic(path: String, payload: Dictionary) -> Error:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	if not f.store_string(JSON.stringify(payload, "\t")):
		f.close()
		return ERR_FILE_CANT_WRITE
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp, path)


func _load_file(path: String) -> Dictionary:
	for p: String in [path, path + ".bak"]:
		if FileAccess.file_exists(p):
			var raw := FileAccess.get_file_as_string(p)
			var parser := JSON.new()
			if parser.parse(raw) == OK and parser.data is Dictionary:
				var d: Dictionary = parser.data
				if d.has("version"):
					d["version"] = int(d["version"])
					return d
	return {}


func _merge_defaults(base: Dictionary, override: Dictionary) -> Dictionary:
	var result := base.duplicate(true)
	for key: Variant in override.keys():
		if result.has(key) and result[key] is Dictionary and override[key] is Dictionary:
			result[key] = _merge_defaults(result[key], override[key])
		else:
			result[key] = override[key]
	return result


func get_setting(key: String, fallback: Variant) -> Variant:
	var settings: Dictionary = data.get("settings", {})
	return settings.get(key, fallback)


func set_setting(key: String, value: Variant) -> void:
	if not data.has("settings") or not (data["settings"] is Dictionary):
		data["settings"] = {}
	var settings: Dictionary = data["settings"]
	settings[key] = value


func get_record(key: String, fallback: Variant) -> Variant:
	var records: Dictionary = data.get("records", {})
	return records.get(key, fallback)


func update_record_min(key: String, value: float) -> bool:
	if value <= 0.0:
		return false
	var current: float = float(get_record(key, 0.0))
	if current <= 0.0 or value < current:
		var records: Dictionary = data["records"]
		records[key] = value
		save_data()
		return true
	return false


func update_record_max(key: String, value: float) -> bool:
	var current: float = float(get_record(key, 0.0))
	if value > current:
		var records: Dictionary = data["records"]
		records[key] = value
		save_data()
		return true
	return false


func add_total_distance(meters: float) -> void:
	if meters <= 0.0:
		return
	var records: Dictionary = data["records"]
	records["total_distance"] = float(records.get("total_distance", 0.0)) + meters
	save_data()
