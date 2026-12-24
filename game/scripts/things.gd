class_name Things
## Things that stand in the street and in the rooms, built where the mason is working.

const IRON := {tone = Color(0.20, 0.20, 0.22)}
const DARK_WOOD := {tone = Color(0.62, 0.48, 0.40)}


static func wood(look := {}) -> Material: return Mason.paint("wood", look)
static func stone(look := {}) -> Material: return Mason.paint("stone", look)
static func iron() -> Material: return Mason.paint("stone", IRON)
static func plain(colour: Color, look := {}) -> Material: return Mason.paint("wall-cream", {tone = Color(colour * 1.12, 1.0)}.merged(look))


static func shift(m: Mason, foot: Vector3, turn := 0.0) -> Transform3D:
	var keep := m.at
	m.at = keep * Transform3D(Basis(Vector3.UP, turn), foot)
	return keep


## A street lamp on a post, or on an arm at a wall when `arm` is set.
static func lamp(m: Mason, foot: Vector3, turn := 0.0, arm := false) -> void:
	var keep := shift(m, foot, turn)
	var top := Vector3(0, 3.5, 0)
	if arm:
		m.tube(iron(), Vector3(0, 0.2, 0), Vector3(0, 0.55, 0.75), 0.03)
		m.tube(iron(), Vector3(0, 0.55, 0), Vector3(0, 0.55, 0.8), 0.03)
		top = Vector3(0, -0.15, 0.75)
	else:
		m.turned(iron(), Vector3.ZERO, [Vector2(0.2, 0), Vector2(0.2, 0.25), Vector2(0.1, 0.45), Vector2(0.06, 1.0), Vector2(0.05, 3.2), Vector2(0.12, 3.35), Vector2(0.05, 3.5)], 8)
		m.solid(Vector3.ZERO, Vector3(0.3, 3, 0.3))
	var light := plain(Color(1.0, 0.86, 0.55), {glow = Color(1.0, 0.72, 0.34, 1.0)})
	m.turned(light, top, [Vector2(0.10, 0), Vector2(0.19, 0.46)], 6)
	m.turned(iron(), top, [Vector2(0.24, 0.44), Vector2(0.20, 0.52), Vector2(0.07, 0.66), Vector2(0.02, 0.78)], 6)
	m.turned(iron(), top, [Vector2(0.02, -0.06), Vector2(0.12, 0.0)], 6)
	m.at = keep


static func bench(m: Mason, foot: Vector3, turn := 0.0) -> void:
	var keep := shift(m, foot, turn)
	for x in [-0.75, 0.75]:
		m.box(iron(), Vector3(x, 0, 0), Vector3(0.07, 0.42, 0.42), 1)
		m.tube(iron(), Vector3(x, 0.4, -0.2), Vector3(x, 0.9, -0.32), 0.03, 5)
	for k in 4:
		m.box(wood(DARK_WOOD), Vector3(0, 0.42, -0.18 + k * 0.125), Vector3(1.8, 0.045, 0.105), 1.4)
	for k in 3:
		m.box(wood(DARK_WOOD), Vector3(0, 0.55 + k * 0.13, -0.25 - k * 0.03), Vector3(1.8, 0.1, 0.035), 1.4)
	m.solid(Vector3(0, 0, -0.05), Vector3(1.8, 0.6, 0.5))
	m.at = keep


static func pot(m: Mason, foot: Vector3, size := 1.0, picture := "bush") -> void:
	var clay := plain(Color(0.80, 0.52, 0.38))
	m.turned(clay, foot, [Vector2(0.20, 0) * size, Vector2(0.30, 0.42) * size, Vector2(0.34, 0.42) * size, Vector2(0.34, 0.52) * size, Vector2(0.27, 0.52) * size, Vector2(0.24, 0.46) * size, Vector2(0.0, 0.46) * size], 10)
	var plant := Mason.paint(picture, {cut = 1.0, sway = 0.015})
	for k in 2:
		m.card(plant, foot + Vector3(0, 0.40, 0) * size, Vector2(1.15, 1.2) * size, k * PI / 2 + 0.4)
	m.solid(foot, Vector3(0.6, 1, 0.6) * size)


