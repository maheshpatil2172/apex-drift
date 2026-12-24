class_name TouchControls
extends Control

## True multi-touch mobile racing controls supporting simultaneous steering,
## gas, brake/reverse, and nitro boost (plus desktop mouse testing!).

var target_car: CarController = null

# Rects recomputed whenever viewport size changes
var _rect_left: Rect2
var _rect_right: Rect2
var _rect_gas: Rect2
var _rect_brake: Rect2
var _rect_nitro: Rect2

# Active touch/mouse pointer tracking: pointer_id -> zone_name
var _active_pointers: Dictionary[int, String] = {}
var _left_held: bool = false
var _right_held: bool = false
var _gas_held: bool = false
var _brake_held: bool = false
var _nitro_held: bool = false
var _show_controls: bool = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apply_visibility()
	if not GameState.settings_changed.is_connected(_apply_visibility):
		GameState.settings_changed.connect(_apply_visibility)
	_recompute_rects()


func _apply_visibility() -> void:
	_show_controls = bool(SaveManager.get_setting("show_touch_controls", true))
	visible = _show_controls
	if not _show_controls:
		_clear_inputs()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_recompute_rects()


func _recompute_rects() -> void:
	var w := size.x
	var h := size.y
	if w < 100.0 or h < 100.0:
		return
	var margin_x := clampf(w * 0.032, 20.0, 56.0)
	var margin_b := clampf(h * 0.045, 18.0, 42.0)
	var steer_w := clampf(w * 0.095, 86.0, 130.0)
	var steer_h := clampf(h * 0.145, 80.0, 114.0)
	var gap := 16.0

	# Bottom-left steering pads
	_rect_left = Rect2(margin_x, h - margin_b - steer_h, steer_w, steer_h)
	_rect_right = Rect2(margin_x + steer_w + gap, h - margin_b - steer_h, steer_w, steer_h)

	# Bottom-right gas & brake pedals + nitro button stacked above
	var gas_w := clampf(w * 0.092, 84.0, 124.0)
	var gas_h := clampf(h * 0.22, 118.0, 168.0)
	var brake_w := clampf(w * 0.088, 78.0, 118.0)
	var brake_h := clampf(h * 0.155, 88.0, 122.0)

	_rect_gas = Rect2(w - margin_x - gas_w, h - margin_b - gas_h, gas_w, gas_h)
	_rect_brake = Rect2(_rect_gas.position.x - gap - brake_w, h - margin_b - brake_h, brake_w, brake_h)

	var nitro_s := clampf(h * 0.125, 76.0, 100.0)
	_rect_nitro = Rect2(
		_rect_gas.position.x + (_rect_gas.size.x - nitro_s) * 0.5,
		_rect_gas.position.y - nitro_s - 14.0,
		nitro_s,
		nitro_s
	)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible or target_car == null or get_tree().paused:
		return
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		if te.pressed:
			var z := _hit_test(te.position)
			if z != "":
				_active_pointers[te.index] = z
				_sync_car_inputs()
		else:
			if _active_pointers.erase(te.index):
				_sync_car_inputs()
	elif event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if _active_pointers.has(de.index):
			var z := _hit_test(de.position)
			_active_pointers[de.index] = z
			_sync_car_inputs()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var z := _hit_test(mb.position)
				if z != "":
					_active_pointers[-1] = z
					_sync_car_inputs()
			else:
				if _active_pointers.erase(-1):
					_sync_car_inputs()
	elif event is InputEventMouseMotion:
		if _active_pointers.has(-1):
			var mm := event as InputEventMouseMotion
			var z := _hit_test(mm.position)
			_active_pointers[-1] = z
			_sync_car_inputs()


func _hit_test(pos: Vector2) -> String:
	if _rect_left.grow(10.0).has_point(pos):
		return "left"
	if _rect_right.grow(10.0).has_point(pos):
		return "right"
	if _rect_gas.grow(10.0).has_point(pos):
		return "gas"
	if _rect_brake.grow(10.0).has_point(pos):
		return "brake"
	if _rect_nitro.grow(10.0).has_point(pos):
		return "nitro"
	return ""


func _sync_car_inputs() -> void:
	_left_held = false
	_right_held = false
	_gas_held = false
	_brake_held = false
	_nitro_held = false
	for zone: String in _active_pointers.values():
		match zone:
			"left": _left_held = true
			"right": _right_held = true
			"gas": _gas_held = true
			"brake": _brake_held = true
			"nitro": _nitro_held = true

	if target_car != null and is_instance_valid(target_car):
		var steer := 0.0
		if _left_held: steer += 1.0
		if _right_held: steer -= 1.0
		target_car.touch_steer = steer
		target_car.touch_throttle = 1.0 if _gas_held else 0.0
		target_car.touch_brake = 1.0 if _brake_held else 0.0
		target_car.touch_nitro = _nitro_held
	queue_redraw()


func _clear_inputs() -> void:
	_active_pointers.clear()
	_sync_car_inputs()


func _draw() -> void:
	var font := get_theme_default_font()
	_draw_pad(_rect_left, "◀", "LEFT", _left_held, Color(0.0, 0.88, 1.0))
	_draw_pad(_rect_right, "▶", "RIGHT", _right_held, Color(0.0, 0.88, 1.0))
	_draw_pad(_rect_brake, "■", "BRAKE / R", _brake_held, Color(1.0, 0.28, 0.28))
	_draw_pad(_rect_gas, "▲", "GAS", _gas_held, Color(0.18, 0.9, 0.56))

	# Circular Nitro Boost Button
	var nc := _rect_nitro.get_center()
	var nr := _rect_nitro.size.x * 0.48
	var nitro_ready := true
	if target_car != null and is_instance_valid(target_car):
		nitro_ready = target_car.nitro > 5.0
	var base_col := Color(0.0, 0.62, 0.88, 0.82) if nitro_ready else Color(0.2, 0.25, 0.3, 0.45)
	if _nitro_held and nitro_ready:
		base_col = Color(0.15, 0.94, 1.0, 0.95)
	draw_circle(nc, nr, base_col)
	draw_arc(nc, nr, 0.0, TAU, 36, Color(0.85, 0.98, 1.0, 0.85) if nitro_ready else Color(0.4, 0.45, 0.5), 3.0, true)
	draw_string(font, Vector2(_rect_nitro.position.x, nc.y + 6.0), "NOS", HORIZONTAL_ALIGNMENT_CENTER, _rect_nitro.size.x, 20, Color.WHITE)


func _draw_pad(r: Rect2, glyph: String, label: String, active: bool, accent: Color) -> void:
	var bg := accent.darkened(0.15) if active else Color(0.06, 0.1, 0.16, 0.62)
	bg.a = 0.88 if active else 0.56
	var brd := Color.WHITE if active else Color(accent.r, accent.g, accent.b, 0.68)
	draw_rect(r, bg, true)
	draw_rect(r, brd, false, 2.5 if active else 1.8)
	var font := get_theme_default_font()
	var cy := r.position.y + r.size.y * 0.5
	draw_string(font, Vector2(r.position.x, cy + 4.0), glyph, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 30, Color.WHITE)
	draw_string(font, Vector2(r.position.x, r.end.y - 12.0), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, Color(0.88, 0.94, 1.0, 0.9))
