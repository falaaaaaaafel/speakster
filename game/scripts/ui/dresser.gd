class_name Dresser
extends VBoxContainer
## Rows to choose how the traveller looks. Used at the start and in front of the mirror at home.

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
	look()[key] = value
	if key == "body":
		look().clothes = "travel"
	changed.emit()
	_build.call_deferred()


func _build() -> void:
	Ui.clear(self)
	var l := look()
	_words("Tubuh", ["Perempuan", "Laki-laki"], ["woman", "man"].find(l.body), func(k): _put("body", ["woman", "man"][k]))
	_dots("Kulit", Cast.SKIN, Cast.SKIN_NAMES, l.skin, func(k): _put("skin", k))
	if l.body == "woman":
		_words("Kepala", ["Rambut", "Hijab"], 1 if l.hijab else 0, func(k): _put("hijab", k == 1))
	if l.hijab and l.body == "woman":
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


func _words(title: String, names: Array, now: int, act: Callable) -> void:
	var flow := _row(title)
	for k in names.size():
		var b := Ui.button(names[k], act.bind(k), "Tab")
		b.toggle_mode = true
		b.button_pressed = k == now
		flow.add_child(b)


func _dots(title: String, colours: Array, names: Array, now: int, act: Callable) -> void:
	var flow := _row(title)
	for k in colours.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(42, 42)
		b.tooltip_text = names[k]
		for state in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, Ui.box(colours[k], Ui.RED if k == now else Ui.LINE, 4 if k == now else 2, 21, Vector2.ZERO))
		b.pressed.connect(func(): App.sound("tap", -8))
		b.pressed.connect(act.bind(k))
		Ui.press(b)
		flow.add_child(b)