## A plane tree, as they stand on the quays of Lyon: a pale trunk and a wide, light crown.
static func tree(m: Mason, foot: Vector3, height := 7.5, seed_ := 1) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var bark := plain(Color(0.66, 0.60, 0.48))
	var fork := foot + Vector3(r.randf_range(-0.2, 0.2), height * 0.42, r.randf_range(-0.2, 0.2))
	m.turned(bark, foot, [Vector2(0.34, 0), Vector2(0.24, 0.5), Vector2(0.20, height * 0.42)], 8, 1.0, 0.75)
	m.solid(foot, Vector3(0.6, 3, 0.6))
	var leaves := Mason.paint("branch", {cut = 1.0, sway = 0.05})
	var crown := foot + Vector3(0, height * 0.72, 0)
	for k in 6:
		var a := TAU * k / 6 + r.randf_range(-0.3, 0.3)
		var tip := crown + Vector3(cos(a) * height * 0.22, r.randf_range(-0.4, 0.5), sin(a) * height * 0.22)
		m.tube(bark, fork, tip, 0.11, 5, 0.03)
	for k in 46:
		var a := k * 2.39996
		var up := 1.0 - 2.0 * (k + 0.5) / 46
		var out := Vector3(cos(a) * sqrt(1 - up * up), up * 0.72, sin(a) * sqrt(1 - up * up))
		var spot := crown + out * height * r.randf_range(0.24, 0.34)
		var side := Vector3(-out.z, r.randf_range(-0.4, 0.4), out.x).normalized() * height * r.randf_range(0.14, 0.19)
		var rise := side.cross(out).normalized() * side.length()
		if rise.y < 0:
			rise = -rise
		m.tint = Color.WHITE * r.randf_range(0.78, 1.18)
		m.quad(leaves, [spot - side - rise, spot + side - rise, spot + side + rise, spot - side + rise], Rect2(0, 0, 1, 1), 0.86, 1.05, Vector2(1, 1), (out + Vector3.UP * 0.5).normalized())
	m.tint = Color.WHITE


static func table(m: Mason, foot: Vector3, cloth := Color.TRANSPARENT) -> void:
	m.turned(iron(), foot, [Vector2(0.24, 0), Vector2(0.22, 0.04), Vector2(0.04, 0.10), Vector2(0.035, 0.70)], 8)
	m.turned(wood(), foot, [Vector2(0.02, 0.70), Vector2(0.44, 0.70), Vector2(0.44, 0.745), Vector2(0.0, 0.746)], 16)
	if cloth.a > 0:
		m.turned(plain(cloth), foot, [Vector2(0.50, 0.50), Vector2(0.455, 0.755), Vector2(0.0, 0.757)], 12)
	m.solid(foot, Vector3(0.7, 0.8, 0.7))


static func chair(m: Mason, foot: Vector3, turn := 0.0, colour := Color(0.55, 0.36, 0.24)) -> void:
	var keep := shift(m, foot, turn)
	var frame := wood({tone = Color(colour * 1.4, 1)})
	for x in [-0.18, 0.18]:
		m.tube(frame, Vector3(x, 0, 0.18), Vector3(x, 0.45, 0.17), 0.02, 5)
		m.tube(frame, Vector3(x, 0, -0.20), Vector3(x, 0.92, -0.24), 0.02, 5)
	m.box(frame, Vector3(0, 0.44, 0), Vector3(0.44, 0.04, 0.42), 1)
	for y in [0.62, 0.78]:
		m.box(frame, Vector3(0, y, -0.225), Vector3(0.38, 0.09, 0.025), 1)
	m.at = keep


