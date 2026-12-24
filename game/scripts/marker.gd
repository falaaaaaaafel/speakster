class_name Marker
extends Node3D
## A golden diamond over whoever has something to say, or a glimmer over a word that wants to be
## heard again. It keeps its light, even where the city is still pale.

var glint := false
var _time := randf() * TAU
var _gem: MeshInstance3D
var _shine: OmniLight3D


func _init(glint_ := false) -> void:
	glint = glint_
	_gem = MeshInstance3D.new()
	var gem := SphereMesh.new()
	gem.radius = 0.09 if glint else 0.15
	gem.height = 0.26 if glint else 0.44
	gem.radial_segments = 4
	gem.rings = 1
	_gem.mesh = gem
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("e84f7a") if glint else Color("e8b13c")
	gold.metallic_specular = 0.7
	gold.roughness = 0.35
	gold.emission_enabled = true
	gold.emission = gold.albedo_color
	gold.emission_energy_multiplier = 0.75
	_gem.material_override = gold
	_gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_gem)
	if glint:
		var dust := CPUParticles3D.new()
		dust.amount = 14
		dust.lifetime = 1.8
		dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		dust.emission_sphere_radius = 0.35
		dust.gravity = Vector3(0, 0.25, 0)
		dust.initial_velocity_max = 0.15
		dust.scale_amount_min = 0.4
		var spark := SphereMesh.new()
		spark.radius = 0.018
		spark.height = 0.036
		spark.radial_segments = 4
		spark.rings = 1
		spark.material = gold
		dust.mesh = spark
		add_child(dust)


func _process(delta: float) -> void:
	_time += delta
	_gem.rotation.y = _time * 1.6
	_gem.position.y = 0.0 if App.settings.still else sin(_time * 2.2) * 0.06
