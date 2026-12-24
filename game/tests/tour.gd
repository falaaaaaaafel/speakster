extends Node
## Walks through the game by itself and takes pictures. Usage: tour.tscn -- <picture prefix> <step>...
## Steps: title, creator, welcome, city, bag:<page>, inside:<room>, talk:<id>, lesson, learn, shop, tray,
## duel, finale, state:<quest,...> (pretend these quests are done), at:<x>,<z>,<yaw>, wait:<seconds>

var main: Node
var prefix := ""
var _n := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	prefix = args[0]
	App.test = true
	App.settings.quality = "high"
	main = load("res://main.tscn").instantiate()
	add_child(main)
	main.curtain(false, 0.01)
	for step in args.slice(1):
		var part := step.split(":")
		var what: String = part[1] if part.size() > 1 else ""
		await _step(part[0], what)
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shoot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	_n += 1
	get_viewport().get_texture().get_image().save_png("%s%02d-%s.png" % [prefix, _n, name_])


func _step(step: String, what: String) -> void:
	match step:
		"wait":
			await _wait(float(what))
			return
		"title":
			main.title()
			await _wait(4.0)
		"creator":
			App.settings.begun = false
			main._begin()
			await _wait(2.5)
		"welcome":
			main.player.place(Vector3(0.6, 0, -32), 0.0)
			main.welcome()
			await _wait(2.5)
		"city":
			main.player.place(Vector3(0.6, 0, -30), 0.0)
			main.enter_city()
			await _wait(2.0)
		"at":
			var p := what.split(",")
			main.player.place(Vector3(float(p[0]), 0, float(p[1])), float(p[2]))
			main.camille.place(Vector3(float(p[0]) + 1.0, 0.1, float(p[1])), float(p[2]))
			main.eye.follow(main.player, true)
			await _wait(1.5)
		"state":
			var state := App.chapter()
			for q in state:
				state[q] = "done" if q in what.split(",") else "open"
			main._state = state
			main._colours(state)
			await _wait(0.4)
			return
		"know": # learns both lessons without a mistake
			for part in 2:
				App.core.start(App.LANGUAGE, "lesson", "", App.now())
				while App.core.screen() != "":
					App.core.finish(App.uid(), App.now(), true, false, false)
			return
		"bag":
			for c in main.layer.get_children():
				if c is Bag:
					c.closed.emit()
			await _wait(0.6)
			main.open_bag(what)
			await _wait(1.6)
		"inside":
			main.go_in(what)
			await _wait(1.0)
			if what == "books":
				main.player.place(main.rooms.books.to_global(Vector3(0.6, 0, 0.8)), main.rooms.books.rotation.y + PI)
			else:
				main.player.place(main.rooms.cafe.to_global(Vector3(0.0, 0, 0.4)), PI)
			await _wait(2.5)
		"meet":
			main.meet(what)
			await _wait(2.5)
		"duel":
			main.duel()
			await _wait(3.5)
		"ride":
			main.player.place(Vector3(6, 0, 4), 0.0)
			main.ride(true)
			Input.action_press("forward")
			await _wait(2.5)
			await _shoot("riding")
			Input.action_release("forward")
			return
		"act": # presses the key at whatever is offered here
			await _wait(0.5)
			if main._near:
				main._near.act.call()
			else:
				push_error("nothing is offered here")
			await _wait(2.5)
		"lesson":
			main.lesson("lesson")
			await _wait(2.5)
		"learn":
			main.learn()
			await _wait(2.5)
		"shop":
			main.open_shop()
			await _wait(1.5)
		"tray":
			main.layer.add_child(Tray.new())
			await _wait(1.5)
		"finale":
			main.finale()
			await _wait(float(what) if what else 2.0)
		"fact":
			main.fact("sights", "fourviere", "french-sight-1", Vector3(20.6, 2.6, 0.5), Vector3(-20, 20, -3))
			await _wait(2.0)
		"say": # speaks a recorded line into the microphone, or nothing at all
			Ears.instead = load("res://content/audio/%s-asli.mp3" % what) if what else AudioStreamGenerator.new()
			for b: Button in main.layer.find_children("*", "Button", true, false):
				if b.text == "Ucapkan":
					b.pressed.emit()
			await _wait(9.0)
		"veil":
			App.settings.look = Cast.DEFAULT.merged({hijab = true}, true)
			main.player.dress(App.settings.look)
			return
		"key":
			var e := InputEventAction.new()
			e.action = what
			e.pressed = true
			Input.parse_input_event(e)
			await _wait(1.2)
	await _shoot(step + ("-" + what.replace(",", "_") if what else ""))
