class_name Room
extends Node3D
## The inside of a building. It lies deep under its own front door, so the colours of that place
## reach it as well. Walls are only painted on the inside: a camera outside looks right through.

const DEPTH := -40.0

var size: Vector3
var seats: Array[Vector3] = [] # tables of the café, in the order of their numbers
var random := RandomNumberGenerator.new()


## `turn` is the direction of the door: 0 opens to the south, PI / 2 to the east.
func _init(kind: String, door: Vector3, turn: float) -> void:
	random.seed = 1505
	size = Vector3(9.0, 3.5, 7.6) if kind == "cafe" else Vector3(8.4, 3.9, 7.6)
	rotation.y = turn
	position = Vector3(door.x, DEPTH, door.z) - Vector3(0, 0, size.z / 2).rotated(Vector3.UP, turn)
	var m := Mason.new()
	_shell(m, kind)
	if kind == "cafe":
		_cafe(m)
	else:
		_books(m)
	add_child(m.finish())
	add_child(m.body())


## Where someone stands who has just come in, in the world.
func entrance() -> Vector3:
	return to_global(Vector3(0, 0, size.z / 2 - 1.0))


func _shell(m: Mason, kind: String) -> void:
	var x := size.x / 2
	var z := size.z / 2
	var wall := Mason.paint("wall-cream", {tone = Color(0.92, 0.84, 0.70)}) if kind == "cafe" else Mason.paint("wall-ochre", {tone = Color(0.86, 0.80, 0.76)})
	var floor_ := Mason.paint("floor") if kind == "cafe" else Mason.paint("wood", {tone = Color(0.92, 0.80, 0.70)})
	m.quad(floor_, [Vector3(-x, 0, z), Vector3(x, 0, z), Vector3(x, 0, -z), Vector3(-x, 0, -z)], Rect2(0, 0, size.x / 2.2, size.z / 2.2))
	m.solid(Vector3(0, -1, 0), Vector3(size.x + 2, 1, size.z + 2))
	var corners := [Vector3(-x, 0, -z), Vector3(x, 0, -z), Vector3(x, 0, z), Vector3(-x, 0, z)]
	for k in 4:
		var a: Vector3 = corners[k]
		var b: Vector3 = corners[(k + 1) % 4]
		var long := a.distance_to(b)
		var up := Vector3.UP * size.y
		m.quad(wall, [a, b, b + up, a + up], Rect2(0, 0, long / 4, size.y / 4), 0.80, 0.98)
		var inward := (b - a).normalized().cross(Vector3.UP) * -1.0
		var keep := m.at
		m.at = Transform3D(Basis((b - a).normalized(), Vector3.UP, inward), (a + b) / 2)
		if kind == "cafe":
			m.box(Things.wood(Things.DARK_WOOD), Vector3(0, 0, 0.0), Vector3(long, 1.05, 0.06), 1.6, 0.8)
			m.box(Things.wood(), Vector3(0, 1.05, 0.02), Vector3(long, 0.07, 0.12), 1.6)
		m.box(Things.wood(), Vector3(0, size.y - 0.18, 0.04), Vector3(long, 0.18, 0.16), 1.6)
		m.solid(Vector3(0, 0, -0.2), Vector3(long, 4, 0.5))
		m.at = keep
	# The ceiling faces down, so neither the sun nor a camera above notices it.
	var plaster := Mason.paint("wall-cream", {tone = Color(0.90, 0.82, 0.68)})
	m.quad(plaster, [Vector3(-x, size.y, -z), Vector3(x, size.y, -z), Vector3(x, size.y, z), Vector3(-x, size.y, z)], Rect2(0, 0, 2, 2), 0.8, 0.8)
	for k in 5:
		m.quad(Things.wood(Things.DARK_WOOD), [Vector3(-x + (k + 0.5) * size.x / 5 - 0.11, size.y - 0.12, -z), Vector3(-x + (k + 0.5) * size.x / 5 + 0.11, size.y - 0.12, -z), Vector3(-x + (k + 0.5) * size.x / 5 + 0.11, size.y - 0.12, z), Vector3(-x + (k + 0.5) * size.x / 5 - 0.11, size.y - 0.12, z)], Rect2(0, 0, 0.2, 5), 0.9, 0.9)
	# The door and two windows look out to the street.
	m.at = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, z))
	m.quad(Mason.paint("door-oak"), [Vector3(-0.7, 0, 0.08), Vector3(0.7, 0, 0.08), Vector3(0.7, 2.4, 0.08), Vector3(-0.7, 2.4, 0.08)])
	for side in [-1, 1]:
		m.box(Things.wood(), Vector3(side * 0.78, 0, 0.06), Vector3(0.16, 2.45, 0.14), 1.2)
		var w := Vector3(side * 2.5, 1.0, 0.05)
		m.quad(Mason.paint("window", {glow = Color(0.85, 0.92, 1.0, 0.9)}), [w + Vector3(-0.8, 0, 0), w + Vector3(0.8, 0, 0), w + Vector3(0.8, 1.9, 0), w + Vector3(-0.8, 1.9, 0)])
		m.box(Things.wood(), w + Vector3(0, -0.08, 0.03), Vector3(1.9, 0.08, 0.2), 1.2)
		m.box(Things.wood(), w + Vector3(0, 1.9, 0.0), Vector3(1.9, 0.12, 0.12), 1.2)
	m.box(Things.wood(), Vector3(0, 2.4, 0.06), Vector3(1.72, 0.16, 0.16), 1.2)
	m.at = Transform3D.IDENTITY


