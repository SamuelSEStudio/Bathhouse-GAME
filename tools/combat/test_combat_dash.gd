extends SceneTree
var actor
var inputs
var machine
var idle
var checks := 0
const DT := 1.0 / 60.0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("DASH_TEST_FAILED: " + label)
		quit(1)
		assert(ok, label)
	checks += 1

func send(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	actor._unhandled_input(event)
	await process_frame

func tick(count: int = 1) -> void:
	for index in count:
		await physics_frame
		machine.process_physics(DT)
		actor.animation_player.advance(DT)

func reset_actor(style: int) -> void:
	for action in [&"Left", &"Right", &"Forward", &"Backward", &"Punch", &"Kick"]:
		Input.action_release(action)
	actor.velocity = Vector3.ZERO
	actor.position = Vector3(0, 0.05, 0)
	actor.combat_movement_style = style
	inputs.set_combat_movement_style(style)
	inputs._buf.clear()
	inputs._last_dash_direction = 0
	machine.change_state(idle)
	for index in 15:
		await physics_frame
		actor.velocity = Vector3(0, -2, 0)
		actor.move_and_slide()
	actor.velocity = Vector3.ZERO
	check(actor.is_on_floor(), "Grounded fixture")

func run() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 0.2, 40)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.1
	root.add_child(floor_body)
	actor = load("res://Scenes/Player/player.tscn").instantiate()
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	actor.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	root.add_child(actor)
	await process_frame
	actor.can_move = true
	inputs = actor.get_node("Player-combat")
	machine = actor.get_node("controllers/state_machine")
	idle = machine.get_node("practice-idle")
	var target := Node3D.new()
	root.add_child(target)
	target.position = Vector3(10, 0, 0)
	actor.combat_target = target
	var forward = machine.get_node("practice-forward")
	var backward = machine.get_node("practice-backward")
	var dash_f = inputs.dash_forward_state
	var dash_b = inputs.dash_backward_state
	check(dash_f != null and dash_b != null, "Saved dash references")
	for style in [0, 1]:
		await reset_actor(style)
		var f: StringName = &"Forward" if style == 1 else (&"Right" if inputs._facing_sign_by_camera() > 0 else &"Left")
		var b: StringName = &"Backward" if style == 1 else (&"Left" if f == &"Right" else &"Right")
		for command in [[f, dash_f], [b, dash_b]]:
			await reset_actor(style)
			await send(command[0], true)
			check(machine.current_state != command[1], "Single tap does not dash")
			await tick(2)
			check(Vector2(actor.velocity.x, actor.velocity.z).length() < 0.001, "Short taps do not translate")
			check(actor.animation_player.current_animation == idle.animation_name, "Short taps retain idle animation")
			await send(command[0], false)
			await send(command[0], true)
			check(machine.current_state == command[1], "Second tap starts correct dash")
			var start: Vector3 = actor.position
			await send(command[0], false)
			await tick(ceili(command[1].duration / DT) + 1)
			var displacement: Vector3 = actor.position - start
			check(absf(displacement.x - command[1].distance * command[1].direction_sign) < 0.04, "Dash distance and direction: " + str(displacement))
			check(machine.current_state == idle, "Dash completes")
			check(Vector2(actor.velocity.x, actor.velocity.z).length() < 0.001, "Dash exit stops motion")
		# A held direction continues walking after the burst, without a new key event.
		await reset_actor(style)
		await send(f, true)
		await send(f, false)
		await send(f, true)
		await tick(ceili(dash_f.duration / DT) + 2)
		check(machine.current_state == forward, "Held direction resumes walking")
		await tick(12)
		check(is_equal_approx(Vector2(actor.velocity.x, actor.velocity.z).length(), forward.speed), "Walking ramps to top speed")
		# Too-slow taps cannot dash; no attack history is consumed by dash detection.
		await reset_actor(style)
		await send(f, true)
		await send(f, false)
		inputs._last_dash_tap -= 1.0
		await send(f, true)
		check(machine.current_state != dash_f, "Expired double tap ignored")
		# FF/BB + either attack button must remain reachable, including while dashing.
		for token in [&"F", &"B"]:
			for button in [&"P", &"K"]:
				await reset_actor(style)
				var action: StringName = f if token == &"F" else b
				await send(action, true)
				await send(action, false)
				await send(action, true)
				check(machine.current_state == (dash_f if token == &"F" else dash_b), "Attack begins from dash")
				# Get the existing resolver's answer without retaining its consumption.
				var history: Array = inputs._buf.duplicate(true)
				inputs._push_input(button)
				var expected = inputs.resolve_attack(button)
				inputs._buf.assign(history)
				await send(&"Punch" if button == &"P" else &"Kick", true)
				check(expected != null and machine.current_state == expected, "Directional attack interrupts dash")
				check(Vector2(actor.velocity.x, actor.velocity.z).length() < 0.001, "No residual dash velocity in attack")
		# Holding a key and keyboard auto-repeat are not additional taps.
		await reset_actor(style)
		await send(f, true)
		await tick(20)
		check(machine.current_state == forward, "Holding does not dash")
		var echo_event := InputEventKey.new()
		for binding in InputMap.action_get_events(f):
			if binding is InputEventKey:
				echo_event = binding.duplicate()
				break
		echo_event.pressed = true
		echo_event.echo = true
		var size: int = inputs._buf.size()
		check(inputs.movement_state_for_event(echo_event, machine.current_state) == null, "Auto-repeat does not dash")
		check(inputs._buf.size() == size, "Auto-repeat does not pollute attack commands")
		await reset_actor(style)
		for action in [f, b, f]:
			await send(action, true)
			await send(action, false)
		check(machine.current_state != dash_f and machine.current_state != dash_b, "Opposite tap breaks dash sequence")
		await reset_actor(style)
		inputs.dash_enabled = false
		await send(f, true)
		await send(f, false)
		await send(f, true)
		check(machine.current_state != dash_f, "Dash can be disabled")
		inputs.dash_enabled = true
		# A dash must not steal control from an attack in progress.
		await reset_actor(style)
		var sweep = machine.get_node("combat-low_sweep_kick")
		machine.change_state(sweep)
		for tap in 2:
			await send(b, true)
			await send(b, false)
		check(machine.current_state == sweep, "No dash during attack")
		# Three-direction Low Sweep retains the FBB history through a backward dash.
		await reset_actor(style)
		for action in [f, b, b]:
			await send(action, true)
			await send(action, false)
		check(machine.current_state == dash_b, "FBB starts backward dash")
		await send(&"Kick", true)
		check(machine.current_state == sweep, "FBB Kick still selects Low Sweep")
		# Airborne double taps cannot start a grounded dash.
		await reset_actor(style)
		actor.position.y = 5.0
		await physics_frame
		actor.move_and_slide()
		for tap in 2:
			await send(f, true)
			await send(f, false)
		check(machine.current_state != dash_f, "No airborne dash")
		print("DASH_CONTROL_MODE_OK ", style)
	# Use real collision movement: a forward dash cannot pass through a wall.
	await reset_actor(1)
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(0.2, 4, 5)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	wall.position = Vector3(0.85, 1, 0)
	root.add_child(wall)
	await physics_frame
	await send(&"Forward", true)
	await send(&"Forward", false)
	await send(&"Forward", true)
	await send(&"Forward", false)
	await tick(ceili(dash_f.duration / DT) + 1)
	check(actor.position.x > 0.1 and actor.position.x < 0.6, "Dash stops at wall: " + str(actor.position))
	wall.free()
	actor.free()
	target.free()
	floor_body.free()
	print("COMBAT_DASH_TESTS_OK checks=", checks)
	quit()
