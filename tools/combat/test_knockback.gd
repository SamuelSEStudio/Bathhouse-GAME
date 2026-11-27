extends SceneTree

var failures: int = 0
var checks: int = 0


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func run() -> void:
	var attacker := Node3D.new()
	var defender := Node3D.new()
	root.add_child(attacker)
	root.add_child(defender)
	defender.position = Vector3(10, 5, 10)
	for file in ["Jab", "Straight", "Back_kick", "whip_kick", "ShovelHook"]:
		var data = load("res://Resources/Attack_gameplay_data/%s.tres" % file).duplicate()
		var strength := Vector2(data.knockback.x, data.knockback.z).length()
		for step in range(16):
			var away := Vector3.FORWARD.rotated(Vector3.UP, TAU * step / 16.0)
			attacker.position = defender.position - away * 3.0 + Vector3.UP * 8.0
			# Deliberately disagree with the attacker's position and visual facing.
			attacker.rotation.y = step * 0.31
			attacker.scale = Vector3(2, 3, 4)
			defender.rotation.y = -step * 0.19
			for angle in [-90.0, -30.0, 0.0, 30.0, 90.0]:
				data.knockback_sideways_angle_degrees = angle
				var push: Vector3 = data.resolve_knockback(attacker, defender)
				check(is_equal_approx(push.length(), strength), file + " strength changed")
				check(is_zero_approx(push.y), "Grounded knockback must be horizontal")
				check(push.dot(away) >= -0.00001, "Knockback pulled toward attacker")
				if angle == 0.0:
					check(push.is_equal_approx(away * strength), "Orbit direction mismatch")
				else:
					check(signf(push.dot(away.cross(Vector3.UP))) == signf(angle), "Sideways sign mismatch")
		attacker.position = defender.position + Vector3.UP
		check(data.resolve_knockback(attacker, defender) == Vector3.ZERO, "Coincident positions must be safe")
		check(data.resolve_knockback(null, defender) == Vector3.ZERO, "Missing attacker must be safe")

	# Pull geometry: every orbit angle, either sideways sign, and huge steps.
	var pull := AttackData.new()
	pull.knockback_mode = AttackData.KnockbackMode.PULL_TOWARD
	pull.knockback = Vector3(3.0, 0.0, 0.0)
	pull.pull_min_distance = 0.8
	attacker.position = Vector3.ZERO
	for step in range(16):
		var away := Vector3.FORWARD.rotated(Vector3.UP, TAU * step / 16.0)
		for angle in [-90.0, -30.0, 0.0, 30.0, 90.0]:
			pull.knockback_sideways_angle_degrees = angle
			defender.position = away * 2.0
			var direction := pull.resolve_knockback(attacker, defender)
			check(direction.dot(away) <= 0.00001, "Pull points away")
			check(is_equal_approx(direction.length(), 3.0), "Pull lost strength")
			if angle == 0.0:
				check(direction.is_equal_approx(-away * 3.0), "Pull not toward attacker")
			elif absf(angle) < 90.0:
				check(signf(direction.dot(away.cross(Vector3.UP))) == signf(angle), "Pull side sign changed")
			for dt in [1.0 / 120.0, 1.0 / 60.0, 0.25, 2.0]:
				var velocity := pull.constrain_pull_velocity(direction * 1000.0, attacker, defender, dt)
				var destination: Vector3 = defender.position + velocity * dt
				check(flat(destination - attacker.position).length() >= 0.8 - 0.00001, "Pull crossed stopping radius")
				check(velocity.length() <= direction.length() * 1000.0 + 0.001, "Clamp accelerated pull")
	pull.knockback_sideways_angle_degrees = 0.0
	for distance in [0.0, 0.3, 0.8]:
		defender.position = Vector3(distance, 7.0, 0.0)
		check(pull.resolve_knockback(attacker, defender) == Vector3.ZERO, "Pull started inside stopping radius")
		check(pull.constrain_pull_velocity(Vector3.LEFT * 100.0, attacker, defender, 1.0) == Vector3.ZERO, "Pull continued inside stopping radius")
	defender.position = Vector3(2, 0, 0)
	check(pull.constrain_pull_velocity(Vector3.LEFT, null, defender, 0.1) == Vector3.ZERO, "Pull missing attacker unsafe")
	check(pull.constrain_pull_velocity(Vector3.LEFT, attacker, defender, 0.0) == Vector3.ZERO, "Pull zero delta unsafe")
	attacker.position = Vector3(3, 0, 0)
	check(pull.constrain_pull_velocity(Vector3.LEFT, attacker, defender, 0.1) == Vector3.ZERO, "Pull continued after attacker crossed behind")

	var player = load("res://Scenes/Player/player.tscn").instantiate()
	var enemy = load("res://Scenes/Enemys/thug_mid.tscn").instantiate()
	for actor in [player, enemy]:
		actor.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
		actor.collision_layer = 0
		actor.collision_mask = 0
		actor.process_mode = Node.PROCESS_MODE_DISABLED
		root.add_child(actor)
	await physics_frame
	await process_frame
	for actor in [player, enemy]:
		var names: Array = ["hit_state", "block_hit_state"] if actor == player else ["E-Combat_Hit_react", "E-Combat_Block_HiState"]
		for state_name in names:
			var state = actor.get_node("controllers/state_machine/" + state_name)
			var blocked: bool = "block" in state_name.to_lower()
			# Isolate motion from the player's existing missing "block_hit" animation.
			if blocked and not actor.animation_player.has_animation(state.default_block_anim):
				state.default_block_anim = StringName(actor.animation_player.get_animation_list()[0])
			var data := AttackData.new()
			data.knockback = Vector3(0.5, 0.3, 0)
			data.hitstun_frames = 60
			data.block_knockback_scale = 0.25
			data.knockback_sideways_angle_degrees = 30.0
			actor.position = Vector3(100, 30, 100)
			attacker.position = actor.position + Vector3(0, 0, 3)
			var ctx := HitContext.new()
			ctx.attacker = attacker
			ctx.attack = data
			state.enter(ctx)
			var scale_factor: float = data.block_knockback_scale if blocked else 1.0
			var expected: Vector3 = data.resolve_knockback(attacker, actor) * scale_factor / state._stun_time
			check(state._knockback_velocity.is_equal_approx(expected), state_name + " entry / block scale mismatch")
			# Once hit, moving/rotating the attacker must not steer the reaction.
			attacker.position = actor.position + Vector3(3, 0, 0)
			attacker.rotation.y += PI
			actor.velocity = Vector3(-20, 0, 20)
			state.process_physics(1.0 / 60.0)
			check(flat(actor.velocity).is_equal_approx(expected), state_name + " inherited movement / redirected push")
			var next: Vector3 = state._knockback_velocity
			state.process_physics(1.0 / 60.0)
			check(flat(actor.velocity).is_equal_approx(next), state_name + " accumulated velocity")
			state.exit()
			# Legacy dictionary payloads and both disabling mechanisms still work.
			state.enter({"attack": data, "attacker": attacker})
			check(state._knockback_velocity.length() > 0.0, state_name + " dictionary payload failed")
			state.exit()
			data.apply_knockback = false
			data.apply_block_knockback = false
			state.enter(ctx)
			check(state._knockback_velocity == Vector3.ZERO, state_name + " ignored attack toggle")
			state.exit()
			data.apply_knockback = true
			data.apply_block_knockback = true
			state.use_knockback = false
			state.enter(ctx)
			check(state._knockback_velocity == Vector3.ZERO, state_name + " ignored state toggle")
			state.exit()
			state.use_knockback = true
			# The real hit and block states enforce the radius on every tick.
			data.knockback_mode = AttackData.KnockbackMode.PULL_TOWARD
			data.pull_min_distance = 0.8
			data.knockback_sideways_angle_degrees = 0.0
			data.knockback = Vector3(20, 0, 0)
			actor.position = Vector3(100, 30, 100)
			attacker.position = actor.position + Vector3(0, 0, 0.82)
			state.enter(ctx)
			check(state._knockback_velocity.z > 0.0, state_name + " did not pull on entry")
			for tick in range(6):
				await physics_frame
				state.process_physics(actor.get_physics_process_delta_time())
				check(flat(actor.global_position - attacker.global_position).length() >= 0.8 - 0.0001, state_name + " pulled through stopping radius")
			check(flat(actor.velocity).length() < 0.001, state_name + " failed to stop pulling")
			state.exit()
			# Re-entering without a payload clears the previous pull context.
			state.enter()
			check(state._knockback_attack == null and state._knockback_attacker == null, state_name + " retained stale pull context")
			state.exit()
			# A removed attacker ends the pull safely.
			var removed := Node3D.new()
			root.add_child(removed)
			removed.position = actor.position + Vector3(0, 0, 3)
			state.enter({"attack": data, "attacker": removed})
			removed.free()
			state.process_physics(1.0 / 60.0)
			check(flat(actor.velocity) == Vector3.ZERO, state_name + " continued pulling after attacker freed")
			state.exit()
			print("KNOCKBACK_STATE_OK ", actor.name, "/", state_name)
	player.free()
	enemy.free()
	attacker.free()
	defender.free()
	print("KNOCKBACK_TESTS checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
