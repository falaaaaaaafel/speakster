class_name Mirror
extends Booth
## The traveller on a page: for the passport and the wardrobe.

var _full: bool


func _init(size_: Vector2i, full := false) -> void:
	super()
	_full = full
	custom_minimum_size = size_


func _ready() -> void:
	if _full:
		eye.fov = 30
		eye.look_at_from_position(Vector3(0.5, 1.25, 3.9), Vector3(0, 0.92, 0))
	else:
		eye.fov = 22
		eye.look_at_from_position(Vector3(0.28, 1.66, 1.95), Vector3(0, 1.53, 0))
	dress(App.settings.look)


func dress(look: Dictionary) -> void:
	welcome(Cast.traveller(look))
	who.rotation.y = 0.12
	who.play("idle")
