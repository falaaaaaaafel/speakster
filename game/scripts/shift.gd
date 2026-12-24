class_name Shift
extends Node3D
## Work in the café: listen to a guest, fetch what they ordered, bring it to their table.

signal moved_on

var main: Node3D
var room: Room
var stopped := false
var _guest: Person
var _order: Dictionary
var _tray: Array = []
var _plates: Node3D
var _chair := 0
var _state := "" # ask, fetch, bring


func _init(main_: Node3D, room_: Room) -> void:
	main = main_
	room = room_


## Works through the session of the learning core. Returns true when every guest was served.
func run() -> bool:
	while not stopped:
		var raw := App.core.screen()
		if raw == "":
			return true
		var s: Dictionary = JSON.parse_string(raw)
		_order = App.find(App.unit.job.orders, s.order)
		var q := Question.of(PackedStringArray([_name_of(_order.wants)]))
		var helped := false
		var at := App.core.position()
		_seat()
		_go("ask", "Meja menunggu (%d dari %d)" % [at.x + 1, at.y], "Dengarkan pesanan tamu di meja yang bertanda.")
		var heard := false
		while not heard:
			await moved_on
			if stopped:
				return false
			var r := await _listen(helped)
			if r.is_empty():
				continue
			helped = helped or r.helped
			heard = true
		if helped:
			q.help()
		var served := false
		while not served:
			_go("fetch", "Isi nampan", "Ambil pesanannya di meja bar. Kamu boleh bertanya lagi kepada tamu.")
			while _state != "bring":
				await moved_on
				if stopped:
					return false
				if _near_guest():
					var r := await _listen(helped)
					if not r.is_empty() and r.helped and not helped:
						helped = true
						q.help()
				else:
					var picked := await _fill_tray()
					if picked:
						_go("bring", "Antar pesanan", "Bawa nampannya ke tamumu.")
			await moved_on
			if stopped:
				return false
			var step: String = q.choose(_name_of(_tray))
			served = await _serve(step)
		App.core.finish(App.uid(), App.now(), q.correct(), q.helped(), false)
		App.save()
		main.hud.coins()
		await _farewell()
	return false


func stop() -> void:
	stopped = true
	moved_on.emit()


## The order of the plates does not matter.
func _name_of(goods: Array) -> String:
	var sorted := goods.duplicate()
	sorted.sort()
	return "+".join(sorted)


func _seat() -> void:
	_chair = (_chair + 1) % room.seats.size()
	_guest = Cast.citizen(_order.citizen)
	add_child(_guest)
	var seat: Vector3 = room.seats[_chair]
	_guest.global_position = room.to_global(seat + Vector3(-0.72, 0.0, 0))
	_guest.rotation.y = room.rotation.y + PI / 2
	_guest.play("sit")


func table() -> Vector3:
	return room.to_global(room.seats[_chair] + Vector3(0.1, 0, 0.9))


func bar() -> Vector3:
	return room.to_global(Vector3(0.4, 0, -room.size.z / 2 + 2.6))


func guest_place() -> Vector3:
	return _guest.global_position


func _near_guest() -> bool:
	return main.player.global_position.distance_to(_guest.global_position) < main.player.global_position.distance_to(bar())


func _go(state: String, title: String, text: String) -> void:
	_state = state
	main.job_note({title = title, text = text}, bar() if state == "fetch" else guest_place())


## What the traveller can do here: [place, reach, words].
func offers() -> Array:
	match _state:
		"ask": return [[guest_place(), 2.0, "Dengarkan pesanan"]]
		"fetch": return [[bar(), 1.9, "Isi nampan"], [guest_place(), 1.7, "Dengarkan lagi"]]
		"bring": return [[guest_place(), 2.0, "Antar pesanan"]]
	return []


func _listen(shown: bool) -> Dictionary:
	var person := App.find(App.unit.citizens, _order.citizen)
	var stage: Stage = main.begin_talk(_guest, "sit_talk")
	var clip: String = "order-" + str(_order.id)
	stage.by_ear = not shown and App.has_voice(clip)
	stage.speak(person, clip, _order)
	var ok := await stage.go_on("Baik, saya ambilkan")
	var r := {helped = stage.helped} if ok else {}
	main.end_talk(stage, _guest, "sit")
	return r