static func umbrella(m: Mason, foot: Vector3, a: Color, b: Color) -> void:
	m.tube(wood(), foot, foot + Vector3(0, 2.75, 0), 0.03)
	for k in 8:
		var t := [TAU * k / 8, TAU * (k + 1) / 8]
		var rim := func(x: float, y: float) -> Vector3: return foot + Vector3(cos(x) * 1.45, y, -sin(x) * 1.45)
		var cloth := plain(a if k % 2 == 0 else b, {sway = 0.02})
		var top := foot + Vector3(0, 2.8, 0)
		m.quad(cloth, [rim.call(t[0], 2.3), rim.call(t[1], 2.3), top, top], Rect2(0, 0, 0.5, 0.5))
		m.quad(cloth, [rim.call(t[0], 2.1), rim.call(t[1], 2.1), rim.call(t[1], 2.3), rim.call(t[0], 2.3)], Rect2(0, 0, 0.4, 0.1), 0.9, 1, Vector2(1, 0))
	m.solid(foot, Vector3(0.2, 2, 0.2))


## Cloth over a shop window, in two colours.
static func awning(m: Mason, left: Vector3, width: float, a: Color, b: Color, reach := 1.1) -> void:
	var stripes := int(width / 0.42)
	var w := width / stripes
	for k in stripes:
		var cloth := plain(a if k % 2 == 0 else b, {sway = 0.015})
		var x := left.x + k * w
		m.quad(cloth, [Vector3(x, left.y - 0.55, left.z + reach), Vector3(x + w, left.y - 0.55, left.z + reach), Vector3(x + w, left.y, left.z), Vector3(x, left.y, left.z)], Rect2(k * 0.2, 0, 0.2, 0.6), 1.05, 0.9)
		m.quad(cloth, [Vector3(x, left.y - 0.8, left.z + reach), Vector3(x + w, left.y - 0.8, left.z + reach), Vector3(x + w, left.y - 0.55, left.z + reach), Vector3(x, left.y - 0.55, left.z + reach)], Rect2(k * 0.2, 0.6, 0.2, 0.2), 0.88, 1, Vector2(1, 0))


## A bicycle that points along +z. The rider's hands, seat and feet are fixed by people.json.
static func bike(m: Mason, foot: Vector3, turn: float, colour: Color, wheels := true) -> void:
	var keep := shift(m, foot, turn)
	var frame := plain(colour)
	var seat := Vector3(0, 0.90, -0.10)
	var crank := Vector3(0, 0.33, 0.13)
	var head := Vector3(0, 0.86, 0.46)
	var back := Vector3(0, 0.34, -0.42)
	var front := Vector3(0, 0.34, 0.66)
	for rod in [[seat, crank], [crank, head], [seat + Vector3(0, -0.12, 0.03), head + Vector3(0, -0.06, 0.01)], [crank, back], [seat + Vector3(0, -0.2, 0.05), back], [head + Vector3(0, 0.12, -0.03), front]]:
		m.tube(frame, rod[0], rod[1], 0.02, 6)
	m.box(wood({tone = Color(0.45, 0.28, 0.18)}), seat + Vector3(0, 0, -0.02), Vector3(0.15, 0.05, 0.26), 0.5)
	m.tube(iron(), head + Vector3(0, 0.1, 0), Vector3(0, 1.05, 0.50), 0.017)
	m.tube(iron(), Vector3(-0.25, 1.08, 0.44), Vector3(0, 1.05, 0.50), 0.014)
	m.tube(iron(), Vector3(0.25, 1.08, 0.44), Vector3(0, 1.05, 0.50), 0.014)
	m.ring(iron(), crank + Vector3(0.05, 0, 0), 0.09, 0.012, 12)
	m.box(wood(), Vector3(0, 0.72, 0.80), Vector3(0.36, 0.24, 0.26), 0.6)
	if wheels:
		wheel(m, back)
		wheel(m, front)
	m.solid(Vector3(0, 0, 0.1), Vector3(0.4, 1, 1.6))
	m.at = keep


