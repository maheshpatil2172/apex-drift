extends Node

## Global game state, mode selection, graphics settings application, and cross-scene signals.

enum GameMode {
	FREE_DRIVE = 0,
	TIME_TRIAL = 1,
	TRAFFIC_RACING = 2,
}

signal settings_changed
signal car_selection_changed(car_id: String, paint_index: int)
signal mode_changed(mode: int)

const TOTAL_LAPS_TIME_TRIAL := 3
const TRAFFIC_RACE_DURATION := 90.0

var selected_mode: int = GameMode.TIME_TRIAL
var selected_car_id: String = "vortex_gt"
var selected_paint_index: int = 0
var last_results: Dictionary = {}

const MAIN_MENU_SCENE := "res://scenes/main_menu.tscn"
const GARAGE_SCENE := "res://scenes/garage.tscn"
const RACE_SCENE := "res://scenes/race_world.tscn"


func _ready() -> void:
	selected_car_id = String(SaveManager.data.get("selected_car", "vortex_gt"))
	selected_paint_index = int(SaveManager.data.get("selected_paint", 0))
	apply_graphics_settings()


func set_mode(mode: int) -> void:
	selected_mode = clampi(mode, GameMode.FREE_DRIVE, GameMode.TRAFFIC_RACING)
	mode_changed.emit(selected_mode)


func set_car_selection(car_id: String, paint_index: int) -> void:
	selected_car_id = car_id
	selected_paint_index = posmod(paint_index, CarCatalog.PAINTS.size())
	SaveManager.data["selected_car"] = selected_car_id
	SaveManager.data["selected_paint"] = selected_paint_index
	SaveManager.save_data()
	car_selection_changed.emit(selected_car_id, selected_paint_index)


func get_selected_car() -> Dictionary:
	return CarCatalog.get_car(selected_car_id)


func get_selected_paint() -> Dictionary:
	return CarCatalog.get_paint(selected_paint_index)


func get_mode_name(mode: int = -1) -> String:
	var m := selected_mode if mode < 0 else mode
	match m:
		GameMode.FREE_DRIVE:
			return "FREE DRIVE"
		GameMode.TIME_TRIAL:
			return "TIME TRIAL"
		GameMode.TRAFFIC_RACING:
			return "TRAFFIC RACING"
		_:
			return "RACE"


func get_graphics_quality() -> int:
	return clampi(int(SaveManager.get_setting("graphics_quality", 1)), 0, 2)


func apply_graphics_settings() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var quality := get_graphics_quality()
	# Skip GPU-only settings under headless dummy renderer to avoid noise.
	if DisplayServer.get_name() == "headless":
		settings_changed.emit()
		return
	match quality:
		0: # Low (Battery Saver / Older Android)
			vp.scaling_3d_scale = 0.72
			vp.msaa_3d = Viewport.MSAA_DISABLED
			RenderingServer.directional_shadow_atlas_set_size(512, true)
		1: # Medium (Balanced 60 FPS Android)
			vp.scaling_3d_scale = 0.88
			vp.msaa_3d = Viewport.MSAA_DISABLED
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
		2: # High (Flagship Android / Desktop)
			vp.scaling_3d_scale = 1.0
			vp.msaa_3d = Viewport.MSAA_2X
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
	settings_changed.emit()


func go_to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func go_to_garage() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(GARAGE_SCENE)


func start_race(mode: int = -1) -> void:
	if mode >= 0:
		set_mode(mode)
	get_tree().paused = false
	get_tree().change_scene_to_file(RACE_SCENE)
