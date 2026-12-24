class_name MinimapView
extends Control

## Crisp circuit minimap drawing TrackBuilder spline, start line, player dot, and traffic dots.

var _track_points: PackedVector2Array = PackedVector2Array()
var _norm_points: PackedVector2Array = PackedVector2Array()
var _bounds_min: Vector2 = Vector2.ZERO
var _bounds_scale: float = 1.0
var _offset: Vector2 = Vector2.ZERO
var _player_pos: Vector2 = Vector2.ZERO
var _traffic_positions: PackedVector2Array = PackedVector2Array()
var _start_pos: Vector2 = Vector2.ZERO


func set_track_points(pts: PackedVector2Array, start_pos: Vector2) -> void:
	_track_points = pts
	_start_pos = start_pos
	_recompute_projection()
	queue_redraw()


func update_positions(player_world: Vector3, traffic_pts: PackedVector2Array) -> void:
	_player_pos = Vector2(player_world.x, player_world.z)
	_traffic_positions = traffic_pts
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_recompute_projection()


func _recompute_projection() -> void:
	if _track_points.size() < 2 or size.x < 16.0 or size.y < 16.0:
		return
	var mn := _track_points[0]
	var mx := _track_points[0]
	for p: Vector2 in _track_points:
		mn.x = minf(mn.x, p.x)
		mn.y = minf(mn.y, p.y)
		mx.x = maxf(mx.x, p.x)
		mx.y = maxf(mx.y, p.y)
	var span := mx - mn
	var pad := 16.0
	var sx := (size.x - pad * 2.0) / maxf(span.x, 1.0)
	var sy := (size.y - pad * 2.0) / maxf(span.y, 1.0)
	_bounds_scale = minf(sx, sy)
	_bounds_min = mn
	var drawn := span * _bounds_scale
	_offset = (size - drawn) * 0.5
	_norm_points.resize(_track_points.size() + 1)
	for i in _track_points.size():
		_norm_points[i] = _project(_track_points[i])
	_norm_points[_track_points.size()] = _norm_points[0]


func _project(world_xz: Vector2) -> Vector2:
	return (world_xz - _bounds_min) * _bounds_scale + _offset


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.07, 0.12, 0.72), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.24, 0.54, 0.7, 0.5), false, 1.5)
	if _norm_points.size() < 3:
		return
	# Circuit ribbon outline & center line
	draw_polyline(_norm_points, Color(0.14, 0.22, 0.32, 0.95), 8.0, true)
	draw_polyline(_norm_points, Color(0.56, 0.76, 0.9, 0.9), 2.5, true)
	# Start/Finish dot
	draw_circle(_project(_start_pos), 4.2, Color(1.0, 0.92, 0.2))
	# Traffic dots
	for tp: Vector2 in _traffic_positions:
		draw_circle(_project(tp), 2.8, Color(1.0, 0.36, 0.32, 0.9))
	# Player glowing dot
	var pp := _project(_player_pos)
	draw_circle(pp, 6.4, Color(0.0, 0.88, 1.0, 0.35))
	draw_circle(pp, 4.2, Color(0.2, 0.95, 1.0))
