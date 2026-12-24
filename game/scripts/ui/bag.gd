class_name Bag
extends Control
## The bag of the traveller: passport, map, phrase cards, words, wardrobe, notes and settings.

signal closed
signal dressed

const PAGES := [["passport", "Paspor", "passport"], ["map", "Peta", "map"], ["cards", "Kartu", "card"], ["words", "Kata", "book"], ["wardrobe", "Lemari", "shirt"], ["quests", "Misi", "quest"], ["settings", "Atur", "gear"]]
const SKILLS := [["listening", "Mendengar", "ear"], ["speaking", "Berbicara", "mouth"], ["reading", "Membaca", "book"], ["writing", "Menulis", "quill"], ["culture", "Budaya", "star"]]

var where := Vector3.ZERO
var goal := Vector3.INF
var people: Array = [] # [name, Vector3]
var _page: VBoxContainer
var _tabs := {}
var _frame: Frame


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	theme = Ui.theme()


func open(first: String) -> void:
	var dim := ColorRect.new()
	dim.color = Color(Ui.NIGHT, 0.5)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	add_child(dim)
	Ui.enter(dim, 0.0, Vector2.ZERO)
	_frame = Frame.new(Vector2(30, 22))
	_frame.set_anchors_preset(PRESET_FULL_RECT)
	_frame.offset_left = 70
	_frame.offset_right = -70
	_frame.offset_top = 40
	_frame.offset_bottom = -40
	add_child(_frame)
	var column := VBoxContainer.new()
	_frame.add_child(column)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	column.add_child(tabs)
	for p in PAGES:
		var b := Ui.button(p[1], func(): turn_to(p[0]), "Tab", p[2])
		b.toggle_mode = true
		tabs.add_child(b)
		_tabs[p[0]] = b
	tabs.add_child(Ui.fill())
	var out := Ui.button("", func(): closed.emit(), "Quiet", "close")
	out.tooltip_text = "Tutup tas"
	tabs.add_child(out)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_page = VBoxContainer.new()
	_page.size_flags_horizontal = SIZE_EXPAND_FILL
	_page.size_flags_vertical = SIZE_EXPAND_FILL
	_page.add_theme_constant_override("separation", 12)
	scroll.add_child(_page)
	Ui.enter(_frame, 0.0, Vector2(0, 50), 0.38)
	App.sound("page", -8)
	turn_to(first)
	_tabs[first].grab_focus.call_deferred()


func turn_to(name_: String) -> void:
	for k in _tabs:
		_tabs[k].set_pressed_no_signal(k == name_)
	Ui.clear(_page)
	App.sound("page", -14)
	call("_" + name_)


func close() -> void:
	App.sound("close", -10)
	App.keep_settings()
	Ui.leave(self, 0.2)


func _add(c: Control) -> Control:
	_page.add_child(c)
	Ui.enter(c, 0.05 * _page.get_child_count())
	return c


func _passport() -> void:
	var hero := App.hero()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 34)
	var photo := Frame.new(Vector2(8, 8), Color("d9c59a"), false)
	photo.add_child(Mirror.new(Vector2i(250, 310)))
	photo.size_flags_vertical = SIZE_SHRINK_BEGIN
	row.add_child(photo)
	var facts := VBoxContainer.new()
	facts.size_flags_horizontal = SIZE_EXPAND_FILL
	facts.add_child(Ui.label(App.traveller_name(), 38, Ui.INK, "title"))
	facts.add_child(Ui.label("Pelancong tingkat %d. Bahasa %s, tujuan %s." % [int(hero.level), App.pack.name, App.unit.level], 19, Ui.SOFT))
	facts.add_child(_bar(float(hero.step) / float(hero.steps), "%d dari %d bukti menuju tingkat berikutnya" % [int(hero.step), int(hero.steps)]))
	facts.add_child(Ui.space(4))
	var most := 1.0
	for s in SKILLS:
		most = maxf(most, hero.skills[s[0]])
	for s in SKILLS:
		var n: int = int(hero.skills[s[0]])
		var line := HBoxContainer.new()
		line.add_child(Ui.sign_(s[2], 24, Ui.RED))
		var l := Ui.label(s[1], 18, Ui.INK, "strong", false)
		l.custom_minimum_size.x = 106
		line.add_child(l)
		var b := _meter(minf(1.0, n / maxf(12.0, most)))
		line.add_child(b)
		var c := Ui.label(str(n), 18, Ui.SOFT, "strong", false)
		c.custom_minimum_size.x = 34
		line.add_child(c)
		facts.add_child(line)
	facts.add_child(Ui.label("Angka naik hanya bila kamu benar tanpa bantuan. Kosakata yang kamu kuasai: %d. Angka berbicara dan menulis adalah perkiraan, dan tidak menentukan kelulusan." % int(hero.words), 15, Ui.SOFT))
	row.add_child(facts)
	var stamps := VBoxContainer.new()
	var t := Ui.label("Cap kota", 22, Ui.RED, "title", false)
	stamps.add_child(t)
	var done: bool = App.chapter().get("duel", "") == "done"
	var st := Stamp.new()
	st.empty = not done
	stamps.add_child(st)
	stamps.add_child(Ui.label("Lyon, bab 1" if done else "Belum dicap", 16, Ui.SOFT, "body", false))
	row.add_child(stamps)
	_add(row)


