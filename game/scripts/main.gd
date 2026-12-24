extends Node3D
## The game itself: one street of Lyon, its people, its quests, and the colours that come back.

const HOMES := { # where people stand, and which way they look
	renaud = [Vector3(-2.35, 0, -7.0), PI / 2], paul = [Vector3(11.4, 0, 18.4), PI], lea = [Vector3(2.7, 0, -19.9), -PI / 2],
}
const SCHOOL := Vector3(-1.9, 0, -25.4)
const GLINTS := [Vector3(1.4, 0, -13.5), Vector3(-1.9, 0, 3.0), Vector3(9.0, 0, 6.2), Vector3(19.5, 0, 2.5), Vector3(20.6, 0, -20.0), Vector3(6.6, 0, 22.5), Vector3(19.0, 0, 27.0), Vector3(0.6, 0, 30.0)]
const PATHS := [
	[Vector3(1.6, 0, -42), Vector3(1.4, 0, -6), Vector3(2.6, 0, 2), Vector3(2.2, 0, 40)],
	[Vector3(-1.5, 0, 42), Vector3(-1.4, 0, 0), Vector3(-1.2, 0, -40)],
	[Vector3(20, 0, -40), Vector3(19.4, 0, -4), Vector3(20.6, 0, 40)],
	[Vector3(21.6, 0, 38), Vector3(21.4, 0, 0), Vector3(21.8, 0, -36)],
	[Vector3(3.0, 0, 1.5), Vector3(7.0, 0, 5.2), Vector3(13.4, 0, 5.4), Vector3(19.0, 0, 2.0), Vector3(18.8, 0, 16.0), Vector3(9.4, 0, 16.4), Vector3(2.8, 0, 14.5)],
	[Vector3(0.2, 0, 36), Vector3(4.8, 0, 28.6), Vector3(10.0, 0, 28.4), Vector3(19.6, 0, 30.4)],
	[Vector3(0.4, 0, -34), Vector3(0.6, 0, 8)],
	[Vector3(20.4, 0, 24), Vector3(20.2, 0, -28)],
]

var lyon: Lyon
var player: Player
var camille: Friend
var eye: Eye
var layer: CanvasLayer
var hud: Hud
var rooms := {}
var inside: Room
var people := {} # id -> Person
var walkers: Array[Walker] = []
var points: Array = []
var glints: Array = []
var shift: Shift
var pigeons: Pigeons
var playing := false
var ending := false
var _marker: Marker
var _state := {}
var _near: Dictionary = {}
var _curtain: ColorRect
var _busy := 0
var _goal := Vector3.INF
var _job: Dictionary = {}
var _title: Control
var _bench := false
var _frames := 0
var _spent := 0.0
var _called := {}


func _ready() -> void:
	lyon = Lyon.new()
	add_child(lyon)
	lyon.sun.reparent(self) # it also shines into the rooms, when the city is hidden
	for k in [["cafe", Lyon.SPOTS.cafe, 0.0], ["books", Lyon.SPOTS.books, PI / 2]]:
		var r := Room.new(k[0], k[1], k[2])
		add_child(r)
		r.visible = false
		rooms[k[0]] = r
	eye = Eye.new()
	add_child(eye)
	eye.make_current()
	player = Player.new(App.settings.look)
	player.eye = eye
	player.stepped.connect(func(): App.sound("step-%d" % randi_range(1, 4), -20, randf_range(0.9, 1.1)))
	add_child(player)
	camille = Friend.new()
	camille.leader = player
	camille.calls = call_out
	add_child(camille)
	for id in HOMES:
		var p := Cast.citizen(id)
		add_child(p)
		p.position = HOMES[id][0]
		p.rotation.y = HOMES[id][1]
		p.play("idle", randf_range(0.9, 1.1))
		people[id] = p
	for k in [["antoine", rooms.cafe, Vector3(-0.4, 0, -2.75)], ["girard", rooms.books, Vector3(0.2, 0, -2.35)]]:
		var p := Cast.citizen(k[0])
		k[1].add_child(p)
		p.position = k[2]
		p.play("idle")
		people[k[0]] = p
	for k in PATHS.size():
		var w := Walker.new(k, PATHS[k])
		w.about = player
		add_child(w)
		walkers.append(w)
	pigeons = Pigeons.new(Vector3(7.6, 0, 5.6))
	add_child(pigeons)
	_marker = Marker.new()
	add_child(_marker)
	_marker.visible = false
	layer = CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	layer.add_child(hud)
	hud.learn.connect(learn)
	hud.open_bag.connect(open_bag)
	hud.visible = false
	var above := CanvasLayer.new()
	above.layer = 5
	add_child(above)
	_curtain = ColorRect.new()
	_curtain.color = Color("120c10")
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	above.add_child(_curtain)
	_make_points()
	_state = App.chapter()
	_colours(_state)
	_quality()
	if not App.test:
		title()


