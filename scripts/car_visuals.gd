class_name CarVisuals
extends Node3D

## Procedural high-detail 3D sports car builder supporting 3 body styles, 6 paints,
## steerable & spinning wheels, glowing lights, nitro exhaust flames, and drift smoke.

var body_root: Node3D
var wheel_pivots: Array[Node3D] = []     # [FL, FR, RL, RR] steering pivots (front steer)
var wheel_spinners: Array[Node3D] = []   # [FL, FR, RL, RR] spin nodes
var brake_lights: Array[MeshInstance3D] = []
var reverse_lights: Array[MeshInstance3D] = []
var nitro_flames: Array[MeshInstance3D] = []
var paint_materials: Array[StandardMaterial3D] = []
var brake_mat: StandardMaterial3D
var reverse_mat: StandardMaterial3D
var headlight_mat: StandardMaterial3D
var _smoke_left: CPUParticles3D
var _smoke_right: CPUParticles3D
var _wheel_radius: float = 0.36
var _current_car_id: String = "vortex_gt"
var _current_paint_idx: int = 0


func build_car(car_id: String, paint_index: int, show_blob_shadow: bool = true) -> void:
	_current_car_id = car_id
	_current_paint_idx = paint_index
	for child in get_children():
		child.queue_free()
	wheel_pivots.clear()
	wheel_spinners.clear()
	brake_lights.clear()
	reverse_lights.clear()
	nitro_flames.clear()
	paint_materials.clear()

	var spec := CarCatalog.get_car(car_id)
	var paint := CarCatalog.get_paint(paint_index)
	var style: String = String(spec.get("body_style", "coupe"))
	var car_len: float = float(spec.get("length", 4.45))
	var car_wid: float = float(spec.get("width", 1.98))
	var car_h: float = float(spec.get("height", 1.18))

	body_root = Node3D.new()
	body_root.name = "BodyRoot"
	add_child(body_root)

	# Materials
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = paint.get("color", Color.RED)
	body_mat.metallic = float(paint.get("metallic", 0.65))
	body_mat.roughness = float(paint.get("roughness", 0.22))
	body_mat.clearcoat_enabled = true
	body_mat.clearcoat = 0.9
	body_mat.clearcoat_roughness = 0.1
	paint_materials.append(body_mat)

	var carbon_mat := StandardMaterial3D.new()
	carbon_mat.albedo_color = Color(0.08, 0.09, 0.11)
	carbon_mat.metallic = 0.35
	carbon_mat.roughness = 0.42

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.05, 0.09, 0.14, 0.94)
	glass_mat.metallic = 0.92
	glass_mat.roughness = 0.06
	glass_mat.clearcoat_enabled = true
	glass_mat.clearcoat = 1.0

	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.07, 0.07, 0.08)
	tire_mat.roughness = 0.88

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.76, 0.8, 0.86)
	rim_mat.metallic = 0.92
	rim_mat.roughness = 0.22

	var caliper_mat := StandardMaterial3D.new()
	caliper_mat.albedo_color = Color(0.95, 0.2, 0.15)
	caliper_mat.roughness = 0.35

	var exhaust_mat := StandardMaterial3D.new()
	exhaust_mat.albedo_color = Color(0.65, 0.68, 0.72)
	exhaust_mat.metallic = 0.95
	exhaust_mat.roughness = 0.18

	headlight_mat = StandardMaterial3D.new()
	headlight_mat.albedo_color = Color(0.9, 0.97, 1.0)
	headlight_mat.emission_enabled = true
	headlight_mat.emission = Color(0.75, 0.94, 1.0)
	headlight_mat.emission_energy_multiplier = 3.2

	brake_mat = StandardMaterial3D.new()
	brake_mat.albedo_color = Color(0.85, 0.08, 0.08)
	brake_mat.emission_enabled = true
	brake_mat.emission = Color(1.0, 0.12, 0.08)
	brake_mat.emission_energy_multiplier = 1.6

	reverse_mat = StandardMaterial3D.new()
	reverse_mat.albedo_color = Color(0.85, 0.88, 0.92)
	reverse_mat.emission_enabled = false
	reverse_mat.emission = Color(1.0, 1.0, 0.95)
	reverse_mat.emission_energy_multiplier = 2.6

	var flame_mat := StandardMaterial3D.new()
	flame_mat.albedo_color = Color(0.15, 0.85, 1.0, 0.9)
	flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.emission_enabled = true
	flame_mat.emission = Color(0.2, 0.88, 1.0)
	flame_mat.emission_energy_multiplier = 4.5

	# Soft grounded contact shadow plane underneath car (used in Race World, hidden on lit showroom)
	if show_blob_shadow:
		var shadow_mesh := _add_box(body_root, Vector3(car_wid * 1.1, 0.02, car_len * 1.04), Vector3(0, 0.03, 0), _make_shadow_mat())
		shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# --- Sculpted multi-part sports car chassis (-Z is FORWARD!) ---
	# Main lower tub
	_add_box(body_root, Vector3(car_wid * 0.92, 0.36, car_len * 0.96), Vector3(0, 0.44, 0), body_mat)
	# Front carbon splitter & side aero skirts
	_add_box(body_root, Vector3(car_wid * 0.98, 0.07, 0.55), Vector3(0, 0.22, -car_len * 0.47), carbon_mat)
	_add_box(body_root, Vector3(0.12, 0.08, car_len * 0.56), Vector3(-car_wid * 0.47, 0.24, 0.04), carbon_mat)
	_add_box(body_root, Vector3(0.12, 0.08, car_len * 0.56), Vector3(car_wid * 0.47, 0.24, 0.04), carbon_mat)
	# Rear diffuser with fins
	_add_box(body_root, Vector3(car_wid * 0.82, 0.18, 0.32), Vector3(0, 0.28, car_len * 0.46), carbon_mat)
	for fin_x: float in [-0.42, -0.14, 0.14, 0.42]:
		_add_box(body_root, Vector3(0.04, 0.16, 0.26), Vector3(fin_x, 0.26, car_len * 0.49), carbon_mat)

	# Sloped aerodynamic nose / hood
	var hood := _add_box(body_root, Vector3(car_wid * 0.84, 0.2, car_len * 0.36), Vector3(0, 0.59, -car_len * 0.27), body_mat)
	hood.rotation_degrees.x = 7.5
	# Sculpted hood power bulge / stripe
	var stripe := _add_box(body_root, Vector3(car_wid * 0.24, 0.03, car_len * 0.9), Vector3(0, 0.69, -0.02), carbon_mat)
	stripe.rotation_degrees.x = 2.0

	# Sculpted front & rear fender haunches (gives aggressive widebody stance)
	for side: float in [-1.0, 1.0]:
		_add_box(body_root, Vector3(0.32, 0.38, 1.25), Vector3(side * (car_wid * 0.42), 0.52, -car_len * 0.28), body_mat)
		_add_box(body_root, Vector3(0.36, 0.44, 1.4), Vector3(side * (car_wid * 0.43), 0.56, car_len * 0.26), body_mat)
		# Dark recessed side intake vents
		_add_box(body_root, Vector3(0.08, 0.24, 0.72), Vector3(side * (car_wid * 0.475), 0.48, 0.36), carbon_mat)
		# Aerodynamic side mirrors
		_add_box(body_root, Vector3(0.22, 0.09, 0.14), Vector3(side * (car_wid * 0.5), 0.78, -0.52), body_mat)

	# Cabin canopy / cockpit
	var cabin_y := 0.78 if style != "hyper" else 0.73
	var cabin_h := 0.42 if style != "hyper" else 0.34
	var cabin_z := 0.12 if style != "hyper" else 0.02
	var cabin_len := car_len * (0.42 if style != "roadster" else 0.34)
	_add_box(body_root, Vector3(car_wid * 0.72, cabin_h, cabin_len * 0.85), Vector3(0, cabin_y + cabin_h * 0.2, cabin_z), glass_mat)

	if style != "roadster":
		# Sleek painted roof cap
		_add_box(body_root, Vector3(car_wid * 0.66, 0.08, cabin_len * 0.6), Vector3(0, cabin_y + cabin_h * 0.66, cabin_z + 0.08), body_mat)
	else:
		# Twin racing roll hoops for roadster
		for side: float in [-0.36, 0.36]:
			_add_box(body_root, Vector3(0.14, 0.22, 0.16), Vector3(side, cabin_y + 0.18, cabin_z + 0.46), carbon_mat)

	# Sloped front windshield
	var ws := _add_box(body_root, Vector3(car_wid * 0.68, 0.07, 0.82), Vector3(0, cabin_y + 0.08, cabin_z - cabin_len * 0.52), glass_mat)
	ws.rotation_degrees.x = -26.0
	# Rear fastback deck
	var deck := _add_box(body_root, Vector3(car_wid * 0.74, 0.18, 0.96), Vector3(0, 0.76, car_len * 0.32), body_mat)
	deck.rotation_degrees.x = -12.0

	# Rear GT Spoiler Wing (style-specific!)
	var wing_y := car_h * 0.82 if style == "coupe" else (car_h * 0.9 if style == "hyper" else 0.88)
	var wing_wid := car_wid * (0.96 if style != "roadster" else 0.82)
	_add_box(body_root, Vector3(wing_wid, 0.05, 0.34), Vector3(0, wing_y, car_len * 0.46), carbon_mat)
	for side: float in [-0.46, 0.46]:
		_add_box(body_root, Vector3(0.06, 0.26, 0.18), Vector3(side, wing_y - 0.14, car_len * 0.45), carbon_mat)
		_add_box(body_root, Vector3(0.04, 0.18, 0.4), Vector3(side * (wing_wid / 0.96), wing_y + 0.02, car_len * 0.46), body_mat)

	# Front grille & glowing LED headlight blades
	_add_box(body_root, Vector3(car_wid * 0.52, 0.16, 0.12), Vector3(0, 0.36, -car_len * 0.48), carbon_mat)
	for side: float in [-1.0, 1.0]:
		var hl := _add_box(body_root, Vector3(0.42, 0.09, 0.14), Vector3(side * (car_wid * 0.31), 0.54, -car_len * 0.475), headlight_mat)
		hl.rotation_degrees.y = side * -12.0

	# Rear LED brake light bar + reverse lights
	for side: float in [-1.0, 1.0]:
		var bl := _add_box(body_root, Vector3(0.5, 0.09, 0.08), Vector3(side * (car_wid * 0.28), 0.62, car_len * 0.485), brake_mat)
		brake_lights.append(bl)
		var rl := _add_box(body_root, Vector3(0.18, 0.07, 0.08), Vector3(side * (car_wid * 0.14), 0.52, car_len * 0.488), reverse_mat)
		reverse_lights.append(rl)

	# Twin chrome exhaust pipes & nitro boost flame cones
	for side: float in [-0.28, 0.28]:
		var ex := _add_cylinder(body_root, 0.07, 0.22, Vector3(side, 0.32, car_len * 0.5), exhaust_mat)
		ex.rotation_degrees.x = 90.0
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.01
		cm.bottom_radius = 0.095
		cm.height = 0.85
		cm.radial_segments = 10
		cone.mesh = cm
		cone.material_override = flame_mat
		cone.position = Vector3(side, 0.32, car_len * 0.5 + 0.46)
		cone.rotation_degrees.x = -90.0
		cone.visible = false
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body_root.add_child(cone)
		nitro_flames.append(cone)

	# 4 detailed steerable & spinning wheels
	var front_z := -car_len * 0.31
	var rear_z := car_len * 0.31
	var track_x := car_wid * 0.47
	var positions: Array[Vector3] = [
		Vector3(-track_x, _wheel_radius, front_z),
		Vector3(track_x, _wheel_radius, front_z),
		Vector3(-track_x, _wheel_radius, rear_z),
		Vector3(track_x, _wheel_radius, rear_z),
	]
	for i in 4:
		var pivot := Node3D.new()
		pivot.name = "WheelPivot_%d" % i
		pivot.position = positions[i]
		add_child(pivot)
		wheel_pivots.append(pivot)

		var spinner := Node3D.new()
		spinner.name = "WheelSpin_%d" % i
		pivot.add_child(spinner)
		wheel_spinners.append(spinner)

		var is_rear := (i >= 2)
		var width := 0.34 if is_rear else 0.28
		var tire := _add_cylinder(spinner, _wheel_radius, width, Vector3.ZERO, tire_mat, 16)
		tire.rotation_degrees.z = 90.0
		var rim := _add_cylinder(spinner, _wheel_radius * 0.65, width + 0.02, Vector3.ZERO, rim_mat, 12)
		rim.rotation_degrees.z = 90.0
		var hub := _add_cylinder(spinner, _wheel_radius * 0.22, width + 0.05, Vector3.ZERO, carbon_mat, 8)
		hub.rotation_degrees.z = 90.0
		# 5 spokes so wheel spin reads clearly!
		var side_sign := -1.0 if i % 2 == 0 else 1.0
		for sp in 5:
			var ang := float(sp) * (TAU / 5.0)
			var spoke := _add_box(
				spinner,
				Vector3(0.04, _wheel_radius * 0.62, 0.06),
				Vector3(side_sign * (width * 0.48), cos(ang) * _wheel_radius * 0.32, sin(ang) * _wheel_radius * 0.32),
				carbon_mat
			)
			spoke.rotation.x = ang
		# Brake caliper mounted on non-spinning pivot
		var cal := _add_box(pivot, Vector3(0.08, 0.16, 0.18), Vector3(side_sign * (width * 0.25), 0.02, -0.14 if is_rear else 0.14), caliper_mat)
		cal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Tire drift smoke particles (rear wheels)
	_smoke_left = _create_smoke_emitter(Vector3(-track_x, 0.12, rear_z + 0.2))
	_smoke_right = _create_smoke_emitter(Vector3(track_x, 0.12, rear_z + 0.2))


