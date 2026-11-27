extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var actor = load("res://Scenes/Player/player.tscn").instantiate()
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(actor)
	await physics_frame
	var sk: Skeleton3D = actor.get_node("Visuals/bluebot-root/main/Skeleton3D")
	assert(sk.get_node_or_null("BA_R_Foot_mixamorig_") == null)
	var left = sk.get_node("BA_HIT_mixamorig_LeftFoot/HitBox_L_foot")
	var right = sk.get_node("BA_HIT_mixamorig_RightFoot/HitBox_R_foot")
	assert(left.get_parent().bone_name == "mixamorig_LeftFoot")
	assert(left.get_parent().bone_idx == sk.find_bone("mixamorig_LeftFoot"))
	assert(left.combatant == actor.get_node("Combatant"))
	assert(left.collision_layer == right.collision_layer and left.collision_mask == right.collision_mask)
	assert(left.col.shape != right.col.shape)
	assert(not left.activation_allowed and not left._active)
	var applier = actor.get_node("AttackHitboxes")
	for asset in applier.profile.attacks:
		assert(applier.apply_move(asset.move), "Existing move no longer resolves: " + String(asset.move))
	applier.end_attack()
	# Test the new foot with a temporary move; leave the authored moveset unchanged.
	applier.profile = applier.profile.duplicate()
	var asset = applier.profile.find_by_move(&"Kick").duplicate()
	asset.move = &"TestLeftFoot"
	asset.bone_names = PackedStringArray(["mixamorig_LeftFoot"])
	asset.node_name = &"HitBox_L_foot"
	applier.profile.attacks.append(asset)
	assert(applier.apply_move(asset.move))
	assert(applier.active_hitbox == left and left.activation_allowed and not right.activation_allowed)
	var defender = load("res://Scripts/Game-Wide/Combat/Combatant.gd").new()
	defender.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(defender)
	var hurt = load("res://Scripts/Game-Wide/HurtBoxes/Hurtbox.gd").new()
	hurt.combatant = defender
	hurt.owner_team = left.combatant.team_id + 1
	left.hit_resolved.disconnect(left._on_hit_resolved)
	var health: int = defender.health
	left.activate(0.3)
	left._on_area_entered(hurt)
	assert(defender.health == health - asset.data.damage)
	left._on_area_entered(hurt)
	assert(defender.health == health - asset.data.damage, "Duplicate hit in same activation")
	applier.end_attack()
	assert(not left._active and not left.activation_allowed)
	hurt.free()
	defender.free()
	actor.free()
	print("PLAYER_FOOT_HITBOX_TESTS_OK")
	quit()