extends SceneTree

const DT := 1.0 / 60.0
var player
var thug
var p
var e
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("THROW_TEST_FAILED: " + label)
		quit(1)
		assert(ok, label)
	checks += 1

func tick(controller, count: int) -> void:
	for i in count:
		controller.machine.process_physics(DT)

func reset_pair() -> void:
	p.cancel()
	e.cancel()
	for controller in [p, e]:
		controller.combatant.is_ko = false
		controller.combatant.has_i_frames = false
		controller.combatant.combat_locked = false
		controller.combatant.movement_locked = false
		controller.combatant.health = 100
		controller.protection_left = 0.0
		controller.combatant.set_blocking(false)
		# Actors are manually stepped in this fixture, so Combatant's grace timer
		# does not tick automatically between otherwise independent scenarios.
		controller.combatant._block_release_grace_remaining = 0.0
		# The fixture disables automatic physics, including the block-grace timer.
		controller.combatant._block_release_grace_remaining = 0.0
		controller.actor.velocity = Vector3.ZERO
		controller.machine.change_state(controller.idle_state)
	player.position = Vector3(0, 0.03, 0)
	thug.position = Vector3(0, 0.03, 1.0)
	player.combat_target = thug
	thug.combat_target = player
	for i in 12:
		await physics_frame
		for actor in [player, thug]:
			actor.velocity = Vector3(0, -2, 0)
			actor.move_and_slide()
	check(player.is_on_floor() and thug.is_on_floor(), "fixture grounded")
	thug.wants_guard = false

func start_pair(controller, w09: bool = false) -> void:
	check(controller.try_start(w09), "throw starts")
	tick(controller, 18)
	check(controller.phase == &"paired", "grab connects: " + String(controller.phase))
	check(controller.partner.machine.current_state == controller.partner.victim_state, "paired reaction state")
	check(is_equal_approx(controller.animator.current_animation_position, controller.partner.animator.current_animation_position), "shared clip clock")

