class_name TrackBuilder
extends Node3D

## Procedural closed-loop 3D racing circuit builder.
## Generates asphalt road mesh, red/white curbs, grass shoulders, guardrails,
## matching static physics collision, start/finish gantry, chevron corner signs,
## and spatial helpers for off-road detection, laps, traffic lanes, and minimap.

@export var road_half_width: float = 9.0
@export var curb_width: float = 1.25
@export var shoulder_width: float = 7.0
@export var sample_spacing: float = 6.0

var curve: Curve3D
var total_length: float = 0.0
var samples: Array[Transform3D] = []     # basis -Z = forward, +X = right, +Y = up
var sample_distances: Array[float] = []
var minimap_points: PackedVector2Array = PackedVector2Array()

# Four clean lane offsets from centerline (right-hand = +X)
const LANE_OFFSETS: Array[float] = [-6.4, -2.2, 2.2, 6.4]


func build_track() -> void:
	for child in get_children():
		child.queue_free()
	samples.clear()
	sample_distances.clear()
	minimap_points.clear()

	_create_circuit_curve()
	_bake_samples()
	_build_road_mesh()
	_build_curbs_and_shoulders()
	_build_barriers_and_posts()
	_build_start_finish_gantry()
	_build_chevron_signs()
	_build_roadside_lamps()


func _create_circuit_curve() -> void:
	curve = Curve3D.new()
	curve.bake_interval = 2.0

	# Sweeping ~1.8 km closed-loop coastal/mountain grand prix circuit
	# Start/Finish straight is flat at X=0, heading along -Z through Z=0.
	var waypoints: Array[Vector3] = [
		Vector3(0.0, 0.0, 120.0),      # Entry to start straight
		Vector3(0.0, 0.0, 0.0),        # Start/Finish line
		Vector3(0.0, 0.0, -170.0),     # Fast straight
		Vector3(24.0, 1.5, -285.0),    # Slight right kink uphill
		Vector3(115.0, 4.5, -340.0),   # Turn 1 sweeping apex
		Vector3(235.0, 6.5, -305.0),   # Crest sweeper
		Vector3(315.0, 4.0, -210.0),   # Backstretch entry downhill
		Vector3(330.0, 1.5, -80.0),    # High-speed skyline run
		Vector3(295.0, 0.5, 45.0),     # Gentle S entry
		Vector3(345.0, 2.0, 165.0),    # Wide right-left chicane
		Vector3(285.0, 3.0, 275.0),    # South sweeper
		Vector3(165.0, 2.0, 315.0),    # Hairpin exit valley
		Vector3(55.0, 0.8, 250.0),     # Final sweeping corner
	]

	var n := waypoints.size()
	for i in n:
		var prev_p := waypoints[posmod(i - 1, n)]
		var cur_p := waypoints[i]
		var next_p := waypoints[posmod(i + 1, n)]
		var tangent := (next_p - prev_p).normalized()
		var prev_dist := cur_p.distance_to(prev_p)
		var next_dist := cur_p.distance_to(next_p)
		var handle_in := -tangent * (prev_dist * 0.34)
		var handle_out := tangent * (next_dist * 0.34)
		# Keep start/finish straight super straight
		if i == 0 or i == 1:
			handle_in = Vector3(0, 0, 40.0)
			handle_out = Vector3(0, 0, -40.0)
		curve.add_point(cur_p, handle_in, handle_out)

	# Close the loop smoothly by repeating point 0 with matching handles
	var first_in := curve.get_point_in(0)
	var first_out := curve.get_point_out(0)
	curve.add_point(waypoints[0], first_in, first_out)
	total_length = curve.get_baked_length()


func _bake_samples() -> void:
	var count := maxi(int(total_length / sample_spacing), 64)
	var step := total_length / float(count)
	for i in count:
		var d := float(i) * step
		var d_next := fposmod(d + 2.0, total_length)
		var pos := curve.sample_baked(d, true)
		var next_pos := curve.sample_baked(d_next, true)
		var fwd := (next_pos - pos).normalized()
		var right := fwd.cross(Vector3.UP).normalized()
		var up := right.cross(fwd).normalized()
		var basis := Basis(right, up, -fwd)
		samples.append(Transform3D(basis, pos))
		sample_distances.append(d)
		minimap_points.append(Vector2(pos.x, pos.z))