# Colours of the city

const PLACE_OF := {hello = "school", bread = "bakery", bike = "bikes", shift = "cafe", secret = "passage"}


## Sets everything as the log says, without any show.
func _colours(state: Dictionary) -> void:
	var reach := {}
	for q in PLACE_OF:
		var on: bool = state.get(q) == "done"
		var place: String = PLACE_OF[q]
		if on:
			reach[place] = Lyon.REACH[place]
		Lyon.spring(place, Lyon.REACH[place] if on else 0.0)
	var whole: bool = state.get("duel") == "done"
	RenderingServer.global_shader_parameter_set("bloom", 1.0 if whole else 0.0)
	lyon.colour_signs(reach, 1.0 if whole else 0.0)
	lyon.party.visible = whole
	_daylight()
	App.loop("birds", 0.5 if whole else 0.0)


## The café shift ends the day: from then on it is a golden evening.
func _daylight() -> void:
	if inside == null:
		lyon.hour(0.75 if _state.get("shift") == "done" else 0.0, 0.0)


## The colours of one place return: from its door they run over stones, walls and people.
func _grow(place: String, long := 4.0) -> void:
	App.sound("bloom", -3)
	App.sound("brush", -6)
	var reach: float = Lyon.REACH[place]
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_method(func(v): Lyon.spring(place, reach * v, 1.0 - smoothstep(0.8, 1.0, v)), 0.0, 1.0, 0.1 if App.settings.still else long)
	await t.finished


# Pictures and sound

func _quality() -> void:
	var high: bool = App.settings.quality != "light"
	get_viewport().msaa_3d = Viewport.MSAA_2X if high else Viewport.MSAA_DISABLED
	get_viewport().scaling_3d_scale = 1.0 if high else 0.72
	RenderingServer.directional_shadow_atlas_set_size(2048 if high else 1024, true)
	for k in walkers.size():
		walkers[k].visible = high or k < 4
		walkers[k].process_mode = Node.PROCESS_MODE_INHERIT if high or k < 4 else Node.PROCESS_MODE_DISABLED


## The first minutes decide once whether this computer needs the light pictures.
func _measure(delta: float) -> void:
	if App.settings.quality != "" or App.test or Engine.get_process_frames() < 60:
		return
	_frames += 1
	_spent += delta
	if _spent > 4.0:
		App.settings.quality = "high" if _frames / _spent > 45.0 else "light"
		App.keep_settings()
		_quality()


func curtain(shut: bool, long := 0.35) -> void:
	var t := create_tween()
	t.tween_property(_curtain, "modulate:a", 1.0 if shut else 0.0, long)
	await t.finished


# The beginning

func title() -> void:
	playing = false
	player.busy = true
	player.place(Vector3(0.4, 0, -36.0), 0.0)
	camille.home = SCHOOL
	camille.place(SCHOOL, PI / 2)
	eye.global_transform = Transform3D(Basis.IDENTITY, Vector3(1.6, 2.2, -40.0)).looking_at(Vector3(0, 3.0, 0))
	eye.glide(Vector3(1.9, 2.6, -20.0), Vector3(-0.6, 3.6, 10), 58)
	App.music(true, 4.0)
	_title = Control.new()
	_title.theme = Ui.theme()
	_title.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_title)
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	column.offset_left = 84
	column.custom_minimum_size.x = 430
	_title.add_child(column)
	var name_ := Ui.label("Speakster", 92, Color("fff3d6"), "title", false)
	name_.add_theme_color_override("font_shadow_color", Color(0.10, 0.05, 0.03, 0.75))
	name_.add_theme_constant_override("shadow_offset_y", 3)
	name_.add_theme_constant_override("shadow_outline_size", 14)
	column.add_child(name_)
	var line := Ui.label("Kota ini kehilangan warnanya karena kata-katanya dilupakan. Kamu bisa mengembalikannya.", 22, Color("fff3d6"), "body")
	line.add_theme_color_override("font_shadow_color", Color(0.10, 0.05, 0.03, 0.9))
	line.add_theme_constant_override("shadow_outline_size", 6)
	line.add_theme_constant_override("shadow_offset_y", 2)
	column.add_child(line)
	column.add_child(Ui.space(10))
	var begin := Ui.button("Lanjutkan" if App.settings.begun else "Mulai", func(): _begin(), "Main", "brush")
	begin.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(begin)
	var leave := Ui.button("Keluar", func(): get_tree().quit(), "Button", "close")
	leave.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(leave)
	for k in column.get_child_count():
		Ui.enter(column.get_child(k), 0.5 + k * 0.1)
	begin.grab_focus.call_deferred()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	curtain(false, 1.4)


