class_name Person
extends Node3D
## Someone in the city: a body in chosen colours that moves smoothly from one movement to the next.

const FOLDER := "res://assets/people/"
const SHADER := preload("res://shaders/person.gdshader")
const BRUSH := preload("res://assets/street/brush.png")

static var moves := {}
static var palettes: Dictionary

var body: String
var skeleton: Skeleton3D
var player: AnimationPlayer
var paints: Array[ShaderMaterial] = []
var _speech := 0.0
var _smile := 0.5
var _time := randf() * 3.0
var _wink := 3.0


## `colours` names slots such as "hair" and the colour that they get; other slots keep their own.
func _init(kind := "man-shirt", colours := {}, scarf := Color.TRANSPARENT) -> void:
	body = kind
	var who := kind.get_slice("-", 0)
	if palettes.is_empty():
		palettes = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "people.json"))
	if not moves.has(who):
		var source: Node = load(FOLDER + "moves-%s.glb" % who).instantiate()
		moves[who] = (source.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer).get_animation_library("")
		source.free()
	var figure: Node3D = load(FOLDER + kind + ".glb").instantiate()
	add_child(figure)
	skeleton = figure.find_children("*", "Skeleton3D", true, false)[0]
	var shape: MeshInstance3D = figure.find_children("*", "MeshInstance3D", true, false)[0]
	paints.append(_paint(palettes[kind], colours))
	paints[0].set_shader_parameter("woman", who == "woman")
	paints[0].set_shader_parameter("veiled", scarf.a > 0)
	shape.material_override = paints[0]
	if scarf.a > 0:
		var cloth: Node3D = load(FOLDER + "scarf.glb").instantiate()
		var drape: MeshInstance3D = cloth.find_children("*", "MeshInstance3D", true, false)[0]
		drape.owner = null
		drape.get_parent().remove_child(drape)
		skeleton.add_child(drape)
		drape.skeleton = NodePath("..")
		paints.append(_paint([{"slot": "scarf", "colour": [scarf.r, scarf.g, scarf.b]}], {"scarf": scarf}))
		drape.material_override = paints[1]
		cloth.free()
	player = AnimationPlayer.new()
	figure.add_child(player)
	player.root_node = NodePath("..")
	player.add_animation_library("", moves[who])
	player.playback_default_blend_time = 0.25


static func _paint(slots: Array, colours: Dictionary) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = SHADER
	paint.set_shader_parameter("brush", BRUSH)
	var palette := PackedColorArray()
	for slot in slots:
		var own := Color(slot.colour[0], slot.colour[1], slot.colour[2]).linear_to_srgb()
		if slot.slot in ["arms", "calves"]: # bare, unless somebody wears sleeves or stockings
			own = colours.get("skin", own)
		palette.append(colours.get(slot.slot, own))
		for part in ["skin", "brow", "eye", "hair"]:
			if slot.slot == part:
				paint.set_shader_parameter(part + "_slot", palette.size() - 1)
	palette.resize(16)
	paint.set_shader_parameter("palette", palette)
	return paint


## People of the painting get their colours from the place where they stand. The traveller and
## the companion always have theirs.
func keep_colour() -> void:
	for p in paints:
		p.set_shader_parameter("own_life", 1.0)


## Puts something on a joint, such as a scarf around the neck. Colours come from `paint_one`.
func wear(joint: String, thing: Node3D) -> void:
	var hook := BoneAttachment3D.new()
	hook.bone_name = joint
	skeleton.add_child(hook)
	hook.add_child(thing)


## A silk scarf around the neck.
func neck_scarf(colour: Color) -> void:
	var cloth := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.052
	ring.outer_radius = 0.105
	ring.rings = 12
	ring.ring_segments = 6
	cloth.mesh = ring
	cloth.position = Vector3(0, 0.02, 0.005)
	cloth.rotation.x = 0.25
	cloth.scale = Vector3(1, 1.15, 1)
	cloth.material_override = dye(colour)
	wear("neck", cloth)


## One plain colour in the painter's manner.
func dye(colour: Color) -> ShaderMaterial:
	var p := _paint([{"slot": "all", "colour": [0, 0, 0]}], {"all": colour})
	p.set_shader_parameter("single", true)
	p.set_shader_parameter("own_life", paints[0].get_shader_parameter("own_life"))
	paints.append(p)
	return p


## Moves the lips for as long as a line is heard.
func speak(seconds: float) -> void:
	_speech = seconds


## A face for the moment: from -1, puzzled, to 1, happy.
func smile(how: float) -> void:
	create_tween().tween_method(func(v): paints[0].set_shader_parameter("smile", v), _smile, how, 0.3)
	_smile = how


func _process(delta: float) -> void:
	_time += delta
	if _speech > 0.0:
		_speech -= delta
		var open := absf(sin(_time * 9.0) * 0.6 + sin(_time * 15.7) * 0.4) if _speech > 0.0 else 0.0
		paints[0].set_shader_parameter("mouth", open)
	if _time > _wink:
		var shut := 1.0 - absf((_time - _wink) / 0.075 - 1.0)
		if _time > _wink + 0.15:
			_wink = _time + randf_range(2.2, 5.5)
			shut = 0.0
		paints[0].set_shader_parameter("blink", shut)


func play(movement: String, speed := 1.0) -> void:
	if player.current_animation != movement:
		player.play(movement)
	player.speed_scale = speed


## Plays a movement once and then goes on with another.
func once(movement: String, then := "idle") -> void:
	player.play(movement)
	player.speed_scale = 1.0
	player.queue(then)
