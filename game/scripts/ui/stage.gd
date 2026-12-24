class_name Stage
extends Control
## A talk with somebody: the face, the line that is said, and what can be answered.
## The learner chooses, types or speaks; all three lead to the same place.

signal picked(n: int, said: bool)

var portrait: Portrait # only where nobody stands before the camera
var helped := false # the written meaning was opened
var left := false
var _listening := false
var by_ear := false # the line is only heard until the learner asks to read it
var frame: Frame
var figure: Person # who is talking, in the city
var _pile: VBoxContainer
var body: VBoxContainer
var _name: Label
var _role: Label
var _line: Label
var _reading: Label
var _meaning: Label
var _replies: VBoxContainer
var _tools: HBoxContainer
var _note: Frame
var _choices: Array[Choice] = []
var _meaning_button: Button
var _clip := ""
var _written := ""
var _slow := true
var _texts: PackedStringArray = []
var top: HBoxContainer


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	theme = Ui.theme()
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	helped = App.settings.meaning
	var dim := TextureRect.new()
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.set_color(0, Color(Ui.NIGHT, 0.0))
	fade.gradient.set_color(1, Color(Ui.NIGHT, 0.82))
	fade.fill_to = Vector2(0, 1)
	dim.texture = fade
	dim.set_anchors_preset(PRESET_FULL_RECT)
	dim.anchor_top = 0.35
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(dim)
	if figure == null:
		portrait = Portrait.new()
		portrait.anchor_top = 1.0
		portrait.anchor_bottom = 1.0
		portrait.offset_right = 430
		portrait.offset_top = -620
		add_child(portrait)
	App.voiced.connect(_on_voice)
	frame = Frame.new(Vector2(34, 22))
	_pile = VBoxContainer.new()
	_pile.set_anchors_preset(PRESET_FULL_RECT)
	_pile.offset_left = 404
	_pile.offset_right = -34
	_pile.offset_bottom = -26
	_pile.alignment = BoxContainer.ALIGNMENT_END
	_pile.add_theme_constant_override("separation", 12)
	_pile.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_pile)
	_pile.add_child(frame)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	frame.add_child(body)
	top = HBoxContainer.new()
	body.add_child(top)
	_name = Ui.label("", 25, Ui.RED, "title", false)
	top.add_child(_name)
	_role = Ui.label("", 17, Ui.SOFT, "body", false)
	_role.size_flags_vertical = SIZE_SHRINK_CENTER
	top.add_child(_role)
	top.add_child(Ui.fill())
	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override("separation", 2)
	top.add_child(_tools)
	_tools.add_child(Ui.button("Dengar lagi", again, "Quiet", "again"))
	_meaning_button = Ui.button("Artinya", show_meaning, "Quiet", "hint")
	_tools.add_child(_meaning_button)
	var out := Ui.button("", leave, "Quiet", "close")
	out.tooltip_text = "Berhenti mengobrol"
	_tools.add_child(out)
	_line = Ui.label("", 31, Ui.INK, "display")
	body.add_child(_line)
	_meaning = Ui.label("", 18, Ui.SOFT)
	body.add_child(_meaning)
	_replies = VBoxContainer.new()
	_replies.add_theme_constant_override("separation", 8)
	body.add_child(_replies)
	Ui.enter(frame, 0.05, Vector2(0, 40), 0.4)


func leave() -> void:
	if left:
		return
	left = true
	App.hush()
	picked.emit(-1, false)