func _begin() -> void:
	Ui.leave(_title, 0.3)
	if App.settings.begun:
		await curtain(true)
		player.place(Vector3(0.6, 0, -30.0), 0.0)
		enter_city()
		curtain(false, 0.8)
		return
	player.place(Vector3(0.9, 0, 1.6), PI)
	eye.glide(Vector3(0.3, 1.5, -2.3), Vector3(-0.35, 1.05, 1.6), 42)
	var c := Creator.new()
	layer.add_child(c)
	c.changed.connect(func():
		player.dress(App.settings.look)
		player.emote("yes"))
	await c.ready_to_go
	c.close()
	App.settings.begun = true
	App.keep_settings()
	await curtain(true)
	player.place(Vector3(0.6, 0, -32.0), 0.0)
	curtain(false, 0.8)
	await welcome()
	enter_city()


## Camille walks up and tells what has happened to the city.
func welcome() -> void:
	player.facing = 0.0
	camille.home = Vector3.INF
	camille.talking = true
	camille.place(Vector3(0.9, 0, -29.6), PI)
	eye.talk(player, camille)
	camille.figure.once("interact")
	var story := [
		["friendly", "Halo, %s! Aku Camille. Selamat datang di Lyon." % App.traveller_name()],
		["surprised", "Lihat jalan ini. Dulu warnanya paling indah di seluruh lukisan. Lalu orang berhenti saling menyapa, dan warnanya ikut pergi."],
		["happy", "Setiap kata yang benar-benar kamu kuasai mengembalikan sebagian warnanya. Aku berjalan bersamamu, jadi tanya saja kalau bingung."],
	]
	var stage := Stage.new()
	stage.figure = camille.figure
	layer.add_child(stage)
	for s in story:
		stage.speak({name = "Camille", id = "camille", role = "sahabatmu di Lyon"}, "", {text = s[1], meaning = "", mood = s[0]})
		stage.plain()
		if not await stage.go_on():
			break
	stage.close()
	camille.talking = false


func enter_city() -> void:
	playing = true
	player.busy = false
	eye.follow(player, true)
	hud.visible = true
	Ui.enter(hud, 0.0, Vector2.ZERO)
	_refresh()
	_make_glints()
	App.music(true)
	_mouse()


# Who and what can be used

func _make_points() -> void:
	for id in ["renaud", "paul", "lea", "antoine", "girard"]:
		var person := App.find(App.unit.citizens, id)
		points.append({who = people[id], reach = 2.6 if id in ["antoine", "girard"] else 2.1, text = "Bicara dengan " + person.name, act = func(): meet(id)})
	points.append({who = camille, reach = 2.0, text = "Bicara dengan Camille", act = ask_camille, when = func(): return _state.hello != "done" or _lesson_here()})
	points.append({at = Lyon.SPOTS.cafe + Vector3(0, 0, 0.7), reach = 1.7, text = "Masuk ke kafe", act = func(): go_in("cafe")})
	points.append({at = Lyon.SPOTS.books + Vector3(0.7, 0, 0), reach = 1.7, text = "Masuk ke toko buku", act = func(): go_in("books")})
	for id in rooms:
		points.append({at = rooms[id].to_global(Vector3(0, 0, rooms[id].size.z / 2 - 0.5)), reach = 1.3, text = "Keluar", act = go_out, when = func(): return shift == null})
	points.append({at = Vector3(12.6, 0, 20.4), reach = 2.2, text = "Ambil sepeda", act = func(): ride(true), when = func(): return _state.bike == "done" and not player.riding})
	points.append({at = Lyon.SPOTS.books + Vector3(0.8, 0, 9.0), reach = 1.7, text = "Lihat toko CADEAUX", act = open_shop})
	points.append({at = Vector3(22.8, 0, 1.0), reach = 1.8, text = "Lihat Basilika Fourvière", act = func(): fact("sights", "fourviere", "french-sight-1", Vector3(20.6, 2.6, 0.5), Vector3(-20, 20, -3))})
	points.append({at = Vector3(1.9, 0, 27.0), reach = 1.8, text = "Baca papan katedral", act = func(): fact("sights", "saint-jean", "french-sight-2")})
	points.append({at = Vector3(9.2, 0, -22.0), reach = 2.2, text = "Lihat dinding lorong", act = func(): fact("secrets", "traboule", "french-thing-traboule")})
	points.append({at = rooms.books.to_global(Vector3(3.0, 0, 2.2)), reach = 1.8, text = "Lihat panggung boneka", act = func(): fact("secrets", "guignol", "")})
	for w in [["pain", Vector3(-2.6, 0, -11.0)], ["cafe", Vector3(8.6, 0, 0.2)], ["livre", Vector3(-2.2, 0, 10.4)], ["cle", Vector3(17.2, 0, -17.0)]]:
		points.append({at = w[1], reach = 1.5, text = "Benda apa ini?", act = func(): word(w[0])})
	for b in [Vector3(5.4, 0, 11.0), Vector3(9.0, 0, 14.2), Vector3(17.6, 0, 8.0), Vector3(17.6, 0, 30.0), Vector3(17.6, 0, -18.0)]:
		points.append({at = b, reach = 1.25, text = "Duduk", act = func(): sit(b), low = true})


