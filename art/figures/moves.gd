extends SceneTree
## Turns recorded movements of real people into the movements of the game.
##
## Usage: godot --headless --path <any project> -s moves.gd -- <Microsoft-Rocketbox> <game/assets/figures>
##
## The recordings come from the Microsoft Rocketbox library (MIT). The library has no man who walks
## at an ordinary pace, so men take the women's recording with calmer hips and wider arms. Cycling
## and carrying a tray are not in the library at all: arms and legs reach for the handlebar, the
## pedals and the tray.

const FPS := 30.0
const ROOT := "Bip01"
const SPINE := ["Bip01 Spine", "Bip01 Spine1", "Bip01 Spine2", "Bip01 Neck", "Bip01 Head"]
const LEGS := ["Bip01", "Bip01 Pelvis", "Bip01 L Thigh", "Bip01 L Calf", "Bip01 L Foot", "Bip01 L Toe0", "Bip01 R Thigh", "Bip01 R Calf", "Bip01 R Foot", "Bip01 R Toe0"]
const FACE := ["Eye", "Jaw", "Lip", "Tongue", "Mouth", "Masseter", "Caninus", "Cheek", "brow", "Nose", "Nub", "Footsteps", "Helper"]
const REFERENCE := {f = "Adults/Female_Adult_01", m = "Adults/Male_Adult_08"}

## name in the game: recording. A star marks one that goes on and on.
const MOVES := {
	"idle1*": "idle_neutral_01", "idle2*": "idle_neutral_02", "idle3*": "idle_neutral_03", "idle4*": "idle_breathe_01",
	"look1": "idle_look_around_01", "look2": "idle_look_around_02",
	"talk1*": "gestic_talk_neutral_01", "talk2*": "gestic_talk_neutral_02", "talk3*": "gestic_talk_relaxed_01", "glad*": "gestic_talk_excited_01",
	"listen1*": "gestic_listen_neutral_01", "listen2*": "gestic_listen_neutral_02",
	"yes": "gestic_listen_accept_01", "yes2": "gestic_listen_accept_02", "no": "gestic_listen_deny_01",
	"think": "gestic_thoughtful_01", "shrug": "gestic_shrug_01", "laugh": "gestic_laugh_low",
	"wave": "wave_01", "clap": "claphands_01", "cheer": "cheer_01", "dance*": "dancing_neutral",
	"sit*": "sit_chair_idle_neutral_01", "sit2*": "sit_chair_idle_neutral_02",
}
const STEPS := {"walk*": "f_walk_neutral", "stroll*": "f_walk_neutral_03", "brisk*": "f_walk_fast_01", "jog*": "f_run_neutral", "run*": "f_run_fast_01"}

var library: String
var body: Skeleton3D
var paces := {}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	library = args[0] + "/Assets/"
	for g in ["f", "m"]:
		var scene := _scene(library + "Avatars/%s/Export/%s_facial.fbx" % [REFERENCE[g], REFERENCE[g].get_file()])
		body = scene.find_children("*", "Skeleton3D", true, false)[0]
		var all := AnimationLibrary.new()
		paces = {}
		var clips := {}
		for name_ in MOVES:
			clips[name_] = _record(g + "_" + MOVES[name_])
		for name_ in STEPS:
			clips[name_] = _in_place(_record(STEPS[name_]), name_.trim_suffix("*"))
			if g == "m":
				_manly(clips[name_])
		clips["carry*"] = _carry(clips["walk*"])
		clips["carry_stand*"] = _carry(clips["idle1*"])
		paces["carry"] = paces["walk"]
		clips["ride*"] = _ride(clips["idle1*"], _record(g + ("_hold_bag_idle_01" if g == "f" else "_hold_bag_idle")))
		clips["sit_talk*"] = _above(clips["sit*"], clips["talk1*"])
		clips["stand_up"] = _record("f_sit_stand_up_chair_right" if g == "f" else "m_sit_stand_up_chair_01")
		clips["sit_down"] = _backwards(clips["stand_up"]) if g == "f" else _record("m_sit_down_chair_01")
		for name_ in clips:
			all.add_animation(name_.trim_suffix("*"), _animation(clips[name_], name_.ends_with("*")))
		all.set_meta("paces", paces)
		all.set_meta("hips", body.get_bone_rest(body.find_bone(ROOT)).origin.y)
		var file := "%s/moves-%s.res" % [args[1], {f = "woman", m = "man"}[g]]
		ResourceSaver.save(all, file, ResourceSaver.FLAG_COMPRESS)
		for name_ in clips:
			prints(name_, snappedf((clips[name_].frames.size() - 1) / FPS, 0.1))
		print(file, " ", FileAccess.get_file_as_bytes(file).size() / 1024, " KB, paces ", paces)
		scene.free()
	quit()