## Somebody says a line. `clip` is its recording, when there is one.
func speak(person: Dictionary, clip: String, line: Dictionary, mood := "") -> void:
	var id: String = person.get("id", "camille")
	feel(id, mood if mood != "" else str(line.get("mood", "friendly")))
	_name.text = person.get("name", "Camille")
	_role.text = person.get("role", "")
	_line.text = "Dengarkan baik-baik…" if by_ear else str(line.text)
	_line.modulate.a = 0.55 if by_ear else 1.0
	_meaning.text = line.meaning
	_written = line.text
	_meaning_button.text = "Tampilkan tulisannya" if by_ear else "Artinya"
	_meaning.visible = App.settings.meaning
	_meaning_button.visible = not _meaning.visible
	_clip = clip
	_line.visible_ratio = 0.0
	var long := App.say(clip)
	_tools.get_child(0).visible = long > 0
	if long == 0.0: # nobody recorded this line, so the lips only move for as long as it takes to read
		(figure if figure else portrait.figure).speak(clampf(str(line.text).length() * 0.06, 0.8, 4.0))
	var t := create_tween()
	t.tween_property(_line, "visible_ratio", 1.0, clampf(long * 0.8, 0.35, 3.0) if not App.settings.still else 0.01)


## Shows a mood on the face of whoever is talking here.
func feel(id: String, mood: String) -> void:
	if figure:
		figure.feel(mood)
	else:
		portrait.show_mood(id, mood)


func _on_voice(line: String, long: float, lips: Array) -> void:
	if figure and not App.mine(line):
		figure.speak(long, lips)


## For a line in Indonesian: there is nothing to translate and nothing to hear again.
func plain() -> void:
	_meaning_button.visible = false
	_tools.get_child(0).visible = false
	_line.add_theme_font_size_override("font_size", 27)


func again() -> void:
	_slow = not _slow if App.speaking() else true
	App.say(_clip, _slow)


func show_meaning() -> void:
	helped = true
	if by_ear: # first the words, then, asked again, the meaning
		by_ear = false
		_line.text = _written
		_line.modulate.a = 1.0
		_meaning_button.text = "Artinya"
		return
	_meaning.visible = true
	_meaning_button.visible = false
	for c in _choices:
		c.explain()


## Offers answers and waits for one. Returns its number, or -1 when the learner left.
## `result[1]` tells whether it was spoken aloud.
func ask(options: Array, title := "") -> Array:
	if left:
		return [-1, false]
	Ui.clear(_replies)
	_choices.clear()
	_texts = PackedStringArray()
	if title != "":
		_replies.add_child(Ui.label(title, 17, Ui.SOFT, "strong"))
	for k in options.size():
		var c := Choice.new(k + 1, options[k].text, options[k].meaning)
		if App.settings.meaning or helped:
			c.explain()
		c.pressed.connect(func(): picked.emit(k, false))
		_replies.add_child(c)
		_choices.append(c)
		_texts.append(options[k].text)
		Ui.enter(c, 0.10 + k * 0.07)
	_writing()
	if _choices:
		_choices[0].grab_focus.call_deferred()
	var got: Array = await picked
	App.hush()
	return got


## A line to type the answer oneself, and the microphone where it can be used.
func _writing() -> void:
	if _texts.is_empty():
		return
	var row := HBoxContainer.new()
	var field := LineEdit.new()
	field.placeholder_text = "…atau ketik jawabanmu sendiri"
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	field.add_theme_font_size_override("font_size", 22)
	field.text_submitted.connect(func(typed: String):
		if typed.strip_edges() == "":
			return
		var n: int = Progress.heard(typed, _texts)
		if n >= 0:
			picked.emit(n, false)
		else:
			note("Kalimat itu belum cocok dengan pilihan di atas. Coba lagi, atau pilih saja.", false))
	row.add_child(field)
	if Ears.ready_():
		var b := Ui.button("Ucapkan", func(): listen(), "Button", "mic")
		row.add_child(b)
	_replies.add_child(row)
	Ui.enter(row, 0.12 + _choices.size() * 0.07)


## Listens once. Not being understood never counts against anybody.
func listen() -> void:
	if _listening:
		return
	_listening = true
	App.hush()
	var texts := _texts.duplicate()
	note("Silakan bicara. Ucapkan salah satu jawaban di bawah.", true)
	var meter := Meter.new()
	_note.get_child(0).add_child(meter)
	var told := func(loud: float):
		if is_instance_valid(meter):
			meter.hear(loud)
	var said: String = await Ears.hear(self, told, func(): return not left and texts == _texts)
	_listening = false
	if left or texts != _texts:
		return
	var n: int = Progress.heard(said, texts) if said != "" else -1
	if n >= 0:
		note("Terdengar: " + texts[n], true)
		await get_tree().create_timer(0.6).timeout
		picked.emit(n, true)
	else:
		note("Belum tertangkap jelas, dan itu tidak dihitung salah. Coba sekali lagi, atau pilih jawabannya. Bila selalu begini, periksa mikrofon di setelan komputermu.", false)


