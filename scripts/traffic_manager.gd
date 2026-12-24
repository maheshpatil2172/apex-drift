class_name TrafficManager
extends Node3D

## Spawns and manages spline-following AI traffic across lanes and detects near-misses.

signal near_miss_triggered(combo: int, bonus_points: int)

const TRAFFIC_SCENE := preload("res://scenes/traffic_car.tscn")

var cars: Array[TrafficCar] = []
var track: TrackBuilder
var player: CarController
var _combo: int = 0
var _combo_timer: float = 0.0
var _active: bool = false


func setup(p_track: TrackBuilder, p_player: CarController, count: int) -> void:
	clear()
	track = p_track
	player = p_player
	_active = count > 0
	if not _active or track == null or track.total_length <= 0.0:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var spacing := track.total_length / float(count)
	var start_prog := track.get_start_line_progress() * track.total_length

	for i in count:
		var dist := fposmod(start_prog + 85.0 + float(i) * spacing + rng.randf_range(-16.0, 16.0), track.total_length)
		var lane_idx := i % TrackBuilder.LANE_OFFSETS.size()
		var lane_x := TrackBuilder.LANE_OFFSETS[lane_idx]
		# Left 2 lanes slightly slower or oncoming in Traffic Racing, right 2 lanes same direction
		var dir_sign := 1.0
		if GameState.selected_mode == GameState.GameMode.TRAFFIC_RACING and lane_idx == 0:
			dir_sign = -1.0
		var spd := rng.randf_range(16.0, 29.0) if dir_sign > 0.0 else rng.randf_range(18.0, 26.0)
		var tc := TRAFFIC_SCENE.instantiate() as TrafficCar
		add_child(tc)
		tc.configure(track, dist, lane_x, spd, dir_sign)
		cars.append(tc)


func clear() -> void:
	for c in cars:
		if is_instance_valid(c):
			c.queue_free()
	cars.clear()
	_combo = 0
	_combo_timer = 0.0
	_active = false


func _process(delta: float) -> void:
	if not _active or player == null or not is_instance_valid(player):
		return
	if _combo_timer > 0.0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo = 0

	var p_speed := player.get_speed_kmh()
	if p_speed < 55.0:
		return
	var p_pos := player.global_position
	for tc in cars:
		if not is_instance_valid(tc):
			continue
		var d := p_pos.distance_to(tc.global_position)
		if d > 18.0:
			tc.near_miss_awarded = false
		elif d > 2.3 and d < 5.6 and not tc.near_miss_awarded:
			tc.near_miss_awarded = true
			_combo = mini(_combo + 1, 10)
			_combo_timer = 4.0
			var bonus := 150 * _combo
			near_miss_triggered.emit(_combo, bonus)
			AudioManager.play_sfx("near_miss", 0.06)


func get_minimap_positions() -> PackedVector2Array:
	var pts := PackedVector2Array()
	for tc in cars:
		if is_instance_valid(tc):
			pts.append(Vector2(tc.global_position.x, tc.global_position.z))
	return pts
