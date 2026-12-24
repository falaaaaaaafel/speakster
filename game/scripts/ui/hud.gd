class_name Hud
extends Control
## What is always on the screen: compass, the current quest, coins, and what can be done here.

signal learn
signal open_bag(page: String)

var compass: Compass
var quest_note: Frame
var _quest_title: Label
var _quest_text: Label
var _quest_far: Label
var _prompt: Frame
var _prompt_text: Label
var _coins: Label
var _bubble: Frame
var _toasts: VBoxContainer
var _learn: Button
var _said: Tween
var _corner: HBoxContainer


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	theme = Ui.theme()
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	compass = Compass.new()
	compass.set_anchors_preset(PRESET_BOTTOM_LEFT)
	compass.offset_left = 24
	compass.offset_right = 200
	compass.offset_top = -200
	compass.offset_bottom = -24
	add_child(compass)
	quest_note = Frame.new(Vector2(22, 14))
	quest_note.mouse_filter = MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	var row := HBoxContainer.new()
	row.add_child(Ui.sign_("quest", 24, Ui.RED))
	_quest_title = Ui.label("", 23, Ui.RED, "title")
	row.add_child(_quest_title)
	_quest_far = Ui.label("", 16, Ui.SOFT, "strong", false)
	row.add_child(_quest_far)
	column.add_child(row)
	_quest_text = Ui.label("", 17, Ui.INK)
	column.add_child(_quest_text)
	quest_note.add_child(column)
	var left := VBoxContainer.new() # as tall as it has to be, which a free frame would not notice
	left.position = Vector2(24, 22)
	left.custom_minimum_size.x = 380
	left.mouse_filter = MOUSE_FILTER_IGNORE
	left.add_child(quest_note)
	add_child(left)
	_corner = HBoxContainer.new()
	_corner.set_anchors_preset(PRESET_TOP_RIGHT)
	_corner.grow_horizontal = GROW_DIRECTION_BEGIN
	_corner.offset_right = -24
	_corner.offset_top = 22
	add_child(_corner)
	var purse := Frame.new(Vector2(16, 8), Ui.PAPER, false)
	var coins := HBoxContainer.new()
	coins.add_theme_constant_override("separation", 6)
	coins.add_child(Ui.sign_("coin", 26))
	_coins = Ui.label("0", 21, Ui.INK, "strong", false)
	coins.add_child(_coins)
	purse.add_child(coins)
	_corner.add_child(purse)
	_learn = Ui.button("Langsung belajar", func(): learn.emit(), "Main", "learn")
	_learn.tooltip_text = "Buka pelajaran atau ulangan hari ini di mana saja (L)"
	_corner.add_child(_learn)
	var bag := Ui.button("Tas", func(): open_bag.emit("passport"), "Button", "bag")
	bag.tooltip_text = "Paspor, peta, kartu, dan catatanmu (B)"
	_corner.add_child(bag)
	for b in [_learn, bag]:
		b.focus_mode = FOCUS_NONE
	_prompt = Frame.new(Vector2(20, 9), Ui.PAPER, false)
	_prompt.set_anchors_preset(PRESET_CENTER_BOTTOM)
	_prompt.grow_horizontal = GROW_DIRECTION_BOTH
	_prompt.grow_vertical = GROW_DIRECTION_BEGIN
	_prompt.offset_bottom = -70
	_prompt.offset_top = -70
	_prompt.mouse_filter = MOUSE_FILTER_IGNORE
	var line := HBoxContainer.new()
	var key := Frame.new(Vector2(11, 1), Ui.RED, false)
	key.add_child(Ui.label("E", 21, Color("fff6e4"), "strong", false))
	line.add_child(key)
	_prompt_text = Ui.label("", 21, Ui.INK, "strong", false)
	line.add_child(_prompt_text)
	_prompt.add_child(line)
	_prompt.visible = false
	add_child(_prompt)
	_toasts = VBoxContainer.new()
	_toasts.set_anchors_preset(PRESET_TOP_RIGHT)
	_toasts.grow_horizontal = GROW_DIRECTION_BEGIN
	_toasts.offset_right = -24
	_toasts.offset_top = 92
	_toasts.custom_minimum_size.x = 380
	_toasts.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_toasts)
	_coins.text = str(App.core.coins())


