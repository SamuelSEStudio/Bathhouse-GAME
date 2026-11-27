extends "res://tools/animation/append_muay_thai_idle.gd"
## Level both soles in idle_sway, preserving yaw, body motion, events and all other clips.
## Default writes a review candidate. Pass -- --apply to install the validated result.

const EDIT_DIR := "res://tools/animation/muay_idle_feet_edit"
const FOOT_BONES := ["mixamorig_LeftFoot", "mixamorig_LeftToeBase", "mixamorig_RightFoot", "mixamorig_RightToeBase"]

func world_pose(bone: int) -> Transform3D:
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone)

func sample_pose(animation: Animation, time: float) -> void:
	for bone in skeleton.get_bone_count():
		var path := NodePath("main/Skeleton3D:" + String(skeleton.get_bone_name(bone)))
		skeleton.set_bone_pose_position(bone, animation.position_track_interpolate(animation.find_track(path, Animation.TYPE_POSITION_3D), time))
		skeleton.set_bone_pose_rotation(bone, animation.rotation_track_interpolate(animation.find_track(path, Animation.TYPE_ROTATION_3D), time))
		skeleton.set_bone_pose_scale(bone, animation.scale_track_interpolate(animation.find_track(path, Animation.TYPE_SCALE_3D), time))
	skeleton.force_update_all_bone_transforms()

func without_feet(animation: Animation) -> String:
	var copy := animation.duplicate() as Animation
	for track in range(copy.get_track_count() - 1, -1, -1):
		if copy.track_get_type(track) == Animation.TYPE_ROTATION_3D and String(copy.track_get_path(track).get_subname(0)) in FOOT_BONES:
			copy.remove_track(track)
	return fingerprint(copy)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(EDIT_DIR)
	FileAccess.open(EDIT_DIR + "/.gdignore", FileAccess.WRITE).store_string("")
	var library := load(MUAY_LIBRARY) as AnimationLibrary
	var current := library.get_animation(IDLE_NAME)
	var backup := EDIT_DIR + "/original.tres"
	if not FileAccess.file_exists(backup):
		assert(ResourceSaver.save(current, backup) == OK)
	var original := load(backup) as Animation
	assert(without_feet(original) == without_feet(current), "Idle changed since preparation")
	var candidate := current.duplicate(true) as Animation
	model = extract_model()
	root.add_child(model)
	skeleton = model.get_node("main/Skeleton3D")
	var sole_up: Dictionary = {}
	var before_angles: Dictionary = {}
	var after_angles: Dictionary = {}
	for name in FOOT_BONES:
		var bone := skeleton.find_bone(name)
		var rest := skeleton.global_transform * skeleton.get_bone_global_rest(bone)
		# The skinned model's bind pose defines a level sole. Retain its anatomical
		# foot-bone inclination instead of forcing the foot-to-toe bone axis horizontal.
		sole_up[name] = rest.basis.orthonormalized().inverse() * Vector3.UP
		before_angles[name] = 0.0
		after_angles[name] = 0.0
	var time_track := original.find_track(NodePath("main/Skeleton3D:mixamorig_LeftFoot"), Animation.TYPE_ROTATION_3D)
	var keys: Array = []
	for key in original.track_get_key_count(time_track):
		var time := original.track_get_key_time(time_track, key)
		sample_pose(original, time)
		for name in FOOT_BONES:
			var bone := skeleton.find_bone(name)
			var basis := world_pose(bone).basis.orthonormalized()
			var up: Vector3 = (basis * sole_up[name]).normalized()
			before_angles[name] = maxf(before_angles[name], rad_to_deg(up.angle_to(Vector3.UP)))
			var desired := Basis(Quaternion(up, Vector3.UP)) * basis
			var parent_basis := world_pose(skeleton.get_bone_parent(bone)).basis.orthonormalized()
			var rotation := (parent_basis.inverse() * desired).orthonormalized().get_rotation_quaternion().normalized()
			var track := candidate.find_track(NodePath("main/Skeleton3D:" + name), Animation.TYPE_ROTATION_3D)
			var index := candidate.track_find_key(track, time, Animation.FIND_MODE_APPROX)
			assert(index >= 0)
			candidate.track_set_key_value(track, index, rotation)
			skeleton.set_bone_pose_rotation(bone, rotation)
			skeleton.force_update_all_bone_transforms()
			keys.append({"time": time, "bone": name, "rotation": [rotation.x, rotation.y, rotation.z, rotation.w]})
		sample_pose(candidate, time)
		for name in FOOT_BONES:
			var up: Vector3 = (world_pose(skeleton.find_bone(name)).basis.orthonormalized() * sole_up[name]).normalized()
			var angle := rad_to_deg(up.angle_to(Vector3.UP))
			after_angles[name] = maxf(after_angles[name], angle)
			assert(angle < 0.01, "Sole is not level")
	assert(without_feet(candidate) == without_feet(current), "Unrelated pose tracks or events changed")
	validate_animation(candidate)
	assert(ResourceSaver.save(candidate, EDIT_DIR + "/flatter.tres") == OK)
	var comparison := AnimationLibrary.new()
	comparison.add_animation("before", original)
	comparison.add_animation("flatter", candidate)
	save_preview(comparison, "muay_thai", "res://.godot/muay_feet_comparison.tscn", "res://.godot/muay_feet_comparison.glb", "flatter")
	model.free()
	FileAccess.open(EDIT_DIR + "/correction.json", FileAccess.WRITE).store_string(JSON.stringify({"clip": IDLE_NAME, "before_max_tilt_degrees": before_angles, "after_max_tilt_degrees": after_angles, "unrelated_tracks_preserved": true, "keys": keys}, "\t") + "\n")
	print("MUAY_FEET_CANDIDATE_OK before=", before_angles, " after=", after_angles)
	if "--apply" in OS.get_cmdline_user_args():
		var before: Dictionary = {}
		for name in library.get_animation_list():
			before[name] = fingerprint(library.get_animation(name))
		library.remove_animation(IDLE_NAME)
		library.add_animation(IDLE_NAME, candidate)
		assert(ResourceSaver.save(library, MUAY_LIBRARY) == OK)
		var reload := ResourceLoader.load(MUAY_LIBRARY, "AnimationLibrary", ResourceLoader.CACHE_MODE_IGNORE) as AnimationLibrary
		for name in before:
			if name != IDLE_NAME:
				assert(fingerprint(reload.get_animation(name)) == before[name], "Other clip changed")
		assert(without_feet(reload.get_animation(IDLE_NAME)) == without_feet(original))
		model = extract_model()
		root.add_child(model)
		skeleton = model.get_node("main/Skeleton3D")
		save_preview(reload, "muay_thai", "res://Scenes/Enemys/muay_thai_preview.tscn", "res://.godot/muay_thai_thug_preview.glb", IDLE_NAME)
		model.free()
		print("MUAY_FEET_APPLIED_OK")
	quit()
