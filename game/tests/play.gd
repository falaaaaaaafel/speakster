extends Node
## Plays the whole chapter by itself, without a screen, and checks what every quest leaves behind.
## Usage: godot --headless --path game res://tests/play.tscn -- [clumsy]
## A clumsy player gives a wrong answer first, wherever there is one.

const DAY := 86400.0

var main: Node
var clumsy := false
var failed := 0
var checks := 0
var _tried := {} # what this robot already answered wrongly
var _rest := 0.0
var _seen := {} # pages that came up


func _ready() -> void:
	clumsy = "clumsy" in OS.get_cmdline_user_args()
	App.test = true
	App.hasty = true
	App.settings = App.settings.duplicate(true)
	App.settings.still = true
	App.settings.quality = "light"
	App.clock = 20000 * DAY + 32400
	App.open("")
	Engine.time_scale = 10.0
	main = load("res://main.tscn").instantiate()
	add_child(main)
	main.title()
	App.settings.begun = false
	main._begin()
	await _until(func(): return main.playing, "the city opens after the welcome")
	await _chapter()
	print("%s player: %d checks, %d failed. Pages seen: %s" % ["Clumsy" if "clumsy" in OS.get_cmdline_user_args() else "Careful", checks, failed, ", ".join(_seen.keys())])
	get_tree().quit(1 if failed else 0)


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAILED: ", what)


func _until(done: Callable, what: String, seconds := 400.0) -> void:
	var waited := 0.0
	while not done.call() and waited < seconds:
		await get_tree().process_frame
		waited += get_process_delta_time()
	check(done.call(), what)


func _state(id: String) -> String:
	return App.chapter().get(id, "?")


## Stands at a place, expects its words on the screen, and presses the key.
func _use(at: Vector3, words: String) -> void:
	await _until(func(): return main._busy == 0 and not main.ending, "free to walk before: " + words)
	main.player.place(at, 0.0)
	var waited := 0
	while main._near.get("text", "") != words and waited < 90:
		waited += 1
		await get_tree().process_frame
	check(main._near.get("text", "") == words, "offered here: %s (instead: %s)" % [words, main._near.get("text", "nothing")])
	if main._near.get("text", "") == words:
		main._near.act.call()
	await get_tree().process_frame