func _scene(file: String) -> Node:
	var state := FBXState.new()
	var doc := FBXDocument.new()
	var problem := doc.append_from_file(file, state)
	assert(problem == OK, file)
	return doc.generate_scene(state, FPS)


## A recording: for every frame how each joint is turned, and where the hips are.
func _record(name_: String) -> Dictionary:
	var file := ""
	for folder in ["static", "xy", "xyz"]:
		var f := library + "Animations/all_animations_max_motextr_%s/%s.max.fbx" % [folder, name_]
		if FileAccess.file_exists(f):
			file = f
	assert(file != "", "no recording " + name_)
	var scene := _scene(file)
	var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	var bones: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var a := player.get_animation(player.get_animation_list()[0])
	var frames := []
	for f in roundi(a.length * FPS) + 1:
		var pose := {}
		for i in body.get_bone_count():
			var n := body.get_bone_name(i)
			if FACE.any(func(x): return n.contains(x)):
				continue
			var k := bones.find_bone(n)
			if k >= 0:
				pose[n] = bones.get_bone_rest(k).basis.get_rotation_quaternion()
		pose.at = bones.get_bone_rest(bones.find_bone(ROOT)).origin
		frames.append(pose)
	for t in a.get_track_count():
		var n := String(a.track_get_path(t)).get_slice(":", 1)
		for f in frames.size():
			if n == ROOT and a.track_get_type(t) == Animation.TYPE_POSITION_3D:
				frames[f].at = a.position_track_interpolate(t, f / FPS)
			elif frames[f].has(n) and a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				frames[f][n] = a.rotation_track_interpolate(t, f / FPS)
	scene.free()
	return {frames = frames}


## Takes the way out of a walk and remembers how fast it was, so that no foot ever slides.
func _in_place(clip: Dictionary, name_: String) -> Dictionary:
	var last: int = clip.frames.size() - 1
	var way: Vector3 = clip.frames[last].at - clip.frames[0].at
	for f in clip.frames.size():
		clip.frames[f].at -= Vector3(way.x, 0, way.z) * f / last
	paces[name_] = snappedf(Vector2(way.x, way.z).length() / (last / FPS), 0.001)
	return clip


## Where every joint is and how it is turned, seen from the ground between the feet.
func _whole(pose: Dictionary) -> Dictionary:
	var all := {}
	for i in body.get_bone_count():
		var n := body.get_bone_name(i)
		var up := body.get_bone_parent(i)
		var rest := body.get_bone_rest(i)
		var own := Transform3D(Basis(pose.get(n, rest.basis.get_rotation_quaternion())), pose.at if n == ROOT else rest.origin)
		all[n] = all[body.get_bone_name(up)] * own if up >= 0 else own
	return all


## Turns one joint (and all that hangs on it) so that it stands like `basis` in the world.
func _turn(pose: Dictionary, bone: String, basis: Basis) -> void:
	var up := body.get_bone_parent(body.find_bone(bone))
	var before: Basis = _whole(pose)[body.get_bone_name(up)].basis if up >= 0 else Basis.IDENTITY
	pose[bone] = (before.inverse() * basis).get_rotation_quaternion()


