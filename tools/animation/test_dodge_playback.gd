extends SceneTree
## Integration checks against the saved player, its real states, and animation library.

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# A level instance must inherit the player's assignments, not old overrides.
	var practice_scene := load("res://Scenes/Levels/world_park_practice.tscn") as PackedScene
	var practice := practice_scene.instantiate()
	var practice_dodge = practice.get_node("Player/controllers/state_machine/dodge")
	assert(practice_dodge.back_dodge_anim == &"dodge/lean_back")
	assert(practice_dodge.side_in_dodge_anim == &"dodge/lean_left")
	assert(practice_dodge.side_out_dodge_anim == &"dodge/lean_right")
	assert(practice_dodge.side_in_playback != null and practice_dodge.side_out_playback != null)
	practice.free()
	print("PRACTICE_DODGE_INHERITANCE_OK")
	var packed := load("res://Scenes/Player/player.tscn") as PackedScene
	assert(packed != null)
	var player = packed.instantiate()
	player.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	player.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(player)
	await physics_frame
	await process_frame
	var dodge = player.get_node("controllers/state_machine/dodge")
	var animator: AnimationPlayer = player.animation_player
	assert(animator.has_animation_library("dodge"))
	var jobs: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tools/animation/dodge_clips.json"))
	for job in jobs:
		assert(animator.has_animation("dodge/" + job.name))
	var combatant = player.get_node("Combatant")
	# Both input layouts must keep selecting the original forward/side semantics.
	for orbit in [false, true]:
		player.combat_movement_style = 1 if orbit else 0
		assert(player.is_orbit_target_relative_combat() == orbit)
		var expected: Dictionary = {"Backward": "dodge/lean_back", "Left": "dodge/lean_left", "Right": "dodge/lean_right"} if orbit else {"Left": "dodge/lean_back", "Forward": "dodge/lean_left", "Backward": "dodge/lean_right"}
		for action in expected:
			Input.action_press(action)
			assert(String(dodge._get_dodge_animation()) == expected[action])
			dodge.enter()
			var settings = dodge._settings_for(dodge._get_dodge_direction())
			var section: Dictionary = settings.resolve(animator.get_animation(expected[action]).length)
			assert(animator.current_animation == expected[action])
			assert(is_equal_approx(animator.current_animation_position, section.start))
			assert(is_equal_approx(animator.get_section_end_time(), section.end))
			assert(is_equal_approx(animator.get_playing_speed(), section.speed))
			assert(is_equal_approx(dodge._time_left, section.duration))
			assert(not combatant.has_i_frames)
			dodge._elapsed = 0.1
			dodge._update_invincibility()
			assert(combatant.has_i_frames)
			dodge._elapsed = 0.25
			dodge._update_invincibility()
			assert(not combatant.has_i_frames)
			animator.advance(0.2)
			assert(animator.current_animation_position > section.start)
			dodge.exit()
			assert(not combatant.has_i_frames)
			dodge.enter()
			assert(is_equal_approx(animator.current_animation_position, section.start), "Repeated dodge did not restart")
			assert(is_equal_approx(dodge._elapsed, 0.0))
			# Expiration still chooses a following state and exit clears invulnerability.
			assert(dodge.process_physics(section.duration + 0.01) != null)
			dodge.exit()
			Input.action_release(action)
			print("DODGE_CASE_OK orbit=", orbit, " action=", action, " duration=", section.duration)
		# A move with no per-move resource retains the existing shared duration.
		dodge.enter()
		assert(animator.current_animation == dodge.neutral_dodge_anim)
		assert(not animator.has_section())
		assert(is_equal_approx(dodge._time_left, dodge.dodge_duration))
		dodge.exit()
	var config = load("res://Scripts/Game-Wide/Combat/DodgePlaybackSettings.gd").new()
	config.start_time = 99.0
	config.end_time = 0.1
	config.playback_speed = 0.0
	var bounded: Dictionary = config.resolve(2.0)
	assert(bounded.start < bounded.end and bounded.end <= 2.0 and bounded.speed > 0.0)
	config.start_time = 0.5
	config.end_time = 1.5
	config.playback_speed = 2.0
	assert(is_equal_approx(config.resolve(2.0).duration, 0.5))
	assert(is_equal_approx(config.resolve(2.0, 0.5).duration, 1.0))
	config.duration_override = 0.75
	assert(is_equal_approx(config.resolve(2.0).duration, 0.75))
	player.free()
	var preview = load("res://Scenes/Player/dodge_preview.tscn").instantiate()
	root.add_child(preview)
	assert(preview.clips.size() == jobs.size())
	assert(preview.selector.item_count == jobs.size())
	for index in preview.clips.size():
		preview._select_clip(index)
		assert(preview.animator.current_animation == "dodge/" + preview.clips[index])
		if not preview.SETTINGS.has(preview.clips[index]):
			assert(not preview.animator.has_section())
	preview.free()
	print("DODGE_LIBRARY_PREVIEW_OK")
	print("DODGE_PLAYBACK_TESTS_OK")
	quit()
