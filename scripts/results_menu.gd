class_name ResultsMenu
extends Control

## Race finish / Game Over results screen showing stats, medals, and new record badge.

signal retry_requested
signal garage_requested
signal menu_requested

var _retry_btn: Button


func setup_results(results: Dictionary) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = RaceTheme.build_theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	for c in get_children():
		c.queue_free()

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.08, 0.78)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var heading := Label.new()
	heading.text = String(results.get("title", "RACE COMPLETE"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 32)
	heading.add_theme_color_override("font_color", RaceTheme.COL_CYAN)
	vbox.add_child(heading)

	var mode_lbl := Label.new()
	mode_lbl.text = String(results.get("subtitle", GameState.get_mode_name()))
	mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mode_lbl.add_theme_font_size_override("font_size", 15)
	mode_lbl.add_theme_color_override("font_color", RaceTheme.COL_MUTED)
	vbox.add_child(mode_lbl)

	if bool(results.get("new_record", false)):
		var rec := Label.new()
		rec.text = "★  NEW PERSONAL RECORD!  ★"
		rec.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rec.add_theme_font_size_override("font_size", 18)
		rec.add_theme_color_override("font_color", RaceTheme.COL_AMBER)
		vbox.add_child(rec)

	var medal: String = String(results.get("medal", ""))
	if medal != "":
		var m_lbl := Label.new()
		m_lbl.text = "RANK: %s" % medal
		m_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		m_lbl.add_theme_font_size_override("font_size", 22)
		var m_col := RaceTheme.COL_AMBER if medal == "GOLD" else (Color(0.84, 0.9, 0.96) if medal == "SILVER" else Color(0.86, 0.56, 0.34))
		m_lbl.add_theme_color_override("font_color", m_col)
		vbox.add_child(m_lbl)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 8)
	vbox.add_child(grid)

	var rows: Array = results.get("rows", [])
	for r: Variant in rows:
		if r is Array and (r as Array).size() >= 2:
			var arr := r as Array
			var k := Label.new()
			k.text = String(arr[0])
			k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			k.add_theme_color_override("font_color", RaceTheme.COL_MUTED)
			grid.add_child(k)
			var v := Label.new()
			v.text = String(arr[1])
			v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			v.add_theme_font_size_override("font_size", 20)
			v.add_theme_color_override("font_color", Color.WHITE)
			grid.add_child(v)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	vbox.add_child(spacer)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 12)
	vbox.add_child(btns)

	_retry_btn = Button.new()
	_retry_btn.text = "RACE AGAIN"
	RaceTheme.style_primary_button(_retry_btn, RaceTheme.COL_AMBER)
	_retry_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		retry_requested.emit()
	)
	btns.add_child(_retry_btn)

	var g_btn := Button.new()
	g_btn.text = "GARAGE"
	g_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		garage_requested.emit()
	)
	btns.add_child(g_btn)

	var m_btn := Button.new()
	m_btn.text = "MENU"
	m_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		menu_requested.emit()
	)
	btns.add_child(m_btn)

	_retry_btn.grab_focus()
