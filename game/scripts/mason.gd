class_name Mason
extends RefCounted
## Builds everything of one place into a single mesh with one surface per painting, which keeps
## the number of things to draw small. Lengths are metres; `at` moves and turns what is built.

const STREET := preload("res://shaders/street.gdshader")
const LEAVES := preload("res://shaders/leaves.gdshader")
const BRUSH := preload("res://assets/street/brush.png")

static var paints := {}

var at := Transform3D.IDENTITY
var tint := Color.WHITE
var parts := {}
var solids: Array = [] # places that nobody can walk through


## One material per painting and use. `look` may set glass, cut, sway and glow. A `tone` colours the
## painting and is kept in the mesh, so any number of colours stays one thing to draw.
static func paint(picture: String, look := {}) -> ShaderMaterial:
	var name := picture + str(look)
	if not paints.has(name):
		var m := ShaderMaterial.new()
		if look.has("tone"):
			var rest := look.duplicate()
			rest.erase("tone")
			m.set_meta("tone", (look.tone as Color).srgb_to_linear())
			m.set_meta("base", paint(picture, rest))
			paints[name] = m
			return m
		m.shader = LEAVES if look.has("cut") or look.has("sway") else STREET
		m.set_shader_parameter("painting", load("res://assets/street/%s.webp" % picture) if not picture.begins_with("res://") else load(picture))
		m.set_shader_parameter("brush", BRUSH)
		for k in look:
			m.set_shader_parameter(k, look[k])
		paints[name] = m
	return paints[name]


func _part(m: Material) -> Dictionary:
	if m.has_meta("base"):
		m = m.get_meta("base")
	if not parts.has(m):
		parts[m] = {v = PackedVector3Array(), n = PackedVector3Array(), u = PackedVector2Array(), w = PackedVector2Array(), c = PackedColorArray()}
	return parts[m]


## Colours are stored at half their strength, so that they can also brighten.
func _shade(m: Material, light: float) -> Color:
	var c: Color = tint * m.get_meta("tone", Color.WHITE) * light * 0.5
	c.a = tint.a
	return c


## Four corners seen from the front: bottom left, bottom right, top right, top left. `low` and
## `high` darken the bottom and the top, `loose` lets the top or the bottom move in the wind.
func quad(m: Material, corners: Array, uv := Rect2(0, 0, 1, 1), low := 1.0, high := 1.0, loose := Vector2.ZERO, normal := Vector3.ZERO) -> void:
	var p := _part(m)
	var q: Array = corners.map(func(c): return at * c)
	var n: Vector3 = (at.basis * normal).normalized() if normal != Vector3.ZERO else (q[1] - q[0]).cross(q[3] - q[0]).normalized()
	var uvs := [Vector2(uv.position.x, uv.end.y), uv.end, Vector2(uv.end.x, uv.position.y), uv.position]
	var colours := [_shade(m, low), _shade(m, low), _shade(m, high), _shade(m, high)]
	for i in [0, 3, 2, 0, 2, 1]:
		p.v.append(q[i])
		p.n.append(n)
		p.u.append(uvs[i])
		p.w.append(Vector2(loose.x if i < 2 else loose.y, 0))
		p.c.append(colours[i])


## A box standing on `foot`. `tile` is how many metres one repeat of the painting covers.
func box(m: Material, foot: Vector3, size: Vector3, tile := 2.0, low := 1.0, high := 1.0, bottom := false) -> void:
	var a := foot - Vector3(size.x / 2, 0, size.z / 2)
	var b := a + size
	var side := func(p: Vector3, q: Vector3, length: float) -> void:
		quad(m, [Vector3(p.x, a.y, p.z), Vector3(q.x, a.y, q.z), Vector3(q.x, b.y, q.z), Vector3(p.x, b.y, p.z)], Rect2(p.x / tile, -b.y / tile, length / tile, size.y / tile), low, high)
	side.call(Vector3(a.x, 0, b.z), Vector3(b.x, 0, b.z), size.x)
	side.call(Vector3(b.x, 0, b.z), Vector3(b.x, 0, a.z), size.z)
	side.call(Vector3(b.x, 0, a.z), Vector3(a.x, 0, a.z), size.x)
	side.call(Vector3(a.x, 0, a.z), Vector3(a.x, 0, b.z), size.z)
	quad(m, [Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z)], Rect2(a.x / tile, a.z / tile, size.x / tile, size.z / tile), high, high)
	if bottom:
		quad(m, [Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z)], Rect2(0, 0, size.x / tile, size.z / tile), low, low)


