class_name RaceManager
extends Node3D

## Orchestrates the playable 3D race session: circuit, environment, player car,
## chase camera, traffic, modes (Free Drive / Time Trial / Traffic Racing),
## countdown, checkpoint-gated laps, pause, settings, and results screen.

const PAUSE_SCENE := preload("res://scenes/ui/pause_menu.tscn")
const SETTINGS_SCENE := preload("res://scenes/ui/settings_menu.tscn")
const RESULTS_SCENE := preload("res://scenes/ui/results_menu.tscn")

@onready var track_builder: TrackBuilder = $TrackBuilder
@onready var env_builder: EnvironmentBuilder = $EnvironmentBuilder
@onready var traffic_manager: TrafficManager = $TrafficManager
@onready var player_car: CarController = $PlayerCar
@onready var chase_cam: ChaseCamera = $ChaseCamera
@onready var ui_layer: CanvasLayer = $UILayer
@onready var hud: RaceHUD = $UILayer/RaceHUD

var race_time: float = 0.0
var lap_start_time: float = 0.0
var best_lap_time: float = 0.0
var current_lap: int = 1
var score: int = 0
var near_misses: int = 0
var countdown_active: bool = false
var race_finished: bool = false

var _last_progress: float = 0.0
var _start_progress: float = 0.0
var _sectors_hit: Array[bool] = [false, false, false]
var _minimap_accum: float = 0.0
var _traffic_time_left: float = GameState.TRAFFIC_RACE_DURATION

var _pause_menu: PauseMenu = null
var _settings_menu: SettingsMenu = null
var _results_menu: ResultsMenu = null


func _ready() -> void:
	# Build world from procedural track spline
	track_builder.build_track()
	env_builder.build_environment(track_builder)

	player_car.track_builder = track_builder
	player_car.apply_car_spec(GameState.selected_car_id, GameState.selected_paint_index)
	chase_cam.target = player_car

	# Wire signals
	if not player_car.collision_impact.is_connected(_on_player_collision):
		player_car.collision_impact.connect(_on_player_collision)
	if not traffic_manager.near_miss_triggered.is_connected(_on_near_miss):
		traffic_manager.near_miss_triggered.connect(_on_near_miss)
	hud.pause_pressed.connect(_toggle_pause)
	hud.restart_pressed.connect(restart_race)
	hud.camera_pressed.connect(_switch_camera)

	hud.bind_car(player_car)
	hud.set_track_minimap(track_builder.minimap_points, Vector2.ZERO)
	hud.set_camera_name(chase_cam.get_view_name())

	AudioManager.set_music_intensity(true)
	AudioManager.start_engine()

	restart_race()


func _exit_tree() -> void:
	AudioManager.stop_engine()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not race_finished:
		if _settings_menu != null and is_instance_valid(_settings_menu):
			_settings_menu.queue_free()
			_settings_menu = null
			if _pause_menu:
				_pause_menu.restore_focus()
		else:
			_toggle_pause()
	elif event.is_action_pressed("camera_switch") and not get_tree().paused:
		_switch_camera()
	elif event.is_action_pressed("restart") and not race_finished:
		restart_race()


func restart_race() -> void:
	get_tree().paused = false
	if _pause_menu:
		_pause_menu.queue_free()
		_pause_menu = null
	if _results_menu:
		_results_menu.queue_free()
		_results_menu = null
	if _settings_menu:
		_settings_menu.queue_free()
		_settings_menu = null

	race_time = 0.0
	lap_start_time = 0.0
	best_lap_time = 0.0
	current_lap = 1
	score = 0
	near_misses = 0
	race_finished = false
	_sectors_hit = [false, false, false]
	_traffic_time_left = GameState.TRAFFIC_RACE_DURATION

	var spawn := track_builder.get_spawn_transform(14.0, 2.2)
	player_car.reset_state(spawn)
	chase_cam.snap_to_target()
	_start_progress = track_builder.get_start_line_progress()
	_last_progress = track_builder.get_progress_ratio(player_car.global_position)

	# Configure traffic count per game mode
	var traffic_count := 0
	match GameState.selected_mode:
		GameState.GameMode.FREE_DRIVE:
			traffic_count = 8
			hud.setup_mode("FREE DRIVE", false)
			hud.set_lap_text("LAP 1")
		GameState.GameMode.TIME_TRIAL:
			traffic_count = 0
			hud.setup_mode("TIME TRIAL", false)
			hud.set_lap_text("1 / %d" % GameState.TOTAL_LAPS_TIME_TRIAL)
		GameState.GameMode.TRAFFIC_RACING:
			traffic_count = 18
			hud.setup_mode("TRAFFIC RACING", true)
			hud.set_lap_text("ENDLESS")
			hud.set_score_text("0")

	traffic_manager.setup(track_builder, player_car, traffic_count)
	hud.set_timer_text(_format_time(0.0))

	if GameState.selected_mode == GameState.GameMode.FREE_DRIVE:
		countdown_active = false
		player_car.controls_enabled = true
		hud.show_countdown("")
		hud.show_toast("FREE DRIVE — ENJOY THE CIRCUIT!", RaceTheme.COL_GREEN)
	else:
		_run_countdown()