func _place(p: Dictionary) -> Vector3:
	return p.who.global_position if p.has("who") else p.at


func _look_around() -> void:
	var best := {}
	var nearest := 99.0
	if player.riding:
		best = {text = "Turun dari sepeda", act = func(): ride(false)}
	else:
		var me := player.global_position
		var offers: Array = []
		if shift:
			for o in shift.offers():
				offers.append({at = o[0], reach = o[1], text = o[2], act = func(): shift.moved_on.emit()})
			offers.append_array(points.filter(func(p): return p.text == "Keluar"))
		else:
			offers = points + glints
		for p in offers:
			var d := me.distance_to(_place(p))
			if d < p.reach and (not p.has("when") or p.when.call()):
				d += 1.0 if p.get("low", false) else 0.0
				if d < nearest:
					nearest = d
					best = p
		if best.is_empty() and shift == null:
			for w in walkers:
				if w.visible and me.distance_to(w.global_position) < 1.7:
					best = {text = "Sapa", act = func(): greet(w)}
	_near = best
	hud.prompt(best.get("text", ""))


func _process(delta: float) -> void:
	_measure(delta)
	hud.compass.where = inside.position * Vector3(1, 0, 1) if inside else player.global_position
	hud.compass.yaw = eye.yaw
	pigeons.who = player
	if eye.mode == Eye.Mode.TALK:
		for w in walkers:
			w.give_way(player.global_position)
	if not playing:
		return
	var turn := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if turn != Vector2.ZERO and _busy == 0:
		eye.turn(turn * delta * 2.6 * App.settings.mouse)
	if _busy == 0:
		_look_around()
		if _goal != Vector3.INF:
			var to := Lyon.SPOTS.cafe if inside == rooms.cafe and _goal.y > -10 else _goal
			hud.distance(player.global_position.distance_to(to) if (inside != null) == (_goal.y < -10) else 0.0)
	_city_sounds()
	for p in people.values(): # people look at whoever stands before them
		if p.visible and _busy == 0 and p.get_parent() == self:
			var near: bool = p.global_position.distance_to(player.global_position) < 4.5
			var want: float = atan2(player.global_position.x - p.global_position.x, player.global_position.z - p.global_position.z) if near else HOMES[people.find_key(p)][1]
			p.rotation.y = lerp_angle(p.rotation.y, want, 1.0 - exp(-3.0 * delta))


func _city_sounds() -> void:
	var x := player.global_position.x
	var out := 0.25 if inside else 1.0
	var life: float = _state.values().count("done") / 9.0
	App.loop("river", clampf((x - 2.0) / 20.0, 0.05, 1.0) * 0.5 * out)
	App.loop("crowd", 0.28 * life * out)
	App.loop("birds", (0.14 + 0.5 * life) * out)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and _busy == 0:
		eye.turn(event.relative * 0.0026 * App.settings.mouse)
	if not playing or _busy > 0:
		return
	if event.is_action_pressed("use") and not event.is_echo():
		if not _near.is_empty():
			get_viewport().set_input_as_handled()
			_near.act.call()
	elif event.is_action_pressed("bag") or event.is_action_pressed("close"):
		open_bag("passport")
	elif event.is_action_pressed("map"):
		open_bag("map")
	elif event.is_action_pressed("learn"):
		learn()
	elif event.is_action_pressed("bell") and player.riding:
		App.sound("bike")
	elif event is InputEventKey and event.keycode == KEY_ALT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if event.pressed else Input.MOUSE_MODE_CAPTURED


func _mouse() -> void:
	if App.test:
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if playing and _busy == 0 else Input.MOUSE_MODE_VISIBLE


## While a page is open or somebody talks, the traveller stands still.
func busy(on: bool) -> void:
	_busy = maxi(0, _busy + (1 if on else -1))
	player.busy = _busy > 0
	if on and _busy == 1:
		hud.rest(true)
	elif _busy == 0:
		hud.rest(false)
		_near = {}
	_mouse()


# Quests

func _refresh() -> void:
	_state = App.chapter()
	var q := App.quest()
	if not _job.is_empty():
		hud.show_quest(_job)
	else:
		hud.show_quest(q)
	_goal = _quest_place(q) if _job.is_empty() else _job.at
	if player.carrying and _job.is_empty():
		player.carrying = false
	hud.compass.goal = _goal * Vector3(1, 0, 1) if _goal != Vector3.INF else _goal
	camille.hint = _goal if _goal.y > -10 else Vector3.INF
	var teach: bool = not q.is_empty() and q.kind == "lesson"
	camille.home = SCHOOL if teach and q.id == "hello" else Vector3.INF
	_marker.visible = _goal != Vector3.INF
	if _marker.visible:
		_marker.position = _goal + Vector3(0, 2.25, 0)
	var marks := []
	for id in Lyon.SPOTS:
		marks.append([Lyon.SPOTS[id], Color("d9cdb2")])
	hud.compass.marks = marks