func set_paint(paint_index: int) -> void:
	_current_paint_idx = paint_index
	var paint := CarCatalog.get_paint(paint_index)
	for mat in paint_materials:
		mat.albedo_color = paint.get("color", Color.RED)
		mat.metallic = float(paint.get("metallic", 0.65))
		mat.roughness = float(paint.get("roughness", 0.22))


func update_visuals(
	delta: float,
	speed_ms: float,
	steer_angle: float,
	pitch_deg: float,
	roll_deg: float,
	braking: bool,
	reversing: bool,
	nitro_active: bool,
	drifting: bool
) -> void:
	if body_root == null:
		return
	var smooth := 1.0 - exp(-12.0 * delta)
	body_root.rotation_degrees.x = lerpf(body_root.rotation_degrees.x, pitch_deg, smooth)
	body_root.rotation_degrees.z = lerpf(body_root.rotation_degrees.z, roll_deg, smooth)

	# Wheel steering & rolling spin
	var spin_delta := -(speed_ms / maxf(_wheel_radius, 0.1)) * delta
	for i in wheel_pivots.size():
		if i < 2:
			wheel_pivots[i].rotation.y = lerpf(wheel_pivots[i].rotation.y, steer_angle, smooth)
		wheel_spinners[i].rotation.x += spin_delta

	# Brake & reverse light glow
	if brake_mat:
		brake_mat.emission_energy_multiplier = 5.0 if braking else 1.4
	if reverse_mat:
		reverse_mat.emission_enabled = reversing

	# Nitro exhaust flame pulse
	for flame in nitro_flames:
		flame.visible = nitro_active
		if nitro_active:
			var flicker := randf_range(0.82, 1.45)
			flame.scale = Vector3(1.0, flicker, 1.0)

	# Drift smoke
	var emit_smoke := drifting or (braking and absf(speed_ms) > 12.0)
	if _smoke_left:
		_smoke_left.emitting = emit_smoke
	if _smoke_right:
		_smoke_right.emitting = emit_smoke


func _create_smoke_emitter(pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.emitting = false
	p.amount = 14
	p.lifetime = 0.45
	p.explosiveness = 0.05
	p.local_coords = false
	var sphere := SphereMesh.new()
	sphere.radius = 0.24
	sphere.height = 0.48
	sphere.radial_segments = 6
	sphere.rings = 4
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.85, 0.87, 0.9, 0.45)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sphere.material = smat
	p.mesh = sphere
	p.direction = Vector3(0, 0.6, 1)
	p.spread = 35.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.4
	p.gravity = Vector3(0, 1.2, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.8
	add_child(p)
	return p


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _add_cylinder(
	parent: Node3D,
	radius: float,
	height: float,
	pos: Vector3,
	mat: Material,
	segs: int = 12
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _make_shadow_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.0, 0.0, 0.0, 0.42)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m
