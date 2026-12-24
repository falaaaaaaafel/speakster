class_name Person
extends Node3D
## Somebody of the city: a photographed body that moves like the people who were recorded for it,
## looks at whoever they talk to, blinks, and shapes the sounds that are heard.

const FOLDER := "res://assets/figures/"
const SHADER := preload("res://shaders/figure.gdshader")
const BRUSH := preload("res://assets/street/brush.png")

## What the game asks for and the recordings that show it. Nobody repeats one of them for long.
const WAYS := {
	"idle": ["idle1", "idle2", "idle3"], "listen": ["listen1", "listen2"], "talk": ["talk1", "talk2", "talk3"], "glad": ["glad", "talk3"],
	"sit": ["sit", "sit2"], "dance": ["dance", "dance_"], "yes": ["yes", "yes2"], "interact": ["wave"],
}
## Ways to go, and up to which speed (in metres a second) each of them looks right.
const GAITS := [["stroll", 1.12], ["walk", 1.42], ["brisk", 2.4], ["jog", 4.4], ["run", 99.0]]
## How many metres of cloth one piece of each pattern covers.
const WIDTH := {"stripes": 0.13, "wool": 0.17, "lace": 0.17, "vines": 0.19, "songket": 0.19, "kawung": 0.115}
## How glad (1) or puzzled (-1), and how surprised a face is.
const MOODS := {
	"friendly": Vector2(0.55, 0.0), "happy": Vector2(1.0, 0.15), "surprised": Vector2(0.15, 1.0), "puzzled": Vector2(-0.8, 0.25), "listening": Vector2(0.3, 0.2),
	"cheer": Vector2(0.8, 0.35), "reserved": Vector2(-0.12, 0.0), "sad": Vector2(-0.55, 0.45),
}
const GESTURES := {"happy": "yes2", "cheer": "yes", "puzzled": "think"}
const MOUTHS := ["PP", "FF", "TH", "DD", "KK", "CH", "SS", "NN", "RR", "AA", "EE", "II", "OO", "UU"]

static var moves := {}
static var book: Dictionary

var id: String
var skeleton: Skeleton3D
var player: AnimationPlayer
var gaze: Gaze
var paints: Array[ShaderMaterial] = []
var _head: MeshInstance3D
var _paces: Dictionary
var _faces := {} # the number of every face that the head can make
var _mode := "" # what the game asked for last
var _clip := ""
var _then := "" # after a movement that comes only once
var _glances := false
var _speech := 0.0
var _track: Array = [] # [second, mouth, how far] for the line that is heard
var _mouth := {}
var _babble := 0.0
var _smile := 0.25
var _wonder := 0.0
var _felt := ""
var _time := randf() * 3.0
var _wink := randf_range(1.0, 4.0)


## `dyes` may name colours for skin, hair, veil, top and bottom, a pattern ("weave" and
## "weave_bottom") and the colours of its thread ("thread", "thread_bottom").
func _init(who := "passer1", dyes := {}) -> void:
	id = who
	if book.is_empty():
		book = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "figures.json"))
	var kind := "man" if who.begins_with("man") or who in ["paul", "antoine", "girard", "passer2", "passer4", "passer6", "passer8"] else "woman"
	if not moves.has(kind):
		var all: AnimationLibrary = load(FOLDER + "moves-%s.res" % kind)
		if not all.has_animation("dance_"): # the same dance again, so that it can flow into itself
			all.add_animation("dance_", all.get_animation("dance"))
		moves[kind] = all
	_paces = moves[kind].get_meta("paces")
	var figure: Node3D = load(FOLDER + who + ".scn").instantiate()
	add_child(figure)
	skeleton = figure.get_node("Skeleton3D")
	for part in ["Body", "Head"]:
		var shape: MeshInstance3D = skeleton.get_node(part)
		for k in shape.mesh.get_surface_count():
			paints.append(_paint({"body": "body", "head": "head", "opacity": "hair"}[shape.mesh.surface_get_name(k)], dyes))
			shape.set_surface_override_material(k, paints[-1])
	_head = skeleton.get_node("Head")
	for k in _head.mesh.get_blend_shape_count():
		_faces[String(_head.mesh.get_blend_shape_name(k))] = k
	gaze = Gaze.new()
	skeleton.add_child(gaze)
	player = AnimationPlayer.new()
	figure.add_child(player)
	player.root_node = NodePath("..")
	player.add_animation_library("", moves[kind])
	player.playback_default_blend_time = 0.35


