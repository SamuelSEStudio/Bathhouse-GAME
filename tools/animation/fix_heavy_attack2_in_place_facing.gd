extends "res://tools/animation/retarget_dodges.gd"
## Correct only this saved clip; preserve all authored events and other animations.
## Run with -- --only-new so the inherited final step only refreshes the preview.

func without_root_motion(animation: Animation) -> String:
	var copy := animation.duplicate() as Animation
	for track in range(copy.get_track_count() - 1, -1, -1):
		if copy.track_get_path(track) == NodePath("main/Skeleton3D:mixamorig_Hips") and copy.track_get_type(track) in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D]:
			copy.remove_track(track)
	return animation_fingerprint(copy)

func run() -> void:
	assert("--only-new" in OS.get_cmdline_user_args())
	var path := "res://Assets/Anims/dodge_player.tres"
	var library := load(path) as AnimationLibrary
	var clip := library.get_animation("heavy_attack2_460313_in_place")
	var previous := float(clip.get_meta("retarget_yaw_degrees", 0.0))
	if is_equal_approx(previous, -90.0):
		print("HEAVY2_IN_PLACE_FACING_ALREADY_CORRECTED")
		quit()
		return
	assert(is_zero_approx(previous) or is_equal_approx(previous, 90.0), "Unexpected previous facing correction")
	var delta := -90.0 - previous
	if not FileAccess.file_exists("res://.godot/dodge_before_heavy2_in_place_facing.tres"):
		assert(ResourceSaver.save(library, "res://.godot/dodge_before_heavy2_in_place_facing.tres") == OK)
	var before: Dictionary = {}
	for name in library.get_animation_list():
		before[name] = animation_fingerprint(library.get_animation(name))
	var unchanged_tracks := without_root_motion(clip)
	var original := clip.duplicate() as Animation
	model = extract_model()
	root.add_child(model)
	skeleton = model.get_node("main/Skeleton3D")
	apply_facing_yaw(clip, -90.0)
	assert(without_root_motion(clip) == unchanged_tracks, "Non-root tracks changed")
	var world_yaw := Basis(Vector3.UP, deg_to_rad(delta))
	var world_basis := skeleton.global_basis.orthonormalized()
	for time in [0.0, clip.length / 2.0, clip.length]:
		var old_basis := world_basis * Basis(original.rotation_track_interpolate(1, time))
		var new_basis := world_basis * Basis(clip.rotation_track_interpolate(1, time))
		assert(new_basis.is_equal_approx(world_yaw * old_basis))
		var old_pos := skeleton.global_basis * original.position_track_interpolate(0, time)
		var new_pos := skeleton.global_basis * clip.position_track_interpolate(0, time)
		assert(new_pos.distance_to(world_yaw * old_pos) < 0.0001)
	validate_animation(clip)
	assert(ResourceSaver.save(library, path) == OK)
	var reloaded := ResourceLoader.load(path, "AnimationLibrary", ResourceLoader.CACHE_MODE_IGNORE) as AnimationLibrary
	for name in before:
		if name != "heavy_attack2_460313_in_place":
			assert(animation_fingerprint(reloaded.get_animation(name)) == before[name], "Other animation changed: " + name)
	assert(without_root_motion(reloaded.get_animation("heavy_attack2_460313_in_place")) == unchanged_tracks)
	var report_path := "res://docs/dodge_retarget_report.json"
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(report_path))
	for entry in report.clips:
		if entry.clip == "heavy_attack2_460313_in_place":
			rotate_report_samples(entry, delta)
	var report_file := FileAccess.open(report_path, FileAccess.WRITE)
	report_file.store_string(JSON.stringify(report, "\t"))
	report_file.close()
	model.free()
	print("HEAVY2_IN_PLACE_FACING_CORRECTION_OK other_clips=", before.size() - 1)
	super.run()