func run() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30, 0.2, 30)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.1
	root.add_child(floor_body)
	player = load("res://Scenes/Player/player.tscn").instantiate()
	thug = load("res://Scenes/Enemys/thug_mid.tscn").instantiate()
	for actor in [player, thug]:
		actor.process_mode = Node.PROCESS_MODE_DISABLED
		actor.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
		root.add_child(actor)
	p = player.get_node("ThrowController")
	e = thug.get_node("ThrowController")
	thug.control_mode = thug.ControlMode.DUMMY_IDLE
	player.can_move = true
	for controller in [p, e]:
		for move in [controller.w12, controller.w09]:
			check(move.is_valid_for(controller.animator, controller.animator), "clips and timing valid")
			for key in [move.attacker_animation, move.victim_animation]:
				var clip: Animation = controller.animator.get_animation(key)
				for track in clip.get_track_count():
					var path: NodePath = clip.track_get_path(track)
					var skeleton := controller.model.get_node(NodePath(path.get_concatenated_names())) as Skeleton3D
					check(skeleton != null and skeleton.find_bone(path.get_subname(0)) >= 0, "animation track resolves on actor")
	# Both moves, both directions, including blocking, single impact, and cleanup.
	for attacker in [p, e]:
		for use_w09 in [false, true]:
			await reset_pair()
			var victim = e if attacker == p else p
			victim.combatant.set_blocking(true)
			start_pair(attacker, use_w09)
			check(victim.combatant.health == 100, "no startup damage")
			check(not victim.try_start(), "captured victim cannot throw")
			var attack := AttackData.new()
			attack.damage = 10
			var context := HitContext.new()
			context.attack = attack
			victim.combatant.receive_hit_ctx(context)
			check(victim.combatant.health == 100 and not context.hit_accepted, "third-party hits rejected")
			tick(attacker, 440)
			check(victim.combatant.health == 100 - attacker.move.damage, "throw bypasses guard and damages once")
			check(attacker.phase.is_empty() and victim.phase.is_empty(), "pair released")
			check(attacker.machine.current_state == attacker.idle_state and victim.machine.current_state == victim.idle_state, "both return to idle")
			check(not victim.combatant.combat_locked and victim.combatant.active_throw == null, "locks restored")
			check(not attacker.actor.get_collision_exceptions().has(victim.actor), "pair collision restored")
			check(not victim.can_be_grabbed(), "post-throw regrab protection")
	# Break input (fresh press), no damage, late break rejection.
	await reset_pair()
	Input.action_press("Throw")
	start_pair(e)
	tick(e, 20)
	check(e.phase == &"paired", "holding throw before contact does not auto-break")
	Input.action_release("Throw")
	e.cancel()
	await reset_pair()
	start_pair(e)
	var event := InputEventAction.new()
	event.action = &"Throw"
	event.pressed = true
	player._unhandled_input(event)
	check(e.phase == &"break", "player Y/Triangle action breaks enemy throw")
	tick(e, 40)
	check(p.combatant.health == 100 and p.phase.is_empty(), "break releases without damage")
	await reset_pair()
	start_pair(p)
	tick(p, 20)
	check(not e.request_break(), "late break rejected")
	p.cancel()
	# AI reacts once with configurable probability and delay.
	await reset_pair()
	thug.control_mode = thug.ControlMode.AI_PROFILE_2
	e.ai_break_chance = 1.0
	start_pair(p)
	tick(p, 10)
	check(p.phase == &"break", "AI break window")
	tick(p, 40)
	check(e.combatant.health == 100, "AI break prevents damage")
	thug.control_mode = thug.ControlMode.DUMMY_IDLE
	e.ai_break_chance = 0.25
	# Whiff, dodge, missing target, friendly target, and obstruction.
	for reason in ["range", "dodge", "missing", "team", "air", "hitstun"]:
		await reset_pair()
		match reason:
			"range": thug.position.z = 3.0
			"dodge": e.combatant.has_i_frames = true
			"missing": player.combat_target = null
			"team": e.combatant.team_id = p.combatant.team_id
			"air": thug.position.y = 1.0
			"hitstun": e.machine.change_state(thug.get_node("controllers/state_machine/E-Combat_Hit_react"))
		check(p.try_start(), "attempt allowed for " + reason)
		tick(p, 60)
		check(e.combatant.health == 100 and p.phase.is_empty(), "whiff recovers without damage: " + reason)
		e.combatant.team_id = 1
	await reset_pair()
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(3.0, 3.0, 0.1)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	wall.position = Vector3(0, 1.5, 0.5)
	root.add_child(wall)
	await physics_frame
	check(p.try_start(), "wall attempt")
	tick(p, 60)
	check(e.combatant.health == 100 and p.phase.is_empty(), "wall blocks grab")
	wall.free()
	# A clear grab can still be unsafe if the landing corridor runs into a wall.
	await reset_pair()
	var landing_wall := StaticBody3D.new()
	var landing_shape := CollisionShape3D.new()
	landing_shape.shape = wall_box
	landing_wall.add_child(landing_shape)
	landing_wall.position = Vector3(0, 1.5, -0.8)
	root.add_child(landing_wall)
	await physics_frame
	check(p.try_start(), "unsafe landing attempt")
	tick(p, 60)
	check(e.combatant.health == 100 and p.phase.is_empty(), "unsafe landing path rejects grab")
	check(not player.get_collision_exceptions().has(thug), "failed alignment restores collision")
	landing_wall.free()
	# Startup can be interrupted by an ordinary strike.
	await reset_pair()
	check(p.try_start(), "interruptible startup")
	var startup_hit := HitContext.new()
	startup_hit.attack = AttackData.new()
	startup_hit.attack.damage = 5
	p.combatant.receive_hit_ctx(startup_hit)
	check(p.phase.is_empty() and p.combatant.health == 95, "strike interrupts startup")
	# External state transitions release the other fighter and preserve new state.
	await reset_pair()
	start_pair(p)
	e.machine.change_state(e.idle_state)
	check(p.phase.is_empty() and e.phase.is_empty(), "external reaction cancels pair")
	check(not p.combatant.combat_locked and not e.combatant.combat_locked, "external cancellation unlocks both")
	await reset_pair()
	start_pair(e)
	player.can_move = false
	e.tick(DT, false)
	check(e.phase.is_empty() and p.phase.is_empty(), "dialogue lock releases pair")
	player.can_move = true
	# AI initiation and training configuration use the same states.
	await reset_pair()
	thug.control_mode = thug.ControlMode.AI_PROFILE_2
	var brain = thug.ai_brain
	brain.throw_chance = 1.0
	brain.throw_chance_against_guard = 1.0
	brain.use_attack_permission = false
	check(brain._try_throw(e), "AI starts a throw")
	tick(e, 440)
	check(p.combatant.health < 100, "AI throw deals damage")
	thug.training_sequence.assign([thug.TrainingMove.THROW_W12, thug.TrainingMove.THROW_W09])
	check(thug._training_state_for(0) == e.attack_w12 and thug._training_state_for(1) == e.attack_w09, "training throw selections")
	# Lethal damage waits for animation release, then routes to KO exactly once.
	await reset_pair()
	thug.control_mode = thug.ControlMode.DUMMY_IDLE
	e.combatant.health = 1
	start_pair(p)
	tick(p, 440)
	check(e.combatant.is_ko and e.combatant.health == 0, "throw KO")
	check(e.machine.current_state == e.combatant.ko_state, "KO state")
	check(e.animator.assigned_animation == p.move.victim_animation, "KO preserves grounded throw pose")
	check(p.phase.is_empty() and not p.combatant.combat_locked, "attacker released after lethal throw")
	await reset_pair()
	start_pair(p)
	thug.free()
	check(p.phase.is_empty() and not p.combatant.combat_locked, "target deletion releases attacker")
	player.free()
	floor_body.free()
	print("THROW_TEST_OK: ", checks, " checks")
	quit()
