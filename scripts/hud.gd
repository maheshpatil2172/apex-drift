class_name RaceHUD
extends Control

## Event-driven mobile racing HUD with safe-area insets, radial speedometer,
## nitro bar, minimap, lap/distance/timer/score cards, camera/pause/restart buttons,
## countdown overlay, near-miss toast, and multi-touch control overlay.

signal pause_pressed
signal restart_pressed
signal camera_pressed

var _safe_margin: MarginContainer
var _timer_lbl: Label
var _lap_lbl: Label
var _dist_lbl: Label
var _score_lbl: Label
var _mode_lbl: Label
var _cam_btn: Button
var _nitro_bar: ProgressBar
var _gauge: SpeedometerGauge
var _minimap: MinimapView
var _countdown_lbl: Label
var _toast_lbl: Label
var _touch_controls: TouchControls
var _toast_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = RaceTheme.build_theme()
	_build_ui()
	if OS.has_feature("mobile"):
		get_viewport().size_changed.connect(_apply_safe_area)
		_apply_safe_area.call_deferred()


func _build_ui() -> void:
	# Multi-touch controls sit behind top corner buttons so top HUD clicks never clash
	_touch_controls = TouchControls.new()
	_touch_controls.name = "TouchControls"
	add_child(_touch_controls)

	_safe_margin = MarginContainer.new()
	_safe_margin.name = "SafeMargin"
	_safe_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe_margin.add_theme_constant_override("margin_left", 18)
	_safe_margin.add_theme_constant_override("margin_top", 14)
	_safe_margin.add_theme_constant_override("margin_right", 18)
	_safe_margin.add_theme_constant_override("margin_bottom", 14)
	add_child(_safe_margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_safe_margin.add_child(root_vbox)

	# --- TOP BAR: Left Telemetry Cards | Center Mode/Timer | Right Actions & Minimap ---
	var top_bar := HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_theme_constant_override("separation", 12)
	root_vbox.add_child(top_bar)

	# Left telemetry cluster
	var left_cards := HBoxContainer.new()
	left_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_cards.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	left_cards.add_theme_constant_override("separation", 10)
	top_bar.add_child(left_cards)

	_lap_lbl = _make_stat_card(left_cards, "LAP", "1 / 3")
	_dist_lbl = _make_stat_card(left_cards, "DIST", "0.00 km")
	_score_lbl = _make_stat_card(left_cards, "SCORE", "0")

	var left_spacer := Control.new()
	left_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(left_spacer)

	# Center Timer & Mode badge
	var center_card := PanelContainer.new()
	center_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	center_card.add_theme_stylebox_override("panel", RaceTheme.make_stylebox(Color(0.04, 0.07, 0.12, 0.8), RaceTheme.COL_BORDER, 10, 1, 18, 6))
	top_bar.add_child(center_card)
	var c_vb := VBoxContainer.new()
	c_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c_vb.add_theme_constant_override("separation", 0)
	center_card.add_child(c_vb)
	_mode_lbl = Label.new()
	_mode_lbl.text = "TIME TRIAL"
	_mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_lbl.add_theme_font_size_override("font_size", 11)
	_mode_lbl.add_theme_color_override("font_color", RaceTheme.COL_CYAN)
	c_vb.add_child(_mode_lbl)
	_timer_lbl = Label.new()
	_timer_lbl.text = "00:00.00"
	_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_lbl.add_theme_font_size_override("font_size", 24)
	_timer_lbl.add_theme_color_override("font_color", Color.WHITE)
	c_vb.add_child(_timer_lbl)

	var right_spacer := Control.new()
	right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(right_spacer)

	# Right action buttons
	var right_col := VBoxContainer.new()
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.add_theme_constant_override("separation", 8)
	top_bar.add_child(right_col)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	right_col.add_child(btn_row)

	_cam_btn = Button.new()
	_cam_btn.text = "CAM: CHASE"
	_cam_btn.focus_mode = Control.FOCUS_NONE
	_cam_btn.add_theme_font_size_override("font_size", 13)
	_cam_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		camera_pressed.emit()
	)
	btn_row.add_child(_cam_btn)

	var rst_btn := Button.new()
	rst_btn.text = "↻"
	rst_btn.tooltip_text = "Restart Race"
	rst_btn.focus_mode = Control.FOCUS_NONE
	rst_btn.custom_minimum_size = Vector2(46, 38)
	rst_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		restart_pressed.emit()
	)
	btn_row.add_child(rst_btn)

	var pause_btn := Button.new()
	pause_btn.text = "❚❚"
	pause_btn.tooltip_text = "Pause Race"
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.custom_minimum_size = Vector2(48, 38)
	pause_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		pause_pressed.emit()
	)
	btn_row.add_child(pause_btn)

	# Compact circuit minimap tucked cleanly under top-right buttons
	var mm_align := HBoxContainer.new()
	mm_align.alignment = BoxContainer.ALIGNMENT_END
	mm_align.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.add_child(mm_align)
	_minimap = MinimapView.new()
	_minimap.name = "Minimap"
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.custom_minimum_size = Vector2(138, 108)
	mm_align.add_child(_minimap)

	# Middle expanding area for Toast & Countdown
	var mid := Control.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(mid)

	_countdown_lbl = Label.new()
	_countdown_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_countdown_lbl.custom_minimum_size = Vector2(360, 120)
	_countdown_lbl.offset_left = -180
	_countdown_lbl.offset_right = 180
	_countdown_lbl.offset_top = -60
	_countdown_lbl.offset_bottom = 60
	_countdown_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_lbl.add_theme_font_size_override("font_size", 76)
	_countdown_lbl.add_theme_color_override("font_color", RaceTheme.COL_AMBER)
	_countdown_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_countdown_lbl.add_theme_constant_override("outline_size", 8)
	_countdown_lbl.visible = false
	mid.add_child(_countdown_lbl)

	_toast_lbl = Label.new()
	_toast_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast_lbl.custom_minimum_size = Vector2(420, 46)
	_toast_lbl.offset_left = -210
	_toast_lbl.offset_right = 210
	_toast_lbl.offset_top = 8
	_toast_lbl.offset_bottom = 54
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_font_size_override("font_size", 24)
	_toast_lbl.add_theme_color_override("font_color", RaceTheme.COL_CYAN)
	_toast_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast_lbl.add_theme_constant_override("outline_size", 5)
	_toast_lbl.modulate.a = 0.0
	mid.add_child(_toast_lbl)

	# Bottom center cluster: Speedometer + Nitro bar (positioned clear of thumb controls!)
	var bot := HBoxContainer.new()
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot.alignment = BoxContainer.ALIGNMENT_CENTER
	root_vbox.add_child(bot)

	var dash := VBoxContainer.new()
	dash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dash.add_theme_constant_override("separation", 4)
	dash.alignment = BoxContainer.ALIGNMENT_CENTER
	bot.add_child(dash)

	_gauge = SpeedometerGauge.new()
	_gauge.name = "Speedometer"
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gauge.custom_minimum_size = Vector2(166, 138)
	dash.add_child(_gauge)

	var n_row := HBoxContainer.new()
	n_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n_row.add_theme_constant_override("separation", 6)
	dash.add_child(n_row)
	var n_tag := Label.new()
	n_tag.text = "NOS"
	n_tag.add_theme_font_size_override("font_size", 12)
	n_tag.add_theme_color_override("font_color", RaceTheme.COL_CYAN)
	n_row.add_child(n_tag)
	_nitro_bar = ProgressBar.new()
	_nitro_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nitro_bar.min_value = 0.0
	_nitro_bar.max_value = 1.0
	_nitro_bar.value = 1.0
	_nitro_bar.show_percentage = false
	_nitro_bar.custom_minimum_size = Vector2(132, 12)
	_nitro_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	n_row.add_child(_nitro_bar)


