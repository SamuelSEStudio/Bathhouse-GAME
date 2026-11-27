extends "res://tools/animation/retarget_leanback.gd"
## Bake the supplied Muay Thai clips onto the thug's own rest pose and proportions.
## Rebuilding replaces this library: preserve any subsequently authored method keys first.

const THUG := "res://Scenes/Enemys/thug_mid.tscn"
const MUAY_LIBRARY := "res://Assets/Anims/muay_thai_thug.tres"
const CONVERSION := "res://docs/muay_thai_conversion.json"

func run() -> void:
	assert(not FileAccess.file_exists(MUAY_LIBRARY) or "--rebuild-muay-thai" in OS.get_cmdline_user_args(), "Library already exists; explicit rebuild required")
	var conversion: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CONVERSION))
	var library := AnimationLibrary.new()
	var reports: Array = []
	for entry in conversion.clips:
		var clip_name: String = entry.animation.replace("-", "_").replace("foreward", "forward")
		# This pack starts facing +X. Align it with the thug's existing +Z clips.
		var result := bake_clip("res://" + entry.glb, entry.animation, clip_name, -90.0)
		var animation: Animation = result.animation
		if clip_name.begins_with("idle_") or clip_name.begins_with("move_"):
			animation.loop_mode = Animation.LOOP_LINEAR
		animation.set_meta("source_glb", "res://" + entry.glb)
		animation.set_meta("retarget_target", THUG)
		validate_animation(animation)
		assert(absf(animation.length - float(entry.duration)) < 0.001, "Clip duration changed")
		assert(library.add_animation(clip_name, animation) == OK)
		result.report.target = THUG
		result.report["loop"] = animation.loop_mode == Animation.LOOP_LINEAR
		result.report["first_pose_foot_forward"] = first_pose_foot_forward(animation)
		reports.append(result.report)
		print("MUAY_BAKED ", clip_name, " seconds=", animation.length, " foot_forward=", result.report.first_pose_foot_forward)
		model.free()
	assert(library.get_animation_list().size() == 11)
	assert(ResourceSaver.save(library, MUAY_LIBRARY) == OK)
	var saved := ResourceLoader.load(MUAY_LIBRARY, "AnimationLibrary", ResourceLoader.CACHE_MODE_IGNORE) as AnimationLibrary
	assert(saved != null and saved.get_animation_list().size() == 11)
	model = extract_model()
	root.add_child(model)
	skeleton = model.get_node("main/Skeleton3D")
	for key in saved.get_animation_list():
		validate_animation(saved.get_animation(key))
	save_preview(saved, "muay_thai", "res://Scenes/Enemys/muay_thai_preview.tscn", "res://.godot/muay_thai_thug_preview.glb", "idle_472672")
	var file := FileAccess.open("res://docs/muay_thai_retarget_report.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"library": MUAY_LIBRARY, "target": THUG, "clips": reports}, "\t"))
	file.close()
	model.free()
	print("MUAY_RETARGET_OK: ", saved.get_animation_list())
	quit()

func first_pose_foot_forward(animation: Animation) -> Array:
	var library := AnimationLibrary.new()
	library.add_animation("pose", animation)
	var player := AnimationPlayer.new()
	model.add_child(player)
	player.add_animation_library("", library)
	player.play("pose")
	player.seek(0.0, true)
	var forward := Vector3.ZERO
	for side in ["Left", "Right"]:
		var foot := skeleton.find_bone("mixamorig_" + side + "Foot")
		var toe := skeleton.find_bone("mixamorig_" + side + "ToeBase")
		forward += skeleton.global_basis * (skeleton.get_bone_global_pose(toe).origin - skeleton.get_bone_global_pose(foot).origin)
	forward.y = 0.0
	forward = forward.normalized()
	player.stop()
	player.free()
	skeleton.reset_bone_poses()
	return [forward.x, forward.y, forward.z]

func extract_model() -> Node3D:
	# Read only the render hierarchy, avoiding AI, combat, and scene ready callbacks.
	var packed := load(THUG) as PackedScene
	var state := packed.get_state()
	var result := Node3D.new()
	result.name = "MuayThaiThugPreview"
	var nodes := {".": result}
	var prefix := "Visuals/mixamo_base/"
	for i in state.get_node_count():
		var full := String(state.get_node_path(i)).trim_prefix("./")
		if not full.begins_with(prefix):
			continue
		var type := state.get_node_type(i)
		if type not in [&"Node3D", &"Skeleton3D", &"MeshInstance3D"]:
			continue
		var path := full.trim_prefix(prefix)
		var parent_path := path.get_base_dir()
		if parent_path.is_empty():
			parent_path = "."
		if not nodes.has(parent_path):
			continue
		var node := ClassDB.instantiate(type) as Node3D
		node.name = state.get_node_name(i)
		nodes[parent_path].add_child(node)
		nodes[path] = node
		if node is Skeleton3D:
			for p in state.get_node_property_count(i):
				var prop := String(state.get_node_property_name(i, p))
				if prop.begins_with("bones/") and prop.ends_with("/name"):
					node.add_bone(state.get_node_property_value(i, p))
		for p in state.get_node_property_count(i):
			var prop := String(state.get_node_property_name(i, p))
			if prop not in ["script", "unique_name_in_owner"]:
				node.set(prop, state.get_node_property_value(i, p))
	return result
