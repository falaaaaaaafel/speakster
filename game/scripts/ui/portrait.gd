class_name Portrait
extends Control
## Whoever is talking, next to the page: as real as in the street. The lips follow the voice, and
## the face and the hands follow the mood.

var figure: Person
var _id := ""
var _booth: Booth


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_booth = Booth.new()
	_booth.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_booth)


func _ready() -> void:
	App.voiced.connect(_on_voice)
	visibility_changed.connect(func(): _booth._view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE)


func show_mood(person: String, mood: String) -> void:
	if person != _id:
		_id = person
		figure = Cast.companion() if person == "camille" else Cast.citizen(person)
		_booth.welcome(figure)
		figure.play("talk")
		figure.rotation.y = 0.22
		var head := figure.rest_eyes()
		_booth.eye.fov = 24
		_booth.eye.look_at_from_position(head + Vector3(0.16, 0.05, 2.15), head + Vector3(0.0, -0.21, 0))
		if not App.settings.still:
			modulate.a = 0.0
			create_tween().tween_property(self, "modulate:a", 1.0, 0.3)
	figure.feel(mood)


func _on_voice(line: String, long: float, track: Array) -> void:
	if figure and is_visible_in_tree() and not App.mine(line):
		figure.speak(long, track)
