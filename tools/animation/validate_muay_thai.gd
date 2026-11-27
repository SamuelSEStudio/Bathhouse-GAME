extends SceneTree
## Validate the saved library through the actual thug AnimationPlayer and skeleton.

func _initialize() -> void:
	call_deferred("run")

func strip_scripts(node: Node) -> void:
	for child in node.get_children():
		strip_scripts(child)
	node.set_script(null)

func run() -> void:
	var scene := load("res://Scenes/Enemys/thug_mid.tscn") as PackedScene
	assert(scene != null)
	var actor := scene.instantiate()
	assert(actor.get_node("controllers/state_machine/E-Combat_Idle").get("animation_name") == "muay_thai/idle_sway")
	strip_scripts(actor)
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(actor)
	var player := actor.get_node("Visuals/mixamo_base/AnimationPlayer") as AnimationPlayer
	var skeleton := actor.get_node("Visuals/mixamo_base/main/Skeleton3D") as Skeleton3D
	for name in ["animations_extra", "anims_again", "throws", "muay_thai"]:
		assert(player.has_animation_library(name), "Missing thug library: " + name)
	var library := player.get_animation_library("muay_thai")
	var conversion: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://docs/muay_thai_conversion.json"))
	var additional: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://docs/muay_thai_idle_conversion.json"))
	conversion.clips.append_array(additional.clips)
	conversion.archives.append_array(additional.archives)
	assert(library.get_animation_list().size() == conversion.clips.size())
	var checked := 0
	var samples := 0
	for entry in conversion.clips:
		# Match provenance so user-renamed clips remain valid.
		var name := ""
		for candidate in library.get_animation_list():
			if library.get_animation(candidate).get_meta("source_glb", "") == "res://" + entry.glb:
				assert(name.is_empty(), "Ambiguous source clip")
				name = candidate
		assert(not name.is_empty(), "Source not represented in library: " + entry.glb)
		assert(FileAccess.get_sha256("res://" + entry.glb) == entry.glb_sha256)
		assert(player.has_animation("muay_thai/" + name))
		var anim := library.get_animation(name)
		assert(absf(anim.length - float(entry.duration)) < 0.001)
		assert(anim.get_track_count() == skeleton.get_bone_count() * 3)
		assert(is_equal_approx(float(anim.get_meta("retarget_yaw_degrees")), -90.0))
		var should_loop := name == "idle" or name.begins_with("idle_") or name.begins_with("move_")
		assert((anim.loop_mode == Animation.LOOP_LINEAR) == should_loop)
		for track in anim.get_track_count():
			assert(anim.track_get_type(track) in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D])
			var path := anim.track_get_path(track)
			assert(path.get_concatenated_names() == "main/Skeleton3D")
			assert(skeleton.find_bone(path.get_subname(0)) >= 0)
			assert(anim.track_get_key_count(track) > 0)
		# Disable crossfade only for exact sampling; retain the scene's authored blend.
		player.play("muay_thai/" + name, 0.0)
		for frame in range(int(ceil(anim.length * 30.0)) + 1):
			var time := minf(frame / 30.0, anim.length - 0.00001)
			player.seek(time, true)
			for bone in skeleton.get_bone_count():
				var pose := skeleton.get_bone_global_pose(bone)
				assert(pose.is_finite(), "Invalid bone pose in " + name)
				var expected := anim.rotation_track_interpolate(bone * 3 + 1, time)
				var actual := skeleton.get_bone_pose_rotation(bone)
				if absf(expected.dot(actual)) <= 0.9999:
					printerr("POSE_MISMATCH clip=", name, " time=", time, " bone=", skeleton.get_bone_name(bone), " expected=", expected, " actual=", actual, " dot=", expected.dot(actual))
					quit(1)
					return
			assert(skeleton.get_bone_pose_position(0).distance_to(anim.position_track_interpolate(0, time)) < 0.001)
			samples += 1
		player.stop()
		checked += 1
	for archive in conversion.archives:
		assert(FileAccess.get_sha256("res://" + archive.path) == archive.sha256)
	actor.free()
	var report := {"clips": checked, "sampled_poses": samples, "target_scene": "res://Scenes/Enemys/thug_mid.tscn", "all_tracks_resolved": true, "durations_preserved": true, "source_hashes_verified": true}
	var file := FileAccess.open("res://docs/muay_thai_validation.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	print("MUAY_VALIDATION_OK clips=", checked, " sampled_poses=", samples)
	quit()