func show_quest(q: Dictionary) -> void:
	quest_note.visible = not q.is_empty()
	if q.is_empty() or _quest_title.text == q.title:
		return
	_quest_title.text = q.title
	_quest_text.text = q.text
	Ui.enter(quest_note, 0.1, Vector2(-40, 0), 0.4)


func distance(metres: float) -> void:
	_quest_far.text = "" if metres < 3.0 else "%d m" % int(metres)


func prompt(text: String) -> void:
	if text == _prompt_text.text and _prompt.visible == (text != ""):
		return
	_prompt_text.text = text
	_prompt.visible = text != ""
	_prompt.reset_size()
	if text != "":
		Ui.enter(_prompt, 0.0, Vector2(0, 8), 0.15)


## Coins fly from the middle of the screen into the purse.
func coins() -> void:
	var now: int = App.core.coins()
	var before := int(_coins.text)
	if now <= before:
		_coins.text = str(now)
		return
	for k in mini(now - before, 8):
		var c := Ui.sign_("coin", 34, Ui.LEAF)
		c.size = Vector2(34, 34)
		c.position = size / 2 + Vector2(randf_range(-60, 60), randf_range(-40, 40))
		add_child(c)
		var goal := _coins.global_position
		var t := c.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		t.tween_interval(k * 0.07)
		t.tween_property(c, "position", goal, 0.01 if App.settings.still else 0.55)
		t.tween_callback(func():
			App.sound("coin", -8, 0.96 + k * 0.03)
			_coins.text = str(mini(now, before + k + 1))
			c.queue_free())
	get_tree().create_timer(1.6).timeout.connect(func(): if is_inside_tree(): _coins.text = str(App.core.coins()))


## News that stays for a moment: a finished quest, a new card.
func toast(icon_: String, title: String, text: String, long := 5.0) -> void:
	var f := Frame.new(Vector2(18, 11))
	f.mouse_filter = MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	var s := Ui.sign_(icon_, 34, Ui.RED)
	s.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(s)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 0)
	column.add_child(Ui.label(title, 21, Ui.INK, "title"))
	column.add_child(Ui.label(text, 16, Ui.SOFT))
	row.add_child(column)
	f.add_child(row)
	_toasts.add_child(f)
	Ui.enter(f)
	await get_tree().create_timer(long).timeout
	if is_instance_valid(f):
		Ui.leave(f, 0.4)


## A short line that somebody calls out while walking.
func bubble(name_: String, text: String, meaning: String, long := 3.4) -> void:
	if _bubble and is_instance_valid(_bubble):
		_bubble.queue_free()
	_bubble = Frame.new(Vector2(24, 10), Color(Ui.PAPER, 0.96), false)
	_bubble.mouse_filter = MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	var l := Ui.label("%s:  %s" % [name_, text], 27, Ui.INK, "display", false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(l)
	var m := Ui.label(meaning, 17, Ui.SOFT, "body", false)
	m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(m)
	_bubble.add_child(column)
	_bubble.set_anchors_preset(PRESET_CENTER_BOTTOM)
	_bubble.grow_horizontal = GROW_DIRECTION_BOTH
	_bubble.grow_vertical = GROW_DIRECTION_BEGIN
	_bubble.offset_top = -138
	_bubble.offset_bottom = -138
	add_child(_bubble)
	Ui.enter(_bubble, 0.0, Vector2(0, 12), 0.25)
	var mine := _bubble
	await get_tree().create_timer(long).timeout
	if is_instance_valid(mine):
		Ui.leave(mine, 0.3)


## Steps aside while people talk.
func rest(on: bool) -> void:
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0 if on else 1.0, 0.22)
	mouse_filter = MOUSE_FILTER_IGNORE
	_learn.disabled = on
	for x in [compass, quest_note, _corner]:
		x.visible = not on or x.visible
	if on:
		prompt("")
	set_process_input(not on)
	_corner.visible = not on
