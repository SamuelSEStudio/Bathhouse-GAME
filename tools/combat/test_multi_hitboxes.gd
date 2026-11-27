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

func advance_to(animator: AnimationPlayer, time: float) -> void:
	while animator.current_animation_position < time - 0.000001:
		animator.advance(minf(0.01, time-animator.current_animation_position))

func run() -> void:
	var actor = load("res://Scenes/Player/player.tscn").instantiate()
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	actor.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	root.add_child(actor)
	await physics_frame
	var applier = actor.get_node("AttackHitboxes")
	applier.profile = applier.profile.duplicate(true)
	var sk: Skeleton3D = applier.skel
	var right = sk.get_node("BA_HIT_mixamorig_RightFoot/HitBox_R_foot")
	var left = sk.get_node("BA_HIT_mixamorig_LeftFoot/HitBox_L_foot")
	# Every configured existing asset still follows its legacy route.
	for existing in applier.profile.attacks:
		if existing == null or existing.data == null:
			print("EXISTING_UNCONFIGURED_ASSET ",existing.move if existing != null else "null")
			continue
		check(applier.apply_move(existing.move),"Existing move failed: "+String(existing.move))
		if existing.hitboxes.is_empty():
			check(applier.active_hitboxes.size() == 1 and applier.active_hitbox == applier.active_hitboxes[0],"Legacy selection changed")
	var asset = applier.profile.find_by_move(&"Kick").duplicate(true)
	asset.move = &"TestTwoFeet"
	asset.data.damage = 5
	asset.data.can_multi_hit = false
	# The old single-box fields must be ignored once the explicit list is populated.
	asset.node_name = &"IgnoredLegacyNode"
	var settings_script = load("res://Scripts/Game-Wide/Combat/AttackHitboxSettings.gd")
	var right_settings = settings_script.new()
	right_settings.bone_names = PackedStringArray(["MissingRigAlias","mixamorig_RightFoot"])
	right_settings.node_name = &"HitBox_R_foot"
	right_settings.target_world_size = Vector3(0.2,0.3,0.4)
	right_settings.target_world_offset = Vector3(0.02,0.08,0.03)
	var left_settings = settings_script.new()
	left_settings.bone_names = PackedStringArray(["mixamorig_LeftFoot"])
	left_settings.node_name = &"HitBox_L_foot"
	left_settings.target_world_size = Vector3(0.4,0.2,0.3)
	left_settings.target_world_offset = Vector3(-0.02,0.1,0.04)
	left_settings.show_debug_mesh = true
	asset.hitboxes.assign([right_settings,left_settings])
	check(ResourceSaver.save(asset,"res://.godot/test_two_feet.tres") == OK,"Cannot save multi-hitbox resource")
	asset = ResourceLoader.load("res://.godot/test_two_feet.tres","",ResourceLoader.CACHE_MODE_IGNORE)
	check(asset.hitboxes.size() == 2 and asset.hitboxes[1].node_name == &"HitBox_L_foot","Resource round-trip lost entry")
	applier.profile.attacks.append(asset)
	check(applier.apply_move(asset.move),"Cannot select both feet")
	check(applier.active_hitboxes == [right,left] and applier.active_hitbox == right,"Incorrect selected list")
	check(not right._active and not left._active,"Selecting hitboxes activated them")
	for index in 2:
		var hit = applier.active_hitboxes[index]
		var settings = asset.hitboxes[index]
		check((hit.col.shape.size*hit.global_basis.get_scale().abs()).is_equal_approx(settings.target_world_size),"Per-foot size ignored")
		check((hit.position*hit.get_parent().global_basis.get_scale().abs()).is_equal_approx(settings.target_world_offset),"Per-foot offset ignored")
		check(hit.data == asset.data,"Shared move data missing")
		check(hit.show_debug_mesh == settings.show_debug_mesh,"Per-entry debug setting ignored")
	check(right.col.shape != left.col.shape,"Feet share mutable collision shape")
	# Real animation method tracks activate/deactivate each foot independently.
	var animator: AnimationPlayer = actor.animation_player
	animator.speed_scale = 1.0
	animator.callback_mode_method = AnimationMixer.ANIMATION_CALLBACK_MODE_METHOD_IMMEDIATE
	var animation := Animation.new()
	animation.length = 0.4
	for entry in [[right,0.05,0.15],[left,0.20,0.30]]:
		var track := animation.add_track(Animation.TYPE_METHOD)
		animation.track_set_path(track,animator.get_node(animator.root_node).get_path_to(entry[0]))
		animation.track_insert_key(track,entry[1],{"method":&"activate","args":[5.0]})
		animation.track_insert_key(track,entry[2],{"method":&"deactivate","args":[]})
	var library := AnimationLibrary.new()
	library.add_animation("two_feet",animation)
	animator.add_animation_library("multi_test",library)
	var machine = actor.get_node("controllers/state_machine")
	var state = machine.get_node("combat-straight")
	state.move_id = asset.move
	state.animation_name = "multi_test/two_feet"
	state.playback = load("res://Scripts/Game-Wide/Combat/AttackPlaybackSettings.gd").new()
	state.playback.blend_time = 0.0
	state.playback.duration_override = -1.0
	state.follow_up_enabled = true
	state.follow_up_state = machine.get_node("combat-kick")
	state.follow_up_open = 0.0
	state.follow_up_close = 0.4
	state.require_hit_confirm = true
	machine.change_state(state)
	check(state._follow_up_hitboxes.size() == 2,"Follow-up did not listen to both feet")
	var observer = load("res://Scripts/UI/Debug/combat_overlap_debug.gd").new()
	check(not observer._combo_window_open(left),"Hit-confirm window opened before contact")
	var defender = load("res://Scripts/Game-Wide/Combat/Combatant.gd").new()
	defender.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(defender)
	var hurt = load("res://Scripts/Game-Wide/HurtBoxes/Hurtbox.gd").new()
	hurt.combatant = defender
	hurt.owner_team = right.combatant.team_id+1
	right.hit_resolved.disconnect(right._on_hit_resolved)
	left.hit_resolved.disconnect(left._on_hit_resolved)
	var health: int = defender.health
	advance_to(animator,0.06)
	check(right._active and not left._active,"First kick did not activate only right foot")
	right._on_area_entered(hurt)
	right._on_area_entered(hurt)
	check(defender.health == health-5,"Right kick damage/duplicate protection failed")
	advance_to(animator,0.16)
	check(not right._active and not left._active,"Right kick did not deactivate")
	# Reset just the test's confirmation flag to verify the second foot can confirm.
	state._follow_up_confirmed = false
	advance_to(animator,0.21)
	check(left._active and not right._active,"Second kick did not activate only left foot")
	left._on_area_entered(hurt)
	left._on_area_entered(hurt)
	check(defender.health == health-10,"Left kick could not hit the same defender separately")
	check(state._follow_up_confirmed,"Left-foot hit did not confirm follow-up")
	check(observer._combo_window_open(right) and observer._combo_window_open(left),"Purple debug excludes a selected foot")
	advance_to(animator,0.31)
	check(not right._active and not left._active,"Second kick did not deactivate")
	right.activate(5.0)
	left.activate(5.0)
	machine.change_state(state.idle_state)
	check(applier.active_hitboxes.is_empty() and applier.active_hitbox == null,"Exit kept selected hitboxes")
	check(not right._active and not left._active and not right.activation_allowed and not left.activation_allowed,"Exit failed to disarm both feet")
	# Invalid/duplicate entries must not partially arm a move.
	for failure in ["missing","duplicate","null","size"]:
		var broken = asset.duplicate(true)
		broken.move = StringName("TestBad_"+failure)
		match failure:
			"missing": broken.hitboxes[1].node_name = &"NotBuilt"
			"duplicate": broken.hitboxes[1] = broken.hitboxes[0]
			"null": broken.hitboxes[1] = null
			"size": broken.hitboxes[1].target_world_size = Vector3.ZERO
		applier.profile.attacks.append(broken)
		applier.apply_move(asset.move)
		right.activate(5.0)
		check(not applier.apply_move(broken.move),"Invalid multi-hitbox asset accepted: "+failure)
		check(applier.active_hitboxes.is_empty() and not right.activation_allowed and not left.activation_allowed and not right._active,"Invalid configuration left a foot armed")
	check(applier.apply_move(&"Kick"),"Could not return from multi-hitbox to legacy attack")
	check(applier.active_hitboxes == [right] and not left.activation_allowed,"Legacy attack inherited second foot")
	check(right.target_world_size == applier.profile.find_by_move(&"Kick").target_world_size,"Legacy geometry was not restored")
	applier.end_attack()
	# Editor build/remove routes use every entry, without removing the normal feet.
	var build_asset = asset.duplicate(true)
	build_asset.hitboxes[0].node_name = &"TestBuiltRight"
	build_asset.hitboxes[1].node_name = &"TestBuiltLeft"
	var setup = actor.get_node("HitboxAutoSetup")
	setup._build_asset(build_asset)
	check(sk.has_node("BA_HIT_mixamorig_RightFoot/TestBuiltRight") and sk.has_node("BA_HIT_mixamorig_LeftFoot/TestBuiltLeft"),"Builder failed to create both feet")
	setup._remove_asset(build_asset)
	await process_frame
	check(not sk.has_node("BA_HIT_mixamorig_RightFoot/TestBuiltRight") and not sk.has_node("BA_HIT_mixamorig_LeftFoot/TestBuiltLeft"),"Remove failed for multiple entries")
	check(is_instance_valid(right) and is_instance_valid(left),"Removing test entries removed other hitboxes")
	hurt.free()
	defender.free()
	observer.free()
	actor.free()
	print("MULTI_HITBOX_TESTS checks=",checks," failures=",failures)
	quit(0 if failures == 0 else 1)
