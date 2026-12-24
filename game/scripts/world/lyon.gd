class_name Lyon
extends Node3D
## One street of old Lyon with a square and the bank of the Saône. East is +x, south is +z. The
## street runs from north to south; the hill of Fourvière lies behind the houses in the west.

const SPOTS := {
	school = Vector3(-3.5, 0, -27.0), bakery = Vector3(-3.5, 0, -8.5), books = Vector3(-3.5, 0, 14.0),
	cafe = Vector3(8.6, 0, -5.0), bikes = Vector3(13.2, 0, 19.0), passage = Vector3(3.5, 0, -22.0),
}
## Size of the coloured ground around a place once its quest is done.
const REACH := {school = 13.0, bakery = 14.0, bikes = 19.0, cafe = 13.0, passage = 13.0}
const SPRINGS := ["school", "bakery", "bikes", "cafe", "passage"]
const WALLS := ["wall-ochre", "wall-rose", "wall-cream", "wall-terra"]
const SHUTTERS := [Color(0.55, 0.72, 0.62), Color(0.55, 0.66, 0.85), Color(0.92, 0.88, 0.80), Color(0.70, 0.45, 0.38), Color(0.62, 0.62, 0.66)]

## Fits a wall that looks east, west, south or north.
const EAST := Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0))
const WEST := Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0))
const SOUTH := Basis.IDENTITY
const NORTH := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1))

var sun: DirectionalLight3D
var sky: ShaderMaterial
var environment: Environment
var party: Node3D
var water: MeshInstance3D
var signs: Array[Label3D] = []
var random := RandomNumberGenerator.new()


func _init() -> void:
	random.seed = 1383


func _ready() -> void:
	_light()
	_ground()
	_west()
	_east()
	_ends()
	_square()
	_quay()
	_far()
	_festive()


func _light() -> void:
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-47, 62, 0)
	sun.light_color = Color(1.0, 0.90, 0.74)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 46
	sun.shadow_blur = 1.4
	sun.shadow_opacity = 0.92
	add_child(sun)
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	sky = ShaderMaterial.new()
	sky.shader = preload("res://shaders/sky.gdshader")
	sky.set_shader_parameter("day", preload("res://assets/street/sky-day.webp"))
	sky.set_shader_parameter("dusk", preload("res://assets/street/sky-dusk.webp"))
	environment.sky.sky_material = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.68, 0.72, 0.86)
	environment.ambient_light_energy = 0.46
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.86, 0.84, 0.80)
	environment.fog_density = 0.0035
	environment.fog_sky_affect = 0.0
	var air := WorldEnvironment.new()
	air.environment = environment
	add_child(air)


func _add(m: Mason, shadows := true) -> void:
	add_child(m.finish(shadows))
	if m.solids:
		add_child(m.body())


## A flat piece of ground between two corners.
func _floor(m: Mason, picture: String, a: Vector2, b: Vector2, y := 0.0, tile := 3.0, look := {}) -> void:
	# Small pieces, because the colours of a place grow over the ground from its middle.
	m.quad(Mason.paint(picture, look), [Vector3(a.x, y, b.y), Vector3(b.x, y, b.y), Vector3(b.x, y, a.y), Vector3(a.x, y, a.y)], Rect2(a.x / tile, a.y / tile, (b.x - a.x) / tile, (b.y - a.y) / tile))


func _ground() -> void:
	var m := Mason.new()
	_floor(m, "cobbles", Vector2(-3.5, -46), Vector2(3.5, 46), 0.0, 2.6)
	for x in [-3.5, 2.4]:
		_floor(m, "paving", Vector2(x, -46), Vector2(x + 1.1, 46), 0.015, 2.2, {tone = Color(0.88, 0.86, 0.84)})
	_floor(m, "stone", Vector2(-0.22, -46), Vector2(0.22, 46), 0.012, 1.2, {tone = Color(0.72, 0.70, 0.68)})
	_floor(m, "paving", Vector2(3.5, -5), Vector2(15, 30), 0.0, 3.2, {tone = Color(0.90, 0.88, 0.86)})
	_floor(m, "cobbles", Vector2(3.5, 30), Vector2(15, 46), 0.0, 2.6)
	_floor(m, "cobbles", Vector2(3.5, -46), Vector2(15, -38), 0.0, 2.6)
	_floor(m, "paving", Vector2(15, -46), Vector2(24.4, 46), 0.008, 3.6, {tone = Color(0.92, 0.88, 0.82)})
	_floor(m, "grass", Vector2(14.6, -34), Vector2(16.4, 44), 0.03, 2.4)
	m.solid(Vector3(8, -1, 0), Vector3(70, 1, 120))
	# The painting ends here.
	m.solid(Vector3(0, 0, -45), Vector3(60, 8, 1))
	m.solid(Vector3(0, 0, 45), Vector3(60, 8, 1))
	_add(m, false)


