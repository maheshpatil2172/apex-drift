extends SceneTree

## Comprehensive headless test suite for Apex Drift (car physics, steering, reverse,
## nitro, track spline, collisions, traffic, all 3 modes, save atomicity, scenes).
## Uses dynamic load() inside methods so Godot registers autoloads before dependent scripts compile.

var passed := 0
var failed := 0


func _initialize() -> void:
	await process_frame
	for t: String in [
		"test_catalog_and_save_atomic",
		"test_track_geometry_and_helpers",
		"test_car_physics_accel_steer_brake_reverse_nitro",
		"test_race_world_all_modes_and_camera",
		"test_main_menu_and_garage_scenes",
	]:
		var ok: Variant = await call(t)
		if ok != true:
			failed += 1
			push_error("FAIL %s: aborted or returned false" % t)
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func assert_true(cond: bool, label: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s" % label)


func assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s: expected %s, got %s" % [label, str(expected), str(actual)])


func test_catalog_and_save_atomic() -> bool:
	var cat: Variant = load("res://data/car_catalog.gd")
	assert_eq(cat.CARS.size(), 3, "three cars defined")
	assert_eq(cat.PAINTS.size(), 6, "six paints defined")

	var sm: Node = root.get_node("SaveManager")
	var test_path := "user://test_apex_save.json"
	var first := {"version": 1, "selected_car": "vortex_gt", "val": 11}
	var second := {"version": 1, "selected_car": "apex_rs", "val": 42}
	assert_eq(sm.call("save_atomic", test_path, first), OK, "atomic save 1 OK")
	assert_eq(sm.call("save_atomic", test_path, second), OK, "atomic save 2 OK")
	var loaded: Dictionary = sm.call("_load_file", test_path)
	assert_eq(String(loaded.get("selected_car", "")), "apex_rs", "latest atomic save loads")
	# Simulate truncated primary and verify .bak fallback
	var f := FileAccess.open(test_path, FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"broken")
	f.close()
	var fallback: Dictionary = sm.call("_load_file", test_path)
	assert_eq(String(fallback.get("selected_car", "")), "vortex_gt", "bak fallback works after corruption")
	for p: String in [test_path, test_path + ".bak", test_path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	return true


func test_track_geometry_and_helpers() -> bool:
	var tb_script: Script = load("res://scripts/track_builder.gd")
	var tb: Node3D = tb_script.new()
	root.add_child(tb)
	tb.call("build_track")
	await physics_frame
	var total_len: float = float(tb.get("total_length"))
	assert_true(total_len > 1000.0, "circuit length > 1 km (got %.1f m)" % total_len)
	assert_true((tb.get("samples") as Array).size() > 120, "circuit has rich sample resolution")
	assert_true((tb.get("minimap_points") as PackedVector2Array).size() == (tb.get("samples") as Array).size(), "minimap points match samples")
	var center_dist: float = float(tb.call("distance_to_centerline", Vector3(0, 0, 0)))
	assert_true(center_dist < 4.0, "start line near centerline (%.2f)" % center_dist)
	var off_dist: float = float(tb.call("distance_to_centerline", Vector3(25.0, 0, 0)))
	assert_true(off_dist > 15.0, "off-track point properly detected")
	tb.queue_free()
	await process_frame
	return true


func test_car_physics_accel_steer_brake_reverse_nitro() -> bool:
	var tb_script: Script = load("res://scripts/track_builder.gd")
	var tb: Node3D = tb_script.new()
	root.add_child(tb)
	tb.call("build_track")
	var car_scene: PackedScene = load("res://scenes/car.tscn")
	var car: CharacterBody3D = car_scene.instantiate()
	root.add_child(car)
	car.set("track_builder", tb)
	car.call("reset_state", tb.call("get_spawn_transform", 14.0, 0.0))
	car.set("controls_enabled", true)
	await physics_frame
	await physics_frame

	# 1. Acceleration forward
	car.set("touch_throttle", 1.0)
	car.set("touch_brake", 0.0)
	car.set("touch_steer", 0.0)
	car.set("touch_nitro", false)
	for _i in 90:
		await physics_frame
	var spd_after_accel: float = float(car.get("forward_speed"))
	assert_true(spd_after_accel > 22.0, "car accelerates cleanly (%.1f m/s)" % spd_after_accel)
	assert_true(float(car.get("distance_traveled")) > 10.0, "distance counter increases (%.1f m)" % float(car.get("distance_traveled")))
	assert_true(car.global_position.z < 5.0, "car drives forward along -Z (z=%.1f)" % car.global_position.z)

	# 2. Nitro boost pushes speed higher and consumes nitro
	var nitro_before: float = float(car.get("nitro"))
	car.set("touch_nitro", true)
	for _i in 45:
		await physics_frame
	assert_true(float(car.get("nitro")) < nitro_before, "nitro drains while boosting")
	assert_true(float(car.get("forward_speed")) > spd_after_accel, "nitro boosts forward speed")
	car.set("touch_nitro", false)

	# 3. Steering rotates car heading
	var yaw_before: float = car.rotation.y
	car.set("touch_steer", 1.0)
	for _i in 25:
		await physics_frame
	assert_true(car.rotation.y > yaw_before + 0.15, "left steering rotates car left")
	car.set("touch_steer", 0.0)

	# 4. Braking slows car to 0 then engages Reverse
	car.set("touch_throttle", 0.0)
	car.set("touch_brake", 1.0)
	for _i in 150:
		await physics_frame
	assert_true(float(car.get("forward_speed")) < -1.0, "brake transitions smoothly into reverse (%.1f m/s)" % float(car.get("forward_speed")))
	assert_eq(String(car.call("get_gear_text")), "R", "gear indicator reads R while reversing")

	car.queue_free()
	tb.queue_free()
	await process_frame
	return true


func test_race_world_all_modes_and_camera() -> bool:
	var gs: Node = root.get_node("GameState")
	var rw_scene: PackedScene = load("res://scenes/race_world.tscn")

	# Test Free Drive
	gs.call("set_mode", 0)
	var rw: Node3D = rw_scene.instantiate()
	root.add_child(rw)
	for _i in 5:
		await physics_frame
	var tm: Node = rw.get("traffic_manager")
	var pcar: Node = rw.get("player_car")
	var ccam: Node = rw.get("chase_cam")
	assert_eq((tm.get("cars") as Array).size(), 8, "Free Drive spawns 8 traffic cars")
	assert_true(bool(pcar.get("controls_enabled")), "Free Drive starts immediately without blocking")
	var sm: Node = root.get_node("SaveManager")
	var prev_cam: int = int(sm.call("get_setting", "default_camera", 0))
	var cam0: String = String(ccam.call("get_view_name"))
	var cam1: String = String(ccam.call("cycle_view"))
	assert_true(cam0 != cam1, "camera switch cycles views")
	sm.call("set_setting", "default_camera", prev_cam)
	sm.call("save_data")
	rw.queue_free()
	await process_frame

	# Test Traffic Racing
	gs.call("set_mode", 2)
	rw = rw_scene.instantiate()
	root.add_child(rw)
	for _i in 5:
		await physics_frame
	tm = rw.get("traffic_manager")
	assert_eq((tm.get("cars") as Array).size(), 18, "Traffic Racing spawns 18 traffic cars")
	rw.queue_free()
	await process_frame

	# Test Time Trial
	gs.call("set_mode", 1)
	rw = rw_scene.instantiate()
	root.add_child(rw)
	for _i in 5:
		await physics_frame
	tm = rw.get("traffic_manager")
	assert_eq((tm.get("cars") as Array).size(), 0, "Time Trial has clean track (0 traffic)")
	rw.queue_free()
	await process_frame
	return true


func test_main_menu_and_garage_scenes() -> bool:
	var mm: Node = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(mm)
	await process_frame
	await process_frame
	assert_true(mm.get_node_or_null("ShowroomTurntable") != null, "Main menu mounts 3D turntable")
	assert_true(root.gui_get_focus_owner() != null, "Main menu gives initial focus")
	mm.queue_free()
	await process_frame

	var gar: Node = load("res://scenes/garage.tscn").instantiate()
	root.add_child(gar)
	await process_frame
	await process_frame
	assert_true(gar.get_node_or_null("ShowroomTurntable") != null, "Garage mounts 3D turntable")
	assert_true(root.gui_get_focus_owner() != null, "Garage gives initial focus")
	gar.queue_free()
	await process_frame
	return true