func _quest_place(q: Dictionary) -> Vector3:
	if q.is_empty():
		return Vector3.INF
	match q.kind:
		"lesson": return SCHOOL
		"talk":
			var who: String = App.find(App.unit.talks, q.target).citizen
			return _where(who)
		"shift": return _where("antoine")
		"duel": return _where("girard")
	return Vector3.INF


## A person, or the door to go through first.
func _where(id: String) -> Vector3:
	var home := {antoine = "cafe", girard = "books"}
	if home.has(id) and inside != rooms[home[id]]:
		return Lyon.SPOTS[home[id]] + (Vector3(0, 0, 0.7) if id == "antoine" else Vector3(0.7, 0, 0))
	return people[id].global_position


func job_note(note: Dictionary, at: Vector3) -> void:
	_job = note.merged({at = at})
	_refresh()


func _lesson_here() -> bool:
	var q := App.quest()
	return not q.is_empty() and q.kind == "lesson"


## Compares the chapter with how it was, and celebrates what is new.
func _news(cards_before: PackedStringArray) -> void:
	var before := _state
	var now := App.chapter()
	var fresh := []
	for q in App.unit.quests:
		if now[q.id] == "done" and before[q.id] != "done":
			fresh.append(q)
	hud.coins()
	for q in fresh:
		App.sound("quest")
		hud.toast("check", "Misi selesai", q.title)
		if q.id == "duel":
			_state = now
			await finale()
		elif PLACE_OF.has(q.id):
			await _return_colours(PLACE_OF[q.id])
			if q.id == "bike":
				hud.toast("star", "Kamu boleh memakai sepeda", "Ambil di bawah tenda Paul. Tekan Spasi untuk membunyikan bel.")
	_state = now
	for c in App.core.cards(App.unit.id):
		if c not in cards_before:
			var card := App.find(App.unit.cards, c)
			App.sound("card", -4)
			hud.toast("card", "Kartu baru: " + card.text, "%s. Bawa ke dalam duel kata." % card.meaning)
	_refresh()


## The camera steps back so that one can see the colours run through the street.
func _return_colours(place: String) -> void:
	busy(true)
	if inside:
		await _through(null, true)
	var at: Vector3 = Lyon.SPOTS[place]
	var views := {
		school = [Vector3(2.6, 3.0, -37.0), Vector3(-1.5, 2.2, -22.0)], bakery = [Vector3(2.9, 3.0, -19.0), Vector3(-2.4, 2.0, -5.0)],
		bikes = [Vector3(3.6, 3.4, 9.6), Vector3(15.0, 1.8, 24.0)], cafe = [Vector3(1.4, 3.6, 8.5), Vector3(9.6, 2.4, -5.0)], passage = [Vector3(-2.6, 2.6, -31.0), Vector3(3.6, 2.2, -18.0)],
	}
	var v: Array = views[place]
	var away: Vector3 = (v[0] - v[1]).normalized()
	eye.global_transform = Transform3D(Basis.IDENTITY, v[0] - away * 2.0).looking_at(v[1])
	eye.glide(v[0], v[1], 64)
	if place == "cafe":
		var t := create_tween()
		t.tween_method(func(h): lyon.hour(h, 0.0), 0.0, 0.75, 4.0)
	call_out("look")
	await _grow(place)
	App.sound("wings", -10)
	_state = App.chapter()
	_colours(_state)
	await get_tree().create_timer(1.6 if not App.hasty else 0.05).timeout
	player.look_at_person(camille)
	player.facing = atan2(at.x - player.position.x, at.z - player.position.z)
	eye.follow(player, true)
	busy(false)


## A person in the city is spoken to.
func meet(id: String) -> void:
	var q := App.quest()
	for open in App.unit.quests:
		if _state[open.id] != "open":
			continue
		var wanted: String = ""
		match open.kind:
			"talk": wanted = App.find(App.unit.talks, open.target).citizen
			"shift": wanted = "antoine"
			"duel": wanted = "girard"
		if wanted == id:
			q = open
			match open.kind:
				"talk": await talk(open.target)
				"shift": await work()
				"duel": await duel()
			return
	await chat(id)


## Opens the stage for a talk with somebody who is standing there.
func begin_talk(who: Person, movement := "talk") -> Stage:
	busy(true)
	player.velocity = Vector3.ZERO
	player.look_at_person(who)
	if movement == "talk":
		var to := player.global_position - who.global_position
		who.rotation.y = atan2(to.x, to.z) - (who.get_parent() as Node3D).global_rotation.y
	who.play(movement)
	eye.talk(player, who)
	var stage := Stage.new()
	stage.figure = who
	layer.add_child(stage)
	return stage


func end_talk(stage: Stage, who: Person, movement := "idle") -> void:
	stage.close()
	who.play(movement)
	eye.follow(player)
	busy(false)


