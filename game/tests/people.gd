extends Node3D
## Takes a picture of people. Usage: godot --path game res://tests/people.tscn --
##   <picture> <cast|travellers|clothes=woman4|colours=man1> [body|face] [movement] [second]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var face := args.size() > 2 and args[2] == "face"
	var movement: String = args[3] if args.size() > 3 else "idle"
	RenderingServer.global_shader_parameter_set("bloom", 1.0)
	var all: Array[Person] = []
	var what := args[1].get_slice("=", 0)
	var who := args[1].get_slice("=", 1)
	var look := Cast.DEFAULT.duplicate()
	look.person = who
	match what:
		"cast":
			for id in ["camille", "renaud", "paul", "antoine", "lea", "girard"]:
				all.append(Cast.citizen(id))
			for n in 8:
				all.append(Cast.passer(n))
		"travellers":
			for id in Cast.TRAVELLERS:
				all.append(Cast.traveller(look.merged({person = id}, true)))
		"clothes":
			for c in Cast.CLOTHES["man" if who.begins_with("man") else "woman"]:
				all.append(Cast.traveller(look.merged({clothes = c}, true)))
				all.append(Cast.traveller(look.merged({clothes = c, colour = all.size() % 7, neck = c == "travel"}, true)))
		"colours":
			for k in 6:
				all.append(Cast.traveller(look.merged({skin = k, hair = k % 5, colour = k}, true)))
	var wide := 0.46 if face else 0.86
	for k in all.size():
		var p := all[k]
		add_child(p)
		p.keep_colour()
		p.position.x = (k - (all.size() - 1) / 2.0) * wide
		p.rotation.y = 0.18
		p.play(movement)
		if args.size() > 4:
			p.player.seek(float(args[4]), true)
	var camera: Camera3D = $Camera
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var shape := get_viewport().get_visible_rect().size
	camera.size = all.size() * wide * shape.y / shape.x
	camera.position = Vector3(0, 1.58 if face else 0.93, 6)
	camera.rotation = Vector3.ZERO
	await get_tree().create_timer(0.7).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(args[0])
	get_tree().quit()
