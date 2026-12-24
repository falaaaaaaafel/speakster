class_name Player
extends CharacterBody3D
## The traveller: walks, runs and cycles. Whoever is talking stands still.

const WALK := 1.7
const JOG := 3.9
const RUN := 5.6
const RIDE := 7.2

signal stepped

var figure: Person
var facing := 0.0
var riding := false
var busy := false
var carrying := false
var eye: Eye
var bike: Node3D
var wheels: Array[Node3D] = []
var goal := Vector3.INF # where a tap or a cut scene sends the traveller
var arrived: Callable
var _stride := 0.0
var _lean := 0.0
var _emote := 0.0


func _init(look: Dictionary) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.28
	shape.shape.height = 1.7
	shape.position.y = 0.86
	add_child(shape)
	floor_snap_length = 0.3
	dress(look)


func dress(look: Dictionary) -> void:
	if figure:
		figure.queue_free()
	figure = Cast.traveller(look)
	add_child(figure)
	figure.rotation.y = facing
	figure.play("ride" if riding else "idle")


func place(at: Vector3, turn: float) -> void:
	global_position = at
	velocity = Vector3.ZERO
	facing = turn
	figure.rotation.y = turn
	goal = Vector3.INF


func go(to: Vector3, then := Callable()) -> void:
	goal = to
	arrived = then


func look_at_person(who: Node3D) -> void:
	var to := who.global_position - global_position
	facing = atan2(to.x, to.z)


func emote(movement: String, long := 1.6) -> void:
	_emote = long
	figure.once(movement)


func mount(on: bool, colour := Color(0.72, 0.14, 0.12)) -> void:
	riding = on
	if on and bike == null:
		bike = Node3D.new()
		add_child(bike)
		var m := Mason.new()
		Things.bike(m, Vector3.ZERO, 0.0, colour, false)
		m.solids = []
		bike.add_child(m.finish())
		for z in [-0.42, 0.66]:
			Things.wheel(m, Vector3.ZERO)
			var w := m.finish()
			w.position = Vector3(0, 0.34, z)
			bike.add_child(w)
			wheels.append(w)
	if bike:
		bike.visible = on
	figure.position.y = 0.0


func _physics_process(delta: float) -> void:
	var wish := Vector3.ZERO
	var push := 0.0
	if not busy:
		var stick := Input.get_vector("left", "right", "forward", "back")
		push = minf(stick.length(), 1.0)
		if push > 0.05:
			goal = Vector3.INF
			var turned := Basis(Vector3.UP, eye.yaw if eye else 0.0)
			wish = (turned * Vector3(stick.x, 0, stick.y)).normalized()
	if goal != Vector3.INF:
		var way := (goal - global_position).slide(Vector3.UP)
		if way.length() < 0.25:
			goal = Vector3.INF
			if arrived.is_valid():
				var then := arrived
				arrived = Callable()
				then.call()
		else:
			wish = way.normalized()
			push = 0.6
	if riding:
		_ride(wish, push, delta)
	else:
		_walk(wish, push, delta)
	velocity.y -= 14.0 * delta
	move_and_slide()
	if is_on_floor():
		velocity.y = 0.0


func _walk(wish: Vector3, push: float, delta: float) -> void:
	var top := RUN if Input.is_action_pressed("run") and not busy and goal == Vector3.INF else JOG
	if Input.is_action_pressed("stroll") or push < 0.65 or carrying:
		top = WALK
	var flat := velocity.slide(Vector3.UP).move_toward(wish * top, (16.0 if wish != Vector3.ZERO else 22.0) * delta)
	velocity = Vector3(flat.x, velocity.y, flat.z)
	if wish != Vector3.ZERO:
		facing = atan2(wish.x, wish.z)
		_emote = 0.0
	figure.rotation.y = lerp_angle(figure.rotation.y, facing, 1.0 - exp(-12.0 * delta))
	var speed := get_real_velocity().slide(Vector3.UP).length()
	_emote = maxf(0.0, _emote - delta)
	if carrying:
		figure.play("carry", clampf(speed / 1.25, 0.0, 1.8))
	elif speed > 2.6:
		figure.play("jog", clampf(speed / 3.6, 0.8, 1.5))
	elif speed > 0.25:
		figure.play("walk", clampf(speed / 1.25, 0.6, 1.8))
	elif _emote == 0.0:
		figure.play("idle")
	_steps(speed, delta)


func _ride(wish: Vector3, push: float, delta: float) -> void:
	var speed := velocity.slide(Vector3.UP).length()
	var top := RIDE * (1.25 if Input.is_action_pressed("run") else 1.0) * push
	speed = move_toward(speed, top, (5.0 if top > speed else 7.0) * delta)
	var before := facing
	if wish != Vector3.ZERO:
		facing = lerp_angle(facing, atan2(wish.x, wish.z), 1.0 - exp(-(4.6 - speed * 0.25) * delta))
	var turning := angle_difference(before, facing) / maxf(delta, 0.001)
	_lean = lerpf(_lean, clampf(-turning * speed * 0.035, -0.35, 0.35), 1.0 - exp(-6.0 * delta))
	velocity = Vector3(sin(facing) * speed, velocity.y, cos(facing) * speed)
	for part in [figure, bike]:
		part.rotation = Vector3(0, facing, _lean)
	figure.play("ride", speed / 3.4)
	for w in wheels:
		w.rotation.x += speed * delta / 0.34


func _steps(speed: float, delta: float) -> void:
	if speed < 0.4:
		_stride = 0.0
		return
	_stride += speed * delta
	if _stride > (0.75 if speed < 2.6 else 1.35):
		_stride = 0.0
		stepped.emit()
