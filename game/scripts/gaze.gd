class_name Gaze
extends SkeletonModifier3D
## Eyes that look at somebody, a head that follows them, and a chest that breathes.
##
## Works on top of the recorded movement: the recording turns the body, this only adds what is
## missing until the face points at `at`.

const REACH := 4.5 # nobody stares across the street
const HEAD := Vector2(1.05, 0.42) # how far a head turns from the chest, sideways and up
const EYES := Vector2(0.42, 0.24)

var at: Node3D # somebody, or something, to look at
var keen := 0.8 # how much of the way the head goes; the eyes do the rest
var breath := 1.0
var _turn := Vector2.ZERO
var _look := Vector2.ZERO
var _dart := Vector2.ZERO # small jumps that eyes always make
var _next := 0.0
var _time := randf() * 9.0
var _bones := {}
var _front := {} # which way of the bone is the way of the face


func _ready() -> void:
	var s := get_skeleton()
	for n in ["Spine1", "Spine2", "Neck", "Head", "LEye", "REye"]:
		_bones[n] = s.find_bone("Bip01 " + n)
		_front[n] = s.get_bone_global_rest(_bones[n]).basis.inverse() * Vector3.BACK


func _process_modification_with_delta(delta: float) -> void:
	var s := get_skeleton()
	_time += delta
	var air := sin(_time * 1.55) * 0.011 * breath
	_lean(s, "Spine1", Basis(Vector3.RIGHT, -air))
	_lean(s, "Neck", Basis(Vector3.RIGHT, air * 0.8))
	var goal := _wanted(s)
	var quick := 1.0 - exp(-4.5 * delta)
	_turn = _turn.lerp(goal * keen, quick)
	for step in [["Neck", 0.38], ["Head", 0.62]]:
		_lean(s, step[0], _way(_turn * step[1]))
	_next -= delta
	if _next <= 0.0:
		_next = randf_range(0.5, 2.6)
		_dart = Vector2(randfn(0, 0.030), randfn(0, 0.018)) if at else Vector2(randfn(0, 0.13), randfn(0, 0.05))
	var rest := Vector2.ZERO
	if goal != Vector2.ZERO:
		rest = goal - _turn
	_look = _look.lerp((rest + _dart).clamp(-EYES, EYES), 1.0 - exp(-28.0 * delta))
	for eye in ["LEye", "REye"]:
		_lean(s, eye, _way(_look))


## A turn sideways (x) and up (y).
func _way(turn: Vector2) -> Basis:
	return Basis(Vector3.UP, turn.x) * Basis(Vector3.RIGHT, -turn.y)


func _lean(s: Skeleton3D, bone: String, by: Basis) -> void:
	var pose := s.get_bone_global_pose(_bones[bone])
	pose.basis = by * pose.basis
	s.set_bone_global_pose(_bones[bone], pose)


## How far the face has to turn from where the recording points it.
func _wanted(s: Skeleton3D) -> Vector2:
	if not is_instance_valid(at) or not at.is_inside_tree():
		return Vector2.ZERO
	var place: Vector3 = at.eyes() if at.has_method("eyes") else at.global_position
	var head := s.get_bone_global_pose(_bones.Head)
	var to := s.global_transform.affine_inverse() * place - (head.origin + Vector3.UP * 0.09)
	if to.length() > REACH or to.length() < 0.25:
		return Vector2.ZERO
	var face: Vector3 = head.basis * _front.Head
	var chest: Vector3 = s.get_bone_global_pose(_bones.Spine2).basis * _front.Spine2
	var side := atan2(to.x, to.z)
	var from_chest := wrapf(side - atan2(chest.x, chest.z), -PI, PI)
	if absf(from_chest) > 1.75:
		return Vector2.ZERO
	var most := clampf(from_chest, -HEAD.x, HEAD.x) - from_chest
	var up := clampf(atan2(to.y, Vector2(to.x, to.z).length()), -HEAD.y, HEAD.y)
	return Vector2(wrapf(side + most - atan2(face.x, face.z), -PI, PI), up - atan2(face.y, Vector2(face.x, face.z).length()))
