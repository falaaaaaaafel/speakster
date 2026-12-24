extends Node3D
## Takes a picture of everybody. Usage: godot --path game res://tests/people.tscn -- <picture> [movement] [second]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var movement: String = args[1] if args.size() > 1 else "idle"
	RenderingServer.global_shader_parameter_set("bloom", 1.0)
	var x := -5.5
	for kind in ["man-traveller", "man-shirt", "man-summer", "man-suit", "man-worker", "man-old", "woman-traveller", "woman-shirt", "woman-dress", "woman-suit", "woman-baker", "woman-young"]:
		var p := Person.new(kind, {}, Color("7a3b4a") if kind == "woman-suit" else Color.TRANSPARENT)
		add_child(p)
		p.position.x = x
		p.rotation.y = 0.25
		p.play(movement)
		p.player.seek(float(args[2]) if args.size() > 2 else 0.5, true)
		p.player.pause()
		x += 1.0
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(args[0])
	get_tree().quit()