func _make_stat_card(parent: Control, label_text: String, initial_val: String) -> Label:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_theme_stylebox_override("panel", RaceTheme.make_stylebox(Color(0.04, 0.07, 0.12, 0.78), RaceTheme.COL_BORDER, 10, 1, 14, 6))
	parent.add_child(pc)
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 0)
	pc.add_child(vb)
	var k := Label.new()
	k.text = label_text
	k.add_theme_font_size_override("font_size", 11)
	k.add_theme_color_override("font_color", RaceTheme.COL_MUTED)
	vb.add_child(k)
	var v := Label.new()
	v.text = initial_val
	v.add_theme_font_size_override("font_size", 20)
	v.add_theme_color_override("font_color", Color.WHITE)
	vb.add_child(v)
	return v


func bind_car(car: CarController) -> void:
	if _touch_controls:
		_touch_controls.target_car = car
	if car != null and not car.telemetry_updated.is_connected(update_telemetry):
		car.telemetry_updated.connect(update_telemetry)


func setup_mode(mode_name: String, show_score: bool) -> void:
	if _mode_lbl:
		_mode_lbl.text = mode_name
	if _score_lbl and _score_lbl.get_parent() and _score_lbl.get_parent().get_parent():
		(_score_lbl.get_parent().get_parent() as Control).visible = show_score


