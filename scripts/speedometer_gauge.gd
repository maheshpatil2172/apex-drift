class_name SpeedometerGauge
extends Control

## Sweeping radial arc speedometer + digital km/h + gear badge drawn crisply via _draw().

var speed_kmh: float = 0.0
var max_speed_kmh: float = 290.0
var gear_text: String = "N"
var nitro_active: bool = false


func set_values(p_speed: float, p_gear: String, p_nitro_active: bool) -> void:
	speed_kmh = p_speed
	gear_text = p_gear
	nitro_active = p_nitro_active
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5 + Vector2(0, 6)
	var radius := minf(size.x, size.y) * 0.42
	if radius <= 10.0:
		return

	var start_ang := deg_to_rad(138.0)
	var total_sweep := deg_to_rad(264.0)
	var end_ang := start_ang + total_sweep
	var ratio := clampf(speed_kmh / maxf(max_speed_kmh, 1.0), 0.0, 1.0)

	# Translucent backing disc
	draw_circle(c, radius + 12.0, Color(0.04, 0.07, 0.12, 0.78))
	draw_arc(c, radius + 12.0, 0.0, TAU, 48, Color(0.24, 0.54, 0.7, 0.55), 2.0, true)

	# Track background arc
	draw_arc(c, radius, start_ang, end_ang, 40, Color(0.16, 0.22, 0.3, 0.9), 10.0, true)

	# Active speed arc with color progression (Cyan -> Amber -> Redline)
	var arc_col := Color(0.0, 0.9, 1.0)
	if nitro_active:
		arc_col = Color(0.35, 0.96, 1.0)
	elif ratio > 0.82:
		arc_col = Color(1.0, 0.24, 0.26)
	elif ratio > 0.62:
		arc_col = Color(1.0, 0.62, 0.14)
	if ratio > 0.01:
		draw_arc(c, radius, start_ang, start_ang + total_sweep * ratio, 36, arc_col, 10.0, true)

	# Tick marks
	for i in 9:
		var frac := float(i) / 8.0
		var ang := start_ang + total_sweep * frac
		var dir := Vector2(cos(ang), sin(ang))
		var tcol := Color(1.0, 0.3, 0.28) if frac >= 0.75 else Color(0.75, 0.84, 0.92, 0.8)
		draw_line(c + dir * (radius - 11.0), c + dir * (radius - 2.0), tcol, 2.2, true)

	# Digital speed & units & gear
	var font := get_theme_default_font()
	var spd_str := "%d" % int(roundf(speed_kmh))
	draw_string(font, c + Vector2(-46, 4), spd_str, HORIZONTAL_ALIGNMENT_CENTER, 92, 36, Color.WHITE)
	draw_string(font, c + Vector2(-36, 22), "KM/H", HORIZONTAL_ALIGNMENT_CENTER, 72, 12, Color(0.68, 0.78, 0.88))

	# Gear pill badge below center
	var gp := Rect2(c.x - 18.0, c.y + 30.0, 36.0, 26.0)
	var gcol := Color(1.0, 0.48, 0.16) if gear_text == "R" else (Color(0.0, 0.88, 1.0) if nitro_active else Color(0.14, 0.22, 0.32))
	draw_rect(gp, gcol, true)
	draw_rect(gp, Color(0.75, 0.92, 1.0, 0.65), false, 1.5)
	draw_string(font, Vector2(gp.position.x, gp.position.y + 19.0), gear_text, HORIZONTAL_ALIGNMENT_CENTER, gp.size.x, 16, Color.WHITE)
