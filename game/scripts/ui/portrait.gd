class_name Portrait
extends Control
## The painted likeness of whoever is talking. The face changes with the mood, and the picture
## breathes a little so that it does not stand there like a poster.

var who := ""
var _now: TextureRect
var _time := 0.0
var _speaks := false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = false


## Moods of the lesson, and which painting shows them.
static func painting(person: String, mood: String) -> Texture2D:
	var names: Array
	if person == "camille":
		names = {friendly = ["french-friendly"], happy = ["french-happy"], surprised = ["french-cheer"], puzzled = ["french-listening"], listening = ["french-listening"], cheer = ["french-cheer"], feast = ["french-feast"], reserved = ["french-listening"]}.get(mood, ["french-friendly"])
	else:
		var face: String = {happy = "happy", surprised = "puzzled", puzzled = "puzzled", reserved = "reserved", sad = "puzzled"}.get(mood, "friendly")
		names = ["%s-%s" % [person, face], "%s-friendly" % person]
	for n in names:
		var t := Ui.picture(n)
		if t:
			return t
	return null


func show_mood(person: String, mood: String) -> void:
	var t := painting(person, mood)
	if _now and _now.texture == t and who == person:
		return
	var fresh := person != who
	who = person
	var old := _now
	_now = Ui.image(t, Vector2.ZERO)
	_now.set_anchors_preset(PRESET_FULL_RECT)
	_now.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_now)
	_now.modulate.a = 0.0
	var w := _now.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	w.tween_property(_now, "modulate:a", 1.0, 0.22)
	if fresh and not App.settings.still:
		_now.position.x = -40
		w.tween_property(_now, "position:x", 0.0, 0.42)
	if old:
		var o := old.create_tween()
		o.tween_property(old, "modulate:a", 0.0, 0.28)
		o.tween_callback(old.queue_free)


func speaks(on: bool) -> void:
	_speaks = on


func _process(delta: float) -> void:
	if _now == null or App.settings.still:
		return
	_time += delta
	_now.pivot_offset = Vector2(size.x / 2, size.y)
	var talk := absf(sin(_time * 7.3)) * 0.006 if _speaks and App.speaking() else 0.0
	_now.scale = Vector2(1.0, 1.0 + sin(_time * 1.7) * 0.004 + talk)