func _hanging_lamp(m: Mason, spot: Vector3, colour := Color(0.70, 0.18, 0.14)) -> void:
	m.tube(Things.iron(), spot, Vector3(spot.x, size.y, spot.z), 0.012, 4)
	m.turned(Things.plain(colour), spot, [Vector2(0.26, -0.16), Vector2(0.16, 0.0), Vector2(0.04, 0.06)], 12)
	m.turned(Things.plain(Color(1.0, 0.90, 0.62), {glow = Color(1.0, 0.80, 0.45, 2.2)}), spot, [Vector2(0.0, -0.24), Vector2(0.09, -0.18), Vector2(0.07, -0.08), Vector2(0.0, -0.05)], 8)


func _picture(m: Mason, middle: Vector3, wide: float, high: float, file: String) -> void:
	m.box(Things.plain(Color(0.70, 0.50, 0.20)), middle - Vector3(0, high / 2 + 0.07, 0), Vector3(wide + 0.14, high + 0.14, 0.06), 0.8)
	if ResourceLoader.exists(file):
		m.quad(Mason.paint(file), [middle + Vector3(-wide / 2, -high / 2, 0.035), middle + Vector3(wide / 2, -high / 2, 0.035), middle + Vector3(wide / 2, high / 2, 0.035), middle + Vector3(-wide / 2, high / 2, 0.035)])


