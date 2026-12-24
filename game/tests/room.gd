extends Node3D
## Pictures of both rooms with all their colours. Usage: res://tests/room.tscn -- <folder>

func _ready() -> void:
	var lyon := Lyon.new()
	add_child(lyon)
	RenderingServer.global_shader_parameter_set("bloom", 1.0)
	var camera := Camera3D.new()
	camera.fov = 58
	add_child(camera)
	var n := 0
	for r in [Room.new("cafe", Lyon.SPOTS.cafe, 0.0), Room.new("books", Lyon.SPOTS.books, PI / 2)]:
		add_child(r)
		for view in [[Vector3(1.6, 2.4, 6.2), Vector3(0, 1.0, -1)], [Vector3(3.2, 1.7, 2.6), Vector3(-1.5, 1.2, -2.0)]]:
			camera.look_at_from_position(r.to_global(view[0]), r.to_global(view[1]))
			for k in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/street-%d.png" % [OS.get_cmdline_user_args()[0], n])
			n += 1
	get_tree().quit()
