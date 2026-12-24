class_name Sheet
extends Control
## A page in the middle of the screen for something to read. Used for sights, secrets and words.

signal closed


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	theme = Ui.theme()


## `parts` are controls that come in one after another.
func open(icon_: String, title: String, parts: Array, button_ := "Lanjut", wide := 640.0) -> void:
	var dim := ColorRect.new()
	dim.color = Color(Ui.NIGHT, 0.45)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	add_child(dim)
	Ui.enter(dim, 0.0, Vector2.ZERO)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(PRESET_FULL_RECT)
	add_child(centre)
	var f := Frame.new(Vector2(42, 32))
	f.custom_minimum_size.x = wide
	centre.add_child(f)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	f.add_child(column)
	if title != "":
		var row := HBoxContainer.new()
		row.add_child(Ui.sign_(icon_, 36, Ui.RED))
		row.add_child(Ui.label(title, 34, Ui.RED, "title"))
		column.add_child(row)
	for k in parts.size():
		column.add_child(parts[k])
		Ui.enter(parts[k], 0.12 + k * 0.09)
	var b := Ui.button(button_, func(): closed.emit(), "Main", "next")
	b.size_flags_horizontal = SIZE_SHRINK_END
	column.add_child(b)
	b.grab_focus.call_deferred()
	Ui.enter(f, 0.0, Vector2(0, 30), 0.35)


func close() -> void:
	Ui.leave(self, 0.2)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("close"):
		get_viewport().set_input_as_handled()
		closed.emit()
