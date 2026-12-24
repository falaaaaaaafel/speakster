extends Node3D
## Paints the map of the street from above. Usage: res://tests/map.tscn -- <file.png>

func _ready() -> void:
	var lyon := Lyon.new()
	add_child(lyon)
	lyon.sun.shadow_enabled = false
	RenderingServer.global_shader_parameter_set("bloom", 1.0)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 96.0
	camera.far = 200
	add_child(camera)
	camera.look_at_from_position(Vector3(10, 90, -6), Vector3(10, 0, -6), Vector3(0, 0, -1))
	for k in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()