func set_track_minimap(pts: PackedVector2Array, start_pos: Vector2) -> void:
	if _minimap:
		_minimap.set_track_points(pts, start_pos)


func update_minimap(player_world: Vector3, traffic_pts: PackedVector2Array) -> void:
	if _minimap:
		_minimap.update_positions(player_world, traffic_pts)


func update_telemetry(speed_kmh: float, gear_text: String, nitro_ratio: float, distance_m: float, nitro_active: bool) -> void:
	if _gauge:
		_gauge.set_values(speed_kmh, gear_text, nitro_active)
	if _nitro_bar:
		_nitro_bar.value = clampf(nitro_ratio, 0.0, 1.0)
	if _dist_lbl:
		_dist_lbl.text = "%.2f km" % (distance_m / 1000.0)


func set_lap_text(text: String) -> void:
	if _lap_lbl:
		_lap_lbl.text = text


func set_timer_text(text: String) -> void:
	if _timer_lbl:
		_timer_lbl.text = text


func set_score_text(text: String) -> void:
	if _score_lbl:
		_score_lbl.text = text


func set_camera_name(cam_name: String) -> void:
	if _cam_btn:
		_cam_btn.text = "CAM: %s" % cam_name


func show_countdown(text: String, color: Color = RaceTheme.COL_AMBER) -> void:
	if _countdown_lbl == null:
		return
	if text == "":
		_countdown_lbl.visible = false
		return
	_countdown_lbl.visible = true
	_countdown_lbl.text = text
	_countdown_lbl.add_theme_color_override("font_color", color)
	_countdown_lbl.scale = Vector2(1.25, 1.25)
	_countdown_lbl.pivot_offset = _countdown_lbl.size * 0.5
	var tw := create_tween()
	tw.tween_property(_countdown_lbl, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func show_toast(text: String, color: Color = RaceTheme.COL_CYAN) -> void:
	if _toast_lbl == null:
		return
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_lbl.text = text
	_toast_lbl.add_theme_color_override("font_color", color)
	_toast_lbl.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(0.95)
	_toast_tween.tween_property(_toast_lbl, "modulate:a", 0.0, 0.35)


func _apply_safe_area() -> void:
	if _safe_margin == null:
		return
	var win := Rect2(DisplayServer.window_get_position(), DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var ui_size := get_viewport_rect().size
	if not win.has_area() or ui_size.x <= 0 or ui_size.y <= 0:
		return
	var inner := safe.intersection(win)
	if not inner.has_area():
		return
	var units := ui_size / win.size
	var first := (inner.position - win.position) * units
	var last := (win.end - inner.end) * units
	_safe_margin.add_theme_constant_override("margin_left", maxi(18, ceili(first.x)))
	_safe_margin.add_theme_constant_override("margin_top", maxi(14, ceili(first.y)))
	_safe_margin.add_theme_constant_override("margin_right", maxi(18, ceili(last.x)))
	_safe_margin.add_theme_constant_override("margin_bottom", maxi(14, ceili(last.y)))