## One house. `w` wide, seen from the front: x to the right, y up, z towards the street.
func house(m: Mason, w: float, floors: int, wall: String, look := {}) -> void:
	var deep: float = look.get("deep", 9.0)
	var low := 3.9
	var step := 3.05
	var h := low + step * floors
	var plaster := Mason.paint(wall)
	var stone := Things.stone()
	m.tint = Color.WHITE * random.randf_range(0.94, 1.06)
	m.box(plaster, Vector3(0, 0, -deep / 2), Vector3(w, h, deep), 4.0, 0.80, 1.0)
	m.tint = Color.WHITE
	m.solid(Vector3(0, 0, -deep / 2), Vector3(w, h, deep))
	if not look.has("open"):
		m.box(stone, Vector3(0, 0, 0.0), Vector3(w, 0.55, 0.14), 1.6, 0.7)
	for k in floors:
		m.box(stone, Vector3(0, low + step * k - 0.14, 0), Vector3(w, 0.15, 0.16), 1.6)
	for side in [-1, 1]: # stones at the corners
		for k in int(h / 0.62):
			m.box(stone, Vector3(side * (w / 2 - (0.17 if k % 2 else 0.24)), k * 0.62, 0), Vector3(0.34 if k % 2 else 0.48, 0.56, 0.07), 1.3)
	m.box(stone, Vector3(0, h - 0.10, 0.05), Vector3(w + 0.1, 0.20, 0.50), 1.6)
	m.box(stone, Vector3(0, h + 0.10, 0.16), Vector3(w + 0.3, 0.14, 0.90), 1.6)
	_roof(m, w, h + 0.2, deep)
	var count := int(w / 2.45)
	var gap := w / count
	var shutter := Mason.paint("shutter", {tone = SHUTTERS[random.randi() % SHUTTERS.size()]})
	for f in floors:
		var tall := 1.95 if f < floors - 1 else 1.55
		for c in count:
			_window(m, Vector3((c - (count - 1) / 2.0) * gap, low + step * f + 0.55, 0.01), Vector2(1.08, tall), shutter, "window-arched" if look.get("arches", false) and f == 0 else "window")
	if look.has("front"):
		_shop(m, look)
	elif not look.has("open"):
		var at_: float = look.get("door_at", -w / 2 + 1.7)
		_door(m, Vector3(at_, 0, 0), look.get("door", "door-oak"))
		for c in count:
			var x := (c - (count - 1) / 2.0) * gap
			if absf(x - at_) > 1.7:
				_window(m, Vector3(x, 1.15, 0.01), Vector2(1.1, 1.75), null, "window-arched")


func _roof(m: Mason, w: float, h: float, deep: float) -> void:
	var tiles := Mason.paint("roof")
	var over := 0.55
	var rise := deep * 0.24
	var mid := -deep / 2
	var s := Vector2(w / 2 + 0.12, h + 0.02)
	var slope := Vector2(deep / 2 + over, rise).length()
	m.quad(tiles, [Vector3(-s.x, s.y, over), Vector3(s.x, s.y, over), Vector3(s.x, s.y + rise, mid), Vector3(-s.x, s.y + rise, mid)], Rect2(random.randf(), 0, w / 2.6, slope / 2.6), 0.95, 1.05)
	m.quad(tiles, [Vector3(s.x, s.y, -deep - over), Vector3(-s.x, s.y, -deep - over), Vector3(-s.x, s.y + rise, mid), Vector3(s.x, s.y + rise, mid)], Rect2(0, 0, w / 2.6, slope / 2.6), 0.95, 1.05)
	for side in [-1, 1]:
		var a := Vector3(side * w / 2, h, 0)
		var b := Vector3(side * w / 2, h, -deep)
		var top := Vector3(side * w / 2, h + rise, mid)
		m.quad(Mason.paint("wall-cream"), [a, b, top, top] if side > 0 else [b, a, top, top], Rect2(0, 0, 2, 0.6))
	for k in random.randi_range(1, 2):
		var x := random.randf_range(-w / 2 + 0.8, w / 2 - 0.8)
		m.box(Mason.paint("wall-terra"), Vector3(x, h + rise * 0.6, mid + 1.0), Vector3(0.9, 1.9, 0.6), 1.5)
		for p in 3:
			m.turned(Things.plain(Color(0.75, 0.42, 0.28)), Vector3(x - 0.28 + p * 0.28, h + rise * 0.6 + 1.9, mid + 1.0), [Vector2(0.10, 0), Vector2(0.08, 0.4)], 6)


func _window(m: Mason, foot: Vector3, size: Vector2, shutter: Material, picture := "window") -> void:
	var stone := Things.stone()
	var w := size.x
	var h := size.y
	m.tint = Color(1, 1, 1, random.randf())
	m.quad(Mason.paint(picture, {glass = 1.0}), [foot + Vector3(-w / 2, 0, 0.02), foot + Vector3(w / 2, 0, 0.02), foot + Vector3(w / 2, h, 0.02), foot + Vector3(-w / 2, h, 0.02)])
	m.tint = Color.WHITE
	for side in [-1, 1]:
		m.box(stone, foot + Vector3(side * (w / 2 + 0.07), 0, 0.03), Vector3(0.15, h, 0.16), 1.3)
	m.box(stone, foot + Vector3(0, h, 0.03), Vector3(w + 0.42, 0.19, 0.20), 1.3)
	m.box(stone, foot + Vector3(0, -0.13, 0.05), Vector3(w + 0.42, 0.13, 0.30), 1.3)
	if shutter:
		var open := random.randf()
		for side in [-1, 1]:
			var wide := w * 0.56
			var a := 0.12 if open < 0.8 else random.randf_range(0.5, 1.0)
			var hinge := foot + Vector3(side * (w / 2 + 0.15), 0, 0.10)
			var tip := hinge + Vector3(side * cos(a) * wide, 0, sin(a) * wide)
			var pair := [hinge, tip] if side > 0 else [tip, hinge]
			m.quad(shutter, [pair[0], pair[1], pair[1] + Vector3(0, h, 0), pair[0] + Vector3(0, h, 0)], Rect2(0, 0, 1, 1), 0.92, 1.0)
			m.quad(shutter, [pair[1], pair[0], pair[0] + Vector3(0, h, 0), pair[1] + Vector3(0, h, 0)], Rect2(0, 0, 1, 1), 0.7, 0.8)
	if random.randf() < 0.42:
		m.card(Mason.paint("flowers", {cut = 1.0, sway = 0.008}), foot + Vector3(0, -0.06, 0.24), Vector2(w * 1.05, 0.52), 0.0, 1.0)


