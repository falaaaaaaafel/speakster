class_name Walker
extends Node3D
## Somebody who strolls along a line through the city, stops now and then, and greets back.

var figure: Person
var path: Array
var pace := 1.15
var _at := 0
var _step := 1
var _rest := 0.0


func _init(n: int, path_: Array) -> void:
	path = path_
	figure = Cast.passer(n)
	add_child(figure)
	pace = 1.0 + (n % 4) * 0.12
	_at = n % path.size()
	position = path[_at]
	figure.play("walk", pace / 1.05)


func greet(who: Node3D) -> void:
	var to := who.global_position - global_position
	rotation.y = atan2(to.x, to.z)
	_rest = 2.6
	figure.once("interact")


func dance(on: bool) -> void:
	set_process(not on)
	figure.play("dance" if on else "walk", randf_range(0.9, 1.1))


func _process(delta: float) -> void:
	if _rest > 0.0:
		_rest -= delta
		if _rest <= 0.0:
			figure.play("walk", pace / 1.05)
		return
	var way: Vector3 = path[_at] - position
	if way.length() < 0.15:
		_at += _step
		if _at >= path.size() or _at < 0:
			_step = -_step
			_at = clampi(_at + _step * 2, 0, path.size() - 1)
		if randf() < 0.18:
			_rest = randf_range(2.0, 5.0)
			figure.play("idle")
		return
	position += way.normalized() * pace * delta
	rotation.y = lerp_angle(rotation.y, atan2(way.x, way.z), 1.0 - exp(-6.0 * delta))