func _build_road_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_faces := PackedVector3Array()
	var n := samples.size()
	var uv_v := 0.0
	var tile_len := 18.0

	for i in n:
		var t0 := samples[i]
		var t1 := samples[(i + 1) % n]
		var seg_len := t0.origin.distance_to(t1.origin)
		var uv_v_next := uv_v + seg_len / tile_len

		var l0 := t0 * Vector3(-road_half_width, 0.0, 0.0)
		var r0 := t0 * Vector3(road_half_width, 0.0, 0.0)
		var l1 := t1 * Vector3(-road_half_width, 0.0, 0.0)
		var r1 := t1 * Vector3(road_half_width, 0.0, 0.0)
		var n0 := t0.basis.y
		var n1 := t1.basis.y

		# CW winding viewed from +Y gives front-face upward normal
		_add_tri(st, l0, l1, r1, Vector2(0.0, uv_v), Vector2(0.0, uv_v_next), Vector2(1.0, uv_v_next), n0, n1, n1)
		_add_tri(st, l0, r1, r0, Vector2(0.0, uv_v), Vector2(1.0, uv_v_next), Vector2(1.0, uv_v), n0, n1, n0)

		col_faces.append(l0)
		col_faces.append(l1)
		col_faces.append(r1)
		col_faces.append(l0)
		col_faces.append(r1)
		col_faces.append(r0)
		uv_v = uv_v_next

	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "RoadMesh"
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/textures/asphalt.png")
	mat.roughness = 0.78
	mat.metallic = 0.04
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

	# Exact matching road collision surface (layer 2 = track)
	var body := StaticBody3D.new()
	body.name = "RoadBody"
	body.collision_layer = 2
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(col_faces)
	shape.backface_collision = true
	col.shape = shape
	body.add_child(col)
	add_child(body)


func _build_curbs_and_shoulders() -> void:
	var curb_st := SurfaceTool.new()
	curb_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sh_st := SurfaceTool.new()
	sh_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sh_faces := PackedVector3Array()

	var n := samples.size()
	var uv_v := 0.0
	var inner_curb := road_half_width
	var outer_curb := road_half_width + curb_width
	var outer_sh := outer_curb + shoulder_width

	for i in n:
		var t0 := samples[i]
		var t1 := samples[(i + 1) % n]
		var seg_len := t0.origin.distance_to(t1.origin)
		var uv_next := uv_v + seg_len / 6.0

		for side: float in [-1.0, 1.0]:
			var ci0 := t0 * Vector3(side * inner_curb, 0.02, 0.0)
			var co0 := t0 * Vector3(side * outer_curb, 0.07, 0.0)
			var ci1 := t1 * Vector3(side * inner_curb, 0.02, 0.0)
			var co1 := t1 * Vector3(side * outer_curb, 0.07, 0.0)
			var so0 := t0 * Vector3(side * outer_sh, -0.18, 0.0)
			var so1 := t1 * Vector3(side * outer_sh, -0.18, 0.0)
			var n0 := t0.basis.y
			var n1 := t1.basis.y

			if side > 0.0:
				_add_tri(curb_st, ci0, ci1, co1, Vector2(0, uv_v), Vector2(0, uv_next), Vector2(1, uv_next), n0, n1, n1)
				_add_tri(curb_st, ci0, co1, co0, Vector2(0, uv_v), Vector2(1, uv_next), Vector2(1, uv_v), n0, n1, n0)
				_add_tri(sh_st, co0, co1, so1, Vector2(0, uv_v * 0.4), Vector2(0, uv_next * 0.4), Vector2(1, uv_next * 0.4), n0, n1, n1)
				_add_tri(sh_st, co0, so1, so0, Vector2(0, uv_v * 0.4), Vector2(1, uv_next * 0.4), Vector2(1, uv_v * 0.4), n0, n1, n0)
				sh_faces.append_array([co0, co1, so1, co0, so1, so0])
			else:
				_add_tri(curb_st, co0, co1, ci1, Vector2(0, uv_v), Vector2(0, uv_next), Vector2(1, uv_next), n0, n1, n1)
				_add_tri(curb_st, co0, ci1, ci0, Vector2(0, uv_v), Vector2(1, uv_next), Vector2(1, uv_v), n0, n1, n0)
				_add_tri(sh_st, so0, so1, co1, Vector2(0, uv_v * 0.4), Vector2(0, uv_next * 0.4), Vector2(1, uv_next * 0.4), n0, n1, n1)
				_add_tri(sh_st, so0, co1, co0, Vector2(0, uv_v * 0.4), Vector2(1, uv_next * 0.4), Vector2(1, uv_v * 0.4), n0, n1, n0)
				sh_faces.append_array([so0, so1, co1, so0, co1, co0])
		uv_v = uv_next

	var curb_mi := MeshInstance3D.new()
	curb_mi.name = "CurbsMesh"
	curb_mi.mesh = curb_st.commit()
	var curb_mat := StandardMaterial3D.new()
	curb_mat.albedo_texture = load("res://assets/textures/curb.png")
	curb_mat.roughness = 0.65
	curb_mi.material_override = curb_mat
	curb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(curb_mi)

	var sh_mi := MeshInstance3D.new()
	sh_mi.name = "ShoulderMesh"
	sh_mi.mesh = sh_st.commit()
	var sh_mat := StandardMaterial3D.new()
	sh_mat.albedo_texture = load("res://assets/textures/grass.png")
	sh_mat.roughness = 0.92
	sh_mi.material_override = sh_mat
	sh_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sh_mi)

	# Shoulder physics collision so off-road driving stays solidly supported
	var sh_body := StaticBody3D.new()
	sh_body.name = "ShoulderBody"
	sh_body.collision_layer = 2
	sh_body.collision_mask = 0
	var sh_col := CollisionShape3D.new()
	var sh_shape := ConcavePolygonShape3D.new()
	sh_shape.set_faces(sh_faces)
	sh_shape.backface_collision = true
	sh_col.shape = sh_shape
	sh_body.add_child(sh_col)
	add_child(sh_body)


