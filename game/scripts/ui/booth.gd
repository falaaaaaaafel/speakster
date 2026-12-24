class_name Booth
extends SubViewportContainer
## A small studio with a painter's light, to show somebody on a page.

var eye: Camera3D
var who: Person
var _view: SubViewport


func _init() -> void:
	stretch = true
	mouse_filter = MOUSE_FILTER_IGNORE
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0, 0, 0, 0)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.74, 0.72, 0.78)
	env.environment.ambient_light_energy = 0.42
	_view.add_child(env)
	_lamp(Vector3(-0.62, 0.75, 0), Color(1.0, 0.91, 0.78), 0.85)
	_lamp(Vector3(-0.35, -2.5, 0), Color(1.0, 0.80, 0.55), 0.55) # a warm line along the hair
	eye = Camera3D.new()
	_view.add_child(eye)


func _lamp(turn: Vector3, colour: Color, power: float) -> void:
	var l := DirectionalLight3D.new()
	l.rotation = turn
	l.light_color = colour
	l.light_energy = power
	_view.add_child(l)


## `p` takes the place of whoever was here.
func welcome(p: Person) -> void:
	if who:
		who.queue_free()
	who = p
	_view.add_child(p)
	p.keep_colour()
	p.regard(eye)
