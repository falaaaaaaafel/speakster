class_name Frame
extends PanelContainer
## A sheet of old paper in a golden double frame.

static var _grain: Texture2D

var fill: Color
var fancy: bool


func _init(pad := Vector2(30, 24), fill_ := Ui.PAPER, fancy_ := true) -> void:
	fill = fill_
	fancy = fancy_
	var s := StyleBoxEmpty.new()
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	add_theme_stylebox_override("panel", s)
	resized.connect(queue_redraw)


func _draw() -> void:
	if _grain == null:
		_grain = load("res://assets/street/wall-cream.webp")
	var all := Rect2(Vector2.ZERO, size)
	var under := Ui.box(fill, Ui.GOLD, 3, 10)
	under.shadow_color = Color(0.12, 0.06, 0.02, 0.38)
	under.shadow_size = 14
	under.shadow_offset = Vector2(0, 5)
	draw_style_box(under, all)
	if fill.a > 0.9:
		draw_texture_rect(_grain, all.grow(-6), true, Color(1, 1, 1, 0.22))
	if not fancy:
		return
	var inner := Ui.box(Color.TRANSPARENT, Color(Ui.GOLD, 0.75), 1, 5)
	inner.draw_center = false
	draw_style_box(inner, all.grow(-9))
	for corner in [Vector2(9, 9), Vector2(size.x - 9, 9), Vector2(9, size.y - 9), Vector2(size.x - 9, size.y - 9)]:
		draw_colored_polygon(PackedVector2Array([corner + Vector2(0, -7), corner + Vector2(7, 0), corner + Vector2(0, 7), corner + Vector2(-7, 0)]), Ui.GOLD)
		draw_colored_polygon(PackedVector2Array([corner + Vector2(0, -3), corner + Vector2(3, 0), corner + Vector2(0, 3), corner + Vector2(-3, 0)]), Ui.LEAF)