func _build_barriers_and_posts() -> void:
	var rail_st := SurfaceTool.new()
	rail_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wall_faces := PackedVector3Array()

	var n := samples.size()
	var barrier_x := road_half_width + curb_width + 1.9
	var rail_bot := 0.35
	var rail_top := 1.02
	var col_top := 2.4

	for i in n:
		var t0 := samples[i]
		var t1 := samples[(i + 1) % n]
		for side: float in [-1.0, 1.0]:
			var bx := side * barrier_x
			var nrm := t0.basis.x * (-side)
			var nrm1 := t1.basis.x * (-side)

			var b0 := t0 * Vector3(bx, rail_bot, 0.0)
			var top0 := t0 * Vector3(bx, rail_top, 0.0)
			var b1 := t1 * Vector3(bx, rail_bot, 0.0)
			var top1 := t1 * Vector3(bx, rail_top, 0.0)

			_add_tri(rail_st, b0, top0, top1, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), nrm, nrm, nrm1)
			_add_tri(rail_st, b0, top1, b1, Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), nrm, nrm1, nrm1)

			var cb0 := t0 * Vector3(bx, -0.5, 0.0)
			var ct0 := t0 * Vector3(bx, col_top, 0.0)
			var cb1 := t1 * Vector3(bx, -0.5, 0.0)
			var ct1 := t1 * Vector3(bx, col_top, 0.0)
			wall_faces.append_array([cb0, ct0, ct1, cb0, ct1, cb1])

	var rail_mi := MeshInstance3D.new()
	rail_mi.name = "GuardrailsMesh"
	rail_mi.mesh = rail_st.commit()
	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color(0.76, 0.8, 0.85)
	rail_mat.metallic = 0.72
	rail_mat.roughness = 0.36
	rail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rail_mi.material_override = rail_mat
	add_child(rail_mi)

	# Solid barrier collision walls (layer 3 = barriers)
	var body := StaticBody3D.new()
	body.name = "BarrierBody"
	body.collision_layer = 4
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(wall_faces)
	shape.backface_collision = true
	col.shape = shape
	body.add_child(col)
	add_child(body)

	# MultiMesh guardrail posts for crisp detail & low mobile draw calls
	var post_transforms: Array[Transform3D] = []
	for i in range(0, n, 2):
		var t := samples[i]
		for side: float in [-1.0, 1.0]:
			var pos := t * Vector3(side * (barrier_x + side * 0.08), 0.45, 0.0)
			post_transforms.append(Transform3D(t.basis, pos))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var pm := BoxMesh.new()
	pm.size = Vector3(0.18, 1.15, 0.18)
	mm.mesh = pm
	mm.instance_count = post_transforms.size()
	for i in post_transforms.size():
		mm.set_instance_transform(i, post_transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "GuardrailPosts"
	mmi.multimesh = mm
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.28, 0.32, 0.38)
	post_mat.roughness = 0.7
	mmi.material_override = post_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _build_start_finish_gantry() -> void:
	var root := Node3D.new()
	root.name = "StartFinishGantry"
	var span := road_half_width + curb_width + 2.4

	var pillar_mat := StandardMaterial3D.new()
	pillar_mat.albedo_color = Color(0.12, 0.15, 0.2)
	pillar_mat.metallic = 0.65
	pillar_mat.roughness = 0.35

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(0.05, 0.9, 1.0)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(0.05, 0.9, 1.0)
	glow_mat.emission_energy_multiplier = 2.8

	var banner_mat := StandardMaterial3D.new()
	banner_mat.albedo_texture = load("res://assets/textures/finish_banner.png")
	banner_mat.roughness = 0.45
	banner_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for side: float in [-1.0, 1.0]:
		var p := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.4, 9.2, 1.8)
		p.mesh = bm
		p.position = Vector3(side * span, 4.6, 0.0)
		p.material_override = pillar_mat
		root.add_child(p)

		var strip := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.18, 7.6, 1.86)
		strip.mesh = sm
		strip.position = Vector3(side * (span - side * 0.72), 4.2, 0.0)
		strip.material_override = glow_mat
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(strip)

	# Overhead checkered arch beam
	var beam := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(span * 2.0 + 1.8, 2.3, 1.4)
	beam.mesh = bmesh
	beam.position = Vector3(0.0, 8.2, 0.0)
	beam.material_override = banner_mat
	root.add_child(beam)

	# Checkered painted start line strip across asphalt
	var line := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(road_half_width * 2.0, 0.03, 2.8)
	line.mesh = lm
	line.position = Vector3(0.0, 0.025, 0.0)
	line.material_override = banner_mat
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(line)

	# 5 start light pods under beam
	var light_mat := StandardMaterial3D.new()
	light_mat.albedo_color = Color(0.95, 0.16, 0.12)
	light_mat.emission_enabled = true
	light_mat.emission = Color(1.0, 0.2, 0.12)
	light_mat.emission_energy_multiplier = 2.6
	for lx: float in [-4.0, -2.0, 0.0, 2.0, 4.0]:
		var pod := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.28
		sm.height = 0.56
		pod.mesh = sm
		pod.position = Vector3(lx, 6.75, 0.72)
		pod.material_override = light_mat
		pod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(pod)

	add_child(root)