func _door(m: Mason, foot: Vector3, picture: String, w := 1.5, h := 2.55) -> void:
	var stone := Things.stone()
	m.quad(Mason.paint(picture), [foot + Vector3(-w / 2, 0.12, 0.09), foot + Vector3(w / 2, 0.12, 0.09), foot + Vector3(w / 2, h, 0.09), foot + Vector3(-w / 2, h, 0.09)], Rect2(0, 0, 1, 1), 0.9)
	for side in [-1, 1]:
		m.box(stone, foot + Vector3(side * (w / 2 + 0.12), 0, 0.06), Vector3(0.26, h + 0.05, 0.26), 1.3, 0.75)
	m.box(stone, foot + Vector3(0, h, 0.08), Vector3(w + 0.7, 0.30, 0.32), 1.3)
	m.box(stone, foot + Vector3(0, 0, 0.22), Vector3(w + 0.4, 0.12, 0.5), 1.3)


func _shop(m: Mason, look: Dictionary) -> void:
	var w: float = look.wide
	var h: float = look.get("high", 3.45)
	var out := 0.34
	var x: float = look.get("front_at", 0.0)
	var frame := Things.plain(look.colour)
	m.tint = Color(1, 1, 1, 0.9)
	m.quad(Mason.paint(look.front, {glass = 0.8}), [Vector3(x - w / 2, 0, out), Vector3(x + w / 2, 0, out), Vector3(x + w / 2, h, out), Vector3(x - w / 2, h, out)], Rect2(0.012, 0.012, 0.976, 0.976))
	m.tint = Color.WHITE
	for side in [-1, 1]:
		var e: float = x + side * w / 2
		var c := [Vector3(e, 0, out), Vector3(e, 0, 0)] if side > 0 else [Vector3(e, 0, 0), Vector3(e, 0, out)]
		m.quad(frame, [c[0], c[1], c[1] + Vector3(0, h, 0), c[0] + Vector3(0, h, 0)], Rect2(0, 0, 0.1, 1), 0.7)
	m.box(frame, Vector3(x, h - 0.02, out / 2 + 0.04), Vector3(w + 0.16, 0.12, out + 0.16), 1.5)
	m.solid(Vector3(x, 0, out / 2), Vector3(w, 3, out))
	if look.has("cloth"):
		Things.awning(m, Vector3(x - w / 2 + 0.15, h - 0.62, out + 0.02), w - 0.3, look.cloth, Color(0.96, 0.92, 0.82), 1.25)
	if look.has("name"):
		sign_(m.at * Vector3(x, h - 0.33, out + 0.04), m.at.basis, look.name, look.get("letters", 0.42))


## Words on a shop. They are part of the language to read, so they stay in French.
func sign_(place: Vector3, turn: Basis, text: String, height := 0.42) -> void:
	var s := Label3D.new()
	s.text = text
	s.font = preload("res://assets/fonts/EBGaramond.ttf")
	s.font_size = 96
	s.pixel_size = height / 96.0
	s.modulate = Color(0.98, 0.84, 0.50)
	s.outline_modulate = Color(0.20, 0.11, 0.05, 0.9)
	s.outline_size = 14
	s.transform = Transform3D(turn, place)
	s.shaded = false
	s.double_sided = false
	add_child(s)
	signs.append(s)


func _row(m: Mason, turn: Basis, start: Vector3, along: Vector3, houses: Array) -> void:
	var at := start
	for look in houses:
		m.at = Transform3D(turn, at + along * look.w / 2)
		house(m, look.w, look.floors, look.wall, look)
		at += along * look.w
	m.at = Transform3D.IDENTITY