## What colours `part` of the body: photographs, and the dyes on top of them.
func _paint(part: String, dyes: Dictionary) -> ShaderMaterial:
	var p := ShaderMaterial.new()
	p.shader = SHADER
	p.set_shader_parameter("brush", BRUSH)
	p.set_shader_parameter("picture", load(FOLDER + "%s-%s.webp" % [id, part]))
	p.set_shader_parameter("holes", part == "hair")
	p.set_shader_parameter("flesh", part == "head")
	if part != "hair":
		p.set_shader_parameter("relief", load(FOLDER + "%s-%s-relief.webp" % [id, part]))
	if dyes.is_empty():
		return p
	var own: Dictionary = book[id]
	if part == "hair": # nothing but hair, or the fringe of a veil
		var only := Image.create_empty(1, 1, false, Image.FORMAT_RGB8)
		only.set_pixel(0, 0, Color(0, 1, 0) if dyes.has("veil") else Color(0, 0, 1))
		p.set_shader_parameter("mask", ImageTexture.create_from_image(only))
	else:
		p.set_shader_parameter("mask", load(FOLDER + "%s-%s-mask.webp" % [id, part]))
		var skin = own["skin" if part == "body" else "face"]
		if dyes.has("skin") and skin:
			var goal := (dyes.skin as Color).srgb_to_linear()
			p.set_shader_parameter("skin_dye", Vector4(goal.r / skin[0], goal.g / skin[1], goal.b / skin[2], 1.0))
	for region in [["second", "top" if part == "body" else "veil"], ["third", "bottom" if part == "body" else "hair"]]:
		var mean = own.get(region[1])
		if mean == null:
			continue
		p.set_shader_parameter(region[0] + "_light", maxf(mean[0] * 0.2126 + mean[1] * 0.7152 + mean[2] * 0.0722, 0.004))
		if dyes.has(region[1]):
			var c := (dyes[region[1]] as Color).srgb_to_linear()
			p.set_shader_parameter(region[0] + "_dye", Vector4(c.r, c.g, c.b, 1.0))
	if part == "body":
		if own.has("sleeves"):
			p.set_shader_parameter("sleeves", Vector3(own.sleeves[0], own.sleeves[1], own.sleeves[2]))
		for region in [["second", "weave", "thread", "top_grain"], ["third", "weave_bottom", "thread_bottom", "bottom_grain"]]:
			var grain = own.get(region[3])
			if dyes.get(region[1], "") != "" and grain != null:
				p.set_shader_parameter(region[0] + "_weave", load(FOLDER + "weave-%s.webp" % dyes[region[1]]))
				var c := (dyes[region[2]] as Color).srgb_to_linear()
				p.set_shader_parameter(region[0] + "_thread", Vector3(c.r, c.g, c.b))
				p.set_shader_parameter(region[0] + "_size", Vector2(grain[0], grain[1]) / WIDTH[dyes[region[1]]])
	return p


## People of the painting get their colours from the place where they stand. The traveller and
## the companion always have theirs.
func keep_colour() -> void:
	for p in paints:
		p.set_shader_parameter("own_life", 1.0)


## Puts something on a joint. `thing` is given where it is when the body stands upright.
func wear(joint: String, thing: Node3D) -> void:
	var hook := BoneAttachment3D.new()
	hook.bone_name = joint
	skeleton.add_child(hook)
	thing.transform = skeleton.get_bone_global_rest(skeleton.find_bone(joint)).affine_inverse() * thing.transform
	hook.add_child(thing)


## A silk scarf around the neck.
func neck_scarf(colour: Color) -> void:
	var cloth := MeshInstance3D.new()
	cloth.mesh = Scarf.make()
	cloth.position = skeleton.get_bone_global_rest(skeleton.find_bone("Bip01 Neck")).origin
	if id == "woman1": # over her veil
		cloth.scale = Vector3(1.42, 1.15, 1.30)
		cloth.position += Vector3(0, 0.0, 0.022)
	cloth.material_override = Scarf.silk(colour)
	paints.append(cloth.material_override)
	cloth.material_override.set_shader_parameter("own_life", paints[0].get_shader_parameter("own_life"))
	wear("Bip01 Neck", cloth)


## Where the eyes are, for others to look at.
func eyes() -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 LEye")).origin


## The same place when they stand upright, whatever they are doing now.
func rest_eyes() -> Vector3:
	return skeleton.get_bone_global_rest(skeleton.find_bone("Bip01 LEye")).origin * Vector3(0, 1, 1)


## Looks at somebody from now on, when they are near. `keen` is less than one for a passing glance.
func regard(who: Node3D, keen := 0.8) -> void:
	gaze.at = who
	gaze.keen = keen


## Moves the lips for as long as a line is heard. With `track` the mouth forms its real sounds.
func speak(seconds: float, track: Array = []) -> void:
	_speech = seconds
	_track = track


## A face for the moment: from -1, puzzled, to 1, happy.
func smile(how: float, wonder := 0.0) -> void:
	var t := create_tween().set_parallel()
	t.tween_property(self, "_smile", how, 0.45)
	t.tween_property(self, "_wonder", wonder, 0.35)


## Shows a mood of the lessons on the face, and now and then with the hands.
func feel(mood: String) -> void:
	var face: Vector2 = MOODS.get(mood, MOODS.friendly)
	smile(face.x, face.y)
	if _mode in ["talk", "glad", "idle"] and _then == "" and mood != _felt and GESTURES.has(mood):
		once(GESTURES[mood], _mode)
	_felt = mood


func _face(name_: String, how: float) -> void:
	_head.set_blend_shape_value(_faces[name_], clampf(how, 0.0, 1.8))


