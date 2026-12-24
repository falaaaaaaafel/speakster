class_name Dresser
extends VBoxContainer
## Rows to choose who is travelling and how they look. Used at the start and in front of the
## mirror at home.

signal changed

var bought := true # at the start only the free clothes are shown


func _init(with_shop: bool) -> void:
	bought = with_shop
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)


func _ready() -> void:
	_build()


func look() -> Dictionary:
	return App.settings.look


func _put(key: String, value) -> void:
	var l := look()
	l[key] = value
	if key == "person": # they first look as they do on their picture
		l.merge({skin = -1, hair = -1, colour = -1}, true)
		var body: String = l.body
		Cast.complete(l)
		if l.body != body:
			l.clothes = "travel"
	changed.emit()
	_build.call_deferred()


func _build() -> void:
	Ui.clear(self)
	var l := look()
	_faces()
	_dots("Kulit", Cast.SKIN, Cast.SKIN_NAMES, l.skin, func(k): _put("skin", k))
	if l.hijab:
		_dots("Warna hijab", Cast.HIJAB, Cast.HIJAB_NAMES, l.hair, func(k): _put("hair", k))
	else:
		_dots("Rambut", Cast.HAIR, Cast.HAIR_NAMES, l.hair, func(k): _put("hair", k))
	_dots("Warna baju", Cast.CLOTH, Cast.CLOTH_NAMES, l.colour, func(k): _put("colour", k))
	var names := []
	var ids := []
	for id in Cast.CLOTHES[l.body]:
		if id in ["travel", "shirt"] or (bought and _owns("%s-%s" % [l.body, id])):
			ids.append(id)
			names.append(Cast.CLOTHES[l.body][id].name)
	_words("Pakaian", names, ids.find(l.clothes), func(k): _put("clothes", ids[k]))


func _owns(id: String) -> bool:
	return JSON.parse_string(App.core.keepsakes()).any(func(k): return (k.id if k is Dictionary else k) == id)


func _row(title: String) -> HFlowContainer:
	var line := HBoxContainer.new()
	var l := Ui.label(title, 17, Ui.SOFT, "strong", false)
	l.custom_minimum_size.x = 112
	line.add_child(l)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	line.add_child(flow)
	add_child(line)
	return flow


## The people to choose from, each with their own face.
func _faces() -> void:
	var flow := _row("Orangnya")
	for id in Cast.TRAVELLERS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(76, 88)
		b.tooltip_text = Cast.TRAVELLERS[id]
		_frame(b, Ui.CARD, id == look().person, 8, Vector2(3, 3))
		var face := Ui.image(load("res://assets/figures/face-%s.webp" % id), Vector2.ZERO)
		face.set_anchors_preset(PRESET_FULL_RECT)
		face.set_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 5)
		b.add_child(face)
		b.pressed.connect(func(): _put("person", id))
		flow.add_child(b)


func _frame(b: Button, fill: Color, now: bool, round_: int, pad: Vector2) -> void:
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, Ui.box(fill, Ui.RED if now else Ui.LINE, 4 if now else 2, round_, pad))
	b.pressed.connect(func(): App.sound("tap", -8))
	Ui.press(b)


func _words(title: String, names: Array, now: int, act: Callable) -> void:
	var flow := _row(title)
	for k in names.size():
		var b := Ui.button(names[k], act.bind(k), "Tab")
		b.toggle_mode = true
		b.button_pressed = k == now
		flow.add_child(b)


## The first choice, -1, is the colour that this person has by nature.
func _dots(title: String, colours: Array, names: Array, now: int, act: Callable) -> void:
	var flow := _row(title)
	var own := Ui.button("Asli", act.bind(-1), "Tab")
	own.toggle_mode = true
	own.button_pressed = now < 0
	own.tooltip_text = "Warna aslinya"
	flow.add_child(own)
	for k in colours.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(42, 42)
		b.tooltip_text = names[k]
		_frame(b, colours[k], k == now, 21, Vector2.ZERO)
		b.pressed.connect(act.bind(k))
		flow.add_child(b)