func _meter(part: float) -> Control:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size.y = 13
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	b.add_theme_stylebox_override("background", Ui.box(Color("dcc99f"), Ui.LINE, 1, 6, Vector2.ZERO))
	b.add_theme_stylebox_override("fill", Ui.box(Ui.GOLD, Ui.GOLD, 0, 6, Vector2.ZERO))
	b.max_value = 1.0
	b.step = 0.001
	b.ready.connect(func(): b.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(b, "value", part, 0.01 if App.settings.still else 0.7).set_delay(0.2))
	return b


func _bar(part: float, text: String) -> Control:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 4)
	c.add_child(_meter(part))
	c.add_child(Ui.label(text, 15, Ui.SOFT))
	return c


func _map() -> void:
	var holder := Control.new()
	holder.size_flags_vertical = SIZE_EXPAND_FILL
	holder.size_flags_horizontal = SIZE_EXPAND_FILL
	holder.custom_minimum_size.y = 460
	holder.draw.connect(func(): _draw_map(holder))
	_add(holder)


func _draw_map(c: Control) -> void:
	# The street runs from north to south, so the map lies on its side: north is on the left.
	var part := Rect2(230, 70, 420, 870)
	var k := minf(c.size.x / part.size.y, c.size.y / part.size.x)
	var wide := Vector2(part.size.y, part.size.x) * k
	var corner := (c.size - wide) / 2
	c.draw_set_transform(corner + Vector2(0, wide.y), -PI / 2, Vector2(k, k))
	c.draw_texture_rect_region(Compass.MAP, Rect2(Vector2.ZERO, part.size), part)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_rect(Rect2(corner, wide), Ui.GOLD, false, 4)
	var spot := func(p: Vector3) -> Vector2:
		var q := (Compass.on_map(p) - part.position) * k
		return corner + Vector2(q.y, wide.y - q.x)
	var f := Ui.font("title")
	var state := App.chapter()
	var names := {school = ["Sekolah", "hello"], bakery = ["Toko roti", "bread"], books = ["Toko buku", "duel"], cafe = ["Kafe Antoine", "shift"], bikes = ["Sepeda Paul", "bike"], passage = ["Lorong rahasia", "secret"]}
	for id in names:
		var p: Vector2 = spot.call(Lyon.SPOTS[id])
		var done: bool = state.get(names[id][1], "") == "done"
		var text: String = names[id][0] if id != "passage" or done else "?"
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		c.draw_circle(p, 8, Color("3b2410"), true, -1, true)
		c.draw_circle(p, 5.5, Ui.LEAF if done else Color("cfc3aa"), true, -1, true)
		var below := 34.0 if Lyon.SPOTS[id].x > 0 else -16.0
		c.draw_style_box(Ui.box(Color(Ui.CARD, 0.94), Ui.GOLD, 1, 5, Vector2.ZERO), Rect2(p + Vector2(-w / 2 - 9, below - 20), Vector2(w + 18, 27)))
		c.draw_string(f, p + Vector2(-w / 2, below), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Ui.INK)
	if goal != Vector3.INF:
		var g: Vector2 = spot.call(goal) + Vector2(0, 26 if goal.x < 0 else -26) # beside the name, not on it
		c.draw_colored_polygon(PackedVector2Array([g + Vector2(0, -15), g + Vector2(10, 0), g + Vector2(0, 15), g + Vector2(-10, 0)]), Ui.RED)
		c.draw_colored_polygon(PackedVector2Array([g + Vector2(0, -9), g + Vector2(6, 0), g + Vector2(0, 9), g + Vector2(-6, 0)]), Ui.LEAF)
	var me: Vector2 = spot.call(where)
	c.draw_circle(me, 11, Color("3b0d18"), true, -1, true)
	c.draw_circle(me, 7.5, Color("fff3d6"), true, -1, true)
	c.draw_string(f, me + Vector2(14, 6), "Kamu", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("3b0d18"))


