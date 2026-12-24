extends SceneTree

## Multi-resolution responsive UI layout & focus verification (16:9, 21:9, 4:3).

const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1680, 720),
	Vector2i(1024, 768),
]


func _initialize() -> void:
	var failed := 0
	for sc_path: String in ["res://scenes/main_menu.tscn", "res://scenes/garage.tscn"]:
		for sz: Vector2i in SIZES:
			var vp := SubViewport.new()
			vp.size = sz
			root.add_child(vp)
			var inst: Node = load(sc_path).instantiate()
			vp.add_child(inst)
			await process_frame
			await process_frame
			var screen := Rect2(Vector2.ZERO, Vector2(sz))
			var ui_root := inst.get_node_or_null("UILayer/Root") as Control
			if ui_root == null:
				failed += 1
				push_error("Missing UILayer/Root in %s" % sc_path)
			else:
				for node in ui_root.find_children("*", "Control", true, false):
					var c := node as Control
					if c.is_visible_in_tree() and c.size.x > 0 and c.size.y > 0:
						if not screen.grow(2.0).encloses(c.get_global_rect()):
							failed += 1
							push_error("%s -> %s off-screen at %s: %s" % [sc_path, c.name, sz, c.get_global_rect()])
				if vp.gui_get_focus_owner() == null:
					failed += 1
					push_error("%s has no initial focus at %s" % [sc_path, sz])
			vp.free()

	# Also test SettingsMenu, PauseMenu, ResultsMenu overlays
	for sz: Vector2i in [Vector2i(1280, 720), Vector2i(1680, 720)]:
		for ov_path: String in ["res://scenes/ui/settings_menu.tscn", "res://scenes/ui/pause_menu.tscn"]:
			var vp := SubViewport.new()
			vp.size = sz
			root.add_child(vp)
			var ov: Control = load(ov_path).instantiate()
			vp.add_child(ov)
			await process_frame
			await process_frame
			if vp.gui_get_focus_owner() == null:
				failed += 1
				push_error("%s has no initial focus at %s" % [ov_path, sz])
			vp.free()

	print("UI Layout Results: %d failed" % failed)
	quit(1 if failed > 0 else 0)