func _cafe(m: Mason) -> void:
	var back := -size.z / 2
	var top := Things.stone({tone = Color(0.95, 0.92, 0.88)})
	# The bar.
	m.box(Things.wood(Things.DARK_WOOD), Vector3(-0.6, 0, back + 1.75), Vector3(5.2, 1.02, 0.62), 1.4, 0.7)
	m.box(top, Vector3(-0.6, 1.02, back + 1.75), Vector3(5.4, 0.07, 0.78), 1.4)
	for k in 5:
		m.box(Things.wood(), Vector3(-2.65 + k * 1.025, 0.16, back + 2.07), Vector3(0.80, 0.70, 0.03), 1.0)
	m.solid(Vector3(-0.6, 0, back + 1.75), Vector3(5.4, 1.2, 0.8))
	# Coffee machine in brass and red.
	var brass := Things.plain(Color(0.80, 0.58, 0.22))
	var spot := Vector3(-2.3, 1.09, back + 1.7)
	m.box(Things.plain(Color(0.66, 0.14, 0.12)), spot, Vector3(0.9, 0.42, 0.44), 1)
	m.box(brass, spot + Vector3(0, 0.42, 0), Vector3(0.96, 0.05, 0.5), 1)
	m.turned(brass, spot + Vector3(0, 0.47, 0), [Vector2(0.13, 0), Vector2(0.13, 0.22), Vector2(0.09, 0.32), Vector2(0.02, 0.36), Vector2(0.03, 0.42), Vector2(0, 0.45)], 12)
	for x in [-0.22, 0.22]:
		m.tube(brass, spot + Vector3(x, 0.20, 0.22), spot + Vector3(x, 0.16, 0.36), 0.03)
	for k in 9: # cups on top
		m.turned(Things.plain(Color(0.96, 0.94, 0.88)), spot + Vector3(-0.34 + (k % 5) * 0.17, 0.47, 0.12 - (k / 5) * 0.28), [Vector2(0.03, 0), Vector2(0.05, 0.06)], 8)
	# Croissants and tarts.
	for k in 3:
		var dish := Vector3(-0.9 + k * 0.85, 1.09, back + 1.75)
		m.turned(Things.plain(Color(0.95, 0.94, 0.90)), dish, [Vector2(0.10, 0), Vector2(0.04, 0.05), Vector2(0.24, 0.16), Vector2(0.0, 0.17)], 14)
		for n in 5:
			var a := n * TAU / 5
			var cake := Things.plain([Color(0.80, 0.50, 0.20), Color(0.86, 0.32, 0.42), Color(0.72, 0.42, 0.18)][k])
			m.turned(cake, dish + Vector3(cos(a) * 0.13, 0.17, sin(a) * 0.13), [Vector2(0.065, 0), Vector2(0.07, 0.035), Vector2(0.0, 0.055)], 8)
	# Shelves with bottles behind the bar.
	for y in [1.45, 1.95, 2.45]:
		m.box(Things.wood(), Vector3(-0.6, y, back + 0.22), Vector3(4.8, 0.05, 0.34), 1.4)
		for k in 22:
			var glass: Color = [Color(0.22, 0.38, 0.24), Color(0.55, 0.30, 0.14), Color(0.62, 0.72, 0.70), Color(0.50, 0.12, 0.14)][random.randi() % 4]
			var h := random.randf_range(0.24, 0.36)
			m.turned(Things.plain(glass), Vector3(-2.9 + k * 0.215, y + 0.05, back + 0.22), [Vector2(0.045, 0), Vector2(0.045, h * 0.6), Vector2(0.016, h * 0.78), Vector2(0.016, h)], 6)
	_board(m, Vector3(3.2, 1.9, back + 0.10))
	for x in [-2.4, -0.6, 1.2]:
		_hanging_lamp(m, Vector3(x, 2.55, back + 1.8))
	# Tables with numbers.
	var places := [Vector3(-3.1, 0, 0.2), Vector3(-0.9, 0, 0.6), Vector3(1.5, 0, 0.1), Vector3(3.3, 0, 1.6), Vector3(-2.7, 0, 2.3)]
	for k in places.size():
		Things.table(m, places[k], Color(0.92, 0.88, 0.78))
		Things.chair(m, places[k] + Vector3(0.72, 0, 0), -PI / 2, Color(0.52, 0.20, 0.14))
		Things.chair(m, places[k] + Vector3(-0.72, 0, 0), PI / 2, Color(0.52, 0.20, 0.14))
		m.turned(Things.plain(Color(0.5, 0.2, 0.15)), places[k] + Vector3(-0.2, 0.757, -0.15), [Vector2(0.05, 0), Vector2(0.05, 0.10)], 8)
		m.card(Mason.paint("flowers", {cut = 1.0}), places[k] + Vector3(-0.2, 0.82, -0.15), Vector2(0.24, 0.16), 0.5, 0.0, Rect2(0.2, 0, 0.6, 0.6))
		seats.append(places[k])
	m.at = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-size.x / 2, 0, 0))
	_picture(m, Vector3(-1.4, 2.05, 0.05), 1.3, 1.3, "res://content/img/french-sight-1.webp")
	_picture(m, Vector3(1.4, 2.05, 0.05), 1.3, 1.3, "res://content/img/french-sight-2.webp")
	m.at = Transform3D.IDENTITY
	_hanging_lamp(m, Vector3(-2.0, 2.6, 1.0))
	_hanging_lamp(m, Vector3(2.2, 2.6, 1.0))


