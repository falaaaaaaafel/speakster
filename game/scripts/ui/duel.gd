class_name DuelStage
extends Stage
## A duel of words. Fitting sentences open a heart; a wrong one only puzzles its owner.

var _hearts: Array[TextureRect] = []
var _hand: HBoxContainer
var _count: Label
var _shown := 0
var _told := false # help was used in this turn


func _ready() -> void:
	super()
	var plan: Dictionary = App.unit.duel
	var high := Frame.new(Vector2(26, 12))
	high.set_anchors_preset(PRESET_CENTER_TOP)
	high.grow_horizontal = GROW_DIRECTION_BOTH
	high.offset_top = 20
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	var head := Ui.label("Hati " + App.find(App.unit.citizens, plan.citizen).name, 22, Ui.RED, "title", false)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	for k in int(plan.heart):
		var h := Ui.sign_("heart", 27, Color(Ui.LINE, 0.55))
		row.add_child(h)
		_hearts.append(h)
	column.add_child(row)
	_count = Ui.label("", 15, Ui.SOFT, "body", false)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_count)
	high.add_child(column)
	add_child(high)
	Ui.enter(high, 0.3, Vector2(0, -30), 0.4)
	_hand = HBoxContainer.new()
	_hand.add_theme_constant_override("separation", 10)
	body.add_child(_hand)


func state() -> Dictionary:
	return JSON.parse_string(App.core.duel())


## Fills the heart up to its new size, one beat after another.
func _fill_heart(now: int) -> void:
	while _shown < mini(now, _hearts.size()):
		var h := _hearts[_shown]
		_shown += 1
		h.pivot_offset = h.size / 2
		var t := h.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(h, "modulate", Color("c4283f"), 0.12)
		if not App.settings.still:
			t.parallel().tween_property(h, "scale", Vector2(1.45, 1.45), 0.14)
			t.tween_property(h, "scale", Vector2.ONE, 0.28)
		App.sound("heart", -9, 0.9 + _shown * 0.05)
		await get_tree().create_timer(0.22).timeout


func _deal(hand: Array) -> void:
	Ui.clear(_hand)
	if hand.is_empty():
		return
	var tip := Ui.label("Kartu ungkapan:", 16, Ui.SOFT, "strong", false)
	tip.size_flags_vertical = SIZE_SHRINK_CENTER
	_hand.add_child(tip)
	for pair in hand: # a card and whether it was played already
		var card := App.find(App.unit.cards, pair[0])
		var b := Ui.button(card.text, func(): _play(card), "Tile")
		b.add_theme_font_size_override("font_size", 19)
		b.tooltip_text = "%s. %s" % [card.meaning, card.tip]
		b.disabled = pair[1]
		_hand.add_child(b)
	var ask_friend := Ui.button("Bantuan Camille", _help, "Quiet", "hint")
	_hand.add_child(Ui.fill())
	_hand.add_child(ask_friend)


func _play(card: Dictionary) -> void:
	var r: int = App.core.duel_card(card.id)
	if r < 0:
		return
	App.sound("card", -4)
	App.say("card-" + card.id)
	_deal(state().hand)
	note("Tepat! %s membuka jalan. Sekarang jawab dengan kalimat lengkap." % card.text if r == 1 else "Ungkapan itu dipakai untuk hal lain: %s Simpan jawabanmu, tidak ada yang hilang." % card.tip, r == 1)
	portrait.show_mood(App.unit.duel.citizen, "friendly" if r == 1 else "puzzled")


func _help() -> void:
	var s := state()
	_need_help()
	App.sound("hint", -6)
	note("Camille berbisik: " + App.find(App.unit.duel.turns, _turn_id(s)).hint, true)


## Tells the core once for every turn that help was used; asking twice would show the answer.
func _need_help() -> void:
	if not _told:
		_told = true
		App.core.duel_help()


func _turn_id(s: Dictionary) -> String:
	return s.turn.id if s.turn is Dictionary else str(s.turn)


## Plays until the end. Returns "won", "lost" or "left".
func fight() -> String:
	var plan: Dictionary = App.unit.duel
	var person := App.find(App.unit.citizens, plan.citizen)
	note(plan.scene, true)
	while true:
		var s := state()
		_count.text = "Giliran %d dari %d" % [mini(int(s.at) + 1, int(s.all)), int(s.all)]
		if s.over:
			return "won" if s.won else "lost"
		var turn: Dictionary = App.find(plan.turns, _turn_id(s))
		var mood = turn.get("mood")
		helped = App.settings.meaning
		_told = false
		speak(person, "duel-" + turn.id, turn, mood if mood != null else "reserved")
		_deal(s.hand)
		var order: Array = s.order
		var done := false
		while not done:
			var got := await ask(order.map(func(n): return turn.replies[int(n)]))
			if got[0] < 0:
				return "left"
			var reply: Dictionary = turn.replies[int(order[got[0]])]
			if helped:
				_need_help()
			var step: String = App.core.duel_reply(int(order[got[0]]))
			if step == "solved":
				no_note()
				mark(got[0], true)
				if not got[1]:
					await _wait(App.say("duel-%s-reply" % turn.id), 0.4)
				App.sound("right", -6)
				var beat: int = int(state().heart)
				App.core.duel_next(App.uid(), App.now(), got[1])
				App.save()
				var now := state()
				_fill_heart(maxi(beat, int(now.heart)))
				speak(person, "duel-pleased", plan.pleased, "happy")
				quiet_replies()
				await _wait(0.0, 1.5)
				done = true
			else:
				App.sound("puzzled", -5)
				speak(person, "duel-puzzled", plan.puzzled, "puzzled")
				var why: String = reply.slip if reply.get("slip") != null else turn.hint
				if step == "reveal":
					var fit: Dictionary = turn.replies.filter(func(r): return r.get("slip") == null)[0]
					note("%s\nYang cocok: %s (%s)" % [why, fit.text, fit.meaning], false)
					if not await go_on():
						return "left"
					App.core.duel_next(App.uid(), App.now(), false)
					App.save()
					done = true
				else:
					note(why, false)
					if not await go_on("Coba lagi"):
						return "left"
					speak(person, "duel-" + turn.id, turn, "reserved")
			if left:
				return "left"
	return "left"