func _build_chevron_signs() -> void:
	var n := samples.size()
	var sign_transforms: Array[Transform3D] = []
	var barrier_x := road_half_width + curb_width + 2.35

	for i in range(0, n, 3):
		var t_prev := samples[posmod(i - 2, n)]
		var t_cur := samples[i]
		var t_next := samples[(i + 2) % n]
		var f0 := -t_prev.basis.z
		var f1 := -t_next.basis.z
		var turn_cross := f0.cross(f1).y
		if absf(turn_cross) > 0.16:
			# Place chevrons on the OUTER side of the turn
			var outer_side := -1.0 if turn_cross > 0.0 else 1.0
			var pos := t_cur * Vector3(outer_side * barrier_x, 1.55, 0.0)
			var b := t_cur.basis
			if outer_side < 0.0:
				b = b.rotated(Vector3.UP, PI)
			sign_transforms.append(Transform3D(b, pos))

	if sign_transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.18, 1.15, 2.2)
	mm.mesh = bm
	mm.instance_count = sign_transforms.size()
	for i in sign_transforms.size():
		mm.set_instance_transform(i, sign_transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "ChevronSigns"
	mmi.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/textures/chevron_sign.png")
	mat.roughness = 0.35
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _build_roadside_lamps() -> void:
	var n := samples.size()
	var pole_xforms: Array[Transform3D] = []
	var bulb_xforms: Array[Transform3D] = []
	var lamp_x := road_half_width + curb_width + 3.2

	for i in range(0, n, 8):
		var t := samples[i]
		var side := -1.0 if (i / 8) % 2 == 0 else 1.0
		var pos := t * Vector3(side * lamp_x, 3.6, 0.0)
		pole_xforms.append(Transform3D(t.basis, pos))
		var bpos := t * Vector3(side * (lamp_x - 1.1), 7.1, 0.0)
		bulb_xforms.append(Transform3D(t.basis, bpos))

	if pole_xforms.is_empty():
		return
	var pmm := MultiMesh.new()
	pmm.transform_format = MultiMesh.TRANSFORM_3D
	var pmesh := CylinderMesh.new()
	pmesh.top_radius = 0.09
	pmesh.bottom_radius = 0.14
	pmesh.height = 7.2
	pmesh.radial_segments = 6
	pmm.mesh = pmesh
	pmm.instance_count = pole_xforms.size()
	for i in pole_xforms.size():
		pmm.set_instance_transform(i, pole_xforms[i])
	var pmmi := MultiMeshInstance3D.new()
	pmmi.name = "LampPoles"
	pmmi.multimesh = pmm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.22, 0.26, 0.32)
	pmat.metallic = 0.7
	pmat.roughness = 0.4
	pmmi.material_override = pmat
	pmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pmmi)

	var bmm := MultiMesh.new()
	bmm.transform_format = MultiMesh.TRANSFORM_3D
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(2.2, 0.18, 0.45)
	bmm.mesh = bmesh
	bmm.instance_count = bulb_xforms.size()
	for i in bulb_xforms.size():
		bmm.set_instance_transform(i, bulb_xforms[i])
	var bmmi := MultiMeshInstance3D.new()
	bmmi.name = "LampHeads"
	bmmi.multimesh = bmm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.94, 0.8)
	bmat.emission_enabled = true
	bmat.emission = Color(1.0, 0.92, 0.72)
	bmat.emission_energy_multiplier = 2.0
	bmmi.material_override = bmat
	bmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bmmi)