func _west() -> void:
	var m := Mason.new()
	# From north to south; every width is chosen so that the shops stand at SPOTS.
	_row(m, EAST, Vector3(-3.5, 0, -46), Vector3(0, 0, 1), [
		{w = 7.0, floors = 3, wall = "wall-terra"},
		{w = 6.5, floors = 4, wall = "wall-cream", arches = true, door_at = 1.4},
		{w = 11.0, floors = 3, wall = "wall-ochre", door = "door-blue", door_at = 0.0, arches = true},
		{w = 7.5, floors = 4, wall = "wall-rose"},
		{w = 11.0, floors = 3, wall = "wall-cream", front = "front-bakery", wide = 5.6, high = 3.6, colour = Color(0.72, 0.53, 0.10), cloth = Color(0.80, 0.56, 0.16), name = "BOULANGERIE"},
		{w = 7.0, floors = 3, wall = "wall-terra", door = "door-green"},
		{w = 5.0, floors = 2, wall = "wall-ochre", door_at = 0.0},
		{w = 10.0, floors = 3, wall = "wall-rose", front = "front-books", wide = 5.4, high = 3.6, colour = Color(0.10, 0.25, 0.16), name = "LIBRAIRIE GIRARD", letters = 0.36},
		{w = 8.0, floors = 2, wall = "wall-cream", front = "front-gifts", wide = 5.2, high = 3.5, colour = Color(0.10, 0.18, 0.42), name = "CADEAUX"},
		{w = 8.0, floors = 4, wall = "wall-ochre", arches = true},
		{w = 11.0, floors = 3, wall = "wall-terra"},
	])
	m.at = Transform3D(EAST, SPOTS.school)
	sign_(m.at * Vector3(0, 3.35, 0.16), EAST, "ÉCOLE DE FRANÇAIS", 0.36)
	for x in [-3.6, 3.6]:
		Things.pot(m, Vector3(x, 0, 0.6), 1.0)
	_ivy(m, Vector3(-4.4, 7.2, 0.12), 2.6, 5.4)
	m.at = Transform3D(EAST, SPOTS.bakery)
	for x in [-4.4, 4.4]:
		Things.pot(m, Vector3(x, 0, 0.55), 0.9)
	m.at = Transform3D(EAST, SPOTS.books)
	_ivy(m, Vector3(3.9, 6.6, 0.12), 2.2, 4.6)
	for x in [3.6]: # a box with old books
		m.box(Things.wood(Things.DARK_WOOD), Vector3(x, 0.55, 0.55), Vector3(1.5, 0.28, 0.6), 1)
		m.box(Things.wood(), Vector3(x, 0, 0.55), Vector3(1.3, 0.55, 0.45), 1)
		m.solid(Vector3(x, 0, 0.55), Vector3(1.5, 0.9, 0.6))
		books(m, Vector3(x - 0.68, 0.72, 0.62), 1.36, 0.3)
	m.at = Transform3D.IDENTITY
	for z in [-38.0, -18.5, 1.5, 21.0, 36.0]:
		Things.lamp(m, Vector3(-3.5, 3.7, z), PI / 2, true)
	_add(m)


func _ivy(m: Mason, top: Vector3, w: float, h: float) -> void:
	m.quad(Mason.paint("ivy", {cut = 1.0, sway = 0.01}), [top + Vector3(-w / 2, -h, 0.08), top + Vector3(w / 2, -h, 0.08), top + Vector3(w / 2, 0, 0.02), top + Vector3(-w / 2, 0, 0.02)], Rect2(0, 0, 1, 1), 0.85, 1.0, Vector2(1, 0.2))


## Books side by side, from the left end of a shelf.
func books(m: Mason, left: Vector3, width: float, tall := 0.34) -> void:
	var covers := [Color(0.55, 0.15, 0.13), Color(0.14, 0.28, 0.20), Color(0.16, 0.20, 0.42), Color(0.60, 0.42, 0.18), Color(0.38, 0.22, 0.14), Color(0.70, 0.62, 0.46), Color(0.34, 0.12, 0.24)]
	var x := 0.0
	while x < width - 0.05:
		var t := random.randf_range(0.035, 0.08)
		var h := tall * random.randf_range(0.70, 1.0)
		m.box(Things.plain(covers[random.randi() % covers.size()]), left + Vector3(x + t / 2, 0, random.randf_range(-0.02, 0.0)), Vector3(t * 0.94, h, 0.2), 0.6, 0.8)
		x += t
		if random.randf() < 0.06:
			x += 0.08


func _east() -> void:
	var m := Mason.new()
	# The block between the street and the quay. A covered passage runs through it.
	_row(m, WEST, Vector3(3.5, 0, -38), Vector3(0, 0, 1), [
		{w = 7.4, floors = 3, wall = "wall-rose", deep = 5.7},
		{w = 6.8, floors = 4, wall = "wall-ochre", deep = 5.7, arches = true},
	])
	_row(m, EAST, Vector3(14.9, 0, -38), Vector3(0, 0, 1), [
		{w = 7.4, floors = 3, wall = "wall-cream", deep = 5.7},
		{w = 6.8, floors = 3, wall = "wall-terra", deep = 5.7},
	])
	_passage(m)
	_row(m, WEST, Vector3(3.5, 0, -20.2), Vector3(0, 0, 1), [
		{w = 8.0, floors = 4, wall = "wall-cream", deep = 5.7},
	])
	_row(m, EAST, Vector3(14.9, 0, -20.2), Vector3(0, 0, 1), [
		{w = 8.0, floors = 3, wall = "wall-ochre", deep = 5.7},
	])
	# The café closes the block towards the square.
	m.at = Transform3D(SOUTH, Vector3(9.2, 0, -5.0))
	house(m, 11.4, 3, "wall-ochre", {deep = 7.2, front = "front-cafe", front_at = -0.6, wide = 6.4, high = 3.6, colour = Color(0.45, 0.10, 0.09), cloth = Color(0.68, 0.16, 0.14), name = "CAFÉ ANTOINE"})
	m.at = Transform3D(WEST, Vector3(3.5, 0, -8.6))
	for f in 3:
		for c in [-1.7, 1.7]:
			_window(m, Vector3(c, 3.9 + 3.05 * f + 0.55, 0.01), Vector2(1.08, 1.8), Mason.paint("shutter", {tone = SHUTTERS[0]}))
	m.at = Transform3D(EAST, Vector3(14.9, 0, -8.6))
	for f in 3:
		for c in [-1.7, 1.7]:
			_window(m, Vector3(c, 3.9 + 3.05 * f + 0.55, 0.01), Vector2(1.08, 1.8), Mason.paint("shutter", {tone = SHUTTERS[0]}))
	m.at = Transform3D.IDENTITY
	for z in [-30.0, -14.0]:
		Things.lamp(m, Vector3(3.5, 3.7, z), -PI / 2, true)
	_add(m)


