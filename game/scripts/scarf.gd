class_name Scarf
## A silk scarf: a folded band around the neck and two ends that hang over the chest.

const AROUND := 44
const ACROSS := 11

static var _mesh: ArrayMesh
static var _silk: Texture2D


## The middle of the ring is the joint of the neck.
static func make() -> ArrayMesh:
	if _mesh:
		return _mesh
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sheet(tool, AROUND, ACROSS, func(u: float, v: float) -> Vector3:
		var a := u * TAU
		# From inside at the top over the fold to outside at the bottom.
		var bulge := sin(v * PI)
		var folds := 0.0045 * sin(v * 26.0 + sin(a * 2.0) * 1.7) + 0.003 * sin(a * 9.0 + v * 7.0)
		var r := lerpf(0.060, 0.098, v) + bulge * 0.016 + folds
		var y := lerpf(0.050, -0.030, v) + bulge * 0.020 - 0.018 * (0.5 + 0.5 * cos(a)) * v
		return Vector3(sin(a) * r, y - 0.012 * cos(a), cos(a) * r * 1.10 + 0.030))
	for side in [-1.0, 1.0]:
		var long := 0.21 if side > 0 else 0.16
		_sheet(tool, 14, 6, func(u: float, v: float) -> Vector3:
			var wide: float = lerpf(0.018, 0.046, smoothstep(0.0, 0.5, u))
			var x: float = 0.030 + side * 0.016 + (v - 0.5) * wide * 2.0 * 0.62 + side * u * 0.022
			return Vector3(x, -0.030 - u * long, 0.136 + 0.010 * sin(v * 9.0 + u * 2.0) * u - u * u * 0.012 + (0.006 if side > 0 else 0.0)))
	# The knot.
	_sheet(tool, 12, 8, func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var b := (v - 0.5) * PI
		return Vector3(0.030 + sin(a) * cos(b) * 0.021, -0.024 + sin(b) * 0.019, 0.132 + cos(a) * cos(b) * 0.017))
	tool.index()
	tool.generate_normals()
	tool.generate_tangents()
	_mesh = tool.commit()
	return _mesh


static func _sheet(tool: SurfaceTool, many: int, rows: int, at: Callable) -> void:
	for i in many:
		for j in rows:
			for corner in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var u := float(i + corner[0]) / many
				var v := float(j + corner[1]) / rows
				tool.set_uv(Vector2(u * 0.6, v * 0.2))
				tool.add_vertex(at.call(u, v))


static func silk(colour: Color) -> ShaderMaterial:
	var p := ShaderMaterial.new()
	p.shader = Person.SHADER
	p.set_shader_parameter("brush", Person.BRUSH)
	if _silk == null:
		var white := Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
		white.fill(Color(0.62, 0.62, 0.62))
		_silk = ImageTexture.create_from_image(white)
	p.set_shader_parameter("picture", _silk)
	var only := Image.create_empty(1, 1, false, Image.FORMAT_RGB8)
	only.set_pixel(0, 0, Color(0, 1, 0))
	p.set_shader_parameter("mask", ImageTexture.create_from_image(only))
	var c := colour.srgb_to_linear()
	p.set_shader_parameter("second_dye", Vector4(c.r, c.g, c.b, 1.0))
	p.set_shader_parameter("second_light", Color(0.62, 0.62, 0.62).srgb_to_linear().g)
	return p
