extends Node
## Plays recorded sentences into the recogniser in place of a microphone, and one silence.
## Usage: godot --headless --path game res://tests/hear.tscn

const LINES := ["je-mappelle", "je-viens-dindonesie", "vous-appelez", "au-revoir"]


func _ready() -> void:
	App.test = true
	var failed := 0
	if not Ears.ready_():
		print("FAILED: no recogniser in game/bin")
		get_tree().quit(1)
		return
	var texts := PackedStringArray(LINES.map(func(id): return App.find(App.unit.items, id).text))
	for k in LINES.size():
		Ears.instead = load("res://content/audio/%s-asli.mp3" % LINES[k])
		var loud := [0.0]
		var from := Time.get_ticks_msec()
		var said: String = await Ears.hear(self, func(v): loud[0] = maxf(loud[0], v), func(): return true)
		var n: int = Progress.heard(said, texts)
		print("%s: \"%s\" in %.1f s, loudness %.2f" % ["ok" if n == k else "FAILED", said, (Time.get_ticks_msec() - from) / 1000.0, loud[0]])
		failed += int(n != k)
	Ears.instead = AudioStreamGenerator.new()
	var nothing: String = await Ears.hear(self, func(_v): pass, func(): return true)
	print("ok: silence is nothing" if nothing == "" else "FAILED: heard '%s' in silence" % nothing)
	get_tree().quit(int(failed > 0 or nothing != ""))
