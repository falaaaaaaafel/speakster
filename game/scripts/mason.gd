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


## One material per painting and use. `look` may set tone, glass, cut and sway.
static func paint(picture: String, look := {}) -> ShaderMaterial:
	var name := picture + str(look)
	if not paints.has(name):
		var m := ShaderMaterial.new()
		m.shader = LEAVES if look.has("cut") or look.has("sway") else STREET
		m.set_shader_parameter("painting", load("res://assets/street/%s.webp" % picture) if not picture.begins_with("res://") else load(picture))
		m.set_shader_parameter("brush", BRUSH)
		for k in look:
			m.set_shader_parameter(k, look[k])
		paints[name] = m
	return paints[name]


func _part(m: Material) -> Dictionary:
	if not parts.has(m):
		parts[m] = {v = PackedVector3Array(), n = PackedVector3Array(), u = PackedVector2Array(), w = PackedVector2Array(), c = PackedColorArray()}
	return parts[m]


## Four corners seen from the front: bottom left, bottom right, top right, top left. `low` and
## `high` darken the bottom and the top, `loose` lets the top or the bottom move in the wind.
func quad(m: Material, corners: Array, uv := Rect2(0, 0, 1, 1), low := 1.0, high := 1.0, loose := Vector2.ZERO, normal := Vector3.ZERO) -> void:
	var p := _part(m)
	var q: Array = corners.map(func(c): return at * c)
	var n: Vector3 = (at.basis * normal).normalized() if normal != Vector3.ZERO else (q[1] - q[0]).cross(q[3] - q[0]).normalized()
	var uvs := [Vector2(uv.position.x, uv.end.y), uv.end, Vector2(uv.end.x, uv.position.y), uv.position]
	var colours := [tint * low, tint * low, tint * high, tint * high]
	for i in [0, 3, 2, 0, 2, 1]:
		p.v.append(q[i])
		p.n.append(n)
		p.u.append(uvs[i])
		p.w.append(Vector2(loose.x if i < 2 else loose.y, 0))
		p.c.append(Color(colours[i], tint.a))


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
				p.u.append(Vector2(angle / TAU * maxf(1, roundf(TAU * maxf(a.x, b.x) / tile)), -spots[i].y / tile))
				p.w.append(Vector2.ZERO)
				p.c.append(Color(tint * lerpf(low, 1.0, clampf(spots[i].y - foot.y, 0, 1)), tint.a))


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