func _run_countdown() -> void:
	countdown_active = true
	player_car.controls_enabled = false
	var seq: Array[String] = ["3", "2", "1"]
	for s: String in seq:
		if not is_inside_tree() or race_finished:
			return
		hud.show_countdown(s, RaceTheme.COL_AMBER)
		AudioManager.play_sfx("countdown_beep", 0.0)
		await get_tree().create_timer(0.82).timeout
		if not is_inside_tree() or not countdown_active:
			return
	countdown_active = false
	player_car.controls_enabled = true
	hud.show_countdown("GO!", RaceTheme.COL_GREEN)
	AudioManager.play_sfx("countdown_go", 0.0)
	await get_tree().create_timer(0.65).timeout
	if is_inside_tree() and hud:
		hud.show_countdown("")


func _process(delta: float) -> void:
	if race_finished or countdown_active:
		return

	race_time += delta
	if GameState.selected_mode == GameState.GameMode.TRAFFIC_RACING:
		_traffic_time_left = maxf(_traffic_time_left - delta, 0.0)
		hud.set_timer_text(_format_time(_traffic_time_left))
		# Award steady distance/speed score
		var speed_factor := player_car.get_speed_kmh() / 100.0
		score += int(roundf(speed_factor * 42.0 * delta))
		hud.set_score_text("%d" % score)
		if _traffic_time_left <= 0.0:
			_finish_traffic_racing()
			return
	else:
		hud.set_timer_text(_format_time(race_time))

	_update_lap_progress()

	# Update minimap at ~15 Hz (cheap on mobile CPU)
	_minimap_accum += delta
	if _minimap_accum >= 0.066:
		_minimap_accum = 0.0
		hud.update_minimap(player_car.global_position, traffic_manager.get_minimap_positions())


func _update_lap_progress() -> void:
	var prog := track_builder.get_progress_ratio(player_car.global_position)
	# Normalize progress relative to start line in [0, 1)
	var rel := fposmod(prog - _start_progress, 1.0)
	var last_rel := fposmod(_last_progress - _start_progress, 1.0)

	# Mark sectors 1, 2, 3 so reversing over the start line cannot fake a lap
	if rel >= 0.2 and rel < 0.42:
		_sectors_hit[0] = true
	elif rel >= 0.45 and rel < 0.68 and _sectors_hit[0]:
		_sectors_hit[1] = true
	elif rel >= 0.72 and rel < 0.94 and _sectors_hit[1]:
		_sectors_hit[2] = true

	# Crossed start/finish line forward after hitting all 3 sectors
	if last_rel > 0.85 and rel < 0.15 and _sectors_hit[0] and _sectors_hit[1] and _sectors_hit[2]:
		_on_lap_completed()
		_sectors_hit = [false, false, false]

	_last_progress = prog


func _on_lap_completed() -> void:
	var lap_time := race_time - lap_start_time
	lap_start_time = race_time
	if best_lap_time <= 0.0 or lap_time < best_lap_time:
		best_lap_time = lap_time
	AudioManager.play_sfx("lap_chime", 0.0)

	if GameState.selected_mode == GameState.GameMode.TIME_TRIAL:
		if current_lap >= GameState.TOTAL_LAPS_TIME_TRIAL:
			_finish_time_trial()
			return
		current_lap += 1
		hud.set_lap_text("%d / %d" % [current_lap, GameState.TOTAL_LAPS_TIME_TRIAL])
		var lap_msg := "FINAL LAP!" if current_lap == GameState.TOTAL_LAPS_TIME_TRIAL else "LAP %d — %s" % [current_lap, _format_time(lap_time)]
		hud.show_toast(lap_msg, RaceTheme.COL_AMBER if current_lap == GameState.TOTAL_LAPS_TIME_TRIAL else RaceTheme.COL_CYAN)
	else:
		current_lap += 1
		hud.set_lap_text("LAP %d" % current_lap if GameState.selected_mode == GameState.GameMode.FREE_DRIVE else "ENDLESS")
		hud.show_toast("LAP COMPLETE — %s" % _format_time(lap_time), RaceTheme.COL_GREEN)


