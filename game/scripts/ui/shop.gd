class_name Shop
extends Control
## CADEAUX, the gift shop. Clothes and keepsakes, for style only.

signal closed

const NAMES := {"french-scarf": ["Syal sutra", "Lyon terkenal dengan suteranya."], "french-praline": ["Praline merah muda", "Manisan khas Lyon."]}

var _list: VBoxContainer


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	theme = Ui.theme()


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(Ui.NIGHT, 0.45)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(PRESET_FULL_RECT)
	add_child(centre)
	var f := Frame.new(Vector2(38, 28))
	f.custom_minimum_size.x = 640
	centre.add_child(f)
	_list = VBoxContainer.new()
	f.add_child(_list)
	Ui.enter(f, 0.0, Vector2(0, 30), 0.3)
	_fill()


func _fill() -> void:
	Ui.clear(_list)
	var head := HBoxContainer.new()
	head.add_child(Ui.label("Cadeaux", 36, Ui.RED, "title"))
	head.add_child(Ui.sign_("coin", 28))
	head.add_child(Ui.label(str(App.core.coins()), 24, Ui.INK, "strong", false))
	_list.add_child(head)
	_list.add_child(Ui.label("Koin datang dari jawaban yang benar tanpa bantuan. Barang di sini hanya untuk gaya dan kenangan.", 16, Ui.SOFT))
	var owned: Array = JSON.parse_string(App.core.keepsakes())
	var body: String = App.settings.look.body
	for pair in JSON.parse_string(Progress.shop()):
		var id: String = pair[0]
		var title := ""
		var text := "Pakaian"
		if NAMES.has(id):
			title = NAMES[id][0]
			text = NAMES[id][1]
		elif id.begins_with(body + "-"):
			title = Cast.CLOTHES[body].get(id.trim_prefix(body + "-"), {}).get("name", "")
		if title == "":
			continue
		var row := HBoxContainer.new()
		var art := Ui.picture("french-thing-" + id.trim_prefix("french-"))
		row.add_child(Ui.image(art, Vector2(54, 54)) if art else Ui.sign_("shirt", 44, Ui.RED))
		var column := VBoxContainer.new()
		column.size_flags_horizontal = SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 0)
		column.add_child(Ui.label(title, 22, Ui.INK, "display"))
		column.add_child(Ui.label(text, 15, Ui.SOFT))
		row.add_child(column)
		if id in owned:
			row.add_child(Ui.button("Milikmu", func(): pass, "Quiet", "check"))
		else:
			var b := Ui.button("%d koin" % int(pair[1]), func(): _buy(id), "Button", "coin")
			b.disabled = App.core.coins() < int(pair[1])
			row.add_child(b)
		_list.add_child(row)
	var out := Ui.button("Selesai", func(): closed.emit(), "Main", "check")
	out.size_flags_horizontal = SIZE_SHRINK_END
	_list.add_child(out)
	out.grab_focus.call_deferred()


func _buy(id: String) -> void:
	if App.core.buy(id, App.now()):
		App.sound("coin")
		if id == "french-scarf":
			App.settings.look.neck = true
		App.save()
	_fill()


func close() -> void:
	Ui.leave(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("close"):
		get_viewport().set_input_as_handled()
		closed.emit()
