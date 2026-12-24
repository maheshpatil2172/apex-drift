extends Node3D

## Car Selection Garage over a live 3D rotating turntable with metallic paint swatches and stat bars.

@onready var turntable: ShowroomTurntable = $ShowroomTurntable
@onready var ui_root: Control = $UILayer/Root

var _car_index: int = 0
var _paint_index: int = 0

var _car_name_lbl: Label
var _car_tag_lbl: Label
var _paint_lbl: Label
var _stat_bars: Dictionary[String, ProgressBar] = {}
var _race_btn: Button


func _ready() -> void:
	get_tree().paused = false
	AudioManager.set_music_intensity(false)
	_car_index = CarCatalog.get_car_index(GameState.selected_car_id)
	_paint_index = GameState.selected_paint_index
	ui_root.theme = RaceTheme.build_theme()
	_build_ui()
	_refresh_preview()
	if _race_btn:
		_race_btn.grab_focus()


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_bottom", 24)
	ui_root.add_child(margin)

	var root_vb := VBoxContainer.new()
	root_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(root_vb)

	# Top Header Bar
	var top := HBoxContainer.new()
	root_vb.add_child(top)
	var back_btn := Button.new()
	back_btn.text = "◀  MENU"
	back_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		GameState.go_to_main_menu()
	)
	top.add_child(back_btn)

	var hdr_sp := Control.new()
	hdr_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(hdr_sp)

	var title := Label.new()
	title.text = "GARAGE  •  CAR SELECT"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", RaceTheme.COL_CYAN)
	top.add_child(title)

	var hdr_sp2 := Control.new()
	hdr_sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(hdr_sp2)

	var filler := Control.new()
	filler.custom_minimum_size = Vector2(110, 0)
	top.add_child(filler)

	# Middle open space showcasing the 3D car
	var mid := Control.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vb.add_child(mid)

	# Bottom panel: Car switcher | Paint swatches | Stat bars | Select & Race
	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 18)
	root_vb.add_child(bot_row)

	# Car info & prev/next card
	var info_panel := PanelContainer.new()
	info_panel.custom_minimum_size = Vector2(340, 0)
	bot_row.add_child(info_panel)
	var ip_vb := VBoxContainer.new()
	ip_vb.add_theme_constant_override("separation", 8)
	info_panel.add_child(ip_vb)

	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 10)
	ip_vb.add_child(nav)
	var prev_btn := Button.new()
	prev_btn.text = "◀"
	prev_btn.custom_minimum_size = Vector2(52, 42)
	prev_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_car_index = posmod(_car_index - 1, CarCatalog.CARS.size())
		_refresh_preview()
	)
	nav.add_child(prev_btn)

	var name_vb := VBoxContainer.new()
	name_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav.add_child(name_vb)
	_car_name_lbl = Label.new()
	_car_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_car_name_lbl.add_theme_font_size_override("font_size", 24)
	_car_name_lbl.add_theme_color_override("font_color", Color.WHITE)
	name_vb.add_child(_car_name_lbl)
	_car_tag_lbl = Label.new()
	_car_tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_car_tag_lbl.add_theme_font_size_override("font_size", 13)
	_car_tag_lbl.add_theme_color_override("font_color", RaceTheme.COL_CYAN)
	name_vb.add_child(_car_tag_lbl)

	var next_btn := Button.new()
	next_btn.text = "▶"
	next_btn.custom_minimum_size = Vector2(52, 42)
	next_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		_car_index = posmod(_car_index + 1, CarCatalog.CARS.size())
		_refresh_preview()
	)
	nav.add_child(next_btn)

	# Paint selector
	_paint_lbl = Label.new()
	_paint_lbl.text = "PAINT: Crimson"
	_paint_lbl.add_theme_font_size_override("font_size", 12)
	_paint_lbl.add_theme_color_override("font_color", RaceTheme.COL_MUTED)
	ip_vb.add_child(_paint_lbl)

	var swatches := HBoxContainer.new()
	swatches.add_theme_constant_override("separation", 8)
	ip_vb.add_child(swatches)
	for i in CarCatalog.PAINTS.size():
		var p: Dictionary = CarCatalog.PAINTS[i]
		var sw := Button.new()
		sw.custom_minimum_size = Vector2(40, 34)
		sw.tooltip_text = String(p["name"])
		var col: Color = p["color"]
		sw.add_theme_stylebox_override("normal", RaceTheme.make_stylebox(col, Color(1, 1, 1, 0.55), 8, 2, 0, 0))
		sw.add_theme_stylebox_override("hover", RaceTheme.make_stylebox(col.lightened(0.12), Color.WHITE, 8, 2, 0, 0))
		sw.add_theme_stylebox_override("focus", RaceTheme.make_stylebox(col.lightened(0.12), RaceTheme.COL_CYAN, 8, 3, 0, 0))
		var p_idx: int = i
		sw.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			_paint_index = p_idx
			_refresh_preview()
		)
		swatches.add_child(sw)

	# Stats card
	var stats_panel := PanelContainer.new()
	stats_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_row.add_child(stats_panel)
	var st_vb := VBoxContainer.new()
	st_vb.add_theme_constant_override("separation", 8)
	stats_panel.add_child(st_vb)
	_stat_bars["stat_speed"] = _add_stat_row(st_vb, "TOP SPEED", RaceTheme.COL_CYAN)
	_stat_bars["stat_accel"] = _add_stat_row(st_vb, "ACCELERATION", RaceTheme.COL_AMBER)
	_stat_bars["stat_handling"] = _add_stat_row(st_vb, "HANDLING", RaceTheme.COL_GREEN)
	_stat_bars["stat_nitro"] = _add_stat_row(st_vb, "NITRO BOOST", Color(0.54, 0.44, 1.0))

	# Action buttons
	var act_vb := VBoxContainer.new()
	act_vb.custom_minimum_size = Vector2(220, 0)
	act_vb.alignment = BoxContainer.ALIGNMENT_END
	act_vb.add_theme_constant_override("separation", 10)
	bot_row.add_child(act_vb)

	_race_btn = Button.new()
	_race_btn.text = "SELECT & RACE"
	_race_btn.custom_minimum_size = Vector2(0, 54)
	RaceTheme.style_primary_button(_race_btn, RaceTheme.COL_AMBER)
	_race_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("countdown_go", 0.0)
		var spec := CarCatalog.get_car_by_index(_car_index)
		GameState.set_car_selection(String(spec["id"]), _paint_index)
		GameState.start_race()
	)
	act_vb.add_child(_race_btn)

	var save_btn := Button.new()
	save_btn.text = "EQUIP CAR"
	save_btn.custom_minimum_size = Vector2(0, 40)
	save_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		var spec := CarCatalog.get_car_by_index(_car_index)
		GameState.set_car_selection(String(spec["id"]), _paint_index)
		GameState.go_to_main_menu()
	)
	act_vb.add_child(save_btn)


func _add_stat_row(parent: Control, label_text: String, bar_col: Color) -> ProgressBar:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(138, 0)
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", RaceTheme.COL_MUTED)
	row.add_child(lbl)
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 100.0
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(120, 14)
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pb.add_theme_stylebox_override("fill", RaceTheme.make_stylebox(bar_col, bar_col, 6, 0, 0, 0))
	row.add_child(pb)
	return pb


func _refresh_preview() -> void:
	var spec := CarCatalog.get_car_by_index(_car_index)
	var paint := CarCatalog.get_paint(_paint_index)
	var car_id := String(spec.get("id", "vortex_gt"))
	if turntable:
		turntable.show_car(car_id, _paint_index)
	if _car_name_lbl:
		_car_name_lbl.text = String(spec.get("name", "VORTEX GT"))
	if _car_tag_lbl:
		_car_tag_lbl.text = String(spec.get("tagline", ""))
	if _paint_lbl:
		_paint_lbl.text = "PAINT: %s" % String(paint.get("name", "Crimson"))
	for key: String in _stat_bars.keys():
		var pb: ProgressBar = _stat_bars[key]
		var target_val := float(spec.get(key, 50))
		var tw := create_tween()
		tw.tween_property(pb, "value", target_val, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
