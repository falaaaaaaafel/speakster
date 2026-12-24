class_name Eye
extends Camera3D
## The camera. It follows the traveller over the shoulder, comes close when people talk, and
## glides on its own for the big moments.

const FAR := 3.6
const HEIGHT := 1.52

enum Mode { FOLLOW, TALK, GLIDE }

var mode := Mode.FOLLOW
var target: Node3D
var yaw := 0.0
var pitch := -0.16
var distance := FAR
var room: Room
var still := false # for people who want less motion
var _look := Vector3.ZERO
var _goal := Transform3D.IDENTITY
var _lens := 62.0
var _free := 0.0


func _ready() -> void:
	fov = _lens
	near = 0.08
	far = 260.0


func turn(by: Vector2) -> void:
	yaw = wrapf(yaw - by.x, -PI, PI)
	pitch = clampf(pitch - by.y, -1.0, 0.45)
	_free = 1.6


func follow(who: Node3D, snap := false) -> void:
	target = who
	mode = Mode.FOLLOW
	_lens = 62.0
	if snap:
		yaw = who.rotation.y + PI
		pitch = -0.16
		_look = who.global_position + Vector3.UP * HEIGHT
		global_transform = _behind()


## Beside the shoulder of `me`, close to the face of `other`, who stands on the left of the picture:
## the words stand on the right. In a duel (`tight`) the face comes closer still.
func talk(me: Node3D, other: Node3D, tight := false) -> void:
	mode = Mode.TALK
	var head: Vector3 = other.eyes() if other.has_method("eyes") else other.global_position + Vector3.UP * 1.6
	var along := (other.global_position - me.global_position).slide(Vector3.UP).normalized()
	var side := along.cross(Vector3.UP)
	var place := head - along * (1.45 if tight else 1.6) - side * 0.42 + Vector3.UP * 0.04
	_lens = 32.0 if tight else 36.0
	var high := tan(deg_to_rad(_lens / 2.0))
	var shape := get_viewport().get_visible_rect().size
	var turned := Basis.looking_at(head - place)
	turned = Basis(Vector3.UP, -atan(0.60 * high * shape.x / shape.y)) * turned * Basis(Vector3.RIGHT, -atan(0.36 * high))
	_goal = Transform3D(turned, place)


func glide(from: Vector3, to: Vector3, lens := 60.0) -> void:
	mode = Mode.GLIDE
	_goal = Transform3D(Basis.IDENTITY, from).looking_at(to)
	_lens = lens


func _behind() -> Transform3D:
	var turned := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var side := turned.x * (0.28 if room else 0.42)
	var wish := (2.7 if room else distance)
	var eye := _look + side + turned.z * wish
	if room:
		var p := room.to_local(eye)
		var edge := Vector3(room.size.x / 2 - 0.25, 0, room.size.z / 2 - 0.25)
		p = Vector3(clampf(p.x, -edge.x, edge.x), clampf(p.y, 0.4, room.size.y - 0.3), clampf(p.z, -edge.z, edge.z))
		eye = room.to_global(p)
	else:
		var ray := PhysicsRayQueryParameters3D.create(_look, eye + turned.z * 0.3, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit:
			eye = _look + side + turned.z * maxf(0.7, _look.distance_to(hit.position) - 0.35)
		eye.y = maxf(eye.y, 0.25)
	return Transform3D(turned, eye).looking_at(_look + side * 0.8)


func _process(delta: float) -> void:
	fov = lerpf(fov, _lens, 1.0 - exp(-5.0 * delta))
	if mode != Mode.FOLLOW:
		var pace := 1.0 - exp(-(3.4 if mode == Mode.TALK else 0.9) * delta)
		global_transform = _goal if still else global_transform.interpolate_with(_goal, pace)
		return
	if target == null:
		return
	_free = maxf(0.0, _free - delta)
	var speed := 0.0
	if target is Player:
		speed = target.velocity.slide(Vector3.UP).length()
		distance = lerpf(distance, FAR + (1.0 if target.riding else 0.0) + speed * 0.10, 1.0 - exp(-2.0 * delta))
		if _free == 0.0 and speed > 0.5: # swings behind the traveller when nobody moves the mouse
			var behind: float = target.facing + PI
			var pull := 0.7 if not target.riding else 1.7
			yaw = lerp_angle(yaw, behind, (1.0 - exp(-pull * delta)) * clampf(1.4 - absf(angle_difference(yaw, behind)) / PI * 1.6, 0.0, 1.0))
	_look = _look.lerp(target.global_position + Vector3.UP * HEIGHT, 1.0 - exp(-14.0 * delta))
	var wish := _behind()
	global_transform = global_transform.interpolate_with(wish, 1.0 - exp(-18.0 * delta))
