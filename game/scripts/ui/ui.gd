class_name Ui
## Colours, letters and small movements that every screen shares: old paper, ink and gold.

const PAPER := Color("f7edd8")
const CARD := Color("fdf7e8")
const INK := Color("2a1c10")
const SOFT := Color("5f4a34")
const LINE := Color("b3935c")
const GOLD := Color("a97a22")
const LEAF := Color("e2b857")
const RED := Color("94233f")
const RIGHT := Color("dcebc8")
const RIGHT_INK := Color("234f17")
const HINT := Color("fbe3a6")
const HINT_INK := Color("624200")
const NIGHT := Color("1c1420")

static var _theme: Theme
static var _fonts := {}


static func font(kind: String) -> Font:
	if not _fonts.has(kind):
		var files := {display = "EBGaramond", italic = "EBGaramond-Italic", body = "SourceSans3", strong = "SourceSans3", title = "EBGaramond"}
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/%s.ttf" % files[kind])
		f.variation_opentype = {"weight": {display = 560, italic = 480, body = 430, strong = 640, title = 700}[kind]}
		_fonts[kind] = f
	return _fonts[kind]


static func icon(name_: String) -> Texture2D:
	return load("res://assets/icons/%s.svg" % name_)


static func picture(name_: String) -> Texture2D:
	var file := "res://content/img/%s.webp" % name_
	return load(file) if ResourceLoader.exists(file) else null


static func box(fill: Color, line := Color.TRANSPARENT, wide := 0, round_ := 8, pad := Vector2(18, 10)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = line
	s.set_border_width_all(wide)
	s.set_corner_radius_all(round_)
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	return s


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font("body")
	t.default_font_size = 19
	t.set_color("font_color", "Label", INK)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_font("normal_font", "RichTextLabel", font("body"))
	t.set_font("bold_font", "RichTextLabel", font("strong"))
	t.set_font("italics_font", "RichTextLabel", font("italic"))
	t.set_font_size("normal_font_size", "RichTextLabel", 19)
	t.set_font_size("bold_font_size", "RichTextLabel", 19)
	t.set_font_size("italics_font_size", "RichTextLabel", 22)
	t.set_constant("line_separation", "RichTextLabel", 4)
	t.set_constant("separation", "VBoxContainer", 12)
	t.set_constant("separation", "HBoxContainer", 12)
	var ring := box(Color.TRANSPARENT, LEAF, 3, 11)
	ring.draw_center = false
	ring.set_expand_margin_all(4)
	for kind in ["Button", "Choice", "Main", "Quiet", "Tab", "Tile"]:
		if kind != "Button":
			t.set_type_variation(kind, "Button")
		t.set_stylebox("focus", kind, ring)
		t.set_font("font", kind, font("strong"))
		t.set_font_size("font_size", kind, 19)
		t.set_constant("h_separation", kind, 10)
		t.set_constant("icon_max_width", kind, 24)
	_button(t, "Button", CARD, LINE, INK)
	_button(t, "Choice", CARD, LINE, INK)
	_button(t, "Main", RED, Color("6d1530"), Color("fff6e4"))
	_button(t, "Quiet", Color(1, 1, 1, 0), Color(0, 0, 0, 0), SOFT)
	_button(t, "Tab", Color(1, 1, 1, 0), Color(0, 0, 0, 0), SOFT)
	_button(t, "Tile", Color("fff9ea"), GOLD, INK)
	t.set_font("font", "Tile", font("display"))
	t.set_font_size("font_size", "Tile", 25)
	t.set_stylebox("pressed", "Tab", box(CARD, GOLD, 2, 8))
	t.set_color("font_pressed_color", "Tab", INK)
	t.set_color("icon_pressed_color", "Tab", RED)
	t.set_stylebox("normal", "LineEdit", box(CARD, GOLD, 2, 8, Vector2(16, 10)))
	t.set_stylebox("focus", "LineEdit", box(Color.TRANSPARENT, LEAF, 3, 8))
	t.set_stylebox("read_only", "LineEdit", box(PAPER, LINE, 2, 8, Vector2(16, 10)))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_uneditable_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(SOFT, 0.75))
	t.set_color("caret_color", "LineEdit", RED)
	t.set_font("font", "LineEdit", font("display"))
	t.set_font_size("font_size", "LineEdit", 27)
	var groove := box(Color("d9c69c"), LINE, 1, 6, Vector2(0, 5))
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", box(GOLD, GOLD, 0, 6, Vector2(0, 5)))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(GOLD, GOLD, 0, 6, Vector2(0, 5)))
	t.set_stylebox("scroll", "VScrollBar", box(Color(LINE, 0.18), Color.TRANSPARENT, 0, 5, Vector2(5, 0)))
	for part in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(part, "VScrollBar", box(Color(GOLD, 0.7), Color.TRANSPARENT, 0, 5, Vector2(5, 0)))
	_theme = t
	return t


