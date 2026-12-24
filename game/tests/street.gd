extends Node3D
## Pictures of the street. Usage: res://tests/street.tscn -- <folder> <bloom> <evening> <night> view...
## A view is x,y,z,tox,toy,toz. Prints how much there is to draw.

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var lyon := Lyon.new()
	add_child(lyon)
	lyon.hour(float(args[2]), float(args[3]))
	var bloom := float(args[1])
	if bloom < 0:
		RenderingServer.global_shader_parameter_set("bloom", 0.0)
		Lyon.spring("bakery", Lyon.REACH.bakery, 1.0)
	else:
		RenderingServer.global_shader_parameter_set("bloom", bloom)
		lyon.party.visible = bloom > 0.9
	var camera := Camera3D.new()
	camera.fov = 62
	add_child(camera)
	var n := 0
	for view in args.slice(4):
		var v: Array = Array(view.split(",")).map(func(t): return float(t))
		camera.look_at_from_position(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]))
		for k in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/street-%d.png" % [args[0], n])
		print("view %d: %d things to draw, %d triangles" % [n, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		n += 1
	get_tree().quit()