## Houses that close the view at both ends of the street, and walls that nobody can pass.
func _ends() -> void:
	var m := Mason.new()
	_row(m, SOUTH, Vector3(-9.0, 0, -46.0), Vector3(1, 0, 0), [
		{w = 9.0, floors = 4, wall = "wall-rose", deep = 7.0, door = "door-green"},
		{w = 8.0, floors = 3, wall = "wall-cream", deep = 7.0, arches = true},
		{w = 8.4, floors = 3, wall = "wall-ochre", deep = 7.0},
	])
	_row(m, NORTH, Vector3(8.0, 0, 47.0), Vector3(-1, 0, 0), [
		{w = 9.0, floors = 4, wall = "wall-ochre", deep = 7.0, arches = true},
		{w = 9.0, floors = 3, wall = "wall-terra", deep = 7.0},
	])
	# The quay ends at a wall with greenery.
	var stone := Things.stone()
	for z in [-45.6, 44.0]:
		m.box(stone, Vector3(20.0, 0, z), Vector3(10.0, 2.3, 0.6), 1.6, 0.8)
		m.box(stone, Vector3(20.0, 2.3, z), Vector3(10.3, 0.16, 0.8), 1.6)
		m.solid(Vector3(20.0, 0, z), Vector3(12.0, 6, 0.8))
		for x in [16.4, 18.6, 20.8, 23.0]:
			Things.pot(m, Vector3(x, 0, z + (0.9 if z < 0 else -0.9)), 1.2)
	m.solid(Vector3(0, 0, -46.3), Vector3(16, 6, 0.8))
	m.solid(Vector3(0, 0, 46.6), Vector3(16, 6, 0.8))
	_add(m)


## The traboule: an arched corridor through the block, 3.6 m wide, with rooms above it.
func _passage(m: Mason) -> void:
	var mid := Vector3(9.2, 0, -22.0)
	var pink := Mason.paint("wall-rose")
	var stone := Things.stone()
	var high := 2.7
	for side in [-1, 1]: # inner walls and the vault, seen from inside
		var wall: float = side * 1.25
		var z: float = mid.z + wall
		var corners := [Vector3(3.5, 0, z), Vector3(14.9, 0, z), Vector3(14.9, high, z), Vector3(3.5, high, z)]
		if side > 0:
			corners = [corners[1], corners[0], corners[3], corners[2]]
		m.quad(pink, corners, Rect2(0, 0, 3.2, 0.8), 0.62, 0.72)
		m.solid(Vector3(9.2, 0, mid.z + side * 1.55), Vector3(11.4, 4, 0.6))
	var arc := 8
	for k in arc:
		var a := [PI * k / arc, PI * (k + 1) / arc]
		var on := func(t: float, x: float) -> Vector3: return Vector3(x, high + sin(t) * 1.0, mid.z - cos(t) * 1.25)
		m.quad(pink, [on.call(a[0], 3.5), on.call(a[0], 14.9), on.call(a[1], 14.9), on.call(a[1], 3.5)], Rect2(0, k * 0.1, 3, 0.1), 0.60, 0.60)
	for x in [5.4, 7.3, 9.2, 11.1, 13.0]: # ribs of stone
		for k in arc:
			var a := [PI * k / arc, PI * (k + 1) / arc]
			var on := func(t: float, r: float) -> Vector3: return Vector3(x, high + sin(t) * r * 0.8, mid.z - cos(t) * r)
			m.quad(stone, [on.call(a[0], 1.10) + Vector3(-0.12, 0, 0), on.call(a[0], 1.10) + Vector3(0.12, 0, 0), on.call(a[1], 1.10) + Vector3(0.12, 0, 0), on.call(a[1], 1.10) + Vector3(-0.12, 0, 0)], Rect2(0, 0, 0.2, 0.3), 0.7, 0.7)
			for face in [-0.12, 0.12]:
				var rim := [on.call(a[0], 1.25), on.call(a[1], 1.25), on.call(a[1], 1.10), on.call(a[0], 1.10)].map(func(v): return v + Vector3(face, 0, 0))
				if face > 0:
					rim.reverse()
				m.quad(stone, rim, Rect2(0, 0, 0.2, 0.1), 0.7, 0.7)
		for side in [-1, 1]:
			m.box(stone, Vector3(x, 0, mid.z + side * 1.18), Vector3(0.24, high, 0.15), 1.2, 0.6)
	_floor(m, "paving", Vector2(3.5, mid.z - 1.25), Vector2(14.9, mid.z + 1.25), 0.02, 2.0, {tone = Color(0.75, 0.72, 0.70)})
	Things.lamp(m, Vector3(8.2, 2.6, mid.z - 1.2), 0, true)
	# Outside: a gate of stone and two floors above it, on both sides.
	for face in [[WEST, 3.5], [EAST, 14.9]]:
		m.at = Transform3D(face[0], Vector3(face[1], 0, mid.z))
		var w := 3.6
		m.box(pink, Vector3(0, 3.95, -2.85), Vector3(w, 6.2, 5.7), 4.0)
		for side in [-1, 1]:
			m.box(stone, Vector3(side * 1.52, 0, -0.1), Vector3(0.56, 3.95, 0.4), 1.3, 0.75)
		for k in arc:
			var a := [PI * k / arc, PI * (k + 1) / arc]
			var low := func(t: float) -> Vector3: return Vector3(-cos(t) * 1.25, high + sin(t) * 1.0, 0.1)
			m.quad(stone, [low.call(a[0]), low.call(a[1]), Vector3(low.call(a[1]).x, 3.95, 0.1), Vector3(low.call(a[0]).x, 3.95, 0.1)], Rect2(k * 0.15, 0, 0.15, 0.5))
			m.quad(stone, [low.call(a[0]), low.call(a[0]) + Vector3(0, 0, -0.5), low.call(a[1]) + Vector3(0, 0, -0.5), low.call(a[1])], Rect2(0, 0, 0.2, 0.3), 0.7, 0.8)
		m.box(stone, Vector3(0, 3.95, 0), Vector3(w, 0.2, 0.3), 1.3)
		for f in 2:
			_window(m, Vector3(0, 4.7 + f * 3.0, 0.01), Vector2(1.08, 1.8), Mason.paint("shutter", {tone = SHUTTERS[1]}), "window-arched")
		m.box(stone, Vector3(0, 10.05, 0.05), Vector3(w + 0.1, 0.2, 0.5), 1.6)
		_roof(m, w, 10.2, 5.7)
	m.at = Transform3D.IDENTITY