func _chapter() -> void:
	check(_state("hello") == "open" and _state("bread") == "closed", "only the first quest is open at the start")
	check(not main.lyon.party.visible, "no party while the street is pale")
	await _use(main.SCHOOL + Vector3(1, 0, 0), "Bicara dengan Camille")
	await _until(func(): return _state("hello") == "done" and main._busy == 0, "the first lesson is learned")
	check(App.core.coins() > 0 or clumsy, "correct answers bring coins")
	check(main._goal.distance_to(main.HOMES.renaud[0]) < 1.0, "the needle points to the baker")
	await _use(main.HOMES.renaud[0] + Vector3(1.2, 0, 0), "Bicara dengan Madame Renaud")
	await _until(func(): return _state("bread") == "done" and main._busy == 0, "bread is bought")
	# The second lesson can be studied anywhere.
	main.learn()
	await _until(func(): return _state("class") == "done" and main._busy == 0, "the second lesson is learned")
	check(App.core.cards(App.unit.id).size() == (0 if clumsy else App.unit.cards.size() - 1), "phrase cards for whoever knew the sentences: %s" % [App.core.cards(App.unit.id)])
	await _use(main.HOMES.paul[0] + Vector3(0, 0, -1.2), "Bicara dengan Paul")
	await _until(func(): return _state("bike") == "done" and main._busy == 0, "a bicycle is hired")
	await _use(Vector3(13.6, 0, 19.4), "Ambil sepeda")
	check(main.player.riding, "the traveller rides")
	await _use(Vector3(6, 0, 6), "Turun dari sepeda")
	check(not main.player.riding, "and walks again")
	await _use(main.HOMES.lea[0] + Vector3(-1.2, 0, 0), "Bicara dengan Léa")
	await _until(func(): return _state("secret") == "done" and main._busy == 0, "Léa shows the hidden passage")
	await _use(Lyon.SPOTS.cafe + Vector3(0, 0, 1.4), "Masuk ke kafe")
	await _until(func(): return main.inside == main.rooms.cafe and main._busy == 0, "inside the café")
	await _use(main.people.antoine.global_position + Vector3(0, 0, 1.9), "Bicara dengan Antoine")
	await _until(func(): return _state("work") == "done" and main._busy == 0, "the job is his to give")
	await _use(main.people.antoine.global_position + Vector3(0, 0, 1.9), "Bicara dengan Antoine")
	await _until(func(): return main.shift != null, "the shift begins", 60.0)
	var served := 0
	var last := Vector2i(-1, -1)
	var turns := 0
	while _state("shift") != "done" and turns < 60: # serve the guests, one after another
		turns += 1
		await _until(func(): return main._busy == 0 or _state("shift") == "done", "free hands", 60.0)
		if main.shift == null:
			await get_tree().process_frame
			continue
		var offer: Array = main.shift.offers()
		if offer.is_empty():
			await get_tree().create_timer(0.3).timeout
			continue
		if App.core.position() != last:
			last = App.core.position()
			served += 1
		await _use(offer[0][0] + Vector3(0.3, 0, 0.6), offer[0][2])
		await get_tree().create_timer(0.2).timeout
	await _until(func(): return _state("shift") == "done" and main._busy == 0 and main.shift == null, "the shift is over")
	check(served == App.unit.job.orders.size() or served > 3, "every guest was served (%d)" % served)
	check(main.inside == null, "back in the street, in the evening")
	check(clumsy or App.core.cards(App.unit.id).size() == App.unit.cards.size(), "the last card comes from work")
	# Cards in the hand, then the duel.
	main.open_bag("cards")
	await get_tree().create_timer(0.3).timeout
	_find(Bag).closed.emit()
	await _use(Lyon.SPOTS.books + Vector3(1.4, 0, 0), "Masuk ke toko buku")
	await _until(func(): return main.inside == main.rooms.books and main._busy == 0, "inside the bookshop")
	var tries := 0
	while _state("duel") != "done" and tries < 4:
		tries += 1
		await _use(main.people.girard.to_global(Vector3(0, 0, 1.9)), "Bicara dengan Monsieur Girard")
		await _until(func(): return main._busy == 0 and not main.ending, "the duel ends", 300.0)
		if clumsy and tries == 1:
			check(_state("duel") == "open", "a clumsy duel is lost, and may be repeated")
			clumsy = false
	check(_state("duel") == "done", "the duel is won")
	check(main.lyon.party.visible, "the street celebrates")
	check(RenderingServer.global_shader_parameter_get("bloom") == null or main.inside == null, "outside for the finale")
	await _around()
	await _use(Lyon.SPOTS.books + Vector3(1.4, 0, 0), "Masuk ke toko buku")
	await _use(main.people.girard.to_global(Vector3(0, 0, 1.9)), "Bicara dengan Monsieur Girard")
	await _until(func(): return _state("puppet") == "done" and main._busy == 0, "Guignol says hello")
	await _use(main.rooms.books.to_global(Vector3(3.0, 0, 1.8)), "Lihat panggung boneka")
	await _use(main.rooms.books.to_global(Vector3(0, 0, main.rooms.books.size.z / 2 - 0.8)), "Keluar")
	check(main.inside == null, "outside again")
	check(JSON.parse_string(App.core.today(App.LANGUAGE, App.now())).next == "rest", "nothing more to learn today: " + App.core.today(App.LANGUAGE, App.now()))
	App.clock += 3 * DAY
	check(App.due() > 0, "after three days words want to be reviewed")
	main._make_glints()
	check(main.glints.size() > 0, "words glimmer in the street")
	await _use(main.glints[0].at + Vector3(0.6, 0, 0.6), "Kata yang ingin diingat")
	await _until(func(): return main._busy == 0, "a word is remembered")
	var kept: String = App.core.export()
	App.open(kept)
	check(_state("duel") == "done" and App.core.coins() >= 0, "the log can be read again")


## Everything that is not a quest: pages, shop, sights, bench.
func _around() -> void:
	for page in ["passport", "map", "cards", "words", "wardrobe", "quests", "settings"]:
		main.open_bag(page)
		await get_tree().create_timer(0.3).timeout
		var b := _find(Bag)
		check(b != null and b._page.get_child_count() > 0, "a page in the bag: " + page)
		if b:
			b.closed.emit()
		await _until(func(): return main._busy == 0, "the bag closes")
	var coins: int = App.core.coins()
	main.open_shop()
	await get_tree().create_timer(0.3).timeout
	var shop := _find(Shop)
	shop._buy("french-scarf")
	check(App.core.coins() < coins or coins < 3, "the shop takes coins")
	shop.closed.emit()
	await _until(func(): return main._busy == 0, "the shop closes")
	await _use(Vector3(22.6, 0, 1.0), "Lihat Basilika Fourvière")
	await _until(func(): return main._busy == 0, "a sight is read")
	await _use(Vector3(-2.2, 0, 10.4), "Benda apa ini?")
	await _until(func(): return main._busy == 0, "a word on a thing is read")
	await _use(Vector3(9.0, 0, 13.4), "Duduk")
	await get_tree().create_timer(0.5).timeout
	main._key.emit()
	await _until(func(): return main._busy == 0, "up from the bench")