## Bends an arm or a leg so that its end comes to `goal`; the middle joint points to `knee`.
func _reach(pose: Dictionary, chain: Array, goal: Vector3, knee: Vector3) -> void:
	var w := _whole(pose)
	var a: Vector3 = w[chain[0]].origin
	var b: Vector3 = w[chain[1]].origin
	var c: Vector3 = w[chain[2]].origin
	var one := a.distance_to(b)
	var two := b.distance_to(c)
	var way := goal - a
	var far := clampf(way.length(), absf(one - two) + 0.01, one + two - 0.002)
	way = way.normalized()
	var along := (one * one - two * two + far * far) / (2.0 * far)
	var out := (knee - way * knee.dot(way)).normalized() * sqrt(maxf(one * one - along * along, 0.0))
	var middle := a + way * along + out
	_turn(pose, chain[0], Basis(Quaternion((b - a).normalized(), (middle - a).normalized())) * w[chain[0]].basis)
	w = _whole(pose)
	var from: Vector3 = (w[chain[2]].origin - w[chain[1]].origin).normalized()
	_turn(pose, chain[1], Basis(Quaternion(from, (a + way * far - w[chain[1]].origin).normalized())) * w[chain[1]].basis)


## Turns a hand: `fingers` is where they point and `palm` where its inside looks.
func _hand(pose: Dictionary, side: String, fingers: Vector3, palm: Vector3) -> void:
	var w := _whole(pose)
	var hand: Transform3D = w["Bip01 %s Hand" % side]
	var index: Vector3 = w["Bip01 %s Finger1" % side].origin
	var small: Vector3 = w["Bip01 %s Finger4" % side].origin
	var x := ((index + small) / 2 - hand.origin).normalized()
	var across := (index - small).normalized()
	var inside := (across.cross(x) if side == "L" else x.cross(across)).normalized()
	var now := Basis(x, inside, x.cross(inside)).orthonormalized()
	var palm_ := (palm - fingers.normalized() * palm.dot(fingers.normalized())).normalized()
	var goal := Basis(fingers.normalized(), palm_, fingers.normalized().cross(palm_))
	_turn(pose, "Bip01 %s Hand" % side, goal * now.inverse() * hand.basis)


func _manly(clip: Dictionary) -> void:
	var frames: Array = clip.frames
	var middle: Quaternion = frames[0]["Bip01 Pelvis"]
	var spot := Vector3.ZERO
	for f in frames.size():
		middle = middle.slerp(frames[f]["Bip01 Pelvis"], 1.0 / (f + 1))
		spot += frames[f].at / frames.size()
	for pose in frames:
		var w := _whole(pose)
		pose["Bip01 Pelvis"] = middle.slerp(pose["Bip01 Pelvis"], 0.55)
		pose.at.x = lerpf(spot.x, pose.at.x, 0.6)
		_turn(pose, "Bip01 Spine2", w["Bip01 Spine2"].basis)
		_turn(pose, "Bip01 Head", w["Bip01 Head"].basis)
		for side in ["L", "R"]:
			var out := 1.0 if side == "L" else -1.0
			var foot: Transform3D = w["Bip01 %s Foot" % side]
			var knee: Vector3 = w["Bip01 %s Calf" % side].origin - (w["Bip01 %s Thigh" % side].origin + foot.origin) / 2
			_reach(pose, ["Bip01 %s Thigh" % side, "Bip01 %s Calf" % side, "Bip01 %s Foot" % side], foot.origin + Vector3(out * 0.018, 0, 0), (knee + Vector3(out * 0.012, 0, 0.02)).normalized())
			_turn(pose, "Bip01 %s Foot" % side, foot.basis)
			_turn(pose, "Bip01 %s UpperArm" % side, Basis(Vector3.BACK, deg_to_rad(out * 6.0)) * w["Bip01 %s UpperArm" % side].basis)


## Walks with both hands under a tray.
func _carry(walk: Dictionary) -> Dictionary:
	var frames := []
	for old in walk.frames:
		var pose: Dictionary = old.duplicate()
		var w := _whole(pose)
		_turn(pose, "Bip01 Spine2", Basis(Vector3.RIGHT, -0.05) * w["Bip01 Spine2"].basis.slerp(_whole(walk.frames[0])["Bip01 Spine2"].basis, 0.6))
		for side in ["L", "R"]:
			var out := 1.0 if side == "L" else -1.0
			var sway: float = pose.at.y - walk.frames[0].at.y
			_reach(pose, ["Bip01 %s UpperArm" % side, "Bip01 %s Forearm" % side, "Bip01 %s Hand" % side], Vector3(out * 0.175, 1.03 + sway * 0.4, 0.33), Vector3(out * 0.55, -1, -0.35))
			_hand(pose, side, Vector3(-out * 0.45, 0.05, 0.9), Vector3(-out * 0.25, 1, 0))
		frames.append(pose)
	return {frames = frames}