func _process(delta: float) -> void:
	_time += delta
	_live(delta)
	_say(delta)
	var shut := 0.0
	if _time > _wink:
		shut = 1.0 - absf((_time - _wink) / 0.085 - 1.0)
		if _time > _wink + 0.17:
			_wink = _time + (0.12 if randf() < 0.12 else randf_range(1.8, 5.5))
			shut = 0.0
	_face("blink", shut)
	var talking := 0.65 if _speech > 0.0 else 1.0
	_face("smile", maxf(_smile, 0.0) * 1.55 * talking)
	_face("squint", maxf(_smile, 0.0) * 0.45)
	_face("frown", maxf(-_smile, 0.0) * 0.55 * talking)
	_face("brow_down", maxf(-_smile, 0.0) * 1.1)
	_face("brow_up", _wonder * 1.25 + (0.22 * maxf(sin(_time * 2.3) * sin(_time * 1.1), 0.0) if _speech > 0.0 else 0.0))


## Mouths follow each other as the sounds do, each one melting into the next.
func _say(delta: float) -> void:
	var goal := {}
	if _speech > 0.0:
		_speech -= delta
		if not _track.is_empty():
			var now: float = App.voice_time()
			for k in _track.size():
				var from: float = _track[k][0]
				var to: float = _track[k + 1][0] if k + 1 < _track.size() else from + 0.12
				if now >= from - 0.05 and now < to + 0.05 and _track[k][1] != "":
					var near := smoothstep(from - 0.05, from + 0.03, now) * smoothstep(to + 0.05, to - 0.03, now)
					goal[_track[k][1]] = maxf(goal.get(_track[k][1], 0.0), near * _track[k][2])
		else: # nobody recorded this line, so the lips only murmur
			_babble -= delta
			if _babble <= 0.0:
				_babble = randf_range(0.09, 0.17)
				_mouth.next = MOUTHS[randi() % MOUTHS.size()] if randf() > 0.12 else ""
			if _mouth.get("next", "") != "":
				goal[_mouth.next] = 0.42
	var quick := 1.0 - exp(-26.0 * delta)
	for m in MOUTHS:
		var was: float = _mouth.get(m, 0.0)
		var is_ := lerpf(was, goal.get(m, 0.0), quick)
		if is_ > 0.002 or was > 0.0:
			_mouth[m] = is_ if is_ > 0.002 else 0.0
			_face(m, _mouth[m])


## Nobody stands like a statue: before a recording ends, another one takes over.
func _live(delta: float) -> void:
	if _clip == "" or not player.is_playing():
		return
	var left := player.current_animation_length - player.current_animation_position
	if _then != "":
		if left < 0.35:
			var next := _then
			_then = ""
			_mode = ""
			play(next)
		return
	if _mode in ["talk", "sit_talk", "glad"]: # who is silent listens
		var speaks := _speech > 0.0
		if speaks != _glances:
			_glances = speaks
			_pick(0.5)
			return
	if _choices().size() > 1 and left < 0.8:
		_pick(0.7)


func _choices() -> Array:
	if _mode in ["talk", "glad"] and _speech <= 0.0:
		return WAYS.listen
	if _mode == "sit_talk" and _speech <= 0.0:
		return WAYS.sit
	return WAYS.get(_mode, [_mode])


func _pick(blend: float) -> void:
	var all: Array = _choices().filter(func(c): return c != _clip)
	if all.is_empty():
		return
	_clip = all[randi() % all.size()]
	player.play(_clip, blend)
	if _clip != "dance" and _clip != "dance_" and player.current_animation_length > 6.0: # two people never move alike
		player.seek(randf() * player.current_animation_length * 0.5)


func play(movement: String, speed := 1.0) -> void:
	_then = ""
	player.speed_scale = speed
	if _mode == movement:
		return
	_mode = movement
	_glances = _speech > 0.0
	if not _clip in _choices():
		_pick(0.45 if _clip != "" else 0.0)


## Goes at `speed` metres a second. The feet stay where they touch the ground.
func go(speed: float, with_tray := false) -> void:
	if speed < 0.08:
		play("carry_stand" if with_tray else "idle")
		return
	var gait := "carry"
	if not with_tray:
		for g in GAITS:
			# A little slack, so that nobody changes step at every breath of wind.
			if speed < g[1] + (0.12 if g[0] == _clip else 0.0):
				gait = g[0]
				break
	if _clip != gait:
		var step := player.current_animation_position / player.current_animation_length if _paces.has(_clip) else 0.0
		var stood := not _paces.has(_clip)
		_then = ""
		_mode = gait
		_clip = gait
		player.play(gait, 0.28 if stood else 0.22)
		player.seek(step * player.current_animation_length)
	player.speed_scale = speed / _paces[gait]


## Plays a movement once and then goes on with another.
func once(movement: String, then := "idle") -> void:
	var all: Array = WAYS.get(movement, [movement])
	_mode = movement
	_clip = all[randi() % all.size()]
	player.play(_clip, 0.3)
	player.seek(0.0)
	player.speed_scale = 1.0
	_then = then
