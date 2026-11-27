extends SceneTree

const Motion = preload("res://Scripts/Game-Wide/Combat/PlaybackForwardMotion.gd")
const Settings = preload("res://Scripts/Game-Wide/Combat/AttackPlaybackSettings.gd")
const DodgeSettings = preload("res://Scripts/Game-Wide/Combat/DodgePlaybackSettings.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var motion := Motion.new()
	motion.distance = 1.0
	motion.start_fraction = 0.2
	motion.end_fraction = 0.8
	assert(is_zero_approx(motion.travelled_at(0.1, 1.0)))
	assert(is_equal_approx(motion.travelled_at(0.5, 1.0), 0.5))
	assert(is_equal_approx(motion.travelled_at(1.0, 1.0), 1.0))
	for duration in [0.5, 1.0, 2.0]:
		var distance := 0.0
		var elapsed := 0.0
		while elapsed < duration + 0.2:
			distance += motion.velocity_for(elapsed, 0.017, duration, duration) * 0.017
			elapsed += 0.017
		assert(is_equal_approx(distance, 1.0), "Speed/frame overshoot changed travel distance")
	motion.start_fraction = 99.0
	motion.end_fraction = -1.0
	assert(is_finite(motion.velocity_for(0.99, 0.02, 1.0, 1.0)))
	var actor = load("res://Scenes/Player/player.tscn").instantiate()
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	actor.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	root.add_child(actor)
	var target := Node3D.new()
	root.add_child(target)
	target.position = Vector3(20, 2, 0)
	actor.combat_target = target
	var animator: AnimationPlayer = actor.animation_player
	for preset_name in ["forward_hook_l_in_place", "forward_hook_r_in_place", "forward_straight_punch_l_in_place", "forward_straight_punch_r_in_place", "heavy_attack2_460313_in_place"]:
		var preset = load("res://Resources/AttackPlayback/InPlace/" + preset_name + ".tres")
		assert(preset != null and preset.forward_motion.distance > 0.0)
		assert(animator.has_animation("dodge/" + preset_name))
		var resolved: Dictionary = preset.resolve(animator.get_animation("dodge/" + preset_name).length, 0.6)
		assert(resolved.duration > 0.6)
		assert(is_equal_approx(preset.forward_motion.travelled_at(resolved.duration, resolved.duration), preset.forward_motion.distance))
	var library := AnimationLibrary.new()
	var clip := Animation.new()
	clip.length = 1.0
	library.add_animation("one", clip)
	animator.add_animation_library("motion_test", library)
	var attack = actor.get_node("controllers/state_machine/combat-straight")
	attack.animation_name = "motion_test/one"
	attack.playback = Settings.new()
	attack.playback.duration_override = -1.0
	attack.playback.forward_motion.distance = 1.0
	attack.playback.forward_motion.ease_in_out = false
	# Drive actual collision-body movement using physics ticks, at two playback speeds.
	for speed in [1.0, 2.0]:
		actor.position = Vector3(0, 2, 0)
		actor.velocity = Vector3.ZERO
		attack.playback.playback_speed = speed
		attack.enter()
		for frame in int(60.0 / speed):
			await physics_frame
			attack.process_physics(1.0 / 60.0)
		assert(absf(actor.position.x - 1.0) < 0.01, "Body did not travel the requested metre")
		var finish: Vector3 = actor.position
		attack.exit()
		assert(actor.position.is_equal_approx(finish), "Exit snapped the body back")
		assert(is_zero_approx(actor.velocity.x) and is_zero_approx(actor.velocity.z))
	# Direction locks at entry, and interruption keeps only distance already travelled.
	actor.position = Vector3(0, 2, 0)
	actor.velocity = Vector3.ZERO
	attack.playback.playback_speed = 1.0
	attack.enter()
	target.position.x = -20.0
	for frame in 15:
		await physics_frame
		attack.process_physics(1.0 / 60.0)
	assert(absf(actor.position.x - 0.25) < 0.01)
	attack.exit()
	assert(absf(actor.position.x - 0.25) < 0.01)
	# Wall collision must prevent traversal; blocked distance is never teleported later.
	target.position.x = 20.0
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.1, 100, 10)
	collision.shape = shape
	wall.add_child(collision)
	root.add_child(wall)
	wall.position.x = 0.8
	actor.position = Vector3(0, 2, 0)
	actor.velocity = Vector3.ZERO
	attack.enter()
	for frame in 60:
		await physics_frame
		attack.process_physics(1.0 / 60.0)
	assert(actor.position.x > 0.0 and actor.position.x < 0.75, "Lunge passed through the wall")
	attack.exit()
	wall.free()
	# Combo steps share the controls, stop velocity on exit, and retain displacement.
	var combo = actor.get_node("controllers/state_machine/String_combo_state")
	combo.steps = combo.steps.duplicate()
	combo.steps[0] = combo.steps[0].duplicate(true)
	combo.steps[0].animation_name = &"motion_test/one"
	combo.steps[0].playback = attack.playback.duplicate(true)
	actor.position = Vector3(0, 2, 0)
	actor.velocity = Vector3.ZERO
	combo.enter()
	for frame in 60:
		await physics_frame
		combo.process_physics(1.0 / 60.0)
	combo.exit()
	assert(absf(actor.position.x - 1.0) < 0.01)
	assert(is_zero_approx(actor.velocity.x))
	# Dodge playback uses the same collision movement.
	var dodge = actor.get_node("controllers/state_machine/dodge")
	dodge.neutral_dodge_anim = &"motion_test/one"
	dodge.neutral_playback = DodgeSettings.new()
	dodge.neutral_playback.forward_motion.distance = 1.0
	actor.position = Vector3(0, 2, 0)
	actor.velocity = Vector3.ZERO
	dodge.enter()
	for frame in 60:
		await physics_frame
		dodge.process_physics(1.0 / 60.0)
	dodge.exit()
	assert(absf(actor.position.x - 1.0) < 0.01)
	# Zero is opt-in: default attack settings add no horizontal travel.
	attack.playback.forward_motion.distance = 0.0
	actor.position = Vector3(0, 2, 0)
	attack.enter()
	await physics_frame
	attack.process_physics(1.0 / 60.0)
	assert(is_zero_approx(actor.position.x))
	attack.exit()
	actor.free()
	target.free()
	print("FORWARD_MOTION_TESTS_OK")
	quit()
