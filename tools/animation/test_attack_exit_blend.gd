extends SceneTree

const Settings = preload("res://Scripts/Game-Wide/Combat/AttackPlaybackSettings.gd")
var method_calls := 0

func record_hit(_time: float) -> void:
	method_calls += 1

func _initialize() -> void:
	call_deferred("run")

func pose_clip(value: float) -> Animation:
	var animation := Animation.new()
	animation.length = 1.0
	var track := animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(track, NodePath("BlendProbe"))
	animation.position_track_insert_key(track, 0.0, Vector3(value, 0, 0))
	animation.position_track_insert_key(track, 1.0, Vector3(value, 0, 0))
	return animation

func run() -> void:
	var actor = load("res://Scenes/Player/player.tscn").instantiate()
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(actor)
	var animator: AnimationPlayer = actor.animation_player
	var probe := Node3D.new()
	probe.name = "BlendProbe"
	probe.set_script(load("res://tools/animation/test_attack_receiver.gd"))
	probe.receiver = self
	animator.get_node(animator.root_node).add_child(probe)
	var library := AnimationLibrary.new()
	library.add_animation("attack", pose_clip(10.0))
	var attack_clip := library.get_animation("attack")
	var method_track := attack_clip.add_track(Animation.TYPE_METHOD)
	attack_clip.track_set_path(method_track, NodePath("BlendProbe"))
	attack_clip.track_insert_key(method_track, 0.35, {"method": &"record_hit", "args": [0.35]})
	animator.callback_mode_method = AnimationMixer.ANIMATION_CALLBACK_MODE_METHOD_IMMEDIATE
	library.add_animation("idle", pose_clip(0.0))
	animator.add_animation_library("blend_test", library)
	animator.playback_default_blend_time = 0.2
	var idle = actor.get_node("controllers/state_machine/practice-idle")
	idle.animation_name = "blend_test/idle"
	var single = actor.get_node("controllers/state_machine/combat-straight")
	single.animation_name = "blend_test/attack"
	single.playback = Settings.new()
	single.playback.blend_time = 0.0
	single.playback.end_time = 0.6
	single.playback.duration_override = -1.0
	var combo = actor.get_node("controllers/state_machine/String_combo_state")
	combo.steps = combo.steps.duplicate()
	combo.steps[0] = combo.steps[0].duplicate(true)
	combo.steps[0].animation_name = &"blend_test/attack"
	combo.steps[0].playback = single.playback.duplicate(true)
	for state in [single, combo]:
		for elapsed in [0.3, 0.61]:
			state.enter()
			animator.advance(elapsed)
			assert(is_equal_approx(probe.position.x, 10.0))
			var calls_before_exit := method_calls
			state.exit()
			# A pause before the next state must not keep executing the attack.
			assert(not animator.is_playing())
			idle.enter()
			animator.advance(0.05)
			animator.advance(0.05)
			print("EXIT_BLEND_SAMPLE ", state.name, " elapsed=", elapsed, " pose=", probe.position.x)
			assert(probe.position.x > 0.1 and probe.position.x < 9.9, "Attack snapped to idle instead of blending")
			animator.advance(0.25)
			animator.advance(0.0)
			assert(is_zero_approx(probe.position.x))
			assert(method_calls == calls_before_exit, "Outgoing blend executed an attack event")
	# A different next combo clip blends without continuing the previous hit events.
	combo.steps[1] = combo.steps[1].duplicate(true)
	combo.steps[1].animation_name = &"blend_test/idle"
	combo.steps[1].playback = Settings.new()
	combo.steps[1].playback.blend_time = 0.2
	combo.enter()
	animator.advance(0.3)
	var before_chain := method_calls
	combo._advance_to_step(1)
	animator.advance(0.05)
	animator.advance(0.05)
	assert(probe.position.x > 0.1 and probe.position.x < 9.9)
	animator.advance(0.25)
	animator.advance(0.0)
	assert(is_zero_approx(probe.position.x) and method_calls == before_chain)
	combo.exit()
	actor.free()
	print("ATTACK_EXIT_BLEND_TESTS_OK")
	quit()
