class_name SettingsMenu
extends Control

## Reusable modal Settings overlay: Graphics Quality, Audio Volumes, Camera Shake,
## Steering Sensitivity, Touch Controls toggle, and Tilt Steering option.

signal closed

var _quality_btn: OptionButton
var _master_slider: HSlider
var _music_slider: HSlider
var _sfx_slider: HSlider
var _shake_slider: HSlider
var _steer_slider: HSlider
var _touch_check: CheckButton
var _tilt_check: CheckButton
var _back_btn: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = RaceTheme.build_theme()
	_build_ui()
	_load_values()
	if _back_btn:
		_back_btn.grab_focus()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.08, 0.78)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", RaceTheme.COL_CYAN)
	vbox.add_child(title)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	# Graphics Quality
	var q_row := _make_row(vbox, "Graphics Quality")
	_quality_btn = OptionButton.new()
	_quality_btn.custom_minimum_size = Vector2(210, 38)
	_quality_btn.add_item("Low (Battery Saver)", 0)
	_quality_btn.add_item("Medium (Balanced)", 1)
	_quality_btn.add_item("High (Best Look)", 2)
	_quality_btn.item_selected.connect(_on_quality_selected)
	q_row.add_child(_quality_btn)

	# Volume Sliders
	_master_slider = _make_slider_row(vbox, "Master Volume", 0.0, 1.0, 0.05)
	_master_slider.value_changed.connect(func(v: float) -> void:
		SaveManager.set_setting("master_volume", v)
		AudioManager.apply_volumes()
	)

	_music_slider = _make_slider_row(vbox, "Music Volume", 0.0, 1.0, 0.05)
	_music_slider.value_changed.connect(func(v: float) -> void:
		SaveManager.set_setting("music_volume", v)
		AudioManager.apply_volumes()
	)

	_sfx_slider = _make_slider_row(vbox, "SFX & Engine", 0.0, 1.0, 0.05)
	_sfx_slider.value_changed.connect(func(v: float) -> void:
		SaveManager.set_setting("sfx_volume", v)
		AudioManager.apply_volumes()
	)

	# Gameplay Sliders
	_shake_slider = _make_slider_row(vbox, "Camera Shake", 0.0, 1.0, 0.05)
	_shake_slider.value_changed.connect(func(v: float) -> void:
		SaveManager.set_setting("camera_shake", v)
		GameState.settings_changed.emit()
	)

	_steer_slider = _make_slider_row(vbox, "Steering Sensitivity", 0.5, 1.6, 0.05)
	_steer_slider.value_changed.connect(func(v: float) -> void:
		SaveManager.set_setting("steer_sensitivity", v)
		GameState.settings_changed.emit()
	)

	# Mobile Control Toggles
	var t_row := _make_row(vbox, "Show Touch Controls")
	_touch_check = CheckButton.new()
	_touch_check.toggled.connect(func(on: bool) -> void:
		SaveManager.set_setting("show_touch_controls", on)
		GameState.settings_changed.emit()
	)
	t_row.add_child(_touch_check)

	var tilt_row := _make_row(vbox, "Tilt Steering (Mobile)")
	_tilt_check = CheckButton.new()
	_tilt_check.toggled.connect(func(on: bool) -> void:
		SaveManager.set_setting("tilt_steering", on)
		GameState.settings_changed.emit()
	)
	tilt_row.add_child(_tilt_check)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vbox.add_child(btn_row)

	var reset_btn := Button.new()
	reset_btn.text = "RESET DEFAULTS"
	reset_btn.pressed.connect(_on_reset_defaults)
	btn_row.add_child(reset_btn)

	_back_btn = Button.new()
	_back_btn.text = "SAVE & CLOSE"
	RaceTheme.style_primary_button(_back_btn, RaceTheme.COL_CYAN)
	_back_btn.pressed.connect(_on_close)
	btn_row.add_child(_back_btn)


func _make_row(parent: Control, label_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_color_override("font_color", RaceTheme.COL_TEXT)
	row.add_child(lbl)
	parent.add_child(row)
	return row


func _make_slider_row(parent: Control, label_text: String, mn: float, mx: float, step_val: float) -> HSlider:
	var row := _make_row(parent, label_text)
	var slider := HSlider.new()
	slider.min_value = mn
	slider.max_value = mx
	slider.step = step_val
	slider.custom_minimum_size = Vector2(210, 28)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	return slider


func _load_values() -> void:
	_quality_btn.select(clampi(int(SaveManager.get_setting("graphics_quality", 1)), 0, 2))
	_master_slider.set_value_no_signal(float(SaveManager.get_setting("master_volume", 0.9)))
	_music_slider.set_value_no_signal(float(SaveManager.get_setting("music_volume", 0.65)))
	_sfx_slider.set_value_no_signal(float(SaveManager.get_setting("sfx_volume", 0.85)))
	_shake_slider.set_value_no_signal(float(SaveManager.get_setting("camera_shake", 0.8)))
	_steer_slider.set_value_no_signal(float(SaveManager.get_setting("steer_sensitivity", 1.0)))
	_touch_check.set_pressed_no_signal(bool(SaveManager.get_setting("show_touch_controls", true)))
	_tilt_check.set_pressed_no_signal(bool(SaveManager.get_setting("tilt_steering", false)))


func _on_quality_selected(index: int) -> void:
	AudioManager.play_sfx("ui_click")
	SaveManager.set_setting("graphics_quality", index)
	GameState.apply_graphics_settings()


func _on_reset_defaults() -> void:
	AudioManager.play_sfx("ui_click")
	var defs: Dictionary = SaveManager.default_data()["settings"]
	SaveManager.data["settings"] = defs.duplicate(true)
	_load_values()
	GameState.apply_graphics_settings()
	AudioManager.apply_volumes()


func _on_close() -> void:
	AudioManager.play_sfx("ui_click")
	SaveManager.save_data()
	closed.emit()
	queue_free()
