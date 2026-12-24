class_name Choice
extends Button
## An answer to choose: a number, the sentence, and its meaning when help was asked for.

var number: Label
var words: Label
var meaning: Label
var _row: MarginContainer


func _init(n: int, text_: String, meaning_ := "", foreign := true) -> void:
	theme_type_variation = "Choice"
	size_flags_horizontal = SIZE_EXPAND_FILL
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	number = Ui.label(str(n), 17, Ui.GOLD, "strong", false)
	number.custom_minimum_size.x = 14
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(number)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	words = Ui.label(text_, 24 if foreign else 19, Ui.INK, "display" if foreign else "body")
	column.add_child(words)
	meaning = Ui.label(meaning_, 16, Ui.SOFT)
	meaning.visible = false
	column.add_child(meaning)
	line.add_child(column)
	_row = Ui.margin(line, 16, 8)
	_row.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_row)
	_quiet(_row)
	_row.minimum_size_changed.connect(_fit)
	_fit()
	Ui.press(self)
	pressed.connect(func(): App.sound("tap", -8))


func _quiet(c: Control) -> void:
	c.mouse_filter = MOUSE_FILTER_IGNORE
	for x in c.get_children():
		_quiet(x)


## A button does not grow with what lies on it, so it is told how tall the sentence is.
func _fit() -> void:
	custom_minimum_size = Vector2(120, maxf(50, _row.get_combined_minimum_size().y))


func explain() -> void:
	meaning.visible = meaning.text != ""


## A choice that did not fit stays readable, but steps back.
func drop() -> void:
	disabled = true
	words.add_theme_color_override("font_color", Color(Ui.INK, 0.5))


func mark(good: bool) -> void:
	var s := Ui.box(Ui.RIGHT if good else Ui.HINT, Ui.RIGHT_INK if good else Ui.GOLD, 2, 9)
	for state in ["normal", "disabled", "hover", "pressed"]:
		add_theme_stylebox_override(state, s)