func get_sample_at_distance(dist: float) -> Transform3D:
	if samples.is_empty():
		return Transform3D.IDENTITY
	var wrapped := fposmod(dist, total_length)
	var idx := clampi(int((wrapped / total_length) * samples.size()), 0, samples.size() - 1)
	var next_idx := (idx + 1) % samples.size()
	var step := total_length / float(samples.size())
	var frac := fposmod(wrapped, step) / maxf(step, 0.001)
	var a := samples[idx]
	var b := samples[next_idx]
	return Transform3D(a.basis.slerp(b.basis, frac), a.origin.lerp(b.origin, frac))


func get_spawn_transform(offset_behind_start: float = 16.0, lane_x: float = 2.2) -> Transform3D:
	# Sample at positive Z approaching Z=0 along -Z
	var pos := Vector3(lane_x, 0.35, offset_behind_start)
	return Transform3D(Basis.IDENTITY, pos)


func get_closest_sample_index(world_pos: Vector3) -> int:
	if samples.is_empty():
		return 0
	var best_idx := 0
	var best_d2 := INF
	for i in samples.size():
		var p := samples[i].origin
		var dx := world_pos.x - p.x
		var dz := world_pos.z - p.z
		var d2 := dx * dx + dz * dz
		if d2 < best_d2:
			best_d2 = d2
			best_idx = i
	return best_idx


func distance_to_centerline(world_pos: Vector3) -> float:
	if samples.is_empty():
		return 0.0
	var idx := get_closest_sample_index(world_pos)
	var p := samples[idx].origin
	return Vector2(world_pos.x - p.x, world_pos.z - p.z).length()


func get_progress_ratio(world_pos: Vector3) -> float:
	if samples.is_empty() or total_length <= 0.0:
		return 0.0
	var idx := get_closest_sample_index(world_pos)
	return sample_distances[idx] / total_length


func get_start_line_progress() -> float:
	return get_progress_ratio(Vector3.ZERO)


func _add_tri(
	st: SurfaceTool,
	v0: Vector3, v1: Vector3, v2: Vector3,
	uv0: Vector2, uv1: Vector2, uv2: Vector2,
	n0: Vector3, n1: Vector3, n2: Vector3
) -> void:
	st.set_normal(n0)
	st.set_uv(uv0)
	st.add_vertex(v0)
	st.set_normal(n1)
	st.set_uv(uv1)
	st.add_vertex(v1)
	st.set_normal(n2)
	st.set_uv(uv2)
	st.add_vertex(v2)
