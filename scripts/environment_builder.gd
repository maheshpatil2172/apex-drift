class_name EnvironmentBuilder
extends Node3D

## Builds mobile-friendly golden-hour sky, sun shadows, valley ground plane,
## MultiMesh trees, pit grandstand & city skyline buildings, and distant mountains.

var _sun: DirectionalLight3D
var _world_env: WorldEnvironment


func build_environment(track: TrackBuilder) -> void:
	for child in get_children():
		child.queue_free()

	_build_sky_and_lighting()
	_build_terrain_ground()
	_build_grandstand_and_paddock()
	_build_city_skyline(track)
	_build_mountains()
	_build_trees(track)
	apply_quality_preset(GameState.get_graphics_quality())
	if not GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.connect(_on_settings_changed)


func _on_settings_changed() -> void:
	apply_quality_preset(GameState.get_graphics_quality())


func apply_quality_preset(quality: int) -> void:
	if _sun:
		_sun.shadow_enabled = (quality >= 1)
		_sun.directional_shadow_max_distance = 140.0 if quality == 1 else 220.0
	if _world_env and _world_env.environment:
		var env := _world_env.environment
		env.fog_enabled = (quality >= 1)


func _build_sky_and_lighting() -> void:
	# Golden-afternoon coastal racing sky — vibrant, high contrast, mobile friendly
	_sun = DirectionalLight3D.new()
	_sun.name = "SunLight"
	_sun.rotation_degrees = Vector3(-34.0, -48.0, 0.0)
	_sun.light_color = Color(1.0, 0.93, 0.8)
	_sun.light_energy = 1.45
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 160.0
	add_child(_sun)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.14, 0.36, 0.68)
	sky_mat.sky_horizon_color = Color(0.95, 0.68, 0.48)
	sky_mat.ground_bottom_color = Color(0.18, 0.24, 0.22)
	sky_mat.ground_horizon_color = Color(0.8, 0.66, 0.54)
	sky_mat.sun_angle_max = 26.0
	sky_mat.sky_curve = 0.14

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.72
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.76, 0.72, 0.68)
	env.fog_density = 0.0014
	env.fog_sky_affect = 0.25

	_world_env = WorldEnvironment.new()
	_world_env.name = "WorldEnvironment"
	_world_env.environment = env
	add_child(_world_env)


func _build_terrain_ground() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "ValleyGround"
	var pm := PlaneMesh.new()
	pm.size = Vector2(2200.0, 2200.0)
	pm.subdivide_width = 4
	pm.subdivide_depth = 4
	mi.mesh = pm
	mi.position = Vector3(160.0, -0.65, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/textures/grass.png")
	mat.uv1_scale = Vector3(90.0, 90.0, 1.0)
	mat.roughness = 0.94
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

	# Safety catch floor below valley so nothing falls into the void
	var body := StaticBody3D.new()
	body.name = "GroundBody"
	body.collision_layer = 2
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2200.0, 1.0, 2200.0)
	col.shape = shape
	col.position = Vector3(160.0, -1.15, 0.0)
	body.add_child(col)
	add_child(body)


