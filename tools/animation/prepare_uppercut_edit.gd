extends "res://tools/animation/retarget_dodges.gd"
## Preserve the original and export just this clip on the player's actual rig.

func run() -> void:
	var folder := "res://tools/animation/uppercut_edit"
	DirAccess.make_dir_recursive_absolute(folder)
	FileAccess.open(folder + "/.gdignore", FileAccess.WRITE).store_string("")
	var library := load("res://Assets/Anims/dodge_player.tres") as AnimationLibrary
	var clip := library.get_animation("forward_uppercut_r")
	var original_path := folder + "/original.tres"
	if FileAccess.file_exists(original_path):
		clip = load(original_path) as Animation
	else:
		assert(ResourceSaver.save(clip, original_path) == OK)
	var times: Array = []
	for key in clip.track_get_key_count(1):
		times.append(clip.track_get_key_time(1,key))
	FileAccess.open(folder + "/input.json", FileAccess.WRITE).store_string(JSON.stringify({"key_times":times,"fingerprint":animation_fingerprint(clip)},"\t"))
	model = extract_model()
	root.add_child(model)
	skeleton = model.get_node("main/Skeleton3D")
	var single := AnimationLibrary.new()
	single.add_animation("forward_uppercut_r",clip)
	save_preview(single,"dodge","res://.godot/uppercut_original_preview.tscn","res://.godot/uppercut_original.glb","forward_uppercut_r")
	model.free()
	print("UPPERCUT_PREPARE_OK")
	quit()