func drop(n: int) -> void:
	if n >= 0 and n < _choices.size():
		_choices[n].drop()


func mark(n: int, good: bool) -> void:
	if n >= 0 and n < _choices.size():
		_choices[n].mark(good)


func quiet_replies() -> void:
	Ui.clear(_replies)
	_choices.clear()
	_texts = PackedStringArray()


## A small sheet above the talk with something to know.
func note(text: String, good: bool) -> void:
	if _note: # it goes at once, or the two would stand on top of each other
		_note.queue_free()
	_note = Frame.new(Vector2(24, 14), Ui.RIGHT if good else Ui.HINT, false)
	var row := HBoxContainer.new()
	row.add_child(Ui.sign_("check" if good else "hint", 26, Ui.RIGHT_INK if good else Ui.HINT_INK))
	row.add_child(Ui.label(text, 19, Ui.RIGHT_INK if good else Ui.HINT_INK))
	_note.add_child(row)
	_note.custom_minimum_size.x = 560
	_note.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_pile.add_child(_note)
	_pile.move_child(_note, 0)
	Ui.enter(_note, 0.0, Vector2(0, 10), 0.25)


func no_note() -> void:
	if _note:
		Ui.leave(_note)
		_note = null


## One button to go on. Returns false when the learner left.
func go_on(text := "Lanjut") -> bool:
	if left:
		return false
	quiet_replies()
	var b := Ui.button(text, func(): picked.emit(0, false), "Main", "next")
	b.size_flags_horizontal = SIZE_SHRINK_END
	_replies.add_child(b)
	b.grab_focus.call_deferred()
	var got: Array = await picked
	return got[0] >= 0


## Runs a written talk from start to end. Returns {} when the learner left, otherwise whether
## every answer fitted and whether help was used.
func converse(dialog: Dictionary, person: Dictionary, clips: String) -> Dictionary:
	var id: String = dialog.start
	var slips := 0
	var spoke := false
	while true:
		var node := App.find(dialog.nodes, id)
		var clip := "%s-%s" % [clips, id]
		speak(person, clip, node)
		if node.replies.is_empty():
			return {} if not await go_on("Selesai") else {correct = slips == 0, helped = helped, said = spoke}
		var got := await ask(node.replies)
		if got[0] < 0:
			return {}
		no_note()
		spoke = spoke or got[1]
		var reply: Dictionary = node.replies[got[0]]
		mark(got[0], reply.get("slip") == null)
		if not got[1]:
			await _wait(App.say("%s-%d" % [clip, got[0] + 1]), 0.35)
		if left:
			return {}
		if reply.get("slip") != null:
			slips += 1
			App.sound("hint", -4)
			feel(person.get("id", "camille"), "puzzled")
			note(reply.slip, false)
			if not await go_on("Mengerti"):
				return {}
			no_note()
		id = reply.next
	return {}


func _wait(long: float, least := 0.0) -> void:
	await get_tree().create_timer(maxf(long, least) + 0.05).timeout


func close() -> void:
	App.hush()
	Ui.leave(self, 0.22)


func _unhandled_input(event: InputEvent) -> void:
	for k in 4:
		if event.is_action_pressed("say_%d" % (k + 1)) and k < _choices.size() and not _choices[k].disabled:
			get_viewport().set_input_as_handled()
			_choices[k].pressed.emit()
			return
	if event.is_action_pressed("again"):
		again()
	elif event.is_action_pressed("help") and _meaning_button.visible:
		show_meaning()
	elif event.is_action_pressed("close"):
		get_viewport().set_input_as_handled()
		leave()
