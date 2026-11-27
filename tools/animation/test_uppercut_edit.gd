extends SceneTree
## Exercise the real attack state, hand attachment, and authored activation key.

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var actor = load("res://Scenes/Player/player.tscn").instantiate()
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	actor.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	root.add_child(actor)
	await physics_frame
	var machine = actor.get_node("controllers/state_machine")
	var state = machine.get_node("combat-back_upper")
	var animator: AnimationPlayer = actor.animation_player
	assert(state.animation_name == "dodge/forward_uppercut_r")
	assert(animator.get_animation(state.animation_name).has_meta("uppercut_central_edit"))
	animator.callback_mode_method = AnimationMixer.ANIMATION_CALLBACK_MODE_METHOD_IMMEDIATE
	machine.change_state(state)
	var hit = actor.get_node("AttackHitboxes").active_hitbox
	assert(hit != null and hit.name == &"HitBox_R_hand")
	assert(hit.activation_allowed and not hit._active)
	assert(is_equal_approx(animator.get_section_start_time(),0.62))
	assert(is_equal_approx(animator.get_section_end_time(),1.53))
	var rate := animator.get_playing_speed()
	for tick in 46:
		animator.advance(0.01/rate)
	assert(not hit._active, "Hit activated before original source time 1.09")
	animator.advance(0.02/rate)
	assert(hit._active, "Existing 1.09 activation key no longer fires")
	await create_timer(0.22).timeout
	assert(not hit._active, "Original 0.2-second hit duration changed")
	var model: Node3D = actor.get_node("Visuals/bluebot-root")
	var skeleton: Skeleton3D = model.get_node("main/Skeleton3D")
	var hand := skeleton.find_bone("mixamorig_RightHand")
	animator.seek(34.0/30.0,true,true)
	skeleton.force_update_all_bone_transforms()
	await process_frame
	var corrected_hand := model.global_transform.affine_inverse() * (skeleton.global_transform * skeleton.get_bone_global_pose(hand)).origin
	var corrected_hit := model.to_local(hit.global_position)
	state.exit()
	var original_library := AnimationLibrary.new()
	original_library.add_animation("original",load("res://tools/animation/uppercut_edit/original.tres"))
	animator.add_animation_library("uppercut_test",original_library)
	animator.play("uppercut_test/original",0.0)
	animator.seek(34.0/30.0,true,true)
	skeleton.force_update_all_bone_transforms()
	await process_frame
	var original_hand := model.global_transform.affine_inverse() * (skeleton.global_transform * skeleton.get_bone_global_pose(hand)).origin
	var original_hit := model.to_local(hit.global_position)
	assert(absf(corrected_hand.x/original_hand.x-0.25) < 0.001)
	assert(absf(corrected_hand.y-original_hand.y) < 0.001)
	assert(absf(corrected_hand.z-original_hand.z) < 0.001)
	assert((corrected_hand-original_hand).distance_to(corrected_hit-original_hit) < 0.001, "Hitbox did not follow corrected hand: hand=%s hitbox=%s" % [corrected_hand-original_hand, corrected_hit-original_hit])
	print("UPPERCUT_RUNTIME_OK original_hand=",original_hand," corrected_hand=",corrected_hand," hitbox_shift=",corrected_hit-original_hit)
	actor.free()
	print("UPPERCUT_TESTS_OK")
	quit()