func _fill_tray() -> bool:
	main.busy(true)
	var t := Tray.new()
	main.layer.add_child(t)
	var picked: Array = await t.done
	t.close()
	main.busy(false)
	if picked.is_empty():
		return false
	_tray = picked
	App.sound("tap")
	_carry(true)
	return true


func _carry(on: bool) -> void:
	if _plates:
		_plates.queue_free()
		_plates = null
	main.player.carrying = on
	if not on:
		return
	var m := Mason.new()
	m.turned(Things.plain(Color(0.72, 0.52, 0.24)), Vector3.ZERO, [Vector2(0.0, 0.0), Vector2(0.19, 0.0), Vector2(0.20, 0.02), Vector2(0.0, 0.021)], 16)
	for k in _tray.size():
		var a := k * TAU / maxi(_tray.size(), 1)
		serving(m, _tray[k], Vector3(cos(a), 0, sin(a)) * (0.09 if _tray.size() > 1 else 0.0) + Vector3(0, 0.02, 0))
	_plates = m.finish(false)
	main.player.figure.add_child(_plates)
	_plates.position = Vector3(0, 1.06, 0.42)


static func serving(m: Mason, id: String, foot: Vector3) -> void:
	var china := Things.plain(Color(0.97, 0.95, 0.90))
	match id:
		"cafe", "the":
			m.turned(china, foot, [Vector2(0.0, 0.0), Vector2(0.07, 0.006), Vector2(0.03, 0.01), Vector2(0.034, 0.012), Vector2(0.045, 0.055)], 10)
			m.turned(Things.plain(Color(0.22, 0.11, 0.05) if id == "cafe" else Color(0.72, 0.40, 0.10)), foot + Vector3(0, 0.048, 0), [Vector2(0.0, 0.0), Vector2(0.042, 0.0), Vector2(0.0, 0.002)], 10)
		"jus", "eau":
			m.turned(Things.plain(Color(0.95, 0.55, 0.10) if id == "jus" else Color(0.68, 0.84, 0.92)), foot, [Vector2(0.028, 0.0), Vector2(0.036, 0.12), Vector2(0.0, 0.121)], 10)
		_:
			m.turned(china, foot, [Vector2(0.0, 0.0), Vector2(0.085, 0.01), Vector2(0.0, 0.011)], 12)
			m.turned(Things.plain(Color(0.80, 0.50, 0.18) if id == "croissant" else Color(0.82, 0.26, 0.34)), foot + Vector3(0, 0.01, 0), [Vector2(0.055, 0.0), Vector2(0.06, 0.03), Vector2(0.0, 0.05)], 8)


func _serve(step: String) -> bool:
	var person := App.find(App.unit.citizens, _order.citizen)
	var stage: Stage = main.begin_talk(_guest, "sit_talk")
	var ok := step == "solved"
	if ok:
		App.sound("right")
		_carry(false)
		stage.portrait.show_mood(_order.citizen, "happy")
		stage.speak(person, "", {text = "Merci !", meaning = "Terima kasih!", mood = "happy"})
		await stage.go_on()
	else:
		App.sound("puzzled")
		_carry(false)
		var wants: String = ", ".join(_order.wants.map(func(w): return App.find(App.unit.job.goods, w).text))
		stage.speak(person, "order-" + _order.id, _order, "puzzled")
		if step == "reveal":
			stage.note("Pesanannya: %s. %s" % [wants, _order.meaning], false)
			_state = "done"
			await stage.go_on()
		else:
			stage.note("Itu bukan pesanannya. Dengarkan sekali lagi, lalu ambil yang benar.", false)
			await stage.go_on("Saya ambilkan yang benar")
	main.end_talk(stage, _guest, "sit")
	return ok or step == "reveal"


func _farewell() -> void:
	_state = ""
	_guest.once("yes", "sit")
	var g := _guest
	await get_tree().create_timer(0.9).timeout
	if is_instance_valid(g):
		g.queue_free()