## A round thing given by its outline: pairs of radius and height from the bottom to the top.
func turned(m: Material, foot: Vector3, outline: Array, sides := 10, tile := 1.0, low := 1.0) -> void:
	var p := _part(m)
	for k in outline.size() - 1:
		var a: Vector2 = outline[k]
		var b: Vector2 = outline[k + 1]
		var slope := Vector2(b.y - a.y, a.x - b.x).normalized()
		for s in sides:
			var t := [TAU * s / sides, TAU * (s + 1) / sides]
			var ring := func(r: Vector2, angle: float) -> Vector3: return foot + Vector3(cos(angle) * r.x, r.y, -sin(angle) * r.x)
			var spots := [ring.call(a, t[0]), ring.call(a, t[1]), ring.call(b, t[1]), ring.call(b, t[0])]
			for i in [0, 3, 2, 0, 2, 1]:
				var angle: float = t[1] if i in [1, 2] else t[0]
				p.v.append(at * spots[i])
				p.n.append((at.basis * Vector3(cos(angle) * slope.x, slope.y, -sin(angle) * slope.x)).normalized())
				if slope.y > 0.9: # lies flat, so the picture is laid on from above
					p.u.append(Vector2(spots[i].x - foot.x, spots[i].z - foot.z) / tile)
				else:
					p.u.append(Vector2(angle / TAU * maxf(1, roundf(TAU * maxf(a.x, b.x) / tile)), -spots[i].y / tile))
				p.w.append(Vector2.ZERO)
				p.c.append(_shade(m, lerpf(low, 1.0, clampf(spots[i].y - foot.y, 0, 1))))


## A straight rod between two points.
func tube(m: Material, a: Vector3, b: Vector3, radius: float, sides := 6, end := -1.0) -> void:
	var keep := at
	var up := (b - a).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	at = keep * Transform3D(Basis(side, up, side.cross(up)), a)
	turned(m, Vector3.ZERO, [Vector2(radius, 0), Vector2(radius if end < 0 else end, a.distance_to(b))], sides, 0.5)
	at = keep


## A ring around the local x axis, such as a wheel.
func ring(m: Material, centre: Vector3, radius: float, thick: float, sides := 20) -> void:
	for s in sides:
		var p := [TAU * s / sides, TAU * (s + 1) / sides]
		var on := func(t: float, r: float, x: float) -> Vector3: return centre + Vector3(x, cos(t) * r, sin(t) * r)
		var o := radius + thick
		var i := radius - thick
		quad(m, [on.call(p[0], o, thick), on.call(p[1], o, thick), on.call(p[1], o, -thick), on.call(p[0], o, -thick)])
		quad(m, [on.call(p[0], i, thick), on.call(p[1], i, thick), on.call(p[1], o, thick), on.call(p[0], o, thick)])
		quad(m, [on.call(p[0], o, -thick), on.call(p[1], o, -thick), on.call(p[1], i, -thick), on.call(p[0], i, -thick)])


## A picture standing upright that is seen from both sides, such as a plant. `loose` moves its top.
func card(m: Material, foot: Vector3, size: Vector2, turn := 0.0, loose := 1.0, uv := Rect2(0, 0, 1, 1)) -> void:
	var side := Vector3(cos(turn), 0, sin(turn)) * size.x / 2
	quad(m, [foot - side, foot + side, foot + side + Vector3.UP * size.y, foot - side + Vector3.UP * size.y], uv, 0.8, 1.0, Vector2(0, loose), at.basis.inverse() * Vector3(0.45, 0.75, 0.45))


## Nobody walks through this box. `foot` is the middle of its bottom.
func solid(foot: Vector3, size: Vector3) -> void:
	solids.append([at * Transform3D(Basis.IDENTITY, foot + Vector3.UP * size.y / 2), size])


func body() -> StaticBody3D:
	var b := StaticBody3D.new()
	for s in solids:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = s[1]
		shape.transform = s[0]
		b.add_child(shape)
	solids = []
	return b


## Finishes the mesh. Everything built so far becomes one node.
func finish(shadows := true) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for m in parts:
		var p: Dictionary = parts[m]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = p.v
		arrays[Mesh.ARRAY_NORMAL] = p.n
		arrays[Mesh.ARRAY_TEX_UV] = p.u
		arrays[Mesh.ARRAY_TEX_UV2] = p.w
		arrays[Mesh.ARRAY_COLOR] = p.c
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parts = {}
	return node
