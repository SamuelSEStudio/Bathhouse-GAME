extends "res://tools/animation/retarget_dodges.gd"
## Align this batch's side-facing source clips; preserve all existing authored clips.
func run() -> void:
	assert("--only-new" in OS.get_cmdline_user_args())
	var library := load("res://Assets/Anims/dodge_player.tres") as AnimationLibrary
	var corrected := ["heavy_attack1", "step_backward_460323", "step_forward_460324"]
	var before: Dictionary = {}
	for key in library.get_animation_list():
		before[key] = animation_fingerprint(library.get_animation(key))
	model = extract_model()
	root.add_child(model)
	skeleton = model.get_node("main/Skeleton3D")
	var report_path := "res://docs/dodge_retarget_report.json"
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(report_path))
	for key in corrected:
		var clip := library.get_animation(key)
		var delta := -90.0 - float(clip.get_meta("retarget_yaw_degrees", 0.0))
		if is_zero_approx(delta):
			continue
		apply_facing_yaw(clip, -90.0)
		validate_animation(clip)
		for entry in report.clips:
			if entry.clip == key:
				rotate_report_samples(entry, delta)
	assert(ResourceSaver.save(library, "res://Assets/Anims/dodge_player.tres") == OK)
	var saved := ResourceLoader.load("res://Assets/Anims/dodge_player.tres", "AnimationLibrary", ResourceLoader.CACHE_MODE_IGNORE) as AnimationLibrary
	for key in before:
		if key not in corrected:
			assert(animation_fingerprint(saved.get_animation(key)) == before[key])
	var file := FileAccess.open(report_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	model.free()
	print("BATCH_1021_FACING_OK")
	super.run()