extends Node3D
## Close pictures of the faces. Usage: godot --path game res://tests/faces.tscn -- <picture>

func _ready() -> void:
	App.test = true
	RenderingServer.global_shader_parameter_set("bloom", 1.0)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.52, 0.40)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.68, 0.72, 0.86)
	env.environment.ambient_light_energy = 0.46
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 40, 0)
	sun.light_color = Color(1.0, 0.90, 0.74)
	add_child(sun)
	var veil: Dictionary = Cast.DEFAULT.duplicate()
	veil.hijab = true
	var man: Dictionary = Cast.DEFAULT.duplicate()
	man.body = "man"
	var people := [Cast.companion(), Cast.traveller(Cast.DEFAULT), Cast.traveller(veil), Cast.traveller(man), Cast.citizen("renaud"), Cast.citizen("paul"), Cast.citizen("antoine"), Cast.citizen("lea"), Cast.citizen("girard"), Cast.passer(3)]
	for k in people.size():
		var p: Person = people[k]
		add_child(p)
		p.position = Vector3((k % 5) * 0.52 - 1.04, -(k / 5) * 0.62, 0)
		p.rotation.y = 0.35 if k % 2 else -0.2
		p.play("idle")
		p.position.z = -(k / 5) * 0.0
	var eye := Camera3D.new()
	eye.fov = 24
	add_child(eye)
	eye.look_at_from_position(Vector3(0, 1.36, 3.35), Vector3(0, 1.33, 0))
	for k in range(5, 10): # the lower row stands in a pit, so hide the bodies of the upper row
		people[k].position.z = 0.6
		people[k].scale = Vector3.ONE * 0.84
		people[k].position.y = -0.32
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()