func _square() -> void:
	var m := Mason.new()
	Things.fountain(m, Vector3(9.0, 0, 9.5))
	for k in [[6.2, 17.5, 7.2], [6.4, 27.0, 7.8], [16.0, 3.0, 8.2], [15.6, 12.5, 7.4], [15.6, 25.5, 8.0], [15.6, 35.0, 7.6], [15.6, -14.0, 7.8], [15.6, -25.0, 7.4]]:
		Things.tree(m, Vector3(k[0], 0, k[1]), k[2], int(k[1] * 7))
	for b in [[Vector3(5.4, 0, 11.0), PI / 2], [Vector3(9.0, 0, 14.2), PI], [Vector3(17.6, 0, 8.0), PI / 2], [Vector3(17.6, 0, 30.0), PI / 2], [Vector3(17.6, 0, -18.0), PI / 2]]:
		Things.bench(m, b[0], b[1])
	# The terrace of the café.
	var chairs := Color(0.62, 0.24, 0.16)
	for t in [Vector3(5.6, 0, -2.0), Vector3(8.6, 0, -1.0), Vector3(11.8, 0, -2.0)]:
		Things.table(m, t, Color(0.86, 0.30, 0.22) if t.x != 8.6 else Color(0.95, 0.92, 0.82))
		Things.chair(m, t + Vector3(-0.75, 0, 0), PI / 2, chairs)
		Things.chair(m, t + Vector3(0.75, 0, 0), -PI / 2, chairs)
	Things.umbrella(m, Vector3(5.6, 0, -1.4), Color(0.72, 0.18, 0.15), Color(0.95, 0.90, 0.78))
	Things.umbrella(m, Vector3(11.8, 0, -1.4), Color(0.72, 0.18, 0.15), Color(0.95, 0.90, 0.78))
	for x in [4.2, 13.6]:
		Things.pot(m, Vector3(x, 0, -3.6), 1.1)
	# The bicycles to hire stand under a small roof.
	var hut := Vector3(12.6, 0, 21.4)
	for x in [-2.4, 2.4]:
		for z in [-0.9, 0.9]:
			m.tube(Things.wood(), hut + Vector3(x, 0, z), hut + Vector3(x, 2.5, z), 0.06)
	m.at = Transform3D(NORTH, hut + Vector3(0, 0, -1.1))
	Things.awning(m, Vector3(-2.7, 3.2, 0), 5.4, Color(0.16, 0.42, 0.40), Color(0.95, 0.90, 0.78), 0.9)
	m.at = Transform3D(SOUTH, hut + Vector3(0, 0, -1.1))
	Things.awning(m, Vector3(-2.7, 3.2, 0), 5.4, Color(0.16, 0.42, 0.40), Color(0.95, 0.90, 0.78), 2.4)
	m.at = Transform3D.IDENTITY
	sign_(hut + Vector3(0, 2.62, -2.05), NORTH, "VÉLOS", 0.5)
	for k in 4:
		var paints := [Color(0.72, 0.14, 0.12), Color(0.12, 0.34, 0.50), Color(0.86, 0.62, 0.16), Color(0.16, 0.42, 0.30)]
		Things.bike(m, hut + Vector3(-1.7 + k * 1.1, 0, 0.2), PI, paints[k])
	for z in [2.0, 15.5, 31.0]:
		Things.lamp(m, Vector3(4.2, 0, z))
	# Houses close the square in the south.
	_row(m, NORTH, Vector3(15.0, 0, 39.0), Vector3(-1, 0, 0), [
		{w = 5.6, floors = 3, wall = "wall-rose", deep = 7.0},
		{w = 5.9, floors = 4, wall = "wall-cream", deep = 7.0, arches = true, door = "door-blue"},
	])
	_market(m)
	_add(m)


