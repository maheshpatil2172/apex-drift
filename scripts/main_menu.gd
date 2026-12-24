extends Node3D

## Main menu controller over a live rotating 3D sports car showroom.

const SETTINGS_SCENE := preload("res://scenes/ui/settings_menu.tscn")

@onready var ui_root: Control = $UILayer/Root

var _mode_buttons: Array[Button] = []
var _best_lbl: Label
var _car_lbl: Label
var _play_btn: Button
var _settings_open: SettingsMenu = null


func _ready() -> void:
	get_tree().paused = false
	AudioManager.set_music_intensity(false)
	ui_root.theme = RaceTheme.build_theme()
	_build_ui()
	_update_mode_highlight()
	if _play_btn:
		_play_btn.grab_focus()


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_bottom", 28)
	ui_root.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 24)
	margin.add_child(hbox)

	# Left Menu Column
	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(390, 0)
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 12)
	hbox.add_child(left_col)

	var title := Label.new()
	title.text = "APEX DRIFT"
	title.add_theme_font_size_override("font_size", 50)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_color_override("font_outline_color", Color(0.0, 0.52, 0.72))
	title.add_theme_constant_override("outline_size", 4)
	left_col.add_child(title)

	var sub := Label.new()
	sub.text = "3D MOBILE GRAND PRIX"
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", RaceTheme.COL_CYAN)
	left_col.add_child(sub)

	var sp1 := Control.new()
	sp1.custom_minimum_size = Vector2(0, 12)
	left_col.add_child(sp1)

	# Mode Selector Panel
	var mode_panel := PanelContainer.new()
	left_col.add_child(mode_panel)
	var mp_vb := VBoxContainer.new()
	mp_vb.add_theme_constant_override("separation", 8)
	mode_panel.add_child(mp_vb)

	var m_hdr := Label.new()
	m_hdr.text = "SELECT GAME MODE"
	m_hdr.add_theme_font_size_override("font_size", 13)
	m_hdr.add_theme_color_override("font_color", RaceTheme.COL_MUTED)
	mp_vb.add_child(m_hdr)

	var modes := [
		{"id": GameState.GameMode.FREE_DRIVE, "name": "FREE DRIVE", "desc": "Cruise the circuit at your own pace"},
		{"id": GameState.GameMode.TIME_TRIAL, "name": "TIME TRIAL", "desc": "3-lap sprint against the clock"},
		{"id": GameState.GameMode.TRAFFIC_RACING, "name": "TRAFFIC RACING", "desc": "Weave & score near-miss combos"},
	]
	_mode_buttons.clear()
	for m: Dictionary in modes:
		var mb := Button.new()
		mb.text = "%s  —  %s" % [String(m["name"]), String(m["desc"])]
		mb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		mb.add_theme_font_size_override("font_size", 15)
		var mode_id: int = int(m["id"])
		mb.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click")
			GameState.set_mode(mode_id)
			_update_mode_highlight()
		)
		mp_vb.add_child(mb)
		_mode_buttons.append(mb)

	_play_btn = Button.new()
	_play_btn.text = "▶  RACE NOW"
	_play_btn.custom_minimum_size = Vector2(0, 56)
	_play_btn.add_theme_font_size_override("font_size", 22)
	RaceTheme.style_primary_button(_play_btn, RaceTheme.COL_AMBER)
	_play_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("countdown_go", 0.0)
		GameState.start_race()
	)
	left_col.add_child(_play_btn)

	var row_btns := HBoxContainer.new()
	row_btns.add_theme_constant_override("separation", 12)
	left_col.add_child(row_btns)

	var garage_btn := Button.new()
	garage_btn.text = "GARAGE"
	garage_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	garage_btn.custom_minimum_size = Vector2(0, 44)
	garage_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		GameState.go_to_garage()
	)
	row_btns.add_child(garage_btn)

	var settings_btn := Button.new()
	settings_btn.text = "SETTINGS"
	settings_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_btn.custom_minimum_size = Vector2(0, 44)
	settings_btn.pressed.connect(_open_settings)
	row_btns.add_child(settings_btn)

	var flex := Control.new()
	flex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(flex)

	var foot := Label.new()
	foot.text = "Controls: Touch Pads  •  WASD / Arrows  •  Shift: Nitro  •  C: Camera  •  P: Pause"
	foot.add_theme_font_size_override("font_size", 12)
	foot.add_theme_color_override("font_color", RaceTheme.COL_MUTED)
	left_col.add_child(foot)

	# Right side spacer exposing the rotating 3D car + floating info badge at bottom-right
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(right_col)

	var top_sp := Control.new()
	top_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.add_child(top_sp)

	var badge_align := HBoxContainer.new()
	badge_align.alignment = BoxContainer.ALIGNMENT_END
	badge_align.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.add_child(badge_align)

	var car_card := PanelContainer.new()
	car_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_align.add_child(car_card)
	var cc_vb := VBoxContainer.new()
	cc_vb.add_theme_constant_override("separation", 4)
	car_card.add_child(cc_vb)

	var spec := GameState.get_selected_car()
	var paint := GameState.get_selected_paint()
	_car_lbl = Label.new()
	_car_lbl.text = "%s  •  %s" % [String(spec.get("name", "VORTEX GT")), String(paint.get("name", "Crimson"))]
	_car_lbl.add_theme_font_size_override("font_size", 18)
	_car_lbl.add_theme_color_override("font_color", RaceTheme.COL_CYAN)
	cc_vb.add_child(_car_lbl)

	_best_lbl = Label.new()
	_best_lbl.text = _format_records()
	_best_lbl.add_theme_font_size_override("font_size", 13)
	_best_lbl.add_theme_color_override("font_color", RaceTheme.COL_MUTED)
	cc_vb.add_child(_best_lbl)


func _update_mode_highlight() -> void:
	for i in _mode_buttons.size():
		var btn := _mode_buttons[i]
		if i == GameState.selected_mode:
			RaceTheme.style_primary_button(btn, RaceTheme.COL_CYAN)
		else:
			btn.remove_theme_stylebox_override("normal")
			btn.remove_theme_stylebox_override("hover")
			btn.remove_theme_stylebox_override("pressed")
			btn.remove_theme_stylebox_override("focus")
			btn.remove_theme_color_override("font_color")
			btn.remove_theme_color_override("font_hover_color")
			btn.remove_theme_color_override("font_focus_color")
			btn.remove_theme_color_override("font_pressed_color")


func _format_records() -> String:
	var best_t: float = float(SaveManager.get_record("time_trial_best_time", 0.0))
	var best_s: int = int(SaveManager.get_record("traffic_best_score", 0))
	var top_spd: int = int(roundf(float(SaveManager.get_record("free_drive_top_speed", 0.0))))
	var t_str := "--:--.--"
	if best_t > 0.0:
		t_str = "%02d:%02d.%02d" % [int(best_t / 60.0), int(fmod(best_t, 60.0)), int(fmod(best_t * 100.0, 100.0))]
	return "BEST TT: %s   |   BEST TRAFFIC: %d   |   TOP: %d km/h" % [t_str, best_s, top_spd]


func _open_settings() -> void:
	AudioManager.play_sfx("ui_click")
	if _settings_open != null and is_instance_valid(_settings_open):
		return
	_settings_open = SETTINGS_SCENE.instantiate() as SettingsMenu
	$UILayer.add_child(_settings_open)
	_settings_open.closed.connect(func() -> void:
		_settings_open = null
		if _play_btn and is_instance_valid(_play_btn):
			_play_btn.grab_focus()
	)
