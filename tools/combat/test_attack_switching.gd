extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	var actors: Array = []
	for index in range(2):
		var actor = load("res://Scenes/Player/player.tscn").instantiate()
		actor.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
		actor.process_mode = Node.PROCESS_MODE_DISABLED
		actor.position.x = index * 100.0
		root.add_child(actor)
		actors.append(actor)
	var actor = actors[0]
	var switching = actor.get_node("AttackHitboxes")
	var other = actors[1].get_node("AttackHitboxes")
	# Tune only in-memory copies: no saved user resources are changed by this test.
	switching.profile = switching.profile.duplicate(true)
	var hook = switching.profile.find_by_move(&"FrontHook")
	hook.target_world_size = Vector3(0.4, 0.2, 0.3)
	hook.target_world_offset = Vector3.ZERO
	hook.show_debug_mesh = true
	var kick = switching.profile.find_by_move(&"BackKick")
	kick.target_world_size = Vector3(0.3, 0.4, 0.5)
	kick.target_world_offset = Vector3(0.2, 0.1, 0.05)
	var hand = null
	var foot = null
	for move in [&"Jab", &"FrontHook", &"ShovelHook", &"Jab", &"Kick", &"BackKick", &"FrontKick", &"Kick", &"Straight"]:
		check(switching.apply_move(move), "Cannot resolve " + move)
		var box = switching.active_hitbox
		if box == null:
			continue
		var asset: AttackAsset = switching.profile.find_by_move(move)
		check(box.data == asset.data, "Wrong data " + move)
		check((box.col.shape.size * box.global_basis.get_scale().abs()).is_equal_approx(asset.target_world_size), "Wrong world size " + move)
		check((box.position * box.get_parent().global_basis.get_scale().abs()).is_equal_approx(asset.target_world_offset), "Wrong offset " + move)
		check(box.dbg.mesh.size.is_equal_approx(box.col.shape.size), "Debug size mismatch")
		check(box.combatant == actor.get_node("Combatant"), "Invalid owning combatant")
		if move in [&"Jab", &"FrontHook", &"ShovelHook"]:
			if hand == null:
				hand = box
			check(hand == box, "Punches should share one hitbox")
		if move in [&"Kick", &"BackKick", &"FrontKick"]:
			if foot == null:
				foot = box
			check(foot == box, "Kicks should share one hitbox")
		for candidate in actor.find_children("*", "HitBox", true, false):
			check(candidate.activation_allowed == (candidate == box), "Unselected hitbox armed")
	check(other.apply_move(&"Jab"), "Other actor Jab missing")
	check(hand.col.shape != other.active_hitbox.col.shape, "Collision resource shared across actors")
	switching.apply_move(&"FrontHook")
	check(other.active_hitbox.data.name == &"Jab", "Changed another actor's data")
	check(other.active_hitbox.target_world_size == Vector3(0.1, 0.1, 0.1), "Changed another actor's size")
	# Exit/interruption and invalid IDs must never reuse the preceding attack.
	for move in [&"UnknownMove", &""]:
		check(not switching.apply_move(move), "Invalid move accepted")
		hand.activate(0.1)
		check(not hand._active, "Invalid move inherited previous hitbox")
	var broken = hook.duplicate()
	broken.move = &"MissingBox"
	broken.node_name = &"NotBuilt"
	switching.profile.attacks.append(broken)
	check(not switching.apply_move(broken.move), "Unbuilt hitbox accepted")
	# Every real combo step and standalone player attack must use the same route.
	var combo = actor.get_node("controllers/state_machine/String_combo_state")
	for index in combo.steps.size():
		combo._advance_to_step(index)
		check(switching.active_move == combo.steps[index].move_id, "Combo selection failed")
		combo.exit()
		check(switching.active_hitbox == null, "Combo exit left a hitbox armed")
	var state_moves = {"combat-jab": &"Jab", "combat-straight": &"Straight", "combat-kick": &"Kick", "combat-back_kick": &"BackKick", "combat-front_kick": &"FrontKick"}
	for state_name in state_moves:
		var state = actor.get_node("controllers/state_machine/" + state_name)
		state.enter()
		check(switching.active_move == state_moves[state_name], "Single attack selection failed " + state_name)
		state.exit()
		check(switching.active_hitbox == null, "Single attack exit left a hitbox armed")
	# Real existing animation method tracks still target the migrated hitboxes.
	actor.animation_player.callback_mode_method = AnimationMixer.ANIMATION_CALLBACK_MODE_METHOD_IMMEDIATE
	for entry in [["combat-straight", 0.75], ["combat-kick", 0.65], ["combat-back_kick", 0.52]]:
		var state = actor.get_node("controllers/state_machine/" + entry[0])
		state.playback = state.playback.duplicate(true)
		state.playback.blend_time = 0.0
		state.enter()
		actor.animation_player.advance(entry[1])
		actor.animation_player.advance(0.0)
		check(switching.active_hitbox._active, "Animation failed to activate migrated hitbox " + entry[0])
		state.exit()
	# A new clip can activate immediately: data must be selected before play().
	var animation := Animation.new()
	animation.length = 0.5
	var track := animation.add_track(Animation.TYPE_METHOD)
	animation.track_set_path(track, actor.animation_player.get_node(actor.animation_player.root_node).get_path_to(hand))
	animation.track_insert_key(track, 0.0, {"method": &"activate", "args": [0.2]})
	var library := AnimationLibrary.new()
	library.add_animation("hook", animation)
	actor.animation_player.add_animation_library("switch_test", library)
	combo.steps = combo.steps.duplicate()
	combo.steps[0] = combo.steps[1].duplicate(true)
	combo.steps[0].animation_name = &"switch_test/hook"
	combo.steps[0].playback = load("res://Scripts/Game-Wide/Combat/AttackPlaybackSettings.gd").new()
	combo.steps[0].playback.blend_time = 0.0
	combo.enter()
	check(hand._active and hand.data == hook.data, "First-frame activation used stale data")
	combo.exit()
	# An old timeout must not terminate a newly selected attack on the same box.
	switching.apply_move(&"Jab")
	hand.activate(0.01)
	switching.apply_move(&"FrontHook")
	hand.activate(0.5)
	await create_timer(0.04).timeout
	check(hand._active and hand.data == hook.data, "Old timer affected next move")
	switching.end_attack()
	hand.activate(0.1)
	check(not hand._active, "Interrupted attack reactivated")
	for item in actors:
		item.free()
	print("ATTACK_SWITCHING_TESTS checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
