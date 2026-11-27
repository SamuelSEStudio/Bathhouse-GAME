extends "res://tools/animation/retarget_leanback.gd"
## Rebuild the complete dodge library from the explicitly selected source clips.

func run() -> void:
	var jobs: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tools/animation/dodge_clips.json"))
	var library := AnimationLibrary.new()
	var reports: Array = []
	var destination := "res://Assets/Anims/dodge_player.tres"
	var only_new := "--only-new" in OS.get_cmdline_user_args()
	var fingerprints: Dictionary = {}
	if only_new and FileAccess.file_exists(destination):
		library = load(destination) as AnimationLibrary
		assert(ResourceSaver.save(library, "res://.godot/dodge_before_append.tres") == OK)
		for clip in library.get_animation_list():
			fingerprints[clip] = animation_fingerprint(library.get_animation(clip))
		if FileAccess.file_exists("res://docs/dodge_retarget_report.json"):
			reports = JSON.parse_string(FileAccess.get_file_as_string("res://docs/dodge_retarget_report.json")).clips
	for job in jobs:
		if only_new and library.has_animation(job.name):
			print("PRESERVED ", job.name)
			continue
		assert(not library.has_animation(job.name), "Duplicate output clip")
		var result := bake_clip(job.source, job.animation, job.name, float(job.get("yaw_degrees", 0.0)))
		if job.has("arm_rotation_edit"):
			apply_arm_rotation_edit(result.animation,job.arm_rotation_edit)
			result.report["arm_rotation_edit"] = job.arm_rotation_edit
		validate_animation(result.animation)
		assert(library.add_animation(job.name, result.animation) == OK)
		reports.append(result.report)
		print("BAKED ", job.name, " source rig=", result.report.source_rig, " seconds=", result.report.duration)
		model.free()
	assert(ResourceSaver.save(library, destination) == OK)
	var reload := ResourceLoader.load(destination, "AnimationLibrary", ResourceLoader.CACHE_MODE_IGNORE) as AnimationLibrary
	for job in jobs:
		assert(reload.has_animation(job.name))
	for clip in fingerprints:
		assert(animation_fingerprint(reload.get_animation(clip)) == fingerprints[clip], "Existing animation changed: " + clip)
	model = extract_model()
	model.name = "DodgePreview"
	root.add_child(model)
	skeleton = model.get_node("main/Skeleton3D")
	for clip in reload.get_animation_list():
		validate_animation(reload.get_animation(clip))
	save_preview(reload, "dodge", "res://Scenes/Player/dodge_preview.tscn", "res://.godot/dodge_preview.glb", "lean_left")
	model.set_script(load("res://Scenes/Player/dodge_preview.gd"))
	var preview := PackedScene.new()
	assert(preview.pack(model) == OK)
	assert(ResourceSaver.save(preview, "res://Scenes/Player/dodge_preview.tscn") == OK)
	var file := FileAccess.open("res://docs/dodge_retarget_report.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"library": destination, "clips": reports}, "\t"))
	file.close()
	model.free()
	print("DODGE_RETARGET_OK: ", reload.get_animation_list())
	quit()

func apply_arm_rotation_edit(animation: Animation, path: String) -> void:
	# Saved Blender correction on the retargeted rig. Only its three arm rotation
	# tracks are replaced; source changes fail validation rather than misapply it.
	var edit: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(is_equal_approx(animation.length,float(edit.length)))
	for entry in edit["keys"]:
		assert(entry.bone in ["mixamorig_RightArm","mixamorig_RightForeArm","mixamorig_RightHand"])
		var track := animation.find_track(NodePath("main/Skeleton3D:"+entry.bone),Animation.TYPE_ROTATION_3D)
		assert(track >= 0)
		var key := animation.track_find_key(track,float(entry.time),Animation.FIND_MODE_APPROX)
		assert(key >= 0)
		var before: Array = entry.original
		var expected := Quaternion(before[0],before[1],before[2],before[3])
		var actual: Quaternion = animation.track_get_key_value(track,key)
		assert(absf(actual.dot(expected)) > 0.99999,"Source arm pose changed; regenerate Blender edit")
		var after: Array = entry.corrected
		animation.track_set_key_value(track,key,Quaternion(after[0],after[1],after[2],after[3]))
	animation.set_meta("uppercut_central_edit",path)

func animation_fingerprint(animation: Animation) -> String:
	var data: Array = [animation.resource_name, animation.length, animation.loop_mode, animation.step]
	for track in animation.get_track_count():
		data.append([animation.track_get_type(track), animation.track_get_path(track), animation.track_get_interpolation_type(track), animation.track_get_interpolation_loop_wrap(track), animation.track_is_enabled(track)])
		for key in animation.track_get_key_count(track):
			data.append([animation.track_get_key_time(track, key), animation.track_get_key_transition(track, key), animation.track_get_key_value(track, key)])
	return var_to_str(data).sha256_text()