func _board(m: Mason, middle: Vector3) -> void:
	m.box(Things.wood(), middle - Vector3(0, 0.75, 0), Vector3(1.5, 1.5, 0.06), 1)
	m.box(Things.plain(Color(0.12, 0.16, 0.14)), middle - Vector3(0, 0.68, -0.02), Vector3(1.34, 1.36, 0.06), 1)
	var l := Label3D.new()
	l.text = "— Carte —\ncafé\nthé\njus d'orange\ncroissant\ntarte"
	l.font = preload("res://assets/fonts/EBGaramond-Italic.ttf")
	l.font_size = 64
	l.pixel_size = 0.0024
	l.modulate = Color(0.96, 0.92, 0.82)
	l.outline_size = 0
	l.position = middle + Vector3(0, 0, 0.06)
	add_child(l)


func _books(m: Mason) -> void:
	var x := size.x / 2
	var back := -size.z / 2
	var dark := Things.wood(Things.DARK_WOOD)
	# Shelves up to the ceiling on three sides.
	for wall in [[Basis.IDENTITY, Vector3(0, 0, back), size.x - 0.2], [Basis(Vector3.UP, PI / 2), Vector3(-x, 0, -0.4), 6.0], [Basis(Vector3.UP, -PI / 2), Vector3(x, 0, -1.6), 3.8]]:
		m.at = Transform3D(wall[0], wall[1])
		var w: float = wall[2]
		var parts := int(w / 1.3)
		m.box(dark, Vector3(0, 0, 0.03), Vector3(w, 3.3, 0.04), 1.6, 0.6, 0.7)
		m.box(dark, Vector3(0, 3.3, 0.2), Vector3(w + 0.1, 0.14, 0.46), 1.4)
		for k in parts + 1:
			m.box(Things.wood(), Vector3(-w / 2 + k * w / parts, 0, 0.18), Vector3(0.07, 3.3, 0.34), 1.4)
		for level in 7:
			var y := 0.12 + level * 0.46
			m.box(Things.wood(), Vector3(0, y - 0.05, 0.18), Vector3(w, 0.05, 0.34), 1.4)
			for k in parts:
				if random.randf() < 0.93:
					_shelf(m, Vector3(-w / 2 + k * w / parts + 0.06, y, 0.2), w / parts - 0.12)
		m.solid(Vector3(0, 0, 0.18), Vector3(w, 3, 0.4))
	m.at = Transform3D.IDENTITY
	# Girard's desk with a lamp and an open book.
	var desk := Vector3(0.2, 0, back + 2.1)
	m.box(dark, desk, Vector3(2.4, 0.86, 0.85), 1.4, 0.7)
	m.box(Things.wood(), desk + Vector3(0, 0.86, 0), Vector3(2.6, 0.06, 1.0), 1.4)
	for k in 3:
		m.box(Things.wood(), desk + Vector3(-0.8 + k * 0.8, 0.14, 0.43), Vector3(0.66, 0.6, 0.03), 1)
	m.solid(desk, Vector3(2.6, 1.0, 1.0))
	m.turned(Things.plain(Color(0.76, 0.56, 0.22)), desk + Vector3(-0.95, 0.92, 0), [Vector2(0.12, 0), Vector2(0.03, 0.05), Vector2(0.02, 0.36)], 10)
	m.turned(Things.plain(Color(0.35, 0.62, 0.42), {glow = Color(0.75, 1.0, 0.60, 1.2)}), desk + Vector3(-0.95, 1.24, 0), [Vector2(0.20, 0), Vector2(0.08, 0.16), Vector2(0.0, 0.17)], 12)
	m.box(Things.plain(Color(0.95, 0.90, 0.78)), desk + Vector3(0.3, 0.92, 0.1), Vector3(0.5, 0.03, 0.34), 1)
	_shelf(m, desk + Vector3(0.75, 0.92, -0.2), 0.42)
	# The ladder.
	for side in [-0.24, 0.24]:
		m.tube(Things.wood(), Vector3(-x + 1.35, 0, -1.6 + side), Vector3(-x + 0.5, 3.1, -1.6 + side), 0.03)
	for k in 8:
		var t := 0.1 + k * 0.11
		m.tube(Things.wood(), Vector3(-x + 1.35 - 0.85 * t, 3.1 * t, -1.84), Vector3(-x + 1.35 - 0.85 * t, 3.1 * t, -1.36), 0.018)
	# A globe.
	var globe := Vector3(2.7, 0, 1.0)
	m.turned(Things.wood(), globe, [Vector2(0.26, 0), Vector2(0.05, 0.08), Vector2(0.04, 0.62)], 8)
	var ball: Array[Vector2] = []
	for k in 9:
		ball.append(Vector2(sin(PI * k / 8) * 0.32, 0.92 - cos(PI * k / 8) * 0.32))
	m.turned(Mason.paint("water", {tone = Color(0.95, 0.86, 0.72)}), globe, ball, 16, 0.8)
	m.solid(globe, Vector3(0.6, 1, 0.6))
	# The small theatre of Guignol, who comes from Lyon.
	m.at = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(x - 0.35, 0, 2.2))
	m.box(Things.plain(Color(0.14, 0.24, 0.48)), Vector3(0, 0, 0), Vector3(1.7, 1.0, 0.5), 1, 0.8)
	for side in [-1, 1]:
		m.box(Things.plain(Color(0.14, 0.24, 0.48)), Vector3(side * 0.77, 1.0, 0), Vector3(0.16, 1.1, 0.5), 1)
		for k in 4:
			m.turned(Things.plain(Color(0.70, 0.12, 0.12)), Vector3(side * (0.64 - k * 0.075), 1.0, 0.12), [Vector2(0.05, 0), Vector2(0.036, 0.5), Vector2(0.045, 1.05)], 6)
	m.box(Things.plain(Color(0.80, 0.60, 0.22)), Vector3(0, 2.1, 0.02), Vector3(1.8, 0.24, 0.56), 1)
	m.box(Things.plain(Color(0.30, 0.12, 0.14)), Vector3(0, 1.0, -0.2), Vector3(1.4, 1.1, 0.04), 1)
	guignol(m, Vector3(0, 1.0, 0.1))
	m.solid(Vector3.ZERO, Vector3(1.8, 2.2, 0.7))
	m.at = Transform3D.IDENTITY
	# A carpet, an armchair and light.
	m.box(Things.plain(Color(0.52, 0.14, 0.14)), Vector3(0, 0.0, 0.9), Vector3(3.6, 0.015, 2.3), 1.6)
	m.box(Things.plain(Color(0.78, 0.58, 0.26)), Vector3(0, 0.004, 0.9), Vector3(3.3, 0.015, 2.0), 1.6)
	m.box(Things.plain(Color(0.46, 0.12, 0.14)), Vector3(0, 0.008, 0.9), Vector3(3.1, 0.015, 1.8), 1.6)
	var seat := Things.plain(Color(0.22, 0.34, 0.26))
	var keep := Things.shift(m, Vector3(-2.7, 0, 2.6), 2.4)
	m.box(seat, Vector3(0, 0.14, 0), Vector3(0.62, 0.32, 0.62), 0.8)
	m.box(seat, Vector3(0, 0.14, -0.34), Vector3(0.86, 0.95, 0.18), 0.8)
	for side in [-1, 1]:
		m.box(seat, Vector3(side * 0.38, 0.14, 0.02), Vector3(0.16, 0.52, 0.66), 0.8)
	m.solid(Vector3.ZERO, Vector3(0.9, 1, 0.9))
	m.at = keep
	for spot in [Vector3(0.2, 2.8, back + 2.2), Vector3(-1.6, 2.8, 1.4), Vector3(1.8, 2.8, 1.4)]:
		_hanging_lamp(m, spot, Color(0.72, 0.52, 0.20))
	for k in 3: # piles of books on the floor
		for n in 5:
			m.at = Transform3D(Basis(Vector3.UP, random.randf_range(-0.4, 0.4)), Vector3([-1.9, 2.1, -1.4][k], n * 0.07, [back + 1.5, back + 1.3, 3.2][k]))
			m.box(Things.plain([Color(0.5, 0.14, 0.12), Color(0.14, 0.26, 0.20), Color(0.62, 0.44, 0.20)][(n + k) % 3]), Vector3.ZERO, Vector3(0.34, 0.065, 0.25), 0.6)
	m.at = Transform3D.IDENTITY


