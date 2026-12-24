class_name ShowroomTurntable
extends Node3D

## Sleek lit 3D showroom turntable shared by the Main Menu and Garage car selector.

var pedestal: Node3D
var car_visuals: CarVisuals
var rotate_speed: float = 0.42


func _ready() -> void:
	_build_studio()
	_build_car(GameState.selected_car_id, GameState.selected_paint_index)
	if not GameState.car_selection_changed.is_connected(_build_car):
		GameState.car_selection_changed.connect(_build_car)


func _build_studio() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, -32.0, 0.0)
	sun.light_color = Color(1.0, 0.95, 0.88)
	sun.light_energy = 1.65
	sun.shadow_enabled = true
	add_child(sun)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-22.0, 145.0, 0.0)
	rim.light_color = Color(0.32, 0.78, 1.0)
	rim.light_energy = 0.95
	rim.shadow_enabled = false
	add_child(rim)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-18.0, 28.0, 0.0)
	fill.light_color = Color(0.88, 0.93, 1.0)
	fill.light_energy = 0.85
	fill.shadow_enabled = false
	add_child(fill)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.05, 0.1, 0.18)
	sky_mat.sky_horizon_color = Color(0.14, 0.28, 0.42)
	sky_mat.ground_bottom_color = Color(0.04, 0.06, 0.1)
	sky_mat.ground_horizon_color = Color(0.12, 0.22, 0.34)

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Reflective showroom floor
	var floor_mi := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 28.0
	fm.bottom_radius = 28.0
	fm.height = 0.2
	floor_mi.mesh = fm
	floor_mi.position = Vector3(0, -0.32, 0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.08, 0.11, 0.16)
	fmat.metallic = 0.35
	fmat.roughness = 0.34
	floor_mi.material_override = fmat
	add_child(floor_mi)

	# Rotating display plinth with glowing cyan halo rim
	pedestal = Node3D.new()
	pedestal.name = "Pedestal"
	pedestal.rotation.y = 2.45
	add_child(pedestal)

	var ring := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 3.74
	rm.bottom_radius = 3.82
	rm.height = 0.08
	rm.radial_segments = 48
	ring.mesh = rm
	ring.position = Vector3(0, -0.06, 0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.0, 0.9, 1.0)
	rmat.emission_enabled = true
	rmat.emission = Color(0.0, 0.9, 1.0)
	rmat.emission_energy_multiplier = 2.6
	ring.material_override = rmat
	pedestal.add_child(ring)

	var plinth := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 3.56
	pm.bottom_radius = 3.68
	pm.height = 0.28
	pm.radial_segments = 48
	plinth.mesh = pm
	plinth.position = Vector3(0, -0.14, 0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.1, 0.13, 0.19)
	pmat.metallic = 0.72
	pmat.roughness = 0.24
	plinth.material_override = pmat
	pedestal.add_child(plinth)

	car_visuals = CarVisuals.new()
	pedestal.add_child(car_visuals)


func _build_car(car_id: String, paint_index: int) -> void:
	if car_visuals == null:
		return
	car_visuals.build_car(car_id, paint_index, false)
	car_visuals.position = Vector3(0, 0.02, 0)


func show_car(car_id: String, paint_index: int) -> void:
	_build_car(car_id, paint_index)


func _process(delta: float) -> void:
	if pedestal:
		pedestal.rotation.y += rotate_speed * delta
