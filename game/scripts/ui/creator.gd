class_name Creator
extends Control
## The first page of the passport: who is travelling?

signal ready_to_go
signal changed


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	theme = Ui.theme()
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	var side := VBoxContainer.new() # keeps the page in the middle, however tall it gets
	side.anchor_left = 0.47
	side.anchor_right = 1.0
	side.anchor_bottom = 1.0
	side.offset_right = -32
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(side)
	var f := Frame.new(Vector2(32, 20))
	side.add_child(f)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	f.add_child(column)
	column.add_child(Ui.label("Paspormu", 36, Ui.RED, "title"))
	var row := HBoxContainer.new()
	var l := Ui.label("Nama", 17, Ui.SOFT, "strong", false)
	l.custom_minimum_size.x = 112
	row.add_child(l)
	var field := LineEdit.new()
	field.max_length = 18
	field.text = App.settings.look.name
	field.placeholder_text = "Namamu di paspor"
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	field.text_changed.connect(func(t): App.settings.look.name = t.strip_edges())
	row.add_child(field)
	column.add_child(row)
	var d := Dresser.new(false)
	d.changed.connect(func(): changed.emit())
	column.add_child(d)
	column.add_child(Ui.label("Semua ini bisa diganti kapan saja di tasmu. Kalimat latihan memakai nama Budi.", 15, Ui.SOFT))
	var b := Ui.button("Masuk ke lukisan", func(): ready_to_go.emit(), "Main", "brush")
	b.size_flags_horizontal = SIZE_SHRINK_END
	column.add_child(b)
	Ui.enter(f, 0.1, Vector2(60, 0), 0.45)


func close() -> void:
	App.keep_settings()
	Ui.leave(self, 0.25)