static func wheel(m: Mason, centre: Vector3) -> void:
	m.ring(iron(), centre, 0.315, 0.022, 22)
	for k in 6:
		var d := Vector3(0, cos(PI * k / 6), sin(PI * k / 6)) * 0.31
		m.tube(plain(Color(0.7, 0.7, 0.7)), centre - d, centre + d, 0.004, 3)
	m.tube(iron(), centre - Vector3(0.05, 0, 0), centre + Vector3(0.05, 0, 0), 0.03)


## A bowl of water on a pillar in an eight-sided basin.
static func fountain(m: Mason, foot: Vector3) -> void:
	m.turned(stone(), foot, [Vector2(2.3, 0), Vector2(2.3, 0.12), Vector2(2.05, 0.14), Vector2(2.05, 0.62), Vector2(2.15, 0.70), Vector2(1.8, 0.72), Vector2(1.75, 0.5)], 12, 1.2, 0.62)
	var pool := Mason.paint("water", {tone = Color(0.62, 0.74, 0.92)})
	m.turned(pool, foot, [Vector2(1.78, 0.56), Vector2(0.0, 0.57)], 12, 2.0)
	m.turned(pool, foot, [Vector2(0.9, 1.80), Vector2(0.0, 1.81)], 12, 2.0)
	m.turned(stone(), foot, [Vector2(0.5, 0.3), Vector2(0.45, 0.7), Vector2(0.2, 0.9), Vector2(0.26, 1.2), Vector2(0.16, 1.5), Vector2(0.95, 1.75), Vector2(1.0, 1.85), Vector2(0.88, 1.83), Vector2(0.2, 1.72), Vector2(0.18, 2.1), Vector2(0.3, 2.3), Vector2(0.12, 2.5), Vector2(0.16, 2.7), Vector2(0.0, 2.85)], 12, 0.8)
	m.solid(foot, Vector3(4.2, 1.2, 4.2))


static func boat(m: Mason, foot: Vector3, turn: float, colour: Color) -> void:
	var keep := shift(m, foot, turn)
	var hull := plain(colour)
	var outline := [[-2.3, 0.5], [-1.4, 0.85], [0.6, 0.9], [1.7, 0.55], [2.5, 0.0]]
	for k in outline.size() - 1:
		var a: Array = outline[k]
		var b: Array = outline[k + 1]
		m.quad(hull, [Vector3(b[1] * 0.7, -0.3, b[0]), Vector3(a[1] * 0.7, -0.3, a[0]), Vector3(a[1], 0.5, a[0]), Vector3(b[1], 0.5, b[0])], Rect2(k * 0.3, 0, 0.3, 0.3))
		m.quad(hull, [Vector3(-a[1] * 0.7, -0.3, a[0]), Vector3(-b[1] * 0.7, -0.3, b[0]), Vector3(-b[1], 0.5, b[0]), Vector3(-a[1], 0.5, a[0])], Rect2(k * 0.3, 0, 0.3, 0.3))
		m.quad(wood(), [Vector3(-a[1], 0.32, a[0]), Vector3(-b[1], 0.32, b[0]), Vector3(b[1], 0.32, b[0]), Vector3(a[1], 0.32, a[0])], Rect2(0, k * 0.4, 1, 0.4), 1, 1, Vector2.ZERO, Vector3.UP)
	m.quad(hull, [Vector3(-0.35, -0.3, -2.3), Vector3(0.35, -0.3, -2.3), Vector3(0.5, 0.5, -2.3), Vector3(-0.5, 0.5, -2.3)].map(func(v): return v * Vector3(-1, 1, 1)))
	m.box(plain(Color(0.9, 0.87, 0.78)), Vector3(0, 0.32, -0.9), Vector3(1.1, 0.8, 1.2), 1)
	m.at = keep
