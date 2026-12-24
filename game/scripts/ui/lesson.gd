class_name Lesson
extends Control
## The page of the lesson book: new sentences, listening, exercises, a story and a talk.
## Which screen comes next is decided by the learning core.

signal answered(result: Dictionary)

const GUIDE := {name = "Camille", id = "camille"}

var left := false
var portrait: Portrait
var page: Frame
var body: VBoxContainer
var actions: HBoxContainer
var feedback: Frame
var _bar: ProgressBar
var _scroll: ScrollContainer
var _question: Question
var _task: Dictionary
var _choices: Array[Choice] = []
var _done := false
var _right := 0
var _asked := 0


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	theme = Ui.theme()


func _ready() -> void:
	_freeze()
	var dim := ColorRect.new()
	dim.color = Color(Ui.NIGHT, 0.38)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	add_child(dim)
	Ui.enter(dim, 0.0, Vector2.ZERO)
	portrait = Portrait.new()
	portrait.anchor_top = 1.0
	portrait.anchor_bottom = 1.0
	portrait.anchor_left = 0.0
	portrait.anchor_right = 0.36
	portrait.offset_top = -700
	add_child(portrait)
	page = Frame.new(Vector2(36, 26))
	page.anchor_left = 0.36
	page.anchor_right = 1.0
	page.anchor_bottom = 1.0
	page.offset_left = 10
	page.offset_right = -36
	page.offset_top = 30
	page.offset_bottom = -30
	add_child(page)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	page.add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 12
	_bar.size_flags_horizontal = SIZE_EXPAND_FILL
	_bar.size_flags_vertical = SIZE_SHRINK_CENTER
	_bar.add_theme_stylebox_override("background", Ui.box(Color("dcc99f"), Ui.LINE, 1, 6, Vector2.ZERO))
	_bar.add_theme_stylebox_override("fill", Ui.box(Ui.GOLD, Ui.GOLD, 0, 6, Vector2.ZERO))
	top.add_child(_bar)
	var out := Ui.button("", leave, "Quiet", "close")
	out.tooltip_text = "Tutup pelajaran. Jawabanmu sudah tersimpan."
	top.add_child(out)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	column.add_child(_scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.add_child(body)
	actions = HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(actions)
	Ui.enter(page, 0.05, Vector2(60, 0), 0.45)


## The city waits as a soft picture, so that a small computer has one thing less to draw.
func _freeze() -> void:
	var now := get_viewport().get_texture().get_image()
	if now == null or now.is_empty():
		return
	now.resize(maxi(now.get_width() / 6, 1), maxi(now.get_height() / 6, 1), Image.INTERPOLATE_BILINEAR)
	var picture := TextureRect.new()
	picture.texture = ImageTexture.create_from_image(now)
	picture.set_anchors_preset(PRESET_FULL_RECT)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(picture)
	get_viewport().disable_3d = true


func _exit_tree() -> void:
	get_viewport().disable_3d = false


func leave() -> void:
	if left:
		return
	left = true
	App.hush()
	answered.emit({})


## Goes through a whole session. Returns true when it came to its end.
func run() -> bool:
	while true:
		var raw := App.core.screen()
		if raw == "":
			break
		var at := App.core.position()
		create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(_bar, "value", 100.0 * at.x / maxi(at.y, 1), 0.4)
		var r := await _show(JSON.parse_string(raw))
		if left or r.is_empty():
			return false
		App.core.finish(App.uid(), App.now(), r.correct, r.helped, r.get("said", false))
		App.save()
	_bar.value = 100
	return true


func _show(s: Dictionary) -> Dictionary:
	_fresh()
	match s.screen:
		"meet": return await _meet(App.find(App.unit.items, s.item))
		"note": return await _note()
		"listen": return await _listen(App.find(App.unit.items, s.item), s.choices)
		"recall": return await _recall(App.find(App.unit.items, s.item), s.choices)
		"exercise": return await _exercise(App.find(App.unit.exercises, s.exercise))
		"story": return await _story()
		"dialog": return await _talk(App.unit.dialog, GUIDE, "dialog")
		"talk":
			var t := App.find(App.unit.talks, s.talk)
			return await _talk(t.dialog, App.find(App.unit.citizens, t.citizen), "talk-" + s.talk)
	return {correct = true, helped = false}


func _fresh() -> void:
	Ui.clear(body)
	Ui.clear(actions)
	feedback = null
	_question = null
	_choices.clear()
	_done = false
	_scroll.scroll_vertical = 0
	App.sound("page", -14, randf_range(0.95, 1.08))


func _add(c: Control) -> Control:
	body.add_child(c)
	Ui.enter(c, 0.06 * body.get_child_count())
	return c


func _title(kicker: String, text: String) -> void:
	_add(Ui.label(kicker, 17, Ui.GOLD.darkened(0.2), "strong"))
	_add(Ui.label(text, 30, Ui.INK, "display"))


## A sentence as the hero of the page, with its two speeds.
func _sentence(item: Dictionary) -> void:
	var card := Frame.new(Vector2(26, 20), Ui.CARD, false)
	var column := VBoxContainer.new()
	column.add_child(Ui.label(item.text, 42, Ui.RED, "display"))
	column.add_child(Ui.label(item.meaning, 21, Ui.INK))
	column.add_child(Ui.label(item.variety, 16, Ui.SOFT))
	column.add_child(_sounds(item.id))
	card.add_child(column)
	_add(card)


func _sounds(clip: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	if App.has_voice(clip):
		row.add_child(Ui.button("Pelan", func(): App.say(clip, true), "Button", "ear"))
		row.add_child(Ui.button("Secepat aslinya", func(): App.say(clip, false), "Button", "ear"))
	return row


func _next(result: Dictionary, text := "Lanjut") -> void:
	Ui.clear(actions)
	var b := Ui.button(text, func(): answered.emit(result), "Main", "next")
	actions.add_child(b)
	b.grab_focus.call_deferred()


func _meet(item: Dictionary) -> Dictionary:
	portrait.show_mood("camille", "friendly")
	_title("Kalimat baru", "Dengarkan, lalu ucapkan ulang.")
	_sentence(item)
	# Saying it after her is practice, not a test, so nothing is written down.
	_microphone(PackedStringArray([item.text]), func(n: int, said: String):
		if n == 0:
			portrait.show_mood("camille", "happy")
			App.sound("right", -8)
			_say_feedback("Terdengar jelas: “%s”" % item.text, Ui.RIGHT, Ui.RIGHT_INK, "check")
		else:
			_say_feedback("Yang terdengar: “%s”. Dengarkan sekali lagi, lalu coba lagi. Ini hanya latihan." % said, Ui.HINT, Ui.HINT_INK, "ear"))
	App.say(item.id)
	_next({correct = true, helped = false})
	return await answered


func _note() -> Dictionary:
	var note: Dictionary = App.unit.note
	portrait.show_mood("camille", "listening")
	_title("Catatan", note.title)
	_add(Ui.label(note.body, 21))
	_sentence(App.find(App.unit.items, note.item))
	_next({correct = true, helped = false})
	return await answered


func _listen(item: Dictionary, choices: Array) -> Dictionary:
	portrait.show_mood("camille", "listening")
	_title("Dengarkan", "Apa artinya?")
	_add(_sounds(item.id))
	var list: Array = choices.map(func(id): return App.find(App.unit.items, id))
	_question = Question.of(PackedStringArray([item.id]))
	_task = {hint = "Dengarkan sekali lagi, kali ini lebih pelan.", why = "", answer = "%s\n%s" % [item.text, item.meaning], clip = item.id}
	_pick(list.map(func(x): return {value = x.id, text = x.meaning}), false)
	App.say(item.id)
	return await _solve(true)


func _recall(item: Dictionary, choices: Array) -> Dictionary:
	portrait.show_mood("camille", "friendly")
	_title("Ingat kembali", "Bagaimana mengatakannya?")
	_add(Ui.label("“%s”" % item.meaning, 26, Ui.RED, "italic"))
	_question = Question.of(PackedStringArray([item.id]))
	_task = {hint = "Bunyinya diawali “%s…”" % item.text.left(3), why = "", answer = item.text, clip = item.id}
	_pick(choices.map(func(id): return {value = id, text = App.find(App.unit.items, id).text}), true)
	var spoken := [false]
	_microphone(PackedStringArray(choices.map(func(id): return App.find(App.unit.items, id).text)), func(n: int, _said: String):
		if n >= 0 and not _choices[n].disabled and not _done:
			spoken[0] = true
			_choices[n].pressed.emit()
		else:
			_say_feedback("Belum tertangkap jelas, dan itu tidak dihitung salah. Coba lagi, atau pilih jawabannya.", Ui.HINT, Ui.HINT_INK, "ear"))
	var r := await _solve(true)
	if not r.is_empty():
		r.said = spoken[0]
	return r


## Offers the microphone below the page, where speech can be recognised. `then` gets the number of
## the sentence that was said (-1 for none) and what was heard. Silence changes nothing.
func _microphone(texts: PackedStringArray, then: Callable) -> void:
	if not Ears.ready_():
		return
	var row := HBoxContainer.new()
	var meter := Meter.new()
	meter.modulate.a = 0.0
	var button := Ui.button("Ucapkan", func(): pass, "Button", "mic")
	button.pressed.connect(func(): # a function made before the button exists could not know it
		button.disabled = true
		App.hush()
		meter.modulate.a = 1.0
		var here := func(): return not left and is_instance_valid(meter) and meter.is_inside_tree()
		var said: String = await Ears.hear(self, func(loud): if here.call(): meter.hear(loud), here)
		if not here.call():
			return
		meter.modulate.a = 0.0
		button.disabled = _done
		if said != "":
			then.call(Progress.heard(said, texts), said)
		else:
			_say_feedback("Tidak ada suara yang tertangkap. Coba lebih dekat, atau periksa mikrofon di setelan komputermu.", Ui.HINT, Ui.HINT_INK, "ear"))
	row.add_child(button)
	row.add_child(meter)
	_add(row)


func _exercise(e: Dictionary) -> Dictionary:
	portrait.show_mood("camille", "friendly")
	_title("Latihan", e.prompt)
	if e.get("context") != null:
		_add(Ui.label(e.context, 30, Ui.RED, "display"))
	_question = Question.of(PackedStringArray(e.answers))
	_task = {hint = e.hint, why = e.why, answer = e.answers[0], clip = e.item}
	match e.kind:
		"choose":
			var mixed: Array = e.options.duplicate()
			mixed.shuffle()
			_pick(mixed.map(func(o): return {value = o, text = o}), not e.get("options_indonesian", false))
			return await _solve(false)
		"order":
			return await _solve(false, _tiles(e.options))
	return await _solve(false, _typing())


func _pick(options: Array, foreign: bool) -> void:
	for k in options.size():
		var c := Choice.new(k + 1, options[k].text, "", foreign)
		c.set_meta("value", options[k].value)
		_choices.append(c)
		_add(c)


## Waits until the question is solved or shown. `by_id` compares names, otherwise the text counts.
func _solve(by_id: bool, value := Callable()) -> Dictionary:
	var help := Ui.button("Beri petunjuk", func(): _step(_question.help(), true), "Quiet", "hint")
	actions.add_child(help)
	for c in _choices:
		c.pressed.connect(func():
			if _done:
				return
			var step := _question.choose(c.get_meta("value")) if by_id else _question.answer(c.get_meta("value"))
			c.mark(step == "solved")
			if step != "solved":
				c.drop()
			_step(step, false))
	if value.is_valid():
		var check := func():
			if _done:
				return
			var v: String = value.call()
			if v.strip_edges() == "":
				_say_feedback("Isi jawabanmu dulu.", Ui.HINT, Ui.HINT_INK, "hint")
				return
			_step(_question.answer(v), false)
		actions.add_child(Ui.button("Periksa", check, "Main", "check"))
		_task.check = check
	elif _choices:
		_choices[0].grab_focus.call_deferred()
	return await answered


func _step(step: String, asked: bool) -> void:
	if step == "hint":
		portrait.show_mood("camille", "cheer")
		App.sound("hint", -6)
		if actions.get_child_count() > 0:
			actions.get_child(0).visible = false
		_say_feedback(("" if asked else "Belum tepat. ") + _task.hint, Ui.HINT, Ui.HINT_INK, "hint")
		return
	_done = true
	var good := _question.correct()
	portrait.show_mood("camille", "happy" if good else "cheer")
	App.sound("right" if good else "hint", -4)
	var lead := "Benar." if good else "Jawabannya: "
	if good and _question.marks_missing():
		lead = "Benar. Perhatikan tandanya: "
	var text: String = lead
	if not good or _question.marks_missing():
		text += _task.answer
	if _task.why != "":
		text += "\n" + _task.why
	_say_feedback(text, Ui.RIGHT if good else Ui.HINT, Ui.RIGHT_INK if good else Ui.HINT_INK, "check" if good else "book", _task.clip)
	for c in _choices:
		c.disabled = true
	_next({correct = good, helped = _question.helped()})


func _say_feedback(text: String, fill: Color, ink: Color, icon_: String, clip := "") -> void:
	if feedback:
		body.remove_child(feedback)
		feedback.queue_free()
	feedback = Frame.new(Vector2(22, 14), fill, false)
	var column := VBoxContainer.new()
	var row := HBoxContainer.new()
	row.add_child(Ui.sign_(icon_, 28, ink))
	row.add_child(Ui.label(text, 20, ink))
	column.add_child(row)
	if clip != "" and App.has_voice(clip):
		column.add_child(Ui.button("Dengar kalimatnya", func(): App.say(clip), "Quiet", "ear"))
	feedback.add_child(column)
	body.add_child(feedback)
	Ui.enter(feedback)
	await get_tree().process_frame
	if is_instance_valid(feedback):
		_scroll.ensure_control_visible(feedback)


func _typing() -> Callable:
	var field := LineEdit.new()
	field.placeholder_text = "Ketik di sini"
	_add(field)
	field.text_submitted.connect(func(_t): if not _done: _task.check.call() else: answered.emit({correct = _question.correct(), helped = _question.helped()}))
	var row := HFlowContainer.new()
	for key in ["é", "è", "ê", "à", "ù", "ç", "ô", "î", "'"]:
		var b := Ui.button(key, func():
			field.insert_text_at_caret(key)
			field.grab_focus())
		b.focus_mode = FOCUS_NONE
		row.add_child(b)
	_add(row)
	field.grab_focus.call_deferred()
	return func(): return field.text


func _tiles(words: Array) -> Callable:
	var line := Frame.new(Vector2(16, 12), Ui.CARD, false)
	line.custom_minimum_size.y = 84
	var chosen := HFlowContainer.new()
	line.add_child(chosen)
	_add(line)
	var bank := HFlowContainer.new()
	_add(bank)
	var mixed := words.duplicate()
	mixed.shuffle()
	for w in mixed:
		var b := Button.new()
		b.text = w
		b.theme_type_variation = "Tile"
		Ui.press(b)
		b.pressed.connect(func():
			if _done:
				return
			App.sound("tap", -4)
			b.reparent(chosen if b.get_parent() == bank else bank)
			b.grab_focus())
		bank.add_child(b)
	return func(): return " ".join(chosen.get_children().map(func(b): return b.text))


func _story() -> Dictionary:
	var story: Dictionary = App.unit.story
	portrait.show_mood("camille", "friendly")
	_title("Kisah dari Prancis", story.title)
	for p in story.text:
		_add(Ui.label(p, 20))
	_add(Ui.sources(story.sources))
	var q: Dictionary = story.question
	_add(Ui.label(q.prompt, 24, Ui.INK, "display"))
	_question = Question.of(PackedStringArray([q.answer]))
	_task = {hint = q.hint, why = q.why, answer = q.answer, clip = ""}
	_pick(q.options.map(func(o): return {value = o, text = o}), false)
	_choices[0].grab_focus.call_deferred()
	return await _solve(false)


## A talk needs the whole picture, so the page makes room for the stage.
func _talk(dialog: Dictionary, person: Dictionary, clips: String) -> Dictionary:
	page.visible = false
	portrait.visible = false
	var stage := Stage.new()
	add_child(stage)
	stage.note(dialog.scene, true)
	var r := await stage.converse(dialog, person, clips)
	stage.close()
	page.visible = true
	portrait.visible = true
	if r.is_empty():
		left = true
	return r


func close() -> void:
	App.hush()
	get_viewport().disable_3d = false
	Ui.leave(self, 0.25)


func _unhandled_input(event: InputEvent) -> void:
	if not page.visible:
		return
	for k in 4:
		if event.is_action_pressed("say_%d" % (k + 1)) and k < _choices.size() and not _choices[k].disabled:
			get_viewport().set_input_as_handled()
			_choices[k].pressed.emit()
			return
	if event.is_action_pressed("again") and _task.get("clip", "") != "":
		App.say(_task.clip)
	elif event.is_action_pressed("close"):
		get_viewport().set_input_as_handled()
		leave()
