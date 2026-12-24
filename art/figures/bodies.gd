extends SceneTree
## Makes the people of the game out of the Microsoft Rocketbox library (MIT).
##
## Usage: godot --headless --path <any project> -s bodies.gd -- <Microsoft-Rocketbox> <game/assets/figures> <work folder> [names...]
##
## Every body becomes two meshes: "Body", which only bends with the bones, and "Head", which also
## has the few faces that the game needs. The work folder gets the outlines on the pictures, from
## which skins.py learns what is skin, hair and cloth.

const CAST := preload("cast.gd").BODIES

## The game's faces and the shapes of the library that make each of them.
const FACES := {
	"PP": ["AA_VI_01"], "FF": ["AA_VI_02"], "TH": ["AA_VI_03"], "DD": ["AA_VI_04"], "KK": ["AA_VI_05"], "CH": ["AA_VI_06"], "SS": ["AA_VI_07"],
	"NN": ["AA_VI_08"], "RR": ["AA_VI_09"], "AA": ["AA_VI_10"], "EE": ["AA_VI_11"], "II": ["AA_VI_12"], "OO": ["AA_VI_13"], "UU": ["AA_VI_14"],
	"blink": ["AK_09", "AK_10"], "smile": ["AK_44", "AK_45"], "frown": ["AK_30", "AK_31"],
	"brow_up": ["AK_03", "AK_04", "AK_05"], "brow_down": ["AK_01", "AK_02"], "squint": ["AK_07", "AK_08", "AK_19", "AK_20"],
}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	for id in CAST:
		if args.size() > 3 and not id in args.slice(3):
			continue
		_make(args[0] + "/Assets/Avatars/" + CAST[id], args[1] + "/" + id + ".scn", args[2] + "/" + id + ".json")
	quit()


func _make(source: String, target: String, notes: String) -> void:
	var state := FBXState.new()
	var doc := FBXDocument.new()
	if doc.append_from_file("%s/Export/%s_facial.fbx" % [source, source.get_file()], state) != OK:
		push_error("cannot read " + source)
		return
	var scene := doc.generate_scene(state)
	var old: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var bones: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var mesh: ArrayMesh = old.mesh
	var names := {}
	for k in mesh.get_blend_shape_count():
		names[String(mesh.get_blend_shape_name(k)).get_slice(".", 1)] = k
	var root := Node3D.new()
	root.name = target.get_file().get_basename()
	var skeleton: Skeleton3D = bones.duplicate(0)
	for c in skeleton.get_children():
		skeleton.remove_child(c)
		c.free()
	skeleton.name = "Skeleton3D"
	root.add_child(skeleton)
	skeleton.owner = root
	var outlines := {}
	var counts := []
	for part in ["Body", "Head"]:
		var made := ImporterMesh.new()
		if part == "Head":
			for face in FACES:
				made.add_blend_shape(face)
			made.set_blend_shape_mode(Mesh.BLEND_SHAPE_MODE_NORMALIZED)
		for s in mesh.get_surface_count():
			var called: String = mesh.surface_get_material(s).resource_name
			var kind := called.get_slice("_", called.get_slice_count("_") - 1)
			if (kind == "body") != (part == "Body"):
				continue
			var arrays := _four_bones(mesh.surface_get_arrays(s))
			outlines[kind] = _outline(arrays, old.skin, bones)
			var shapes := []
			if part == "Head":
				var all := mesh.surface_get_blend_shape_arrays(s)
				for face in FACES:
					shapes.append(_face(arrays, all, FACES[face], names, mesh.blend_shape_mode))
			# No compressed numbers: Godot 4.8 draws such a body crushed as soon as it has bones.
			made.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes, {}, null, kind)
			counts.append((arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)
		made.generate_lods(60, 25, [])
		var shape := MeshInstance3D.new()
		shape.name = part
		shape.mesh = made.get_mesh()
		shape.skin = old.skin
		skeleton.add_child(shape)
		shape.owner = root
		shape.skeleton = NodePath("..")
	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, target, ResourceSaver.FLAG_COMPRESS)
	FileAccess.open(notes, FileAccess.WRITE).store_string(JSON.stringify(outlines))
	print("%s: %s triangles, %d KB" % [root.name, counts, FileAccess.get_file_as_bytes(target).size() / 1024])
	root.free()
	scene.free()


## Some bodies hang on eight bones at every corner. The four strongest are enough.
func _four_bones(arrays: Array) -> Array:
	# One body also carries second pictures that nobody looks at.
	for k in [Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
		if arrays[k] != null:
			print("  left out: array ", k)
			arrays[k] = null
	var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	if weights.size() == count * 4:
		return arrays
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var kept := PackedFloat32Array()
	var which := PackedInt32Array()
	for v in count:
		var all := []
		for k in 8:
			all.append([weights[v * 8 + k], bones[v * 8 + k]])
		all.sort_custom(func(a, b): return a[0] > b[0])
		var sum := 0.0
		for k in 4:
			sum += all[k][0]
		for k in 4:
			kept.append(all[k][0] / sum)
			which.append(all[k][1])
	arrays[Mesh.ARRAY_WEIGHTS] = kept
	arrays[Mesh.ARRAY_BONES] = which
	return arrays


## Several shapes of the library added up, as one shape.
func _face(base: Array, all: Array, parts: Array, names: Dictionary, mode: int) -> Array:
	var places: PackedVector3Array = base[Mesh.ARRAY_VERTEX].duplicate()
	var normals: PackedVector3Array = base[Mesh.ARRAY_NORMAL].duplicate()
	for part in parts:
		var k := -1
		for n in names:
			if n.begins_with(part):
				k = names[n]
		assert(k >= 0, "no shape " + part)
		var p: PackedVector3Array = all[k][Mesh.ARRAY_VERTEX]
		var q: PackedVector3Array = all[k][Mesh.ARRAY_NORMAL]
		for v in places.size():
			places[v] += p[v] - (base[Mesh.ARRAY_VERTEX][v] if mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED else Vector3.ZERO)
			normals[v] += q[v] - (base[Mesh.ARRAY_NORMAL][v] if mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED else Vector3.ZERO)
	for v in normals.size():
		normals[v] = normals[v].normalized()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = places
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_TANGENT] = base[Mesh.ARRAY_TANGENT]
	return out


## For every corner its place on the picture and the bone that moves it most.
func _outline(arrays: Array, skin: Skin, bones: Skeleton3D) -> Dictionary:
	var uv := []
	var bone := []
	var places := []
	var many: int = (arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).size() / (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for v in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		var best := 0
		for k in many:
			if arrays[Mesh.ARRAY_WEIGHTS][v * many + k] > arrays[Mesh.ARRAY_WEIGHTS][v * many + best]:
				best = k
		var bind: int = arrays[Mesh.ARRAY_BONES][v * many + best]
		var called := String(skin.get_bind_name(bind))
		bone.append(called if called != "" else bones.get_bone_name(skin.get_bind_bone(bind)))
		uv.append([snappedf(arrays[Mesh.ARRAY_TEX_UV][v].x, 0.0001), snappedf(arrays[Mesh.ARRAY_TEX_UV][v].y, 0.0001)])
		var p: Vector3 = arrays[Mesh.ARRAY_VERTEX][v]
		places.append([snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)])
	return {uv = uv, bone = bone, places = places, corners = Array(arrays[Mesh.ARRAY_INDEX])}
