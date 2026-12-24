class_name CarController
extends CharacterBody3D

## Arcade-sim sports car controller built on CharacterBody3D for crisp, flip-free
## mobile handling with torque/gears, drift slip, braking, reverse, nitro, and audio cues.

signal telemetry_updated(speed_kmh: float, gear_text: String, nitro_ratio: float, distance_m: float, nitro_active: bool)
signal collision_impact(strength: float)

const GRAVITY := 24.0
const WHEEL_STEER_MAX := 0.56
const GEAR_THRESHOLDS: Array[float] = [0.0, 11.0, 22.0, 34.0, 46.0, 58.0, 999.0]

@export var controls_enabled: bool = true

# Car specification loaded from CarCatalog
var max_speed: float = 64.0
var reverse_speed: float = 18.0
var acceleration: float = 25.0
var brake_force: float = 38.0
var handling: float = 1.0
var drift_grip: float = 5.2
var nitro_boost: float = 24.0
var nitro_capacity: float = 100.0
var nitro_drain: float = 28.0
var nitro_recharge: float = 11.0

# Runtime driving state
var forward_speed: float = 0.0
var lateral_speed: float = 0.0
var nitro: float = 100.0
var nitro_active: bool = false
var current_gear: int = 1
var rpm_ratio: float = 0.15
var distance_traveled: float = 0.0
var top_speed_kmh: float = 0.0
var is_drifting: bool = false
var off_road: bool = false
var is_braking: bool = false
var is_reversing: bool = false
var steer_visual: float = 0.0

# Mobile touch input overrides (set by TouchControls)
var touch_throttle: float = 0.0
var touch_brake: float = 0.0
var touch_steer: float = 0.0
var touch_nitro: bool = false

# External track reference for off-road surface detection
var track_builder: TrackBuilder = null

var _collision_cooldown: float = 0.0
var _emit_accum: float = 0.0
var _chassis_pitch: float = 0.0
var _chassis_roll: float = 0.0
var _input_throttle: float = 0.0
var _input_brake: float = 0.0
var _input_steer: float = 0.0
var _steer_sens: float = 1.0
var _tilt_enabled: bool = false

@onready var visuals: CarVisuals = $CarVisuals


func _ready() -> void:
	add_to_group("player")
	_load_settings()
	if not GameState.settings_changed.is_connected(_load_settings):
		GameState.settings_changed.connect(_load_settings)
	apply_car_spec(GameState.selected_car_id, GameState.selected_paint_index)


func _load_settings() -> void:
	_steer_sens = float(SaveManager.get_setting("steer_sensitivity", 1.0))
	_tilt_enabled = bool(SaveManager.get_setting("tilt_steering", false))


func apply_car_spec(car_id: String, paint_index: int) -> void:
	var spec := CarCatalog.get_car(car_id)
	max_speed = float(spec.get("max_speed", 64.0))
	reverse_speed = float(spec.get("reverse_speed", 18.0))
	acceleration = float(spec.get("acceleration", 25.0))
	brake_force = float(spec.get("brake_force", 38.0))
	handling = float(spec.get("handling", 1.0))
	drift_grip = float(spec.get("drift_grip", 5.2))
	nitro_boost = float(spec.get("nitro_boost", 24.0))
	nitro_capacity = float(spec.get("nitro_capacity", 100.0))
	nitro_drain = float(spec.get("nitro_drain", 28.0))
	nitro_recharge = float(spec.get("nitro_recharge", 11.0))
	nitro = nitro_capacity
	if visuals:
		visuals.build_car(car_id, paint_index)


func reset_state(spawn_transform: Transform3D) -> void:
	global_transform = spawn_transform
	velocity = Vector3.ZERO
	forward_speed = 0.0
	lateral_speed = 0.0
	nitro = nitro_capacity
	nitro_active = false
	current_gear = 1
	rpm_ratio = 0.15
	distance_traveled = 0.0
	top_speed_kmh = 0.0
	is_drifting = false
	is_braking = false
	is_reversing = false
	steer_visual = 0.0
	_chassis_pitch = 0.0
	_chassis_roll = 0.0
	_collision_cooldown = 0.0
	reset_physics_interpolation()
	telemetry_updated.emit(0.0, "1", 1.0, 0.0, false)


