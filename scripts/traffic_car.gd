class_name TrafficCar
extends AnimatableBody3D

## Lightweight AI traffic vehicle cruising smoothly along the TrackBuilder spline.

const TRAFFIC_COLORS: Array[Color] = [
	Color(0.86, 0.88, 0.92),
	Color(0.16, 0.34, 0.68),
	Color(0.68, 0.16, 0.18),
	Color(0.24, 0.28, 0.34),
	Color(0.92, 0.68, 0.14),
	Color(0.18, 0.56, 0.44),
]

var track: TrackBuilder
var track_distance: float = 0.0
var lane_offset: float = 2.2
var speed: float = 18.0
var direction_sign: float = 1.0
var near_miss_awarded: bool = false

var _body_mesh: MeshInstance3D


func _ready() -> void:
	add_to_group("traffic")
	sync_to_physics = false
	_build_visual(randi() % TRAFFIC_COLORS.size(), randi() % 3)


func configure(
	p_track: TrackBuilder,
	start_dist: float,
	p_lane_offset: float,
	p_speed: float,
	p_dir_sign: float = 1.0
) -> void:
	track = p_track
	track_distance = start_dist
	lane_offset = p_lane_offset
	speed = p_speed
	direction_sign = p_dir_sign
	near_miss_awarded = false
	_place_on_track()


func _build_visual(color_idx: int, vehicle_type: int) -> void:
	for c in get_children():
		if c.name == "VisualRoot":
			c.queue_free()
	var vr := Node3D.new()
	vr.name = "VisualRoot"
	add_child(vr)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = TRAFFIC_COLORS[posmod(color_idx, TRAFFIC_COLORS.size())]
	body_mat.metallic = 0.45
	body_mat.roughness = 0.32

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.06, 0.1, 0.16)
	glass_mat.metallic = 0.85
	glass_mat.roughness = 0.1

	var wheel_mat := StandardMaterial3D.new()
	wheel_mat.albedo_color = Color(0.08, 0.08, 0.09)
	wheel_mat.roughness = 0.9

	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = Color(0.95, 0.14, 0.1)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(1.0, 0.15, 0.1)
	tail_mat.emission_energy_multiplier = 2.0

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(1.0, 0.96, 0.85)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.95, 0.82)
	head_mat.emission_energy_multiplier = 2.0

	var len_z := 4.4 if vehicle_type == 0 else (5.0 if vehicle_type == 1 else 4.2)
	var wid_x := 1.92 if vehicle_type != 1 else 2.08
	var cab_h := 0.56 if vehicle_type == 0 else (0.98 if vehicle_type == 1 else 0.42)
	var cab_len := len_z * (0.5 if vehicle_type == 0 else (0.78 if vehicle_type == 1 else 0.44))

	_body_mesh = _box(vr, Vector3(wid_x, 0.62, len_z), Vector3(0, 0.56, 0), body_mat)
	_box(vr, Vector3(wid_x * 0.84, cab_h, cab_len), Vector3(0, 0.87 + cab_h * 0.42, 0.2), glass_mat)
	_box(vr, Vector3(wid_x * 0.8, 0.1, cab_len * 0.88), Vector3(0, 0.88 + cab_h * 0.9, 0.2), body_mat)

	for side: float in [-1.0, 1.0]:
		_box(vr, Vector3(0.4, 0.14, 0.08), Vector3(side * wid_x * 0.3, 0.62, -len_z * 0.5), head_mat)
		_box(vr, Vector3(0.44, 0.14, 0.08), Vector3(side * wid_x * 0.3, 0.64, len_z * 0.5), tail_mat)
		for zf: float in [-len_z * 0.32, len_z * 0.32]:
			var w := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.34
			cm.bottom_radius = 0.34
			cm.height = 0.24
			cm.radial_segments = 10
			w.mesh = cm
			w.position = Vector3(side * wid_x * 0.48, 0.34, zf)
			w.rotation_degrees.z = 90.0
			w.material_override = wheel_mat
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			vr.add_child(w)


func _physics_process(delta: float) -> void:
	if track == null or track.total_length <= 0.0:
		return
	track_distance = fposmod(track_distance + speed * direction_sign * delta, track.total_length)
	_place_on_track()


func _place_on_track() -> void:
	if track == null or track.total_length <= 0.0:
		return
	var t := track.get_sample_at_distance(track_distance)
	var pos := t * Vector3(lane_offset, 0.02, 0.0)
	var b := t.basis
	if direction_sign < 0.0:
		b = b.rotated(Vector3.UP, PI)
	global_transform = Transform3D(b, pos)


func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi
