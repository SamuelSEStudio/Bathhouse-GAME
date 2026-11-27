extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func press(action: StringName = &"Punch", pressed: bool = true) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	return event

func run() -> void:
	var actor = load("res://Scenes/Player/player.tscn").instantiate()
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	actor.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	root.add_child(actor)
	await physics_frame
	var machine = actor.get_node("controllers/state_machine")
	var attack = machine.get_node("combat-back_hook")
	# The saved BackHook asset is not assigned yet. Use an existing right-hand
	# asset in this isolated instance to exercise real hit resolution.
	attack.move_id = &"Straight"
	var follow = machine.get_node("combat-straight")
	# Saved attacks may now opt in. Check the script default independently.
	var fresh = load("res://Scripts/StateMachine/Attacks/player_C_straight.gd").new()
	check(not fresh.follow_up_enabled, "New attack must default off")
	fresh.free()
	attack.follow_up_enabled = false
	attack.follow_up_button = &"Punch"
	var settings = load("res://Scripts/Game-Wide/Combat/AttackPlaybackSettings.gd").new()
	settings.start_time = 0.2
	settings.end_time = 1.2
	settings.playback_speed = 2.0
	settings.duration_override = -1.0
	attack.playback = settings
	attack.follow_up_state = follow
	attack.follow_up_open = 0.6
	attack.follow_up_close = 1.0
	var debug = load("res://Scripts/UI/Debug/combat_overlap_debug.gd").new()
	root.add_child(debug)
	debug.set_combo_windows_enabled(true)
	debug._refresh_boxes()
	# Existing attacks default off. Merely assigning a target does not enable it.
	machine.change_state(attack)
	attack.move_attack(0.3)
	check(not attack.follow_up_enabled and not attack.can_accept_combo_input(), "Feature must default off")
	check(attack.process_input(press()) == null, "Disabled follow-up accepted input")
	attack.follow_up_enabled = true
	# Source 0.6-1.0 with start 0.2 and speed 2 resolves to elapsed 0.2-0.4.
	for elapsed in [0.0, 0.199, 0.2, 0.3, 0.4, 0.401, 0.5]:
		machine.change_state(attack)
		attack.move_attack(elapsed)
		var expected: bool = elapsed >= 0.2 and elapsed <= 0.4
		var hit = actor.get_node("AttackHitboxes").active_hitbox
		debug._process(0.0)
		var visual: MeshInstance3D = debug._boxes[hit.get_instance_id()].visual
		check(attack.can_accept_combo_input() == expected, "Eligibility boundary " + str(elapsed))
		check((visual.visible and visual.material_override.albedo_color == debug.COMBO_WINDOW) == expected, "Purple boundary " + str(elapsed))
		check((attack.process_input(press()) == follow) == expected, "Input boundary " + str(elapsed))
		if expected:
			check(attack.process_input(press()) == null, "One-shot consumption failed")
	# Early presses never appear later, and nothing chains automatically at completion.
	machine.change_state(attack)
	machine.process_input(press())
	machine.process_physics(0.3)
	check(machine.current_state == attack, "Early input was buffered")
	check(attack.can_accept_combo_input(), "Window should be open")
	check(attack.process_input(press(&"Kick")) == null, "Wrong button accepted")
	check(attack.process_input(press(&"Punch", false)) == null, "Release accepted")
	for binding in InputMap.action_get_events(&"Punch"):
		if binding is InputEventKey:
			var repeat := binding.duplicate() as InputEventKey
			repeat.pressed = true
			repeat.echo = true
			check(attack.process_input(repeat) == null, "Keyboard repeat accepted")
			break
	machine.process_physics(0.21)
	check(machine.current_state == attack.idle_state, "Completion should return idle")
	# Actual state transition uses the inherited input method and cleans up the old hitbox.
	machine.change_state(attack)
	machine.process_physics(0.3)
	var previous_hit = actor.get_node("AttackHitboxes").active_hitbox
	machine.process_input(press())
	check(machine.current_state == follow, "State machine did not enter follow-up")
	check(not previous_hit._active and not attack.can_accept_combo_input(), "Exit cleanup failed")
	# Isolate hit resolution from camera shake/hitstop effects in this headless test.
	for hit in get_nodes_in_group("HitBoxes"):
		if actor.is_ancestor_of(hit) and hit.hit_resolved.is_connected(hit._on_hit_resolved):
			hit.hit_resolved.disconnect(hit._on_hit_resolved)
	var defender = load("res://Scripts/Game-Wide/Combat/Combatant.gd").new()
	defender.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(defender)
	var hurt = load("res://Scripts/Game-Wide/HurtBoxes/Hurtbox.gd").new()
	hurt.combatant = defender
	hurt.owner_team = actor.get_node("Combatant").team_id + 1
	attack.require_hit_confirm = true
	for mode in ["miss", "block", "block_grace", "invulnerable", "already_ko", "hit", "finishing_hit"]:
		defender._is_blocking = mode == "block"
		defender._block_release_grace_remaining = 0.06 if mode == "block_grace" else 0.0
		defender.has_i_frames = mode == "invulnerable"
		defender.is_ko = mode == "already_ko"
		defender.health = 1 if mode == "finishing_hit" else 100
		machine.change_state(attack)
		machine.process_physics(0.3)
		var hit = actor.get_node("AttackHitboxes").active_hitbox
		check(not attack.can_accept_combo_input(), "Stale confirmation on re-entry")
		if mode != "miss":
			hit.activate(1.0)
			hit._on_area_entered(hurt)
		var expected: bool = mode in ["hit", "finishing_hit"]
		check(attack.can_accept_combo_input() == expected, "Hit requirement: " + mode)
		check(debug._combo_window_open(hit) == expected, "Purple hit requirement: " + mode)
		check((attack.process_input(press()) == follow) == expected, "Hit-confirm input: " + mode)
	# A hit before open is remembered, but the press itself still needs to be in-window.
	defender.is_ko = false
	defender.has_i_frames = false
	defender.health = 100
	machine.change_state(attack)
	var confirmed_hit = actor.get_node("AttackHitboxes").active_hitbox
	confirmed_hit.activate(1.0)
	confirmed_hit._on_area_entered(hurt)
	check(attack._follow_up_confirmed and not attack.can_accept_combo_input(), "Early hit must wait for open")
	machine.process_input(press())
	machine.process_physics(0.3)
	check(machine.current_state == attack and attack.can_accept_combo_input(), "Early press leaked or hit was lost")
	attack.require_hit_confirm = false
	attack.follow_up_button = &"Kick"
	check(attack.process_input(press()) == null and attack.process_input(press(&"Kick")) == follow, "Configurable button failed")
	machine.change_state(attack.idle_state)
	check(not confirmed_hit.hit_confirmed.is_connected(attack._on_follow_up_hit_confirmed), "Signal leaked after exit")
	# Invalid targets/windows cannot show purple or accept input.
	attack.follow_up_button = &"Punch"
	machine.change_state(attack)
	machine.process_physics(0.3)
	attack.follow_up_state = null
	check(not attack.can_accept_combo_input(), "Missing target enabled follow-up")
	attack.follow_up_state = attack
	check(not attack.can_accept_combo_input(), "Self target enabled follow-up")
	attack.follow_up_state = follow
	attack.follow_up_open = 1.1
	attack.follow_up_close = 1.0
	check(not attack.can_accept_combo_input(), "Reversed window enabled follow-up")
	attack.follow_up_open = 0.01
	attack.follow_up_close = 0.1
	check(not attack.can_accept_combo_input(), "Trimmed-out window enabled follow-up")
	machine.change_state(attack.idle_state)
	hurt.free()
	defender.free()
	debug.free()
	actor.free()
	if failures == 0:
		print("ATTACK_FOLLOW_UP_TESTS_OK checks=", checks)
	quit(1 if failures else 0)