static func _button(t: Theme, kind: String, fill: Color, line: Color, ink: Color) -> void:
	var wide := 0 if line.a == 0 else 2
	var shine := fill.lerp(Color("fff3cf"), 0.5) if fill.get_luminance() > 0.5 else fill.lightened(0.12)
	if fill.a == 0:
		shine = Color(LEAF, 0.22)
	var pad := Vector2(18, 11)
	t.set_stylebox("normal", kind, box(fill, line, wide, 9, pad))
	t.set_stylebox("hover", kind, box(shine, GOLD if wide else line, wide, 9, pad))
	t.set_stylebox("pressed", kind, box(fill.darkened(0.06) if fill.a > 0 else Color(LEAF, 0.35), GOLD if wide else line, wide, 9, pad))
	t.set_stylebox("disabled", kind, box(Color(fill, fill.a * 0.6), Color(line, line.a * 0.5), wide, 9, pad))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, kind, ink)
	t.set_color("font_disabled_color", kind, Color(ink, 0.55))
	for c in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
		t.set_color(c, kind, ink if kind == "Main" else GOLD.darkened(0.15))
	t.set_color("icon_disabled_color", kind, Color(ink, 0.4))


static func label(text: String, size := 19, colour := INK, kind := "body", wrap := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(kind))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## Where a fact comes from. Every name opens its page in the browser.
static func sources(list: Array) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("h_separation", 12)
	row.add_child(label("Sumber:", 15, SOFT, "body", false))
	for s in list:
		var link := LinkButton.new()
		link.text = s.name
		link.uri = s.url
		link.tooltip_text = s.url
		link.underline = LinkButton.UNDERLINE_MODE_ALWAYS
		link.add_theme_font_override("font", font("body"))
		link.add_theme_font_size_override("font_size", 15)
		link.add_theme_color_override("font_color", SOFT)
		for state in ["font_hover_color", "font_pressed_color", "font_focus_color"]:
			link.add_theme_color_override(state, RED)
		row.add_child(link)
	return row


static func button(text: String, act: Callable, kind := "Button", picture_ := "") -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = kind
	if picture_ != "":
		b.icon = icon(picture_)
	b.pressed.connect(func(): App.sound("tap", -8))
	b.pressed.connect(act)
	press(b)
	return b


## A pressed button gives way a little.
static func press(b: BaseButton) -> void:
	var to := func(size: float):
		if not b.is_inside_tree() or App.settings.still:
			return
		b.pivot_offset = b.size / 2
		b.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(b, "scale", Vector2.ONE * size, 0.15)
	b.button_down.connect(to.bind(0.96))
	b.button_up.connect(to.bind(1.0))


## The part that comes in fades and slides a little. `wait` makes parts follow one another.
static func enter(c: Control, wait := 0.0, from := Vector2(0, 14), long := 0.32) -> void:
	c.modulate.a = 0.0
	if not c.is_inside_tree():
		await c.ready
	var t := c.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(c, "modulate:a", 1.0, long).set_delay(wait)
	if not App.settings.still and from != Vector2.ZERO:
		c.offset_transform_enabled = true
		c.offset_transform_position = from
		t.tween_property(c, "offset_transform_position", Vector2.ZERO, long).set_delay(wait)


static func leave(c: Control, long := 0.16) -> void:
	if not c.is_inside_tree():
		c.queue_free()
		return
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := c.create_tween()
	t.tween_property(c, "modulate:a", 0.0, long)
	t.tween_callback(c.queue_free)


static func space(high: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = high
	return c


static func fill() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func margin(inside: Control, x := 24, y := 20) -> MarginContainer:
	var m := MarginContainer.new()
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, x)
	for side in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, y)
	m.add_child(inside)
	return m


static func image(t: Texture2D, size: Vector2, cover := false) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func sign_(name_: String, size := 26.0, colour := GOLD) -> TextureRect:
	var r := image(icon(name_), Vector2(size, size))
	r.modulate = colour
	return r


static func clear(c: Node) -> void:
	for x in c.get_children():
		c.remove_child(x)
		x.queue_free()
