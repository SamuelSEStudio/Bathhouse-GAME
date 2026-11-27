extends SceneTree
## Isolate the four existing pose-only clips; leave the player's source library intact.

func _initialize() -> void:
	var source := load("res://Assets/Anims/dodge_player.tres") as AnimationLibrary
	var library := AnimationLibrary.new()
	for key in [&"w09_knee_strike", &"w09_strike_and_lift_drop", &"w12_hip_throw", &"w12_slammed_face_down"]:
		var clip := source.get_animation(key).duplicate(true) as Animation
		for track in range(clip.get_track_count() - 1, -1, -1):
			if clip.track_get_type(track) not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
				clip.remove_track(track)
		clip.loop_mode = Animation.LOOP_NONE
		library.add_animation(key, clip)
	assert(ResourceSaver.save(library, "res://Assets/Anims/throws.tres") == OK)
	print("THROW_LIBRARY_OK: ", library.get_animation_list())
	quit()
