extends SceneTree

const Settings = preload("res://Scripts/Game-Wide/Combat/AttackPlaybackSettings.gd")
var method_calls: Array[float] = []

func _initialize() -> void:
	call_deferred("run")

func record_hit(time: float) -> void:
	method_calls.append(time)

func run() -> void:
	var player = load("res://Scenes/Player/player.tscn").instantiate()
	var enemy = load("res://Scenes/Enemys/thug_mid.tscn").instantiate()
	for actor in [player, enemy]:
		actor.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
		actor.process_mode = Node.PROCESS_MODE_DISABLED
		root.add_child(actor)
	enemy.position.x = 20.0
	await physics_frame
	await process_frame
	var count := 0
	for actor in [player, enemy]:
		var animator: AnimationPlayer = actor.animation_player
		for state in actor.get_node("controllers/state_machine").get_children():
			if not state.has_method("start_attack"):
				continue
			count += 1
			var legacy: float = state.total_time if actor == player else state.attack_duration
			assert(state.playback != null)
			# Test defaults independently of the user's current saved tuning.
			state.playback = Settings.new()
			state.enter()
			assert(is_equal_approx(state._attack_duration, legacy), "Default timing changed: " + state.name)
			state.exit()
			state.playback = Settings.new()
			state.playback.start_time = 0.15
			state.playback.end_time = 0.45
			state.playback.playback_speed = 2.0
			state.playback.blend_time = 0.0
			state.playback.duration_override = -1.0
			state.enter()
			assert(is_equal_approx(animator.current_animation_position, 0.15))
			assert(is_equal_approx(animator.get_section_end_time(), 0.45))
			assert(is_equal_approx(animator.get_playing_speed(), 2.0))
			assert(is_equal_approx(state._attack_duration, 0.15))
			animator.advance(0.04)
			state.enter()
			assert(is_equal_approx(animator.current_animation_position, 0.15), "Repeat failed")
			if actor == player:
				assert(state.process_physics(0.16) == state.idle_state)
			# Cleanup affects only this actor, including interrupted/truncated hits.
			for hitbox in get_nodes_in_group("HitBoxes"):
				if actor.is_ancestor_of(hitbox):
					hitbox._active = true
			state.exit()
			for hitbox in get_nodes_in_group("HitBoxes"):
				if actor.is_ancestor_of(hitbox):
					assert(not hitbox._active)
			print("ATTACK_STATE_OK ", actor.name, "/", state.name)
	assert(count == 7)
	var combo = player.get_node("controllers/state_machine/String_combo_state")
	combo.steps = combo.steps.duplicate()
	for index in combo.steps.size():
		combo.steps[index] = combo.steps[index].duplicate(true)
		combo.steps[index].playback = Settings.new()
	# Every saved combo step, including the repeated jab entry, gets settings.
	for index in combo.steps.size():
		var step = combo.steps[index]
		assert(step.playback != null)
		combo._advance_to_step(index)
		assert(is_equal_approx(combo._step_duration, step.total_time))
		assert(is_equal_approx(combo._cancel_window.x, step.cancel_open))
		assert(is_equal_approx(combo._cancel_window.y, step.cancel_close))
	combo.steps = combo.steps.duplicate()
	combo.steps[0] = combo.steps[0].duplicate(true)
	var first = combo.steps[0]
	first.playback = Settings.new()
	first.cancel_open = 0.36
	first.cancel_close = 0.45
	first.playback.start_time = 0.2
	first.playback.end_time = 0.6
	first.playback.playback_speed = 2.0
	first.playback.duration_override = -1.0
	combo.enter()
	assert(is_equal_approx(combo._step_duration, 0.2))
	assert(is_equal_approx(combo._cancel_window.x, 0.08))
	var punch := InputEventAction.new()
	punch.action = &"Punch"
	punch.pressed = true
	combo.process_input(punch)
	combo.process_physics(combo._cancel_window.x + 0.001)
	assert(combo._step_index == first.next_on_p, "Trimmed combo failed to chain")
	assert(player.animation_player.current_animation == combo.steps[first.next_on_p].animation_name)
	combo.exit()
	print("ATTACK_COMBO_OK")
	# New imported clips work through the same controls when assigned to an attack.
	var jab = player.get_node("controllers/state_machine/combat-jab")
	jab.animation_name = "dodge/jab_l"
	jab.enter()
	assert(player.animation_player.current_animation == "dodge/jab_l")
	jab.exit()
	# Test actual method-track execution under trimming/speed without hitting an actor.
	var fixture := Node.new()
	fixture.name = "AttackFixture"
	root.add_child(fixture)
	var anim := Animation.new()
	anim.length = 1.0
	var track := anim.add_track(Animation.TYPE_METHOD)
	anim.track_set_path(track, NodePath("."))
	anim.track_insert_key(track, 0.1, {"method": &"record_hit", "args": [0.1]})
	anim.track_insert_key(track, 0.5, {"method": &"record_hit", "args": [0.5]})
	var animator := AnimationPlayer.new()
	root.add_child(animator)
	# Method keys target a lightweight forwarding node with this SceneTree as receiver.
	fixture.set_script(load("res://tools/animation/test_attack_receiver.gd"))
	fixture.receiver = self
	animator.root_node = animator.get_path_to(fixture)
	animator.callback_mode_method = AnimationMixer.ANIMATION_CALLBACK_MODE_METHOD_IMMEDIATE
	var library := AnimationLibrary.new()
	library.add_animation("test", anim)
	animator.add_animation_library("", library)
	var settings := Settings.new()
	settings.start_time = 0.2
	settings.end_time = 0.8
	settings.playback_speed = 2.0
	settings.duration_override = -1.0
	settings.play(animator, &"test", 1.0)
	assert(method_calls.is_empty(), "Skipped startup event fired")
	animator.advance(0.14)
	assert(method_calls.is_empty())
	animator.advance(0.02)
	assert(method_calls == [0.5], "Hit event did not follow trimmed/speed-adjusted timing")
	animator.free()
	fixture.free()
	# Invalid ranges, global speed and explicit duration remain bounded/predictable.
	settings.start_time = 99.0
	settings.end_time = 0.1
	settings.playback_speed = 0.0
	var section := settings.resolve(2.0, 1.0)
	assert(section.start < section.end and section.end <= 2.0 and section.speed > 0.0)
	settings.start_time = 0.2
	settings.end_time = 0.8
	settings.playback_speed = 2.0
	assert(is_equal_approx(settings.resolve(2.0, 1.0, 0.5).duration, 0.6))
	settings.duration_override = 0.75
	assert(is_equal_approx(settings.resolve(2.0, 1.0).duration, 0.75))
	assert(ResourceSaver.save(settings, "res://.godot/attack_settings_test.tres") == OK)
	var saved = ResourceLoader.load("res://.godot/attack_settings_test.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	assert(is_equal_approx(saved.start_time, 0.2) and is_equal_approx(saved.duration_override, 0.75))
	# Earlier activation timers must not deactivate a subsequent fast attack.
	var switching = player.get_node("AttackHitboxes")
	assert(switching.apply_move(&"Jab"))
	var box = switching.active_hitbox
	box.activate(0.01)
	box.deactivate()
	box.activate(1.0)
	await create_timer(0.03).timeout
	assert(box._active, "Old timer ended the next attack")
	box.deactivate()
	player.free()
	enemy.free()
	print("ATTACK_PLAYBACK_TESTS_OK")
	quit()