func _finish_time_trial() -> void:
	race_finished = true
	player_car.controls_enabled = false
	AudioManager.play_sfx("countdown_go", 0.0)
	SaveManager.add_total_distance(player_car.distance_traveled)
	var new_rec := SaveManager.update_record_min("time_trial_best_time", race_time)
	SaveManager.update_record_min("time_trial_best_lap", best_lap_time)
	SaveManager.update_record_max("free_drive_top_speed", player_car.top_speed_kmh)

	var medal := "BRONZE"
	if race_time <= 105.0:
		medal = "GOLD"
	elif race_time <= 128.0:
		medal = "SILVER"

	_show_results({
		"title": "RACE COMPLETE!",
		"subtitle": "TIME TRIAL — %d LAPS" % GameState.TOTAL_LAPS_TIME_TRIAL,
		"medal": medal,
		"new_record": new_rec,
		"rows": [
			["TOTAL TIME", _format_time(race_time)],
			["BEST LAP", _format_time(best_lap_time)],
			["TOP SPEED", "%d km/h" % int(roundf(player_car.top_speed_kmh))],
			["DISTANCE", "%.2f km" % (player_car.distance_traveled / 1000.0)],
		],
	})


func _finish_traffic_racing() -> void:
	race_finished = true
	player_car.controls_enabled = false
	AudioManager.play_sfx("lap_chime", 0.0)
	SaveManager.add_total_distance(player_car.distance_traveled)
	var new_rec := SaveManager.update_record_max("traffic_best_score", float(score))
	SaveManager.update_record_max("traffic_best_distance", player_car.distance_traveled)
	SaveManager.update_record_max("free_drive_top_speed", player_car.top_speed_kmh)

	var medal := "BRONZE"
	if score >= 7000:
		medal = "GOLD"
	elif score >= 4000:
		medal = "SILVER"

	_show_results({
		"title": "TIME UP — FINISH!",
		"subtitle": "TRAFFIC RACING",
		"medal": medal,
		"new_record": new_rec,
		"rows": [
			["FINAL SCORE", "%d" % score],
			["NEAR MISSES", "%d" % near_misses],
			["TOP SPEED", "%d km/h" % int(roundf(player_car.top_speed_kmh))],
			["DISTANCE", "%.2f km" % (player_car.distance_traveled / 1000.0)],
		],
	})


func _show_results(payload: Dictionary) -> void:
	GameState.last_results = payload
	_results_menu = RESULTS_SCENE.instantiate() as ResultsMenu
	ui_layer.add_child(_results_menu)
	_results_menu.setup_results(payload)
	_results_menu.retry_requested.connect(restart_race)
	_results_menu.garage_requested.connect(GameState.go_to_garage)
	_results_menu.menu_requested.connect(GameState.go_to_main_menu)


func _on_player_collision(strength: float) -> void:
	chase_cam.add_trauma(clampf(strength * 0.72, 0.25, 0.95))
	if GameState.selected_mode == GameState.GameMode.TRAFFIC_RACING and strength > 0.62:
		hud.show_toast("IMPACT!", RaceTheme.COL_RED)


func _on_near_miss(combo: int, bonus_points: int) -> void:
	if GameState.selected_mode != GameState.GameMode.TRAFFIC_RACING:
		return
	near_misses += 1
	score += bonus_points
	player_car.nitro = minf(player_car.nitro + 12.0, player_car.nitro_capacity)
	hud.set_score_text("%d" % score)
	var label := "NEAR MISS! +%d (x%d)" % [bonus_points, combo]
	hud.show_toast(label, RaceTheme.COL_AMBER if combo >= 3 else RaceTheme.COL_CYAN)


func _switch_camera() -> void:
	var cam_name := chase_cam.cycle_view()
	hud.set_camera_name(cam_name)
	hud.show_toast("CAMERA: %s" % cam_name, RaceTheme.COL_CYAN)


func _toggle_pause() -> void:
	if race_finished:
		return
	if get_tree().paused:
		get_tree().paused = false
		if _pause_menu:
			_pause_menu.queue_free()
			_pause_menu = null
	else:
		get_tree().paused = true
		_pause_menu = PAUSE_SCENE.instantiate() as PauseMenu
		ui_layer.add_child(_pause_menu)
		_pause_menu.resume_requested.connect(_toggle_pause)
		_pause_menu.restart_requested.connect(restart_race)
		_pause_menu.camera_requested.connect(func() -> void:
			_switch_camera()
		)
		_pause_menu.settings_requested.connect(_open_settings_from_pause)
		_pause_menu.main_menu_requested.connect(GameState.go_to_main_menu)


func _open_settings_from_pause() -> void:
	if _settings_menu != null and is_instance_valid(_settings_menu):
		return
	_settings_menu = SETTINGS_SCENE.instantiate() as SettingsMenu
	ui_layer.add_child(_settings_menu)
	_settings_menu.closed.connect(func() -> void:
		_settings_menu = null
		if _pause_menu:
			_pause_menu.restore_focus()
	)


func _format_time(seconds: float) -> String:
	var s := maxf(seconds, 0.0)
	var mins := int(s / 60.0)
	var secs := int(fmod(s, 60.0))
	var hundredths := int(fmod(s * 100.0, 100.0))
	return "%02d:%02d.%02d" % [mins, secs, hundredths]
