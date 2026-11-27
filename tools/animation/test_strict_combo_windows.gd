extends SceneTree
# Regression for restoring buffered behaviour; retained filename for existing commands.

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var actor = load("res://Scenes/Player/player.tscn").instantiate()
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	actor.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	root.add_child(actor)
	await physics_frame
	var combo = actor.get_node("controllers/state_machine/String_combo_state")
	combo.combo_ref = null
	actor.get_node("controllers/state_machine").change_state(combo)
	var debug = load("res://Scripts/UI/Debug/combat_overlap_debug.gd").new()
	root.add_child(debug)
	debug.set_combo_windows_enabled(true)
	debug._refresh_boxes()
	assert(is_equal_approx(combo.steps[1].cancel_open, 0.72))
	assert(is_equal_approx(combo.steps[1].cancel_close, 0.88))
	assert(is_equal_approx(combo.late_chain_grace, 0.18))
	var punch := InputEventAction.new()
	punch.action = &"Punch"
	punch.pressed = true
	# For every saved step compare purple with real buffered input outcomes.
	var cases := 0
	for index in combo.steps.size():
		for fraction in [0.0, 0.25, 0.75, 0.99]:
			for button in [&"P", &"K"]:
				combo._advance_to_step(index)
				combo._t = combo._step_duration * fraction
				var step_data = combo.steps[index]
				var next: int = step_data.next_on_p if button == &"P" else step_data.next_on_k
				var expected: bool = step_data.next_on_p >= 0 or step_data.next_on_k >= 0
				var hit = actor.get_node("AttackHitboxes").active_hitbox
				debug._process(0.0)
				var visual: MeshInstance3D = debug._boxes[hit.get_instance_id()].visual
				assert(combo.can_accept_combo_input() == expected)
				assert((visual.visible and visual.material_override.albedo_color == debug.COMBO_WINDOW) == expected)
				assert(combo._queued_button == &"", "Debug must not queue input")
				var event := InputEventAction.new()
				event.action = &"Punch" if button == &"P" else &"Kick"
				event.pressed = true
				combo.process_input(event)
				var result: State = null
				for tick in 300:
					result = combo.process_physics(1.0 / 60.0)
					if result != null or combo._step_index != index:
						break
				assert(combo._step_index == (next if next >= 0 else index))
				assert((result == null) == (next >= 0))
				cases += 1
	# Reproduce the four cases recorded before the unwanted timing changes.
	for index in [0, 1]:
		for time in [0.05, 0.2]:
			combo._advance_to_step(index)
			combo._t = time
			assert(not combo.is_combo_window_open())
			combo.process_input(punch)
			assert(combo._step_index == index and combo._queued_button == &"P")
			assert(combo.process_physics(combo._step_duration - time + 0.001) == null)
			assert(combo._step_index == index + 1)
			assert(combo._queued_button == &"")
	# Early input is consumed on reaching an authored cancel window.
	combo.steps = combo.steps.duplicate()
	combo.steps[0] = combo.steps[0].duplicate(true)
	var step = combo.steps[0]
	step.cancel_open = 1.03
	step.cancel_close = 1.18
	combo._advance_to_step(0)
	assert(is_equal_approx(combo._cancel_window.x, 0.30))
	assert(is_equal_approx(combo._cancel_window.y, 0.45))
	combo.process_input(punch)
	combo.process_physics(0.1)
	assert(combo._step_index == 0 and not combo.is_combo_window_open())
	combo.process_physics(0.21)
	assert(combo._step_index == 1 and combo._queued_button == &"")
	combo.exit()
	debug.free()
	actor.free()
	print("RESTORED_COMBO_WINDOWS_OK input_debug_cases=", cases)
	quit()
