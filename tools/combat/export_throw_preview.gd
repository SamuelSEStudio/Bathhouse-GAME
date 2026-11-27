extends "res://tools/animation/retarget_leanback.gd"

func run() -> void:
	model = extract_model()
	root.add_child(model)
	skeleton = model.get_node("main/Skeleton3D")
	skeleton.reset_bone_poses()
	var animator := AnimationPlayer.new()
	model.add_child(animator)
	animator.add_animation_library("throws", load("res://Assets/Anims/throws.tres"))
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	assert(document.append_from_scene(model, state) == OK)
	assert(document.write_to_filesystem(state, "res://.godot/throw_preview.glb") == OK)
	var data: Array = []
	for path in ["res://Resources/Throws/W12_HipThrow.tres", "res://Resources/Throws/W09_KneeLift.tres"]:
		var settings = load(path)
		var samples: Array = []
		for time in [settings.contact_time, settings.impact_time - 0.6, settings.impact_time - 0.3, settings.impact_time]:
			var offset: Vector2 = settings.offset_at(time)
			samples.append({"time": time, "forward": offset.x, "side": offset.y})
		data.append({"attacker": settings.attacker_animation, "victim": settings.victim_animation, "samples": samples})
	var file := FileAccess.open("res://.godot/throw_preview.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	model.free()
	print("THROW_PREVIEW_EXPORT_OK")
	quit()
