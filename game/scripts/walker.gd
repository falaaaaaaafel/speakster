class_name Walker
extends Node3D
## Somebody who strolls along a line through the city, stops now and then, and greets back.

var figure: Person
var path: Array
var pace := 1.15
var about: Node3D # the traveller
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
	figure.go(pace)


func _ready() -> void:
	figure.regard(about, 0.55)


func greet(who: Node3D) -> void:
	var to := who.global_position - global_position
	rotation.y = atan2(to.x, to.z)
	_rest = 2.6
	figure.once("interact")


func dance(on: bool) -> void:
	set_process(not on)
	if on:
		figure.play("dance", randf_range(0.9, 1.1))
	else:
		figure.go(pace)


## Turns round when people are talking on the way ahead.
func give_way(to: Vector3) -> void:
	var away := position - to
	var way: Vector3 = path[_at] - position
	if away.length() < 5.0 and way.dot(away) < 0.0 and _rest <= 0.0:
		_turn()


func _turn() -> void:
	_step = -_step
	_at = clampi(_at + _step, 0, path.size() - 1)


## The way from the line between the traveller and the camera to here.
func _off() -> Vector3:
	var a := about.global_position
	var b := about.get_viewport().get_camera_3d().global_position
	a.y = 0
	b.y = 0
	var line := b - a
	var near := a + line * clampf((position - a).dot(line) / maxf(line.length_squared(), 0.01), 0.0, 1.0)
	return position - near


## Nobody walks through the traveller, or between them and the camera.
func _aside(off: Vector3) -> Vector3:
	var d := off.length()
	return off.normalized() * clampf(1.3 - d, 0.0, 1.0) * 3.0 if d > 0.02 else Vector3(1, 0, 0)


func _process(delta: float) -> void:
	if _rest > 0.0:
		_rest -= delta
		if _rest <= 0.0:
			figure.go(pace)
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
	var off := _off()
	if about.busy and off.length() < 2.8 and way.dot(off) < 0.0: # somebody is talking there
		_turn()
		return
	position += (way.normalized() * pace + _aside(off)) * delta
	rotation.y = lerp_angle(rotation.y, atan2(way.x, way.z), 1.0 - exp(-6.0 * delta))


func eyes() -> Vector3:
	return figure.eyes()