## A written talk that belongs to a quest.
func talk(name_: String) -> void:
	var t := App.find(App.unit.talks, name_)
	var cards := App.core.cards(App.unit.id)
	if not App.core.start(App.LANGUAGE, "talk", name_, App.now()):
		return
	var who: Person = people[t.citizen]
	var stage := begin_talk(who)
	stage.note(t.goal, true)
	var r := await stage.converse(t.dialog, App.find(App.unit.citizens, t.citizen), "talk-" + name_)
	end_talk(stage, who)
	if r.is_empty():
		return
	App.core.finish(App.uid(), App.now(), r.correct, r.helped, r.said)
	App.save()
	if t.get("gives") == "traboule":
		App.core.find("traboule", App.now())
		App.save()
	await _news(cards)


## Small talk with somebody who has no quest now: an old talk can be repeated.
func chat(id: String) -> void:
	for q in App.unit.quests:
		if q.kind == "talk" and _state[q.id] == "done" and App.find(App.unit.talks, q.target).citizen == id:
			await talk(q.target)
			return
	var person := App.find(App.unit.citizens, id)
	var who: Person = people[id]
	var stage := begin_talk(who)
	stage.speak(person, "", {text = "Bonjour !", meaning = "Halo!", mood = "friendly"})
	stage.note("%s belum bisa mengobrol banyak denganmu. Selesaikan dulu misimu yang sekarang, lalu kembali ke sini." % person.name, true)
	await stage.go_on("Bonjour !")
	end_talk(stage, who)


func ask_camille() -> void:
	if _lesson_here():
		await lesson("lesson")


## A session of the lesson book. `kind` is lesson, review or glint.
func lesson(kind: String) -> bool:
	var cards := App.core.cards(App.unit.id)
	if not App.core.start(App.LANGUAGE, kind, App.unit.id, App.now()):
		return false
	busy(true)
	var gap := camille.global_position.distance_to(player.global_position)
	var here := gap > 0.4 and gap < 5.0
	if here:
		camille.talking = true
		camille.face(player)
		camille.figure.play("talk")
		player.look_at_person(camille)
		eye.talk(player, camille)
	var page := Lesson.new()
	layer.add_child(page)
	var whole := await page.run()
	page.close()
	camille.talking = false
	eye.follow(player)
	busy(false)
	await _news(cards)
	return whole


## The learner wants to study right now, wherever they are.
func learn() -> void:
	if not playing or _busy > 0 or shift:
		return
	var plan: Dictionary = JSON.parse_string(App.core.today(App.LANGUAGE, App.now()))
	var next: String = plan.next if plan.next is String else ""
	if next in ["lesson", "review"]:
		var q := App.quest()
		if next == "lesson" and _state.hello == "done" and (q.is_empty() or q.kind != "lesson") and _state["class"] == "closed":
			next = "lesson" # the lesson book may run ahead of the story
		await lesson(next)
		return
	busy(true)
	var s := Sheet.new()
	layer.add_child(s)
	var wait = plan.get("wait_days")
	var text := "Kamu sudah menyelesaikan semua yang siap untuk hari ini."
	if wait != null:
		text += " Kata-katamu siap diulang dalam %d hari. Mengulang terlalu cepat kurang membantu ingatan." % maxi(1, ceili(wait))
	s.open("learn", "Cukup untuk hari ini", [Ui.label(text, 20), Ui.label("Sambil menunggu, kamu bebas mengobrol, bekerja di kafe, atau bersepeda.", 18, Ui.SOFT)], "Baik")
	await s.closed
	s.close()
	busy(false)


func work() -> void:
	var cards := App.core.cards(App.unit.id)
	if not App.core.start(App.LANGUAGE, "shift", App.unit.id, App.now()):
		return
	var who: Person = people.antoine
	var stage := begin_talk(who)
	stage.speak(App.find(App.unit.citizens, "antoine"), "", {text = "Alors, au travail !", meaning = "Kalau begitu, ayo bekerja!", mood = "happy"})
	stage.note(App.unit.job.text, true)
	var ok := await stage.go_on("Mulai bekerja")
	end_talk(stage, who)
	if not ok:
		return
	shift = Shift.new(self, rooms.cafe)
	rooms.cafe.add_child(shift)
	await shift.run()
	shift.queue_free()
	shift = null
	_job = {}
	player.carrying = false
	await _news(cards)


