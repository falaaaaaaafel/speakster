class_name Tray
extends Control
## The counter of the café with everything that can go on the tray. The names are French only:
## whoever understood the order knows what to take.

signal done(goods: Array)

var _picked: Array = []
var _shown: HFlowContainer
var _go: Button


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	theme = Ui.theme()


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(Ui.NIGHT, 0.35)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(PRESET_FULL_RECT)
	add_child(centre)
	var f := Frame.new(Vector2(34, 26))
	f.custom_minimum_size.x = 760
	centre.add_child(f)
	var column := VBoxContainer.new()
	f.add_child(column)
	column.add_child(Ui.label("Apa yang dipesan?", 32, Ui.RED, "title"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	column.add_child(grid)
	var first: Button
	for good in App.unit.job.goods:
		var b := Button.new()
		b.theme_type_variation = "Tile"
		b.text = good.text
		b.custom_minimum_size = Vector2(222, 128)
		var art := Ui.picture("french-thing-" + good.id)
		if art:
			b.icon = art
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			b.add_theme_constant_override("icon_max_width", 92)
			for c in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
				b.add_theme_color_override(c, Color.WHITE)
		b.pressed.connect(func(): _take(good))
		Ui.press(b)
		grid.add_child(b)
		if first == null:
			first = b
	var board := Frame.new(Vector2(16, 10), Color("c99f5c"), false)
	board.custom_minimum_size.y = 72
	_shown = HFlowContainer.new()
	board.add_child(_shown)
	column.add_child(board)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(Ui.button("Kembali", func(): done.emit([]), "Quiet", "close"))
	_go = Ui.button("Bawa nampan", func(): done.emit(_picked), "Main", "check")
	row.add_child(_go)
	column.add_child(row)
	Ui.enter(f, 0.0, Vector2(0, 30), 0.3)
	first.grab_focus.call_deferred()
	_fill()


func _take(good: Dictionary) -> void:
	if _picked.size() < 4:
		_picked.append(good.id)
		App.sound("tap", -4, 1.1)
		_fill()


func _fill() -> void:
	Ui.clear(_shown)
	_go.disabled = _picked.is_empty()
	if _picked.is_empty():
		_shown.add_child(Ui.label("Nampan masih kosong", 18, Color("4a3212"), "body", false))
	for k in _picked.size():
		var b := Ui.button(App.find(App.unit.job.goods, _picked[k]).text, func():
			_picked.remove_at(k)
			_fill(), "Tile")
		b.tooltip_text = "Kembalikan"
		_shown.add_child(b)


func close() -> void:
	Ui.leave(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("close"):
		get_viewport().set_input_as_handled()
		done.emit([])