func _cards() -> void:
	var earned := App.core.cards(App.unit.id)
	var hand := App.hand()
	_add(Ui.label("Ungkapan yang kamu kuasai menjadi kartu. Bawa empat kartu ke dalam duel kata. Kartu tidak bisa dibeli.", 18, Ui.SOFT))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 16)
	flow.add_theme_constant_override("v_separation", 16)
	_page.add_child(flow)
	for k in App.unit.cards.size():
		var card: Dictionary = App.unit.cards[k]
		var mine: bool = card.id in earned
		var f := Frame.new(Vector2(20, 18), Ui.CARD if mine else Color("e4d7b8"), mine)
		f.custom_minimum_size = Vector2(246, 208)
		var column := VBoxContainer.new()
		if mine:
			column.add_child(Ui.label(card.text, 25, Ui.RED, "display"))
			column.add_child(Ui.label(card.meaning, 18))
			column.add_child(Ui.label(card.tip, 15, Ui.SOFT))
			column.add_child(Ui.fill())
			var on: bool = card.id in hand
			column.add_child(Ui.button("Dibawa" if on else "Bawa", func(): _carry(card.id, on), "Main" if on else "Button", "check" if on else "card"))
		else:
			column.alignment = BoxContainer.ALIGNMENT_CENTER
			var s := Ui.sign_("lock", 40, Ui.LINE)
			column.add_child(s)
			var l := Ui.label("Belum kamu kuasai. " + card.tip, 16, Ui.SOFT)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			column.add_child(l)
		f.add_child(column)
		flow.add_child(f)
		Ui.enter(f, 0.05 * k)


func _carry(id: String, on: bool) -> void:
	var hand := Array(App.hand())
	if on:
		if hand.size() > 1:
			hand.erase(id)
	else:
		if hand.size() >= 4:
			hand.pop_front()
		hand.append(id)
	App.settings.hand = hand
	App.sound("card", -8)
	turn_to("cards")


func _words() -> void:
	var known: Array = JSON.parse_string(App.core.known(App.LANGUAGE, App.now()))
	if known.is_empty():
		_add(Ui.label("Bukumu masih kosong. Kalimat pertamamu menunggu di depan sekolah.", 20, Ui.SOFT))
	for k in known:
		var item := App.find(App.unit.items, k.item)
		if item.is_empty():
			continue
		var row := HBoxContainer.new()
		if App.has_voice(item.id):
			row.add_child(Ui.button("", func(): App.say(item.id), "Button", "ear"))
		var column := VBoxContainer.new()
		column.size_flags_horizontal = SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 0)
		column.add_child(Ui.label(item.text, 25, Ui.INK, "display"))
		column.add_child(Ui.label(item.meaning, 17, Ui.SOFT))
		row.add_child(column)
		var due := int(k.due_in)
		var l := Ui.label("Siap diulang" if due <= 0 else "Diulang %d hari lagi" % due, 16, Ui.RED if due <= 0 else Ui.SOFT, "strong", false)
		l.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(l)
		_add(row)
	var found: Array = JSON.parse_string(App.core.keepsakes())
	var things: Array = App.unit.place.secrets.filter(func(s): return found.any(func(f): return (f.id if f is Dictionary else f) == s.id))
	if things:
		_add(Ui.label("Yang kamu temukan", 26, Ui.RED, "title"))
		for s in things:
			_add(Ui.label("%s. %s" % [s.name, s.text], 18))