## A stall with flowers and fruit.
func _market(m: Mason) -> void:
	var keep := Things.shift(m, Vector3(8.4, 0, 31.5), PI)
	m.box(Things.wood(), Vector3(0, 0, 0), Vector3(3.2, 0.85, 1.0), 1.2)
	m.solid(Vector3.ZERO, Vector3(3.2, 1.2, 1.0))
	for x in [-1.55, 1.55]:
		m.tube(Things.wood(), Vector3(x, 0, 0.45), Vector3(x, 2.2, 0.45), 0.04)
		m.tube(Things.wood(), Vector3(x, 0, -0.45), Vector3(x, 2.7, -0.45), 0.04)
	Things.awning(m, Vector3(-1.7, 2.75, -0.5), 3.4, Color(0.18, 0.42, 0.24), Color(0.96, 0.91, 0.80), 1.5)
	var fruit := [Color(0.80, 0.16, 0.12), Color(0.92, 0.56, 0.12), Color(0.52, 0.66, 0.18), Color(0.45, 0.16, 0.35)]
	for k in 4:
		var x := -1.2 + k * 0.8
		m.box(Things.wood(Things.DARK_WOOD), Vector3(x, 0.85, 0.12), Vector3(0.68, 0.14, 0.6), 1)
		for n in 12:
			var spot := Vector3(x - 0.24 + (n % 4) * 0.16, 1.0, -0.08 + (n / 4) * 0.17)
			m.turned(Things.plain(fruit[k]), spot, [Vector2(0.0, -0.06), Vector2(0.075, 0.0), Vector2(0.0, 0.075)], 6)
	for x in [-1.9, 1.9]:
		m.card(Mason.paint("flowers", {cut = 1.0, sway = 0.01}), Vector3(x, 0.0, 0.7), Vector2(0.9, 0.5), 0.3)
		m.card(Mason.paint("flowers", {cut = 1.0, sway = 0.01}), Vector3(x, 0.0, 0.3), Vector2(0.9, 0.5), -0.4)
	m.at = keep


func _quay() -> void:
	var m := Mason.new()
	var stone := Things.stone()
	# A low wall with pillars, open at the steps to the boats.
	for k in 30:
		var z := -45.0 + k * 3.0
		m.box(stone, Vector3(24.2, 0, z), Vector3(0.55, 1.05, 0.55), 1.2, 0.8)
		m.box(stone, Vector3(24.2, 0, z + 1.5), Vector3(0.34, 0.80, 2.5), 1.4, 0.8)
		m.box(stone, Vector3(24.2, 0.80, z + 1.5), Vector3(0.48, 0.12, 2.5), 1.4)
	m.solid(Vector3(24.3, 0, 0), Vector3(0.6, 3, 92))
	m.quad(stone, [Vector3(24.5, -3, 46), Vector3(24.5, -3, -46), Vector3(24.5, 0, -46), Vector3(24.5, 0, 46)], Rect2(0, 0, 40, 1.4), 0.6, 0.95)
	for z in [-33.0, -20.0, -6.0, 8.0, 20.0, 33.0]:
		Things.lamp(m, Vector3(23.2, 0, z))
	Things.boat(m, Vector3(27.4, -1.35, 4.0), 0.06, Color(0.14, 0.30, 0.42))
	Things.boat(m, Vector3(27.2, -1.35, -12.0), PI + 0.08, Color(0.62, 0.16, 0.12))
	Things.boat(m, Vector3(27.6, -1.35, 24.0), 0.1, Color(0.20, 0.40, 0.28))
	_add(m)
	water = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(100, 180)
	plane.subdivide_width = 40
	plane.subdivide_depth = 60
	water.mesh = plane
	water.position = Vector3(74, -1.5, 0)
	var wet := ShaderMaterial.new()
	wet.shader = preload("res://shaders/water.gdshader")
	wet.set_shader_parameter("painting", preload("res://assets/street/water.webp"))
	wet.set_shader_parameter("brush", Mason.BRUSH)
	water.material_override = wet
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


## Two long paintings: the hill in the west and the other bank of the river.
func _far() -> void:
	add_child(_panorama("hill", 74, 74, PI, 1.7, -2.0, Rect2(0.33, 0.05, 0.64, 0.80), 0.24))
	add_child(_panorama("far-bank", 82, 27, 0.0, 1.7, -3.2, Rect2(0.03, 0.05, 0.94, 0.70), 0.28))