func duel() -> void:
	if not App.core.challenge(App.unit.id, App.hand(), App.now()):
		return
	busy(true)
	call_out("luck")
	var who: Person = people.girard
	player.look_at_person(who)
	who.play("idle")
	eye.talk(player, who, true)
	var stage := DuelStage.new()
	stage.figure = who
	layer.add_child(stage)
	App.music(true)
	var end := await stage.fight()
	stage.close()
	eye.follow(player)
	busy(false)
	if end == "left":
		return
	busy(true)
	var s := Sheet.new()
	layer.add_child(s)
	if end == "won":
		App.sound("win")
		s.open("heart", "Hatinya terbuka", [Ui.label(App.unit.duel.won, 22)], "Ambil halaman terakhir")
	else:
		s.open("heart", "Hampir", [Ui.label(App.unit.duel.lost, 22), Ui.label("Coba bawa kartu yang cocok, atau minta bantuan Camille.", 18, Ui.SOFT)], "Baik")
	await s.closed
	s.close()
	busy(false)
	if end == "won":
		await _news(App.core.cards(App.unit.id))


## The whole street gets its colours back.
func finale() -> void:
	busy(true)
	ending = true
	if inside:
		await _through(null, true)
	camille.home = Vector3(1.0, 0, 12.8)
	camille.place(camille.home, PI / 2)
	player.place(Vector3(-0.2, 0, 14.2), PI / 2)
	eye.global_transform = Transform3D(Basis.IDENTITY, Vector3(2.4, 2.2, 21.0)).looking_at(Vector3(-0.5, 2.0, 0))
	eye.glide(Vector3(2.6, 7.4, 30.0), Vector3(1.0, 2.6, -8.0), 66)
	App.sound("bloom")
	App.music(true, 1.0)
	call_out("look")
	lyon.party.visible = true
	var t := create_tween()
	var long := 0.1 if App.hasty or App.settings.still else 7.0
	t.tween_method(func(v):
		RenderingServer.global_shader_parameter_set("bloom", v)
		lyon.colour_signs({}, v), 0.0, 1.0, long)
	await t.finished
	App.sound("win", -4)
	App.sound("wings", -4)
	call_out("party")
	for w in walkers:
		w.dance(true)
	camille.talking = true
	camille.figure.play("dance")
	player.figure.play("dance")
	player.set_physics_process(false)
	eye.glide(Vector3(3.4, 2.1, 19.2), Vector3(-0.6, 1.4, 12.6), 58)
	await get_tree().create_timer(0.05 if App.hasty else 5.0).timeout
	var s := Sheet.new()
	layer.add_child(s)
	var stamp := Stamp.new("LYON", "BAB 1", Color("7d2140"), 210)
	var hold := CenterContainer.new()
	hold.add_child(stamp)
	var hero := App.hero()
	s.open("passport", "Cap pertama di paspormu", [
		Ui.label("Jalan yang pucat hidup lagi. Kamu menyapa, berkenalan, bertanya, meminta, dan berpamitan dalam bahasa Prancis.", 20),
		hold,
		Ui.label("Tingkat %d. Kosakata yang kamu kuasai: %d. Ulang lagi besok supaya semuanya menetap di ingatan." % [int(hero.level), int(hero.words)], 18, Ui.SOFT),
	], "Kembali ke kota")
	stamp.press_down(0.7)
	await s.closed
	s.close()
	for w in walkers:
		w.dance(false)
	player.set_physics_process(true)
	camille.talking = false
	camille.home = Vector3.INF
	_state = App.chapter()
	_colours(_state)
	eye.follow(player, true)
	ending = false
	busy(false)


# Doors, bicycle, bench

func go_in(id: String) -> void:
	App.sound("door", -4)
	busy(true)
	await _through(rooms[id])
	busy(false)
	_refresh()


func go_out() -> void:
	busy(true)
	await _through(null)
	busy(false)
	_refresh()


func _through(room: Room, quick := false) -> void:
	await curtain(true, 0.05 if quick or App.hasty else 0.3)
	if player.riding:
		ride(false)
	var from := inside
	inside = room
	eye.room = room
	lyon.visible = room == null
	if room:
		lyon.indoors()
	else:
		_daylight()
	for r in rooms.values():
		r.visible = r == room
	for w in walkers:
		w.visible = room == null and (App.settings.quality != "light" or walkers.find(w) < 4)
	for id in HOMES:
		people[id].visible = room == null
	if room:
		var at := room.entrance()
		player.place(at, room.rotation.y + PI)
		camille.place(at + Vector3(1.1, 0, 0.1).rotated(Vector3.UP, room.rotation.y), room.rotation.y + PI)
	else:
		var out: Vector3 = Lyon.SPOTS.cafe + Vector3(0, 0, 1.3) if from == rooms.cafe else Lyon.SPOTS.books + Vector3(1.4, 0, 0)
		player.place(out, from.rotation.y if from else 0.0)
		camille.place(out + Vector3(1.0, 0, 0.6), 0.0)
	eye.follow(player, true)
	await curtain(false, 0.05 if App.hasty else 0.35)


func ride(on: bool) -> void:
	player.mount(on)
	App.sound("bike", -6)
	if on:
		if not _called.has("slow"):
			_called.slow = true
			call_out("slow")
	elif player.global_position.distance_to(Vector3(12.6, 0, 20.4)) > 6.0:
		hud.toast("star", "Sepedamu kembali ke Paul", "Ambil lagi kapan saja di alun-alun.", 3.0)


