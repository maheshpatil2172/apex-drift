class_name ChaseCamera
extends Camera3D

## Multi-view racing camera with frame-rate-independent exponential smoothing,
## speed/nitro FOV kick, and decaying trauma-based screen shake.

enum ViewMode {
	CHASE_NEAR = 0,
	CHASE_FAR = 1,
	HOOD = 2,
	ROOF = 3,
}

const VIEW_NAMES: Array[String] = ["CHASE", "FAR CHASE", "HOOD", "ROOF"]

@export var target: CarController
@export var follow_rate: float = 9.0
@export var look_rate: float = 12.0

var view_mode: int = ViewMode.CHASE_NEAR
var trauma: float = 0.0
var _shake_time: float = 0.0
var _shake_strength: float = 0.8
var _current_look: Vector3 = Vector3.ZERO
var _initialized: bool = false


func _ready() -> void:
	top_level = true
	current = true
	far = 900.0
	near = 0.25
	fov = 68.0
	view_mode = clampi(int(SaveManager.get_setting("default_camera", 0)), 0, 3)
	_shake_strength = float(SaveManager.get_setting("camera_shake", 0.8))
	if not GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.connect(_on_settings_changed)


func _on_settings_changed() -> void:
	_shake_strength = float(SaveManager.get_setting("camera_shake", 0.8))


func cycle_view() -> String:
	view_mode = (view_mode + 1) % VIEW_NAMES.size()
	SaveManager.set_setting("default_camera", view_mode)
	SaveManager.save_data()
	if target != null:
		snap_to_target()
	return VIEW_NAMES[view_mode]


func get_view_name() -> String:
	return VIEW_NAMES[clampi(view_mode, 0, VIEW_NAMES.size() - 1)]


func add_trauma(amount: float) -> void:
	trauma = minf(trauma + maxf(0.0, amount), 1.0)


func snap_to_target() -> void:
	if target == null:
		return
	var goal := _desired_position()
	var look_at_pt := _desired_look_target()
	global_position = goal
	_current_look = look_at_pt
	if global_position.distance_squared_to(_current_look) > 0.01:
		look_at(_current_look, Vector3.UP)
	_initialized = true


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	if not _initialized:
		snap_to_target()
		return

	var goal_pos := _desired_position()
	var goal_look := _desired_look_target()

	if view_mode == ViewMode.HOOD or view_mode == ViewMode.ROOF:
		global_position = goal_pos
		_current_look = goal_look
	else:
		var pos_t := 1.0 - exp(-follow_rate * delta)
		var look_t := 1.0 - exp(-look_rate * delta)
		global_position = global_position.lerp(goal_pos, pos_t)
		_current_look = _current_look.lerp(goal_look, look_t)

	# Speed & nitro FOV kick for visceral sense of velocity
	var speed_ratio := clampf(target.get_speed_kmh() / 240.0, 0.0, 1.1)
	var target_fov := 66.0 + speed_ratio * 14.0 + (9.0 if target.nitro_active else 0.0)
	if view_mode == ViewMode.HOOD:
		target_fov += 6.0
	fov = lerpf(fov, target_fov, 1.0 - exp(-6.0 * delta))

	# Small micro-rumble during nitro boost
	if target.nitro_active and target.get_speed_kmh() > 40.0:
		trauma = maxf(trauma, 0.14)

	# Decaying trauma-based shake applied AFTER follow so follow never fights shake
	var shake_off := Vector3.ZERO
	if trauma > 0.0:
		trauma = maxf(trauma - 2.1 * delta, 0.0)
		var s := trauma * trauma * _shake_strength
		_shake_time += delta * 36.0
		shake_off = Vector3(
			sin(_shake_time * 1.7) * 0.34 * s,
			sin(_shake_time * 2.3) * 0.24 * s,
			0.0
		)

	if global_position.distance_squared_to(_current_look) > 0.01:
		look_at(_current_look, Vector3.UP)
	global_position += global_transform.basis * shake_off


func _desired_position() -> Vector3:
	var xf := target.get_global_transform_interpolated()
	match view_mode:
		ViewMode.CHASE_NEAR:
			return xf * Vector3(0.0, 2.75, 6.9)
		ViewMode.CHASE_FAR:
			return xf * Vector3(0.0, 4.1, 10.6)
		ViewMode.HOOD:
			return xf * Vector3(0.0, 1.12, -1.05)
		ViewMode.ROOF:
			return xf * Vector3(0.0, 1.78, 0.45)
		_:
			return xf * Vector3(0.0, 2.75, 6.9)


func _desired_look_target() -> Vector3:
	var xf := target.get_global_transform_interpolated()
	match view_mode:
		ViewMode.CHASE_NEAR:
			return xf * Vector3(0.0, 1.25, -4.5)
		ViewMode.CHASE_FAR:
			return xf * Vector3(0.0, 1.35, -6.0)
		ViewMode.HOOD:
			return xf * Vector3(0.0, 1.0, -28.0)
		ViewMode.ROOF:
			return xf * Vector3(0.0, 1.35, -24.0)
		_:
			return xf * Vector3(0.0, 1.25, -4.5)
