extends "res://tools/animation/retarget_muay_thai.gd"
## Append the replacement source idle while preserving all user-edited clips.

const IDLE_SOURCE := "res://Assets/Anims/Muaythai/GLB/idle_sway/idle-472672.glb"
const IDLE_NAME := "idle_sway"

func fingerprint(animation: Animation) -> String:
	return var_to_bytes(animation_data(animation)).hex_encode().sha256_text()

func animation_data(animation: Animation) -> Array:
	var result: Array = [animation.resource_name, animation.length, animation.loop_mode, animation.step]
	for track in animation.get_track_count():
		result.append([animation.track_get_type(track), animation.track_get_path(track), animation.track_get_interpolation_type(track), animation.track_get_interpolation_loop_wrap(track), animation.track_is_enabled(track)])
		for key in animation.track_get_key_count(track):
			result.append([animation.track_get_key_time(track, key), animation.track_get_key_transition(track, key), animation.track_get_key_value(track, key)])
	for meta in animation.get_meta_list():
		result.append([meta, animation.get_meta(meta)])
	return result

func motion_metrics(animation: Animation) -> Dictionary:
	var library := AnimationLibrary.new()
	library.add_animation("sample", animation)
	var player := AnimationPlayer.new()
	model.add_child(player)
	player.add_animation_library("", library)
	player.play("sample", 0.0)
	var positions: Dictionary = {}
	for bone in ["Hips", "Head", "LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase"]:
		positions[bone] = []
	for frame in range(int(ceil(animation.length * FPS)) + 1):
		player.seek(minf(frame / FPS, animation.length - 0.00001), true)
		for key in positions:
			var bone := skeleton.find_bone("mixamorig_" + key)
			var pos := skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
			positions[key].append(pos)
	var metrics: Dictionary = {}
	for key in positions:
		var maximum := 0.0
		var initial: Vector3 = positions[key][0]
		for point: Vector3 in positions[key]:
			maximum = maxf(maximum, Vector2(point.x - initial.x, point.z - initial.z).length())
		var final: Vector3 = positions[key][-1]
		metrics[key] = {"max_horizontal_displacement_m": maximum, "loop_seam_m": initial.distance_to(final)}
	player.stop()
	player.free()
	skeleton.reset_bone_poses()
	return metrics

func run() -> void:
	var library := load(MUAY_LIBRARY) as AnimationLibrary
	assert(library != null and not library.has_animation(IDLE_NAME))
	assert(library.has_animation("idle"), "Expected the user's renamed idle clip")
	var fingerprints: Dictionary = {}
	for key in library.get_animation_list():
		fingerprints[key] = fingerprint(library.get_animation(key))
	assert(ResourceSaver.save(library, "res://.godot/muay_thai_before_idle_sway.tres") == OK)
	var result := bake_clip(IDLE_SOURCE, "idle-472672", IDLE_NAME, -90.0)
	var animation: Animation = result.animation
	animation.loop_mode = Animation.LOOP_LINEAR
	animation.set_meta("source_glb", IDLE_SOURCE)
	animation.set_meta("retarget_target", THUG)
	validate_animation(animation)
	result.report.target = THUG
	result.report["loop"] = true
	result.report["old_idle_motion"] = motion_metrics(library.get_animation("idle"))
	result.report["new_idle_motion"] = motion_metrics(animation)
	result.report["first_pose_foot_forward"] = first_pose_foot_forward(animation)
	print("IDLE_MOTION_COMPARISON ", JSON.stringify({"old": result.report.old_idle_motion, "new": result.report.new_idle_motion}))
	assert(library.add_animation(IDLE_NAME, animation) == OK)
	assert(ResourceSaver.save(library, MUAY_LIBRARY) == OK)
	var saved := ResourceLoader.load(MUAY_LIBRARY, "AnimationLibrary", ResourceLoader.CACHE_MODE_IGNORE) as AnimationLibrary
	assert(saved.get_animation_list().size() == fingerprints.size() + 1)
	for key in fingerprints:
		assert(fingerprint(saved.get_animation(key)) == fingerprints[key], "Existing clip changed: " + key)
	validate_animation(saved.get_animation(IDLE_NAME))
	var comparison := AnimationLibrary.new()
	comparison.add_animation("old_idle", saved.get_animation("idle"))
	comparison.add_animation(IDLE_NAME, saved.get_animation(IDLE_NAME))
	save_preview(comparison, "muay_thai", "res://.godot/muay_idle_comparison.tscn", "res://.godot/muay_idle_comparison.glb", IDLE_NAME)
	model.free()
	model = extract_model()
	root.add_child(model)
	skeleton = model.get_node("main/Skeleton3D")
	save_preview(saved, "muay_thai", "res://Scenes/Enemys/muay_thai_preview.tscn", "res://.godot/muay_thai_thug_preview.glb", IDLE_NAME)
	var file := FileAccess.open("res://docs/muay_thai_idle_retarget_report.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"library": MUAY_LIBRARY, "preserved_clips": fingerprints.keys(), "clip": result.report}, "\t") + "\n")
	file.close()
	model.free()
	print("MUAY_IDLE_APPEND_OK clips=", saved.get_animation_list().size(), " preserved=", fingerprints.size())
	quit()