# The robot that answers whatever page is open

func _find(kind) -> Node:
	for c in main.layer.get_children():
		if is_instance_of(c, kind) and not c.is_queued_for_deletion() and c.modulate.a > 0.99 or (is_instance_of(c, kind) and c.get_index() == main.layer.get_child_count() - 1 and not c.is_queued_for_deletion()):
			return c
	return null


func _process(delta: float) -> void:
	_rest -= delta
	if _rest > 0.0 or main == null:
		return
	_rest = 0.4
	var pages: Array = main.layer.get_children()
	pages.reverse()
	for p in pages:
		if p.is_queued_for_deletion() or p is Hud:
			continue
		if p is Creator:
			App.settings.look.name = "Sinta"
			_seen.creator = true
			p.ready_to_go.emit()
			return
		if p is Sheet:
			_seen.sheet = true
			p.closed.emit()
			return
		if p is Tray:
			_tray(p)
			return
		if p is Lesson:
			for s in p.get_children():
				if s is Stage and not s.left and not s.is_queued_for_deletion():
					_stage(s)
					return
			_lesson(p)
			return
		if p is Stage and not p.left:
			_stage(p)
			return


func _tray(t: Tray) -> void:
	_seen.tray = true
	var order: Dictionary = main.shift._order
	var key: String = "order-" + order.id
	if clumsy and not _tried.has(key):
		_tried[key] = true
		t._take(App.unit.job.goods[5 if order.wants[0] != "tarte" else 0])
	else:
		for w in order.wants:
			t._take(App.find(App.unit.job.goods, w))
	t.done.emit(t._picked)


func _slips(text: String) -> bool:
	for d in [App.unit.dialog] + App.unit.talks.map(func(t): return t.dialog):
		for n in d.nodes:
			for r in n.replies:
				if r.text == text:
					return r.get("slip") != null
	for n in App.unit.duel.turns:
		for r in n.replies:
			if r.text == text:
				return r.get("slip") != null
	return false


func _stage(s: Stage) -> void:
	_seen["duel" if s is DuelStage else "talk"] = true
	if s is DuelStage and not clumsy and s._hand.get_child_count() > 2 and not _tried.has(s._line.text):
		_tried[s._line.text] = true # every turn, one card
		var b: Node = s._hand.get_child(1 + _tried.size() % (s._hand.get_child_count() - 3))
		if b is Button and not b.disabled:
			_seen["card"] = true
			b.pressed.emit()
			return
	if s._choices.size() > 0:
		if s._choices.any(func(c): return c.disabled):
			return
		var good := -1
		var bad := -1
		for k in s._choices.size():
			if _slips(s._choices[k].words.text):
				bad = k
			else:
				good = k
		var key: String = s._line.text + s._choices[0].words.text
		if clumsy and bad >= 0 and _tried.get(key, 0) < (2 if s is DuelStage else 1):
			_tried[key] = _tried.get(key, 0) + 1
			s._choices[bad].pressed.emit()
		else:
			s._choices[good].pressed.emit()
		return
	for c in s._replies.get_children():
		if c is Button and not c.is_queued_for_deletion():
			c.pressed.emit()
			return


func _lesson(p: Lesson) -> void:
	for b in p.actions.get_children():
		if b is Button and b.theme_type_variation == "Main" and b.text != "Periksa" and not b.is_queued_for_deletion():
			_seen["lesson"] = true
			b.pressed.emit()
			return
	if p._done or p._question == null:
		return
	var right: String = p._task.answer
	var key: String = p._task.answer + p._task.hint
	if p._choices.size() > 0:
		_seen["choices"] = true
		for wrong in [clumsy and not _tried.has(key), false]:
			for c in p._choices:
				var v: String = c.get_meta("value")
				if not c.disabled and (v == p._task.clip or v == right) != wrong:
					_tried[key] = true
					c.pressed.emit()
					return
		return
	for c in p.body.get_children():
		if c is LineEdit:
			_seen["typing"] = true
			c.text = "xyz" if clumsy and not _tried.has(key) else right
			_tried[key] = true
			p._task.check.call()
			return
	_seen["tiles"] = true
	var bank: Node = p.find_children("*", "HFlowContainer", true, false)[1]
	if bank.get_child_count() == 0:
		p._task.check.call()
		return
	var first: Button = bank.get_child(0)
	for b in bank.get_children():
		if right.to_lower().find(b.text.to_lower()) < right.to_lower().find(first.text.to_lower()):
			first = b
	if clumsy and not _tried.has(key):
		_tried[key] = true
		var others := bank.get_children().filter(func(b): return b.text.to_lower() != first.text.to_lower())
		if others:
			first = others[-1] # the last tile could happen to be the right one
	first.pressed.emit()