func _wardrobe() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	var glass := Frame.new(Vector2(8, 8), Color("d9c59a"), false)
	var mirror := Mirror.new(Vector2i(270, 440), true)
	glass.add_child(mirror)
	row.add_child(glass)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	var d := Dresser.new(true)
	d.changed.connect(func():
		mirror.dress(App.settings.look)
		dressed.emit())
	column.add_child(d)
	column.add_child(Ui.label("Pakaian hanya gaya. Tidak ada pakaian yang membuat latihan lebih mudah. Yang baru dijual di toko CADEAUX.", 15, Ui.SOFT))
	row.add_child(column)
	_add(row)


func _quests() -> void:
	var state := App.chapter()
	_add(Ui.label("Bab 1: Jalan yang pucat", 30, Ui.RED, "title"))
	for q in App.unit.quests:
		var s: String = state[q.id]
		var row := HBoxContainer.new()
		row.add_child(Ui.sign_({done = "check", open = "quest", closed = "lock"}[s], 28, {done = Ui.RIGHT_INK, open = Ui.RED, closed = Ui.LINE}[s]))
		var column := VBoxContainer.new()
		column.size_flags_horizontal = SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 0)
		column.add_child(Ui.label(q.title + (" (boleh dilewati)" if q.optional else ""), 22, Ui.INK if s != "closed" else Ui.SOFT, "display"))
		if s != "closed":
			column.add_child(Ui.label(q.text, 17, Ui.SOFT))
		row.add_child(column)
		_add(row)


func _settings() -> void:
	_slider("Suara", "volume")
	_slider("Musik", "music")
	_slider("Kecepatan kamera", "mouse", 0.3, 2.2)
	_switch("Kualitas gambar", ["Ringan", "Tinggi"], 1 if App.settings.quality == "high" else 0, func(k): App.settings.quality = ["light", "high"][k], "Pilih Ringan bila gerakannya tersendat.")
	_switch("Gerakan layar", ["Penuh", "Sedikit"], 1 if App.settings.still else 0, func(k): App.settings.still = k == 1, "Pilih Sedikit bila kamu mudah pusing.")
	_switch("Arti kalimat", ["Bila diminta", "Selalu tampil"], 1 if App.settings.meaning else 0, func(k): App.settings.meaning = k == 1, "Bila selalu tampil, jawabanmu dicatat sebagai jawaban dengan bantuan.")
	_add(Ui.label("Tombol", 24, Ui.RED, "title"))
	_add(Ui.label("Jalan: W A S D atau panah. Lari: Shift. Putar kamera: tetikus. Bicara, masuk, ambil: E. Jawab: 1 sampai 4. Dengar lagi: R. Tas: B. Peta: M. Langsung belajar: L. Bel sepeda: Spasi. Tunjukkan tetikus: tahan Alt. Kontroler juga bisa dipakai.", 17, Ui.SOFT))
	_add(Ui.label("Tentang", 24, Ui.RED, "title"))
	_add(Ui.label("Materi, suara, musik, dan lukisan dibuat dengan AI, lalu diperiksa oleh AI. Belum ada penutur asli yang memeriksanya. Tubuh dan gerak tokoh: Quaternius (CC0). Huruf: EB Garamond dan Source Sans 3 (OFL). Mesin: Godot (MIT).", 16, Ui.SOFT))
	_add(Ui.button("Keluar dari Speakster", func(): get_tree().quit(), "Button", "close"))


func _slider(title: String, key: String, low := 0.0, high := 1.0) -> void:
	var row := HBoxContainer.new()
	var l := Ui.label(title, 19, Ui.INK, "strong", false)
	l.custom_minimum_size.x = 210
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = 0.05
	s.value = App.settings[key]
	s.custom_minimum_size = Vector2(340, 34)
	s.value_changed.connect(func(v):
		App.settings[key] = v
		App.keep_settings())
	row.add_child(s)
	_add(row)


func _switch(title: String, names: Array, now: int, act: Callable, tip: String) -> void:
	var row := HBoxContainer.new()
	var l := Ui.label(title, 19, Ui.INK, "strong", false)
	l.custom_minimum_size.x = 210
	row.add_child(l)
	for k in names.size():
		var b := Ui.button(names[k], func():
			act.call(k)
			App.keep_settings()
			turn_to("settings"), "Tab")
		b.toggle_mode = true
		b.button_pressed = k == now
		row.add_child(b)
	row.add_child(Ui.label(tip, 15, Ui.SOFT))
	_add(row)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("close") or event.is_action_pressed("bag") or event.is_action_pressed("map"):
		get_viewport().set_input_as_handled()
		closed.emit()
