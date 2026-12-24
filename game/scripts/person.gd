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
	shape.material_override = _paint(palettes[kind], colours)
	if scarf.a > 0:
		var cloth: Node3D = load(FOLDER + "scarf.glb").instantiate()
		var drape: MeshInstance3D = cloth.find_children("*", "MeshInstance3D", true, false)[0]
		drape.owner = null
		drape.get_parent().remove_child(drape)
		skeleton.add_child(drape)
		drape.skeleton = NodePath("..")
		drape.material_override = _paint([{"slot": "scarf", "colour": [scarf.r, scarf.g, scarf.b]}], {"scarf": scarf})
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
		palette.append(colours.get(slot.slot, own))
	palette.resize(16)
	paint.set_shader_parameter("palette", palette)
	return paint


func play(movement: String, speed := 1.0) -> void:
	if player.current_animation != movement:
		player.play(movement)
	player.speed_scale = speed


## Plays a movement once and then goes on with another.
func once(movement: String, then := "idle") -> void:
	player.play(movement)
	player.speed_scale = 1.0
	player.queue(then)
