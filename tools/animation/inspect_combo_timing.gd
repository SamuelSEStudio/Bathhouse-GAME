extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var actor = load("res://Scenes/Player/player.tscn").instantiate()
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	actor.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	root.add_child(actor)
	await physics_frame
	var combo = actor.get_node("controllers/state_machine/String_combo_state")
	var press := InputEventAction.new()
	press.action = &"Punch"
	press.pressed = true
	for index in [0, 1]:
		for press_time in [0.05, 0.2]:
			combo._advance_to_step(index)
			combo._t = press_time
			print("BEFORE_INPUT step=", index, " time=", press_time, " duration=", combo._step_duration, " window=", combo._cancel_window, " purple=", combo.is_combo_window_open())
			combo.process_input(press)
			combo.process_physics(maxf(0.0, combo._step_duration - press_time) + 0.001)
			print("AFTER_FINISH step=", combo._step_index)
			combo.exit()
	actor.free()
	quit()