func _shelf(m: Mason, left: Vector3, width: float) -> void:
	var covers := [Color(0.55, 0.15, 0.13), Color(0.14, 0.28, 0.20), Color(0.16, 0.20, 0.42), Color(0.60, 0.42, 0.18), Color(0.38, 0.22, 0.14), Color(0.70, 0.62, 0.46), Color(0.34, 0.12, 0.24)]
	var x := 0.0
	while x < width - 0.06:
		var t := random.randf_range(0.04, 0.095)
		var h := random.randf_range(0.24, 0.36)
		# Only the back and the top of a book can be seen on a shelf.
		var c := Things.plain(covers[random.randi() % covers.size()])
		var a := left + Vector3(x, 0, 0.12)
		var b := a + Vector3(t * 0.92, 0, 0)
		var up := Vector3.UP * h
		m.quad(c, [a, b, b + up, a + up], Rect2(x, 0, t, h), 0.8, 1.05)
		m.quad(c, [a + up, b + up, b + up - Vector3(0, 0, 0.2), a + up - Vector3(0, 0, 0.2)], Rect2(0, 0, t, 0.2), 0.7, 0.7)
		m.quad(c, [b, b - Vector3(0, 0, 0.2), b + up - Vector3(0, 0, 0.2), b + up], Rect2(0, 0, 0.2, h), 0.6, 0.6)
		x += t


