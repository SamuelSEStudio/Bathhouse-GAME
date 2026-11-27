extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func send(actor, inputs, action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	actor._unhandled_input(event)
	inputs._process(0.0)
func run() -> void:
	var actor = load("res://Scenes/Player/player.tscn").instantiate()
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(actor)
	await process_frame
	var machine = actor.get_node("controllers/state_machine")
	var inputs = actor.get_node("Player-combat")
	var sweep = machine.get_node("combat-low_sweep_kick")
	actor.can_move = true
	for style in [0, 1]:
		actor.combat_movement_style = style
		inputs.set_combat_movement_style(style)
		machine.change_state(sweep.idle_state)
		inputs._buf.clear()
		var f: StringName = &"Forward" if style == 1 else (&"Right" if inputs._facing_sign_by_camera() > 0 else &"Left")
		var b: StringName = &"Backward" if style == 1 else (&"Left" if f == &"Right" else &"Right")
		for action in [f,b,b]:
			send(actor, inputs, action, true)
			await process_frame
			send(actor, inputs, action, false)
			await process_frame
		print("BEFORE_KICK style=", style, " history=", inputs._buf, " state=", machine.current_state.name)
		send(actor, inputs, &"Kick", true)
		print("AFTER_KICK style=", style, " state=", machine.current_state.name, " animation=", actor.animation_player.current_animation)
		assert(machine.current_state == sweep)
		assert(actor.animation_player.current_animation == "anims_again/Leg_sweep")
		await process_frame
		send(actor, inputs, &"Kick", false)
		await process_frame
	actor.free()
	print("SWEEP_INPUT_OK")
	quit()