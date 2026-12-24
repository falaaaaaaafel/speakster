extends Node
## Makes the pictures from which the traveller is chosen, and one sheet with everybody's moods.
## Usage: godot --path game res://tests/faces.tscn -- <folder for the pictures> [sheet]

const SIZE := Vector2i(156, 180)


func _ready() -> void:
	App.test = true
	RenderingServer.global_shader_parameter_set("bloom", 1.0)
	var args := OS.get_cmdline_user_args()
	var booth := Booth.new()
	booth.custom_minimum_size = SIZE * 2
	add_child(booth)
	if args.size() > 1:
		await _sheet(booth, args[1])
		get_tree().quit()
		return
	for id in Cast.TRAVELLERS:
		var picture := await _shoot(booth, Cast.traveller(Cast.DEFAULT.merged({person = id}, true)), "friendly")
		picture.save_webp("%s/face-%s.webp" % [args[0], id], true, 0.92)
	get_tree().quit()


func _shoot(booth: Booth, p: Person, mood: String) -> Image:
	booth.welcome(p)
	p.play("idle")
	p.feel(mood)
	var head := p.rest_eyes()
	booth.eye.fov = 20
	booth.eye.look_at_from_position(head + Vector3(0.24, 0.03, 1.14), head + Vector3(0, -0.02, 0))
	await get_tree().create_timer(0.9).timeout
	await RenderingServer.frame_post_draw
	var bust := booth._view.get_texture().get_image()
	bust.convert(Image.FORMAT_RGBA8)
	var ground := Image.create_empty(bust.get_width(), bust.get_height(), false, Image.FORMAT_RGBA8)
	for y in ground.get_height(): # a dark, warm wall that is lighter behind the shoulder
		for x in ground.get_width():
			var near := Vector2(x, y).distance_to(Vector2(0.72, 0.62) * Vector2(ground.get_size())) / ground.get_height()
			ground.set_pixel(x, y, Color("a98a63").lerp(Color("4a3626"), clampf(near * 1.25, 0.0, 1.0)))
	ground.blend_rect(bust, Rect2i(Vector2i.ZERO, bust.get_size()), Vector2i.ZERO)
	ground.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	return ground


func _sheet(booth: Booth, file: String) -> void:
	var all := Image.create_empty(SIZE.x * 8, SIZE.y * 3, false, Image.FORMAT_RGBA8)
	var moods: Array = Person.MOODS.keys()
	var row := 0
	for id in ["camille", "girard", "paul"]:
		for k in moods.size():
			var picture := await _shoot(booth, Cast.citizen(id), moods[k])
			all.blit_rect(picture, Rect2i(Vector2i.ZERO, SIZE), Vector2i(k * SIZE.x, row * SIZE.y))
		row += 1
	all.save_png(file)