## The wooden puppet with his black hat and brown coat.
static func guignol(m: Mason, foot: Vector3) -> void:
	m.turned(Things.plain(Color(0.45, 0.28, 0.16)), foot, [Vector2(0.17, 0), Vector2(0.13, 0.22), Vector2(0.06, 0.34)], 10)
	m.turned(Things.plain(Color(0.88, 0.62, 0.46)), foot + Vector3(0, 0.42, 0), [Vector2(0.0, -0.10), Vector2(0.075, -0.06), Vector2(0.09, 0.02), Vector2(0.06, 0.09), Vector2(0, 0.11)], 10)
	m.turned(Things.plain(Color(0.10, 0.09, 0.10)), foot + Vector3(0, 0.47, 0), [Vector2(0.105, 0), Vector2(0.10, 0.05), Vector2(0.085, 0.10), Vector2(0, 0.12)], 10)
	for side in [-1, 1]:
		m.box(Things.plain(Color(0.10, 0.09, 0.10)), foot + Vector3(side * 0.10, 0.36, 0), Vector3(0.02, 0.13, 0.07), 1)
		m.tube(Things.plain(Color(0.45, 0.28, 0.16)), foot + Vector3(side * 0.09, 0.28, 0), foot + Vector3(side * 0.24, 0.22, 0.08), 0.035)
	m.box(Things.plain(Color(0.78, 0.12, 0.12)), foot + Vector3(0, 0.30, 0.07), Vector3(0.12, 0.05, 0.02), 1)
