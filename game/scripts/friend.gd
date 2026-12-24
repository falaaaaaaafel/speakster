class_name Friend
extends CharacterBody3D
## Camille. She walks along, waits, and shows the way when the traveller seems lost.

var figure: Person
var leader: Player
var home := Vector3.INF # where she stands when she teaches; otherwise she follows
var hint := Vector3.INF # the place of the current quest
var calls: Callable
var _still := 0.0
var _stuck := 0.0
var _facing := 0.0
var talking := false


func _init() -> void:
	collision_layer = 0
	collision_mask = 1
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.24
	shape.shape.height = 1.6
	shape.position.y = 0.82
	add_child(shape)
	figure = Cast.companion()
	add_child(figure)
	figure.play("idle")


func place(at: Vector3, turn: float) -> void:
	global_position = at
	velocity = Vector3.ZERO
	_facing = turn
	figure.rotation.y = turn


func face(who: Node3D) -> void:
	var to := who.global_position - global_position
	_facing = atan2(to.x, to.z)


func _physics_process(delta: float) -> void:
	if leader == null:
		return
	var me := global_position
	var you := leader.global_position
	var goal := me
	var gap := me.distance_to(you)
	if talking:
		pass
	elif home != Vector3.INF:
		goal = home
	else:
		var resting := leader.velocity.length() < 0.3 and not leader.busy
		_still = _still + delta if resting else 0.0
		if absf(you.y - me.y) > 6.0 or gap > 26.0:
			place(leader.global_position - Vector3(sin(leader.facing), 0, cos(leader.facing)) * 1.6 + Vector3(0, 0.1, 0), leader.facing)
			return
		if _still > 9.0 and hint != Vector3.INF and you.distance_to(hint) > 9.0:
			goal = you + (hint - you).slide(Vector3.UP).normalized() * 4.0
			if _still < 9.0 + delta * 1.5 and calls.is_valid():
				calls.call("here")
			if _still > 22.0:
				_still = 0.0
		elif gap > 2.6:
			var side := Vector3(cos(leader.facing), 0, -sin(leader.facing)) * 1.1
			goal = you - Vector3(sin(leader.facing), 0, cos(leader.facing)) * 1.1 + side
	var way := (goal - me).slide(Vector3.UP)
	var speed := 0.0
	if way.length() > 0.3:
		speed = clampf(way.length() * 1.5, 1.2, 8.6 if leader.riding else 5.4)
		_facing = atan2(way.x, way.z)
	elif not talking and gap < 6.0 and home == Vector3.INF:
		face(leader)
	var flat := velocity.slide(Vector3.UP).move_toward(way.normalized() * speed, 14.0 * delta)
	velocity = Vector3(flat.x, velocity.y - 14.0 * delta, flat.z)
	move_and_slide()
	if is_on_floor():
		velocity.y = 0
	var real := get_real_velocity().slide(Vector3.UP).length()
	_stuck = _stuck + delta if speed > 1.0 and real < 0.3 else 0.0
	if _stuck > 2.5: # around a corner that she cannot find: she turns up behind the traveller
		_stuck = 0.0
		place((home if home != Vector3.INF else you - Vector3(sin(leader.facing), 0, cos(leader.facing)) * 1.4) + Vector3(0, 0.1, 0), _facing)
	figure.rotation.y = lerp_angle(figure.rotation.y, _facing, 1.0 - exp(-9.0 * delta))
	if talking:
		return
	if real > 2.6:
		figure.play("jog", clampf(real / 3.6, 0.8, 1.7))
	elif real > 0.25:
		figure.play("walk", clampf(real / 1.25, 0.7, 1.8))
	else:
		figure.play("idle")
