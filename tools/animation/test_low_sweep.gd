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
	var state = machine.get_node("combat-low_sweep_kick")
	var inputs = actor.get_node("Player-combat")
	inputs._buf.clear()
	for token in [&"F", &"B", &"B", &"K"]:
		inputs._push_input(token)
	assert(inputs.resolve_attack(&"K") == state)
	# Input recognition uses a separate total-sequence window, not attack cancel timing.
	for elapsed in [0.70, 0.85]:
		inputs._buf.clear()
		var now := Time.get_ticks_msec() * 0.001
		for index in 4:
			inputs._buf.append({"i": [&"F", &"B", &"B", &"K"][index], "s": now - elapsed + elapsed * index / 3.0})
		assert((inputs.resolve_attack(&"K") == state) == (elapsed < inputs.low_sweep_input_window))
	var animator: AnimationPlayer = actor.animation_player
	assert(is_equal_approx(animator.speed_scale, 1.0))
	animator.callback_mode_method = AnimationMixer.ANIMATION_CALLBACK_MODE_METHOD_IMMEDIATE
	var clip := animator.get_animation(state.animation_name)
	var applier = actor.get_node("AttackHitboxes")
	for speed in [1.0, 1.5, 2.0]:
		animator.speed_scale = speed
		machine.change_state(state)
		var hit = applier.active_hitbox
		assert(hit != null and hit.name == &"HitBox_R_foot")
		assert(hit.data == applier.profile.find_by_move(&"LowSweep").data)
		assert(hit.activation_allowed and not hit._active)
		assert(is_equal_approx(state._attack_duration, clip.length / speed))
		for tick in 49:
			animator.advance(0.01 / speed)
		assert(not hit._active)
		animator.advance(0.02 / speed)
		assert(hit._active)
		for tick in 45:
			animator.advance(0.01 / speed)
		assert(not hit._active)
		assert(state.process_physics(state._attack_duration - 0.01) == null)
		assert(state.process_physics(0.02) == state.idle_state)
		machine.change_state(state.idle_state)
		animator.advance(0.2)
		machine.change_state(state)
		for tick in 51:
			animator.advance(0.01 / speed)
		assert(hit._active)
		machine.change_state(state.idle_state)
		assert(not hit._active)
		print("LOW_SWEEP_WIRING_OK speed=", speed)
	actor.free()
	print("LOW_SWEEP_TESTS_OK")
	quit()