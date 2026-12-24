class_name PauseMenu
extends Control

## Pause overlay running with PROCESS_MODE_ALWAYS so it stays responsive while paused.

signal resume_requested
signal restart_requested
signal camera_requested
signal settings_requested
signal main_menu_requested

var _resume_btn: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = RaceTheme.build_theme()
	_build_ui()
	if _resume_btn:
		_resume_btn.grab_focus()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.08, 0.72)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(360, 0)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", RaceTheme.COL_CYAN)
	vbox.add_child(title)

	var mode_lbl := Label.new()
	mode_lbl.text = GameState.get_mode_name()
	mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mode_lbl.add_theme_font_size_override("font_size", 14)
	mode_lbl.add_theme_color_override("font_color", RaceTheme.COL_MUTED)
	vbox.add_child(mode_lbl)

	_resume_btn = Button.new()
	_resume_btn.text = "RESUME RACE"
	RaceTheme.style_primary_button(_resume_btn, RaceTheme.COL_GREEN)
	_resume_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		resume_requested.emit()
	)
	vbox.add_child(_resume_btn)

	var restart_btn := Button.new()
	restart_btn.text = "RESTART"
	restart_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		restart_requested.emit()
	)
	vbox.add_child(restart_btn)

	var cam_btn := Button.new()
	cam_btn.text = "SWITCH CAMERA"
	cam_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		camera_requested.emit()
	)
	vbox.add_child(cam_btn)

	var set_btn := Button.new()
	set_btn.text = "SETTINGS"
	set_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		settings_requested.emit()
	)
	vbox.add_child(set_btn)

	var menu_btn := Button.new()
	menu_btn.text = "MAIN MENU"
	menu_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		main_menu_requested.emit()
	)
	vbox.add_child(menu_btn)


func restore_focus() -> void:
	if _resume_btn and is_instance_valid(_resume_btn):
		_resume_btn.grab_focus()
