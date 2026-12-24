class_name Stamp
extends Control
## An ink stamp for the passport, drawn like a real one: two rings, letters along the edge, a bridge.

var city := "LYON"
var line := "BAB 1"
var ink := Color("7d2140")
var empty := false


func _init(city_ := "LYON", line_ := "BAB 1", ink_ := Color("7d2140"), size_ := 170.0) -> void:
	city = city_
	line = line_
	ink = ink_
	custom_minimum_size = Vector2(size_, size_)
	offset_transform_enabled = true
	offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	offset_transform_rotation = -0.14
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := custom_minimum_size / 2
	var r := c.x * 0.94
	var colour := Color(ink, 0.88)
	if empty:
		for k in 24:
			draw_arc(c, r, k * TAU / 24, (k + 0.5) * TAU / 24, 6, Color(Ui.LINE, 0.8), 2, true)
		return
	draw_arc(c, r, 0, TAU, 90, colour, 4.5, true)
	draw_arc(c, r * 0.70, 0, TAU, 80, colour, 2, true)
	var f := Ui.font("title")
	var size_ := int(r * 0.21)
	for part in [["SPEAKSTER", -PI / 2, 1.0], [line, PI / 2, -1.0]]:
		var text: String = part[0]
		var step := 0.262
		for k in text.length():
			var a: float = part[1] + part[2] * (k - (text.length() - 1) / 2.0) * step
			var turn: float = a + (PI / 2 if part[2] > 0 else -PI / 2)
			var w := f.get_string_size(text[k], HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
			draw_set_transform(c + Vector2(cos(a), sin(a)) * r * (0.79 if part[2] > 0 else 0.92), turn)
			draw_string(f, Vector2(-w / 2, 0), text[k], HORIZONTAL_ALIGNMENT_LEFT, -1, size_, colour)
	draw_set_transform(Vector2.ZERO)
	var big := int(r * 0.36)
	var wide := f.get_string_size(city, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	draw_string(f, c + Vector2(-wide / 2, r * 0.02), city, HORIZONTAL_ALIGNMENT_LEFT, -1, big, colour)
	var y := c.y + r * 0.22
	draw_line(Vector2(c.x - r * 0.5, y), Vector2(c.x + r * 0.5, y), colour, 3, true)
	for k in 3:
		draw_arc(Vector2(c.x + (k - 1) * r * 0.32, y + r * 0.16), r * 0.13, PI, TAU, 14, colour, 2.5, true)


## Comes down on the page with weight.
func press_down(wait := 0.0) -> void:
	if App.settings.still:
		return
	modulate.a = 0.0
	offset_transform_scale = Vector2(2.1, 2.1)
	offset_transform_rotation = -0.34
	var t := create_tween()
	t.tween_interval(wait)
	t.tween_property(self, "modulate:a", 1.0, 0.08)
	t.parallel().tween_property(self, "offset_transform_scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(self, "offset_transform_rotation", -0.14, 0.22)
	t.tween_callback(func(): App.sound("stamp"))