func _build_grandstand_and_paddock() -> void:
	var stand_root := Node3D.new()
	stand_root.name = "PitGrandstand"

	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color(0.84, 0.85, 0.87)
	concrete.roughness = 0.8

	var accent := StandardMaterial3D.new()
	accent.albedo_color = Color(0.06, 0.62, 0.84)
	accent.roughness = 0.45

	var seat_red := StandardMaterial3D.new()
	seat_red.albedo_color = Color(0.82, 0.18, 0.18)
	seat_red.roughness = 0.72

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.14, 0.17, 0.22)
	dark_mat.roughness = 0.5

	# Main spectator grandstand along left side of start/finish straight
	for tier in 4:
		var step := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.8, 1.4, 96.0)
		step.mesh = bm
		step.position = Vector3(-24.0 - tier * 2.5, 0.9 + tier * 1.4, -18.0)
		step.material_override = seat_red if tier % 2 == 0 else concrete
		stand_root.add_child(step)

	var roof := MeshInstance3D.new()
	var rbm := BoxMesh.new()
	rbm.size = Vector3(14.5, 0.9, 100.0)
	roof.mesh = rbm
	roof.position = Vector3(-27.5, 10.2, -18.0)
	roof.rotation_degrees.z = -8.0
	roof.material_override = accent
	stand_root.add_child(roof)

	# Structural steel pillars connecting grandstand roof to base
	for pz in range(-62, 30, 18):
		var col_p := MeshInstance3D.new()
		var cm_p := BoxMesh.new()
		cm_p.size = Vector3(0.85, 10.6, 0.85)
		col_p.mesh = cm_p
		col_p.position = Vector3(-32.8, 5.2, float(pz))
		col_p.material_override = dark_mat
		stand_root.add_child(col_p)
	var back_wall := MeshInstance3D.new()
	var bw_m := BoxMesh.new()
	bw_m.size = Vector3(0.9, 9.8, 96.0)
	back_wall.mesh = bw_m
	back_wall.position = Vector3(-33.4, 4.9, -18.0)
	back_wall.material_override = concrete
	stand_root.add_child(back_wall)

	# Pit garages on right side of start/finish straight
	var pit_base := MeshInstance3D.new()
	var pbm := BoxMesh.new()
	pbm.size = Vector3(12.0, 6.2, 82.0)
	pit_base.mesh = pbm
	pit_base.position = Vector3(26.0, 3.1, -18.0)
	pit_base.material_override = concrete
	stand_root.add_child(pit_base)

	var pit_trim := MeshInstance3D.new()
	var ptm := BoxMesh.new()
	ptm.size = Vector3(12.4, 0.9, 82.6)
	pit_trim.mesh = ptm
	pit_trim.position = Vector3(26.0, 6.3, -18.0)
	pit_trim.material_override = accent
	stand_root.add_child(pit_trim)

	# Garage bay doors
	for gz in range(-50, 20, 12):
		var door := MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(0.25, 3.8, 7.5)
		door.mesh = dm
		door.position = Vector3(19.9, 1.9, float(gz))
		door.material_override = dark_mat
		door.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stand_root.add_child(door)

	add_child(stand_root)


func _build_city_skyline(track: TrackBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026

	var facade_mat := StandardMaterial3D.new()
	facade_mat.albedo_texture = load("res://assets/textures/building_facade.png")
	facade_mat.roughness = 0.42
	facade_mat.metallic = 0.35

	var root := Node3D.new()
	root.name = "CitySkyline"

	# Place modern skyscraper cluster inside center & east of the circuit
	var candidates: Array[Vector3] = [
		Vector3(120, 0, -140), Vector3(165, 0, -165), Vector3(205, 0, -120),
		Vector3(150, 0, -70), Vector3(110, 0, -40), Vector3(195, 0, -15),
		Vector3(165, 0, 50), Vector3(115, 0, 85), Vector3(190, 0, 125),
		Vector3(235, 0, 165), Vector3(145, 0, 160), Vector3(95, 0, -210),
		# Outer skyline towers for dramatic horizon silhouettes
		Vector3(-95, 0, -140), Vector3(-115, 0, -45), Vector3(-88, 0, 65),
		Vector3(-125, 0, 160), Vector3(415, 0, -140), Vector3(425, 0, -20),
		Vector3(415, 0, 110), Vector3(180, 0, -440), Vector3(295, 0, -420),
	]

	for c: Vector3 in candidates:
		if track.distance_to_centerline(c) < 30.0:
			continue
		var w := rng.randf_range(18.0, 34.0)
		var d := rng.randf_range(18.0, 34.0)
		var h := rng.randf_range(26.0, 92.0)
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w, h, d)
		b.mesh = bm
		b.position = Vector3(c.x, h * 0.5 - 0.6, c.z)
		b.rotation.y = rng.randf_range(-0.3, 0.3)
		var mat := facade_mat.duplicate() as StandardMaterial3D
		mat.uv1_scale = Vector3(w / 14.0, h / 18.0, 1.0)
		mat.albedo_color = Color(rng.randf_range(0.76, 1.0), rng.randf_range(0.82, 1.0), rng.randf_range(0.88, 1.0))
		b.material_override = mat
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(b)

	add_child(root)


