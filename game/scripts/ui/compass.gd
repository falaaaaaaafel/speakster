class_name Compass
extends Control
## A round map in a golden rim. It turns with the camera; the needle points to the quest.

const MAP := preload("res://assets/map.webp")
const SCALE := 10.0 # pixels of the picture for one metre
const ORIGIN := Vector2(38, 54) # metres from the corner of the picture to the middle of the world

var where := Vector3.ZERO
var yaw := 0.0
var goal := Vector3.INF
var marks: Array = [] # [Vector3, Color]
var _face: ColorRect


static func on_map(p: Vector3) -> Vector2:
	return (Vector2(p.x, p.z) + ORIGIN) * SCALE


func _init() -> void:
	custom_minimum_size = Vector2(176, 176)
	mouse_filter = MOUSE_FILTER_IGNORE
	_face = ColorRect.new()
	_face.set_anchors_preset(PRESET_FULL_RECT)
	_face.mouse_filter = MOUSE_FILTER_IGNORE
	_face.show_behind_parent = true
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/compass.gdshader")
	paint.set_shader_parameter("map", MAP)
	_face.material = paint
	add_child(_face)


func _process(_d: float) -> void:
	_face.material.set_shader_parameter("middle", on_map(where) / Vector2(MAP.get_size()))
	_face.material.set_shader_parameter("turn", yaw)
	queue_redraw()


func _spot(p: Vector3, limit: float) -> Vector2:
	var away := (Vector2(p.x, p.z) - Vector2(where.x, where.z)).rotated(yaw) * 3.4
	return size / 2 + away.limit_length(limit)


func _draw() -> void:
	var c := size / 2
	var r := c.x - 4
	draw_arc(c, r, 0, TAU, 72, Color("5e3f12"), 9, true)
	draw_arc(c, r, 0, TAU, 72, Ui.GOLD, 6, true)
	draw_arc(c, r + 1.5, 0, TAU, 72, Ui.LEAF, 1.5, true)
	for k in 4:
		var d := Vector2(0, -1).rotated(yaw + k * PI / 2)
		draw_circle(c + d * r, 5.5 if k == 0 else 3.0, Ui.RED if k == 0 else Color("5e3f12"), true, -1, true)
	for m in marks:
		draw_circle(_spot(m[0], r - 12), 4.0, Color("3b2410"), true, -1, true)
		draw_circle(_spot(m[0], r - 12), 2.8, m[1], true, -1, true)
	if goal != Vector3.INF:
		var p := _spot(goal, r - 12)
		var beat := 1.0 + 0.15 * sin(Time.get_ticks_msec() / 260.0)
		for s in [[10.0, Color("5e1220")], [7.5, Ui.LEAF]]:
			var q: float = s[0] * beat
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -q), p + Vector2(q * 0.7, 0), p + Vector2(0, q), p + Vector2(-q * 0.7, 0)]), s[1])
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -10), c + Vector2(6.5, 7), c + Vector2(0, 3.5), c + Vector2(-6.5, 7)]), Color("3b0d18"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(4.2, 4.6), c + Vector2(0, 2.2), c + Vector2(-4.2, 4.6)]), Color("fff3d6"))
