extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var actor = load("res://Scenes/Player/player.tscn").instantiate()
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	actor.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	root.add_child(actor)
	await physics_frame
	var machine = actor.get_node("controllers/state_machine")
	var first = machine.get_node("combat-back_hook")
	var second = machine.get_node("combat-back_hookstep2")
	assert(first.follow_up_enabled and first.follow_up_state == second)
	assert(first.follow_up_button == &"Punch")
	assert(second.animation_name == "dodge/lowcut_l")
	var applier = actor.get_node("AttackHitboxes")
	assert(applier.profile.find_by_move(&"BackHook").data != null)
	assert(applier.profile.find_by_move(&"lowcut_l").data != null)
	var debug = load("res://Scripts/UI/Debug/combat_overlap_debug.gd").new()
	root.add_child(debug)
	debug.set_combo_windows_enabled(true)
	debug._refresh_boxes()
	for action in [&"Punch", &"Kick"]:
		first.follow_up_button = action
		machine.change_state(first)
		assert(is_equal_approx(first._attack_section.start, 1.28))
		assert(is_equal_approx(first._attack_section.end, 1.87))
		assert(is_equal_approx(first._attack_duration, 0.59))
		var window: Vector2 = first.attack_cancel_window(first.follow_up_open, first.follow_up_close)
		assert(is_zero_approx(window.x) and is_equal_approx(window.y, 0.59))
		machine.process_physics(0.15)
		assert(first.can_accept_combo_input())
		assert(debug._combo_window_open(applier.active_hitbox))
		var wrong := InputEventAction.new()
		wrong.action = &"Kick" if action == &"Punch" else &"Punch"
		wrong.pressed = true
		machine.process_input(wrong)
		assert(machine.current_state == first)
		# Exercise the configured physical keyboard binding, not just an action event.
		var keyboard: InputEventKey
		for binding in InputMap.action_get_events(action):
			if binding is InputEventKey:
				keyboard = binding.duplicate()
				break
		assert(keyboard != null)
		keyboard.pressed = true
		machine.process_input(keyboard)
		assert(machine.current_state == second)
		assert(actor.animation_player.current_animation == "dodge/lowcut_l")
		assert(applier.active_move == &"lowcut_l" and applier.active_hitbox.activation_allowed)
		assert(applier.active_hitbox.data == applier.profile.find_by_move(&"lowcut_l").data)
		print("BACK_HOOK_FOLLOW_UP_OK action=", action, " target=", second.name)
	# Inspect authored hit events without adding or moving any keys.
	var clip: Animation = actor.animation_player.get_animation("dodge/lowcut_l")
	for track in clip.get_track_count():
		if clip.track_get_type(track) == Animation.TYPE_METHOD:
			for key in clip.track_get_key_count(track):
				print("LOWCUT_EVENT ", clip.track_get_key_time(track, key), " ", clip.track_get_key_value(track, key))
	machine.change_state(second.idle_state)
	debug.free()
	actor.free()
	print("BACK_HOOK_SAVED_WIRING_TESTS_OK")
	quit()