func _build_mountains() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var root := Node3D.new()
	root.name = "Mountains"

	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.24, 0.29, 0.38)
	rock_mat.roughness = 0.96

	var snow_mat := StandardMaterial3D.new()
	snow_mat.albedo_color = Color(0.92, 0.95, 0.99)
	snow_mat.roughness = 0.85

	var center := Vector3(160.0, 0.0, 0.0)
	var count := 28
	for i in count:
		var ang := float(i) * (TAU / float(count)) + rng.randf_range(-0.08, 0.08)
		var dist := rng.randf_range(560.0, 740.0)
		var h := rng.randf_range(115.0, 260.0)
		var rad := rng.randf_range(110.0, 195.0)
		var pos := center + Vector3(cos(ang) * dist, h * 0.44 - 6.0, sin(ang) * dist)

		var peak := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = rad * 0.06
		cm.bottom_radius = rad
		cm.height = h
		cm.radial_segments = 6
		peak.mesh = cm
		peak.position = pos
		peak.rotation.y = rng.randf_range(0.0, TAU)
		peak.material_override = rock_mat
		peak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(peak)

		# Snow cap on tall peaks
		if h > 160.0:
			var cap := MeshInstance3D.new()
			var scm := CylinderMesh.new()
			scm.top_radius = rad * 0.04
			scm.bottom_radius = rad * 0.34
			scm.height = h * 0.32
			scm.radial_segments = 7
			cap.mesh = scm
			cap.position = pos + Vector3(0.0, h * 0.35, 0.0)
			cap.rotation.y = peak.rotation.y
			cap.material_override = snow_mat
			cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(cap)

	add_child(root)


func _build_trees(track: TrackBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var trunk_xforms: Array[Transform3D] = []
	var foliage_low_xforms: Array[Transform3D] = []
	var foliage_high_xforms: Array[Transform3D] = []

	var center := Vector3(160.0, 0.0, 0.0)
	for _i in 460:
		var ang := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(40.0, 490.0)
		var p := center + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
		# Keep road, shoulders, and pit area clear
		if track.distance_to_centerline(p) < 25.0:
			continue
		if p.x > -48.0 and p.x < 42.0 and p.z > -78.0 and p.z < 42.0:
			continue
		var s := rng.randf_range(0.8, 1.55)
		var yaw := rng.randf_range(0.0, TAU)
		var basis := Basis.IDENTITY.rotated(Vector3.UP, yaw).scaled(Vector3(s, s, s))
		trunk_xforms.append(Transform3D(basis, Vector3(p.x, 1.9 * s - 0.5, p.z)))
		foliage_low_xforms.append(Transform3D(basis, Vector3(p.x, 5.1 * s - 0.5, p.z)))
		foliage_high_xforms.append(Transform3D(basis, Vector3(p.x, 8.2 * s - 0.5, p.z)))

	if trunk_xforms.is_empty():
		return

	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.36, 0.24, 0.14)
	trunk_mat.roughness = 0.95

	var leaf_low_mat := StandardMaterial3D.new()
	leaf_low_mat.albedo_color = Color(0.14, 0.42, 0.2)
	leaf_low_mat.roughness = 0.88

	var leaf_high_mat := StandardMaterial3D.new()
	leaf_high_mat.albedo_color = Color(0.2, 0.52, 0.24)
	leaf_high_mat.roughness = 0.86

	_make_multimesh("TreeTrunks", _make_cyl(0.32, 0.48, 4.0, 6), trunk_mat, trunk_xforms)
	_make_multimesh("TreeCanopyLow", _make_cyl(0.45, 2.8, 4.6, 7), leaf_low_mat, foliage_low_xforms)
	_make_multimesh("TreeCanopyHigh", _make_cyl(0.12, 2.0, 4.0, 7), leaf_high_mat, foliage_high_xforms)


func _make_cyl(top_r: float, bot_r: float, h: float, segs: int) -> CylinderMesh:
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	return cm


func _make_multimesh(node_name: String, mesh: Mesh, mat: Material, xforms: Array[Transform3D]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