func sit(at: Vector3) -> void:
	if _bench:
		return
	_bench = true
	busy(true)
	var turn := PI if at == Vector3(9.0, 0, 14.2) else PI / 2
	var stand := player.global_position
	player.place(at, turn)
	player.set_physics_process(false)
	player.figure.position = Vector3(0, 0, 0.06)
	player.figure.once("sit_down", "sit")
	var front := Vector3(sin(turn), 0, cos(turn))
	eye.glide(at + front * 3.4 + Vector3(front.z, 0, -front.x) * 1.9 + Vector3.UP * 1.7, at + Vector3.UP * 1.0 + front * 0.5, 55)
	if _state.duel == "done" or not _called.has("nice"):
		_called.nice = true
		call_out("nice")
	await _any_key()
	player.figure.once("stand_up")
	await get_tree().create_timer(0.05 if App.hasty else 0.7).timeout
	player.figure.position = Vector3.ZERO
	player.set_physics_process(true)
	player.place(stand, turn)
	eye.follow(player)
	busy(false)
	_bench = false


signal _key

func _any_key() -> void:
	hud.modulate.a = 1.0
	hud.prompt("Berdiri")
	await _key


func _input(event: InputEvent) -> void:
	if _bench and (event.is_action_pressed("use") or event.is_action_pressed("close") or (event is InputEventMouseButton and event.pressed)):
		get_viewport().set_input_as_handled()
		_key.emit()


# Things to find

func fact(kind: String, id: String, art: String, from := Vector3.INF, to := Vector3.ZERO) -> void:
	var f := App.find(App.unit.place[kind], id)
	busy(true)
	if from != Vector3.INF:
		eye.glide(from, to, 40)
	var parts: Array = []
	var t := Ui.picture(art) if art != "" else null
	if t:
		parts.append(Ui.image(t, Vector2(0, 250)))
	parts.append(Ui.label(f.text, 21))
	parts.append(Ui.label("Sumber: " + ", ".join(f.sources.map(func(s): return s.name)), 15, Ui.SOFT))
	var s := Sheet.new()
	layer.add_child(s)
	s.open("star" if kind == "secrets" else "eye", f.name, parts, "Tutup")
	await s.closed
	s.close()
	eye.follow(player)
	busy(false)
	if kind == "secrets":
		App.core.find(id, App.now())
		App.save()


func word(id: String) -> void:
	var o := App.find(App.unit.place.objects, id)
	busy(true)
	var s := Sheet.new()
	layer.add_child(s)
	var parts: Array = []
	var t := Ui.picture("french-thing-" + id)
	if t:
		parts.append(Ui.image(t, Vector2(0, 190)))
	parts.append(Ui.label(o.text, 44, Ui.RED, "display"))
	parts.append(Ui.label(o.meaning, 22))
	App.say("object-" + id)
	s.open("eye", "", parts, "Lanjut", 420)
	await s.closed
	s.close()
	busy(false)


func greet(w: Walker) -> void:
	w.greet(player)
	player.look_at_person(w)
	player.emote("interact")
	hud.bubble("Kamu", "Bonjour !", "Halo!", 1.6)
	App.say("bonjour")
	await get_tree().create_timer(1.7).timeout
	if _busy == 0:
		hud.bubble("Warga", "Bonjour !", "Halo!", 1.8)


func call_out(id: String) -> void:
	var c := App.find(App.unit.calls, id)
	if c.is_empty():
		return
	App.say("call-" + id)
	var b := hud
	if not b.visible:
		return
	hud.bubble("Camille", c.text, c.meaning)


## Words that wait for a review glimmer in the street. Answering them is one stroke of the brush.
func _make_glints() -> void:
	for g in glints:
		g.node.queue_free()
	glints.clear()
	var due := App.due()
	var free: Array = GLINTS.duplicate()
	free.shuffle()
	for k in mini(ceili(due / 3.0), 3):
		var m := Marker.new(true)
		m.position = free[k] + Vector3(0, 1.15, 0)
		add_child(m)
		var g := {at = free[k], reach = 1.9, text = "Kata yang ingin diingat", node = m}
		g.act = func():
			if await lesson("glint"):
				App.sound("brush")
			_make_glints()
		glints.append(g)


func open_shop() -> void:
	busy(true)
	var s := Shop.new()
	layer.add_child(s)
	await s.closed
	s.close()
	busy(false)
	hud.coins()


func open_bag(page: String) -> void:
	if _busy > 0:
		return
	busy(true)
	var b := Bag.new()
	b.where = hud.compass.where
	b.goal = hud.compass.goal
	b.dressed.connect(func(): player.dress(App.settings.look))
	layer.add_child(b)
	b.open(page)
	await b.closed
	b.close()
	_quality()
	busy(false)