func _read_inputs() -> void:
	if not controls_enabled:
		_input_throttle = 0.0
		_input_brake = 0.0
		_input_steer = 0.0
		nitro_active = false
		return

	var kb_gas := Input.get_action_strength("accelerate")
	var kb_brake := Input.get_action_strength("brake")
	var kb_steer := Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
	var kb_nitro := Input.is_action_pressed("nitro")

	var accel_steer := 0.0
	if _tilt_enabled and OS.has_feature("mobile"):
		var accel := Input.get_accelerometer()
		accel_steer = clampf(-accel.x * 0.25, -1.0, 1.0)

	_input_throttle = maxf(kb_gas, touch_throttle)
	_input_brake = maxf(kb_brake, touch_brake)
	_input_steer = clampf(kb_steer + touch_steer + accel_steer, -1.0, 1.0)

	var wants_nitro := kb_nitro or touch_nitro
	if wants_nitro and nitro > 1.5 and _input_brake <= 0.1 and forward_speed >= -0.5:
		nitro_active = true
		if _input_throttle < 0.5:
			_input_throttle = 1.0
	else:
		nitro_active = false


func _physics_process(delta: float) -> void:
	_read_inputs()
	_collision_cooldown = maxf(_collision_cooldown - delta, 0.0)

	# Detect off-road shoulder slowdown using track spline distance
	off_road = false
	if track_builder != null:
		var dist_from_center := track_builder.distance_to_centerline(global_position)
		off_road = dist_from_center > (track_builder.road_half_width + 1.0)

	var speed_cap := max_speed * (0.7 if off_road else 1.0)
	if nitro_active:
		speed_cap += nitro_boost
		nitro = maxf(nitro - nitro_drain * delta, 0.0)
	else:
		nitro = minf(nitro + nitro_recharge * delta, nitro_capacity)

	# Longitudinal acceleration, braking, reverse, and aerodynamic drag
	var prev_speed := forward_speed
	is_braking = false
	is_reversing = false

	if _input_brake > 0.05:
		if forward_speed > 1.5:
			is_braking = true
			forward_speed = maxf(0.0, forward_speed - brake_force * _input_brake * delta)
		else:
			# Smooth reverse gear once stopped
			is_reversing = true
			forward_speed = maxf(-reverse_speed, forward_speed - (acceleration * 0.65) * _input_brake * delta)
	elif _input_throttle > 0.05:
		# Torque curve tapers slightly near top speed for realistic feel
		var ratio := clampf(absf(forward_speed) / maxf(speed_cap, 1.0), 0.0, 1.15)
		var torque := lerpf(1.18, 0.42, clampf(ratio, 0.0, 1.0))
		var boost_mult := 1.48 if nitro_active else 1.0
		forward_speed += acceleration * torque * boost_mult * _input_throttle * delta
	else:
		# Natural rolling resistance & engine braking
		var coast_drag := 11.5 if off_road else 6.8
		if absf(forward_speed) < coast_drag * delta:
			forward_speed = 0.0
		else:
			forward_speed -= signf(forward_speed) * coast_drag * delta

	# Quadratic aero drag clamping gracefully above speed cap
	if forward_speed > speed_cap:
		forward_speed = lerpf(forward_speed, speed_cap, 1.0 - exp(-4.0 * delta))

	# Steering response scaled by speed (crisp at medium speed, stable at high speed)
	var speed_abs := absf(forward_speed)
	var steer_factor := clampf(speed_abs / 8.0, 0.0, 1.0)
	var high_speed_stab := lerpf(1.0, 0.56, clampf(speed_abs / max_speed, 0.0, 1.0))
	var dir_sign := 1.0 if forward_speed >= -0.2 else -1.0
	var yaw_rate := _input_steer * _steer_sens * handling * 2.55 * steer_factor * high_speed_stab * dir_sign
	rotation.y += yaw_rate * delta
	steer_visual = _input_steer * WHEEL_STEER_MAX

	# Lateral tire grip & playful drift slip!
	var slip_inject := -yaw_rate * forward_speed * 0.16
	lateral_speed += slip_inject * delta
	var grip := drift_grip * (0.55 if is_braking else 1.0) * (0.65 if off_road else 1.0)
	lateral_speed *= exp(-grip * delta)
	lateral_speed = clampf(lateral_speed, -22.0, 22.0)

	is_drifting = speed_abs > 16.0 and (absf(lateral_speed) > 3.6 or (is_braking and absf(_input_steer) > 0.3))

	# Compute world velocity (Godot -Z is forward, +X is right)
	var fwd := -global_transform.basis.z
	var right := global_transform.basis.x
	var horiz_vel := fwd * forward_speed + right * lateral_speed
	velocity.x = horiz_vel.x
	velocity.z = horiz_vel.z
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y = maxf(velocity.y - GRAVITY * delta, -40.0)

	var prev_pos := global_position
	move_and_slide()

	# Align car pitch gently to floor normal on hills
	if is_on_floor():
		var fn := get_floor_normal()
		if fn.dot(Vector3.UP) > 0.7:
			var local_fwd := -global_transform.basis.z
			var slope_fwd := local_fwd.slide(fn).normalized()
			var target_pitch := asin(clampf(slope_fwd.y, -0.35, 0.35))
			rotation.x = lerpf(rotation.x, target_pitch, 1.0 - exp(-10.0 * delta))
	else:
		rotation.x = lerpf(rotation.x, 0.0, 1.0 - exp(-5.0 * delta))

	# Handle barrier & traffic collisions cleanly (bounce & scrub speed without getting stuck)
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var normal := col.get_normal()
		if absf(normal.y) < 0.65:
			var impact := absf(horiz_vel.dot(normal))
			if impact > 3.0:
				var collider := col.get_collider()
				var is_traffic := collider != null and (collider as Node).is_in_group("traffic")
				if is_traffic:
					forward_speed *= 0.48
					lateral_speed = clampf(lateral_speed + signf(normal.dot(right)) * 9.0, -16.0, 16.0)
				else:
					forward_speed *= 0.78
					# Slide smoothly away from guardrail along tangent
					var push_sign := signf(normal.dot(right))
					global_position += normal * 0.08
					lateral_speed = lerpf(lateral_speed, push_sign * 4.0, 0.5)
				if _collision_cooldown <= 0.0:
					_collision_cooldown = 0.28
					var strength := clampf(impact / 28.0, 0.2, 1.0)
					if is_traffic:
						strength = maxf(strength, 0.65)
					collision_impact.emit(strength)
					AudioManager.play_sfx("crash", 0.08)

	# Accumulate distance & top speed
	var moved := Vector2(global_position.x - prev_pos.x, global_position.z - prev_pos.z).length()
	if moved < 10.0:
		distance_traveled += moved
	var speed_kmh := speed_abs * 3.6
	if speed_kmh > top_speed_kmh:
		top_speed_kmh = speed_kmh

	# Simulated 6-speed gearbox & RPM ratio for audio & HUD
	_update_gear_and_rpm(speed_abs)

	# Visual chassis pitch (squat on accel / dive on brake) & body roll on turns
	var accel_g := (forward_speed - prev_speed) / maxf(delta, 0.001)
	_chassis_pitch = clampf(accel_g * 0.14, -4.2, 3.6)
	_chassis_roll = clampf(-_input_steer * (speed_abs / maxf(max_speed, 1.0)) * 4.8, -5.0, 5.0)
	if visuals:
		visuals.update_visuals(
			delta,
			forward_speed,
			steer_visual,
			_chassis_pitch,
			_chassis_roll,
			is_braking,
			is_reversing,
			nitro_active,
			is_drifting
		)

	# Audio cues
	var slip_mag := clampf(absf(lateral_speed) / 8.0, 0.0, 1.0) if speed_abs > 10.0 else 0.0
	if is_braking and speed_abs > 12.0:
		slip_mag = maxf(slip_mag, 0.65)
	AudioManager.update_car_audio(rpm_ratio, _input_throttle, slip_mag, nitro_active)

	# Throttled event-driven telemetry update (~20 Hz)
	_emit_accum += delta
	if _emit_accum >= 0.05:
		_emit_accum = 0.0
		telemetry_updated.emit(
			speed_kmh,
			get_gear_text(),
			nitro / maxf(nitro_capacity, 1.0),
			distance_traveled,
			nitro_active
		)


func _update_gear_and_rpm(speed_abs: float) -> void:
	if forward_speed < -0.5:
		current_gear = -1
		rpm_ratio = clampf(0.2 + speed_abs / reverse_speed * 0.8, 0.2, 1.0)
		return
	if speed_abs < 0.8:
		current_gear = 1
		rpm_ratio = lerpf(0.14, 0.48, _input_throttle)
		return
	var g := 1
	for i in range(1, 6):
		if speed_abs >= GEAR_THRESHOLDS[i]:
			g = i + 1
	current_gear = g
	var low: float = GEAR_THRESHOLDS[g - 1]
	var high: float = minf(GEAR_THRESHOLDS[g], max_speed + (nitro_boost if nitro_active else 0.0))
	var span := maxf(high - low, 8.0)
	rpm_ratio = clampf(0.32 + ((speed_abs - low) / span) * 0.72, 0.28, 1.12)


func get_gear_text() -> String:
	if current_gear == -1:
		return "R"
	if absf(forward_speed) < 0.4 and _input_throttle <= 0.05:
		return "N"
	return str(current_gear)


func get_speed_kmh() -> float:
	return absf(forward_speed) * 3.6
