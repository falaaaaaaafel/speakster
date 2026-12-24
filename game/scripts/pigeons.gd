class_name Pigeons
extends MultiMeshInstance3D
## A flock that pecks on the square and flies up when somebody comes too close.

const COUNT := 14
var who: Node3D
var _home: Vector3
var _spots: Array[Vector3] = []
var _phase: Array[float] = []
var _up := 0.0 # 0 on the ground, 1 in the air
var _time := 0.0


func _init(home: Vector3) -> void:
	_home = home
	var m := Mason.new()
	var grey := Things.plain(Color(0.46, 0.48, 0.55))
	m.turned(grey, Vector3(0, 0.05, 0), [Vector2(0, 0), Vector2(0.055, 0.035), Vector2(0.06, 0.08), Vector2(0.03, 0.12), Vector2(0, 0.13)], 6)
	m.turned(Things.plain(Color(0.24, 0.40, 0.36)), Vector3(0, 0.13, 0.055), [Vector2(0.026, 0), Vector2(0.024, 0.05), Vector2(0, 0.075)], 6)
	m.quad(grey, [Vector3(-0.03, 0.11, -0.05), Vector3(0.03, 0.11, -0.05), Vector3(0.03, 0.09, -0.17), Vector3(-0.03, 0.09, -0.17)], Rect2(0, 0, 0.1, 0.1), 0.9, 0.9)
	for side in [-1, 1]:
		var w := [Vector3(0.0, 0.12, 0.04), Vector3(side * 0.15, 0.13, 0.0), Vector3(side * 0.13, 0.12, -0.08), Vector3(0.0, 0.12, -0.06)]
		m.quad(Things.plain(Color(0.58, 0.60, 0.66)), w if side < 0 else [w[3], w[2], w[1], w[0]], Rect2(0, 0, 0.1, 0.1))
	var body := m.finish(false)
	var first: MeshInstance3D = body if body is MeshInstance3D else body.find_children("*", "MeshInstance3D", true, false)[0]
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = first.mesh
	if first.material_override:
		material_override = first.material_override
	multimesh.instance_count = COUNT
	body.queue_free()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(home - Vector3(12, 1, 12), Vector3(24, 14, 24))
	for k in COUNT:
		_spots.append(home + Vector3(randf_range(-2.2, 2.2), 0, randf_range(-1.8, 1.8)))
		_phase.append(randf() * TAU)


func _process(delta: float) -> void:
	_time += delta
	var near := who != null and who.global_position.distance_to(_home) < 3.4
	if near and _up < 0.05:
		App.sound("wings", -6)
	_up = move_toward(_up, 1.0 if near or (_up > 0.05 and _up < 1.0 and who and who.global_position.distance_to(_home) < 7.0) else 0.0, delta * (0.9 if near else 0.28))
	for k in COUNT:
		var p := _phase[k]
		var a := p + _time * 0.8
		var sky := _home + Vector3(cos(a) * (5.0 + k % 3), 5.5 + sin(p * 3.0) * 1.4, sin(a) * (5.0 + k % 4))
		var t := smoothstep(0.0, 1.0, clampf(_up * 1.3 - (k % 5) * 0.06, 0.0, 1.0))
		var spot := _spots[k].lerp(sky, t)
		var peck := maxf(0.0, sin(_time * 2.2 + p * 5.0)) * 0.55 * (1.0 - t)
		var turn := lerp_angle(p * 2.0, -a, t)
		var flap := 1.0 + sin(_time * 22.0 + p) * 0.7 * t
		multimesh.set_instance_transform(k, Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, peck) * Basis.from_scale(Vector3(1.0 + 0.8 * t * absf(flap - 1.0), 1, 1)), spot + Vector3(0, 0.05 * (flap - 1.0) * t, 0)))