## Sits on a bicycle and pedals once around.
func _ride(stand: Dictionary, fist: Dictionary) -> Dictionary:
	const SADDLE := Vector3(0, 0.96, -0.03)
	const CRANK := Vector3(0, 0.33, 0.13)
	const GRIP := Vector3(0.27, 1.07, 0.55)
	const LEAN := {"Bip01 Pelvis": 8.0, "Bip01 Spine": 13.0, "Bip01 Spine1": 17.0, "Bip01 Spine2": 20.0, "Bip01 Neck": 13.0, "Bip01 Head": 2.0}
	var frames := []
	for f in 25:
		var pose: Dictionary = stand.frames[0].duplicate()
		var w := _whole(pose)
		pose.at = SADDLE
		for bone in LEAN:
			_turn(pose, bone, Basis(Vector3.RIGHT, deg_to_rad(LEAN[bone])) * w[bone].basis)
		for side in ["L", "R"]:
			var out := 1.0 if side == "L" else -1.0
			for n in pose:
				if n is String and n.begins_with("Bip01 %s Finger" % side):
					pose[n] = fist.frames[0][n if fist.frames[0].has(n) else n]
			_reach(pose, ["Bip01 %s UpperArm" % side, "Bip01 %s Forearm" % side, "Bip01 %s Hand" % side], GRIP * Vector3(out, 1, 1) + Vector3(0, 0.04, -0.08), Vector3(out * 0.8, -1, -0.3))
			_hand(pose, side, Vector3(out * 0.05, -0.25, 1), Vector3(-out * 0.15, -1, 0))
			var angle := TAU * f / 24.0 + (0.0 if out > 0 else PI)
			var pedal := CRANK + Vector3(out * 0.12, 0.165 * cos(angle), 0.165 * sin(angle))
			_reach(pose, ["Bip01 %s Thigh" % side, "Bip01 %s Calf" % side, "Bip01 %s Foot" % side], pedal + Vector3(0, 0.12, -0.10), Vector3(out * 0.05, 0.3, 1))
			_turn(pose, "Bip01 %s Foot" % side, Basis(Vector3.RIGHT, deg_to_rad(10 + 12 * sin(angle))) * w["Bip01 %s Foot" % side].basis)
		frames.append(pose)
	return {frames = frames}


## The legs of one recording and everything above the hips of another.
func _above(legs: Dictionary, chest: Dictionary) -> Dictionary:
	var frames := []
	for f in chest.frames.size():
		var pose: Dictionary = chest.frames[f].duplicate()
		var low: Dictionary = legs.frames[f % (legs.frames.size() - 1)]
		for bone in LEGS:
			pose[bone] = low[bone]
		pose.at = low.at
		# The chest keeps the angle of somebody who sits.
		pose["Bip01 Spine"] = low["Bip01 Spine"].slerp(pose["Bip01 Spine"], 0.35)
		frames.append(pose)
	return {frames = frames}


func _backwards(clip: Dictionary) -> Dictionary:
	var frames: Array = clip.frames.duplicate()
	frames.reverse()
	return {frames = frames}


func _animation(clip: Dictionary, loops: bool) -> Animation:
	var a := Animation.new()
	a.length = (clip.frames.size() - 1) / FPS
	a.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
	var way := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(way, NodePath("Skeleton3D:" + ROOT))
	for f in clip.frames.size():
		a.position_track_insert_key(way, f / FPS, clip.frames[f].at)
	for bone in clip.frames[0]:
		if bone == "at":
			continue
		var t := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(t, NodePath("Skeleton3D:" + bone))
		for f in clip.frames.size():
			a.rotation_track_insert_key(t, f / FPS, clip.frames[f][bone])
	a.optimize(0.02, 0.012, 3)
	a.compress(8192, 60, 4.0)
	return a
