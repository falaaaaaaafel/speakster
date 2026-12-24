class_name Mirror
extends SubViewportContainer
## The traveller in three dimensions on a page: for the passport and the wardrobe.

var _view: SubViewport
var _who: Person
var _eye: Camera3D
var _full: bool


func _init(size_: Vector2i, full := false) -> void:
	_full = full
	custom_minimum_size = size_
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
	env.environment.ambient_light_color = Color(0.80, 0.72, 0.66)
	env.environment.ambient_light_energy = 0.62
	_view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.65, 0)
	sun.light_color = Color(1.0, 0.91, 0.76)
	sun.light_energy = 0.95
	_view.add_child(sun)
	_eye = Camera3D.new()
	_view.add_child(_eye)


func _ready() -> void:
	if _full:
		_eye.fov = 30
		_eye.look_at_from_position(Vector3(0.5, 1.25, 3.9), Vector3(0, 0.92, 0))
	else:
		_eye.fov = 22
		_eye.look_at_from_position(Vector3(0.28, 1.62, 1.75), Vector3(0, 1.50, 0))
	dress(App.settings.look)


func dress(look: Dictionary) -> void:
	if _who:
		_who.queue_free()
	_who = Cast.traveller(look)
	_view.add_child(_who)
	_who.rotation.y = 0.12
	_who.play("idle")