## Part of a wide cylinder around the street, seen from inside. Its edges melt into the sky.
func _panorama(picture: String, radius: float, high: float, middle: float, width: float, foot: float, uv: Rect2, fade: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across := 28
	var rows := [0.0, 1.0 - fade, 1.0]
	for i in across:
		for j in 2:
			var corner := func(a: int, b: int) -> void:
				var u := float(i + a) / across
				var v: float = rows[j + b]
				var t := middle + (u - 0.5) * width * (1.0 if cos(middle) > 0 else -1.0)
				var side := smoothstep(0.0, 0.16, u) * smoothstep(1.0, 0.84, u)
				st.set_color(Color(1, 1, 1, side * (1.0 if j + b < 2 else 0.0)))
				st.set_uv(Vector2(uv.position.x + uv.size.x * u, uv.end.y - uv.size.y * v))
				st.add_vertex(Vector3(8 + cos(t) * radius, foot + high * v, sin(t) * radius))
			for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				corner.call(c[0], c[1])
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/backdrop.gdshader")
	m.set_shader_parameter("painting", load("res://assets/street/%s.webp" % picture))
	m.set_shader_parameter("brush", Mason.BRUSH)
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Lines of small flags over the street. They only hang there when the city celebrates.
func _festive() -> void:
	var m := Mason.new()
	var colours := [Color(0.80, 0.20, 0.16), Color(0.95, 0.80, 0.36), Color(0.20, 0.40, 0.62), Color(0.95, 0.92, 0.84), Color(0.30, 0.52, 0.30)]
	for k in 9:
		var z := -34.0 + k * 8.0
		_line(m, Vector3(-3.4, 6.6, z), Vector3(3.6 if z < -4 else 6.4, 6.2, z + 2.0), colours, k)
	for k in 5:
		_line(m, Vector3(9.0, 2.8, 9.5), Vector3(9.0, 5.4, 9.5) + Vector3(cos(k * TAU / 5), 0, sin(k * TAU / 5)) * 7.0, colours, k)
	party = m.finish(false)
	party.visible = false
	add_child(party)


func _line(m: Mason, a: Vector3, b: Vector3, colours: Array, k: int) -> void:
	var count := int(a.distance_to(b) / 0.42)
	var along := (b - a).normalized()
	var before := a
	for n in count + 1:
		var t := float(n) / count
		var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * 0.8, 0)
		m.tube(Things.wood(), before, p + Vector3(0, 0.0001, 0), 0.008, 3)
		before = p
		if n % 2 == 1:
			m.quad(Things.plain(colours[(n / 2 + k) % colours.size()], {sway = 0.12, cut = 1.0}), [p + along * 0.13 - Vector3(0, 0.34, 0), p + along * 0.13 - Vector3(0, 0.34, 0), p + along * 0.27, p], Rect2(0, 0, 0.1, 0.1), 1, 1, Vector2(1, 0))


## Letters are not painted by the street shader, so they learn here whether their place has colour.
func colour_signs(state: Dictionary, bloom: float) -> void:
	for s in signs:
		var life := bloom
		for place in state:
			var at: Vector3 = SPOTS[place]
			if Vector2(at.x - s.position.x, at.z - s.position.z).length() < state[place] - 2.0:
				life = 1.0
		s.modulate = Color(0.62, 0.55, 0.45).lerp(Color(0.98, 0.84, 0.50), life)


## Gives a place its colours. `glow` lights the edge while they are still growing.
static func spring(place: String, reach: float, glow := 0.0) -> void:
	var at: Vector3 = SPOTS[place]
	RenderingServer.global_shader_parameter_set("spring_%d" % (SPRINGS.find(place) + 1), Vector4(at.x, at.z, reach, glow))


## Day, evening and night, from 0 to 1 each.
## Light from the windows and the lamp, while the city itself is out of sight.
func indoors() -> void:
	RenderingServer.global_shader_parameter_set("evening", 0.0)
	RenderingServer.global_shader_parameter_set("night", 0.0)
	sun.shadow_enabled = false
	sun.light_color = Color(1.0, 0.86, 0.66)
	sun.light_energy = 0.72
	environment.ambient_light_color = Color(0.92, 0.80, 0.70)
	environment.ambient_light_energy = 0.50


func hour(evening: float, night: float) -> void:
	sun.shadow_enabled = true
	RenderingServer.global_shader_parameter_set("evening", evening)
	RenderingServer.global_shader_parameter_set("night", night)
	sun.light_color = Color(1.0, 0.90, 0.74).lerp(Color(1.0, 0.62, 0.38), evening).lerp(Color(0.45, 0.55, 0.95), night)
	sun.light_energy = lerpf(lerpf(1.0, 0.92, evening), 0.30, night)
	environment.ambient_light_color = Color(0.68, 0.72, 0.86).lerp(Color(0.72, 0.60, 0.78), evening).lerp(Color(0.32, 0.36, 0.62), night)
	environment.ambient_light_energy = lerpf(0.46, 0.42, night)
	environment.fog_light_color = Color(0.86, 0.84, 0.80).lerp(Color(0.90, 0.66, 0.56), evening).lerp(Color(0.12, 0.14, 0.26), night)
