extends SceneTree
## Integration tests use temporary resources; authored moves/timings are untouched.
var checks := 0
var failures := 0
var results: Array = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func tick(animator: AnimationPlayer, duration: float) -> void:
	var left := duration
	while left > 0.000001:
		var delta := minf(left,0.005)
		animator.advance(delta)
		left -= delta

func run() -> void:
	var fx = root.get_node("CombatFx_Loader")
	fx.enable_hitstop = false
	fx.enable_shake = false
	fx.enable_vfx = false
	fx.enable_sfx = false
	var actors: Array = []
	for index in 2:
		var actor = load("res://Scenes/Player/player.tscn").instantiate()
		actor.process_mode = Node.PROCESS_MODE_DISABLED
		actor.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
		actor.position.x = index*100.0
		root.add_child(actor)
		actors.append(actor)
	await physics_frame
	var attacker = actors[0]
	var defender = actors[1]
	var selecting = attacker.get_node("AttackHitboxes")
	var defending = defender.get_node("AttackHitboxes")
	selecting.profile = selecting.profile.duplicate(true)
	defending.profile = defending.profile.duplicate(true)
	var asset = selecting.profile.find_by_move(&"DoublePunch").duplicate(true)
	asset.move = &"TestNamedPunch"
	asset.data.damage = 2
	asset.data.can_multi_hit = false
	var definition = load("res://Scripts/Game-Wide/Combat/AttackHitDefinition.gd")
	var first = definition.new()
	first.hit_id = &"first_punch"
	first.normal_data = asset.data.duplicate()
	first.normal_data.damage = 3
	first.normal_data.hitstun_frames = 12
	first.normal_data.reaction_id = &"HURT_LIGHT_FRONT"
	var second = definition.new()
	second.hit_id = &"second_punch"
	second.normal_data = asset.data.duplicate()
	second.normal_data.damage = 7
	second.normal_data.hitstun_frames = 24
	second.normal_data.reaction_id = &"HURT_LIGHT_SIDE"
	second.counter_hit_data = second.normal_data.duplicate()
	second.counter_hit_data.damage = 13
	second.counter_hit_data.hitstun_frames = 36
	second.counter_hit_data.reaction_id = &"HURT_HEAVY"
	second.counter_hit_data.knockback = Vector3(0,0,6)
	var fallback = definition.new()
	fallback.hit_id = &"default_hit"
	asset.hits.assign([first,second,fallback])
	check(ResourceSaver.save(asset,"res://.godot/named_hit_test_asset.tres") == OK,"Resource save failed")
	asset = ResourceLoader.load("res://.godot/named_hit_test_asset.tres","",ResourceLoader.CACHE_MODE_IGNORE)
	check(asset.hits.size() == 3 and asset.hits[1].counter_hit_data.damage == 13,"Named hits did not survive save/reload")
	selecting.profile.attacks.append(asset)
	check(selecting.apply_move(asset.move),"Named move preparation failed")
	var hand = selecting.skel.get_node("BA_HIT_mixamorig_RightHand/HitBox_R_hand")
	var size: Vector3 = hand.target_world_size
	var offset: Vector3 = hand.target_world_offset
	hand.hit_resolved.disconnect(hand._on_hit_resolved)
	hand.hit_resolved.connect(func(_hit, _target, ctx): results.append(ctx))
	var hurt = load("res://Scripts/Game-Wide/HurtBoxes/Hurtbox.gd").new()
	var hurt2 = load("res://Scripts/Game-Wide/HurtBoxes/Hurtbox.gd").new()
	var combatant = defender.get_node("Combatant")
	combatant.max_health = 10000
	combatant.health = 10000
	for area in [hurt,hurt2]:
		area.combatant = combatant
		area.owner_team = hand.combatant.team_id+1
	var reaction = combatant.hit_react_state
	var block_reaction = combatant.block_hit_react
	# Deterministic reaction clips let us inspect animation restart and selection.
	var reactions := AnimationLibrary.new()
	for key in ["light","side","heavy","block","block_heavy"]:
		var clip := Animation.new()
		clip.length = 2.0
		reactions.add_animation(key,clip)
	defender.animation_player.add_animation_library("named_react",reactions)
	reaction.default_anim = &"named_react/light"
	reaction.light_front_anim = &"named_react/light"
	reaction.light_side_anim = &"named_react/side"
	reaction.heavy_anim = &"named_react/heavy"
	block_reaction.default_block_anim = &"named_react/block"
	block_reaction.heavy_block_anim = &"named_react/block_heavy"
	var health: int = combatant.health
	hand.activate_hit(&"first_punch",5.0)
	hand._on_area_entered(hurt)
	hand._on_area_entered(hurt2)
	check(combatant.health == health-3 and results.size() == 1,"Same strike counted multiple hurtboxes")
	check(results[-1].hit_id == &"first_punch" and results[-1].move_id == asset.move,"Context lost move/hit ID")
	check(is_equal_approx(reaction._stun_time,12.0/Engine.physics_ticks_per_second),"First-hit stun not applied")
	check(defender.animation_player.assigned_animation == &"named_react/light","First reaction not selected")
	var first_activation: int = results[-1].activation_id
	hand.activate_hit(&"second_punch",5.0)
	hand._on_area_entered(hurt)
	check(combatant.health == health-10,"Same hand's second hit did not use different damage")
	check(results[-1].activation_id != first_activation and not results[-1].was_counterhit,"Second strike identity/counter state wrong")
	check(defender.animation_player.assigned_animation == &"named_react/side","Second reaction not selected")
	defender.animation_player.advance(0.2)
	hand.activate_hit(&"second_punch",5.0)
	hand._on_area_entered(hurt)
	check(defender.animation_player.current_animation_position < 0.01,"Repeated reaction animation did not restart")
	check(hand.target_world_size == size and hand.target_world_offset == offset,"Named hits altered standard geometry")
	hand.activate(5.0)
	hand._on_area_entered(hurt)
	check(results[-1].damage == 2 and results[-1].hit_id == &"","Legacy activate retained named data")
	hand.activate_hit(&"default_hit",5.0)
	hand._on_area_entered(hurt)
	check(results[-1].damage == 2,"Empty normal override did not fall back")
	# Build a defender move with a trimmed/sped animation and a source-time window.
	var defence_asset = defending.profile.find_by_move(&"DoublePunch").duplicate(true)
	defence_asset.move = &"TestCounterVulnerable"
	defence_asset.can_be_counter_hit = true
	defence_asset.use_counter_window = true
	defence_asset.counter_open = 0.7
	defence_asset.counter_close = 0.9
	defending.profile.attacks.append(defence_asset)
	var defence_state = defender.get_node("controllers/state_machine/combat-straight")
	defence_state.move_id = defence_asset.move
	defence_state.animation_name = "named_react/light"
	defence_state.playback = load("res://Scripts/Game-Wide/Combat/AttackPlaybackSettings.gd").new()
	defence_state.playback.start_time = 0.5
	defence_state.playback.end_time = 1.2
	defence_state.playback.playback_speed = 2.0
	defence_state.playback.duration_override = -1.0
	defence_state.playback.blend_time = 0.0
	var machine = combatant.state_machine
	machine.change_state(defence_state)
	check(not combatant.is_counter_vulnerable(),"Window opened before source start")
	tick(defender.animation_player,0.11)
	check(combatant.is_counter_vulnerable(),"Trimmed/sped move did not enter source window")
	hand.activate_hit(&"second_punch",5.0)
	hand._on_area_entered(hurt)
	var counter = results[-1]
	check(counter.was_counterhit and counter.damage == 13 and counter.hitstun_frames == 36,"Counter data not resolved")
	check(counter.attack == asset.hits[1].counter_hit_data,"Effects context differs from counter data")
	check(defender.animation_player.assigned_animation == &"named_react/heavy","Counter reaction not selected")
	check(reaction._knockback_velocity.length() > 0,"Counter knockback not applied")
	check(not combatant.is_counter_vulnerable(),"Counter vulnerability survived reaction transition")
	# One activation may contact both a vulnerable and an ordinary defender.
	var bystander = load("res://Scripts/Game-Wide/Combat/Combatant.gd").new()
	root.add_child(bystander)
	var other_hurt = load("res://Scripts/Game-Wide/HurtBoxes/Hurtbox.gd").new()
	other_hurt.combatant = bystander
	other_hurt.owner_team = hurt.owner_team
	hand._on_area_entered(other_hurt)
	check(results[-1].damage == 7 and not results[-1].was_counterhit and bystander.health == 93,"Counter result leaked to another defender in same activation")
	check(counter.damage == 13 and counter.attack == asset.hits[1].counter_hit_data,"Later contact mutated earlier result")
	other_hurt.free()
	bystander.free()
	hand.activate_hit(&"second_punch",5.0)
	hand._on_area_entered(hurt)
	check(not results[-1].was_counterhit and results[-1].damage == 7,"Following hit inherited counter bonus")
	check(asset.data.damage == 2 and asset.hits[1].normal_data.damage == 7,"Shared normal resources were mutated")
	# End boundary, toggle off, whole-move option, and missing counter replacement.
	machine.change_state(defence_state)
	defender.animation_player.seek(0.9,true,true)
	check(not combatant.is_counter_vulnerable(),"Counter close must be exclusive")
	defence_asset.use_counter_window = false
	check(combatant.is_counter_vulnerable(),"Whole-move vulnerability not supported")
	defence_asset.can_be_counter_hit = false
	check(not combatant.is_counter_vulnerable(),"Counter toggle ignored")
	defence_asset.can_be_counter_hit = true
	hand.activate_hit(&"first_punch",5.0)
	hand._on_area_entered(hurt)
	check(results[-1].was_counterhit and results[-1].damage == 3,"Counter without replacement should retain normal data")
	machine.change_state(defence_state)
	combatant.is_blocking = true
	hand.activate_hit(&"second_punch",5.0)
	hand._on_area_entered(hurt)
	check(results[-1].was_blocked and not results[-1].was_counterhit and results[-1].damage == 1,"Blocked hit incorrectly used counter data")
	combatant.is_blocking = false
	combatant._block_release_grace_remaining = 0.0
	for ignored in ["invulnerable","throw","ko"]:
		machine.change_state(defence_state)
		combatant.has_i_frames = ignored == "invulnerable"
		combatant.is_ko = ignored == "ko"
		combatant.active_throw = defender if ignored == "throw" else null
		var count := results.size()
		var before_health: int = combatant.health
		hand.activate_hit(&"second_punch",5.0)
		hand._on_area_entered(hurt)
		check(results.size() == count and combatant.health == before_health,"Ignored contact caused damage/effects: "+ignored)
	combatant.has_i_frames = false
	combatant.is_ko = false
	combatant.active_throw = null
	hand.activate_hit(&"misspelled",5.0)
	check(not hand._active and hand.data == asset.data,"Unknown ID reused old strike")
	for invalid in ["duplicate","empty","null"]:
		var bad = asset.duplicate(true)
		bad.move = StringName("Bad_"+invalid)
		match invalid:
			"duplicate": bad.hits[1].hit_id = bad.hits[0].hit_id
			"empty": bad.hits[1].hit_id = &""
			"null": bad.hits[1] = null
		selecting.profile.attacks.append(bad)
		check(not selecting.apply_move(bad.move) and selecting.active_hitboxes.is_empty(),"Invalid IDs armed a move")
	# Real method keys select named hits on the same hand; a legacy key resets data.
	selecting.apply_move(asset.move)
	var clip := Animation.new()
	clip.length = 0.6
	var track := clip.add_track(Animation.TYPE_METHOD)
	clip.track_set_path(track,attacker.animation_player.get_node(attacker.animation_player.root_node).get_path_to(hand))
	clip.track_insert_key(track,0.05,{"method":&"activate_hit","args":["first_punch",1.0]})
	clip.track_insert_key(track,0.20,{"method":&"activate_hit","args":["second_punch",1.0]})
	clip.track_insert_key(track,0.40,{"method":&"activate","args":[1.0]})
	var library := AnimationLibrary.new()
	library.add_animation("sequence",clip)
	attacker.animation_player.add_animation_library("named_test",library)
	attacker.animation_player.callback_mode_method = AnimationMixer.ANIMATION_CALLBACK_MODE_METHOD_IMMEDIATE
	attacker.animation_player.play("named_test/sequence",0.0)
	tick(attacker.animation_player,0.06)
	check(hand.current_hit_id == &"first_punch" and hand.data.damage == 3,"First named method key failed")
	tick(attacker.animation_player,0.15)
	check(hand.current_hit_id == &"second_punch" and hand.data.damage == 7,"Second named method key failed")
	tick(attacker.animation_player,0.20)
	check(hand.current_hit_id == &"" and hand.data.damage == 2,"Legacy key did not reset override")
	selecting.end_attack()
	check(not hand._active and not hand.activation_allowed and hand.data == asset.data,"Exit kept an override/active hit")
	# Keep one hand physically inside two hurtboxes across successive activations.
	# Move the defender's actual body away so only this controlled fixture overlaps.
	var hit_scene = load("res://Scenes/CharacterNodes/hit_box.tscn").instantiate()
	hit_scene.process_mode = Node.PROCESS_MODE_ALWAYS
	hit_scene.owner_combatant_path = ^"../Combatant"
	hit_scene.position = Vector3(0,10,0)
	attacker.add_child(hit_scene)
	hit_scene.hit_resolved.disconnect(hit_scene._on_hit_resolved)
	hit_scene.apply_attack_asset(asset,asset.get_hitbox_settings()[0])
	hit_scene.hit_resolved.connect(func(_h,_t,ctx): results.append(ctx))
	combatant.hit_react_state = null
	combatant.block_hit_react = null
	machine.change_state(defence_state.idle_state)
	for area in [hurt,hurt2]:
		var shape := CollisionShape3D.new()
		shape.name = "CollisionShape3D"
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(0.5,0.5,0.5)
		area.add_child(shape)
		var debug_mesh := MeshInstance3D.new()
		debug_mesh.name = "MeshInstance3D"
		area.add_child(debug_mesh)
		area.owner_combatant_path = combatant.get_path()
		area.collision_layer = 64
		area.collision_mask = 0
		root.add_child(area)
	# apply_attack_asset sets an offset; position the fixture after applying it.
	hit_scene.position = Vector3(0,10,0)
	for area in [hurt,hurt2]: area.global_position = hit_scene.global_position
	var physical_health: int = combatant.health
	hit_scene.activate_hit(&"first_punch",1.0)
	for frame in 6: await physics_frame
	check(combatant.health == physical_health-3,"Physics overlap did not produce exactly one first hit")
	hit_scene.activate_hit(&"second_punch",1.0)
	for frame in 6: await physics_frame
	check(combatant.health == physical_health-10,"Still-overlapping hand did not produce second hit exactly once")
	hit_scene.deactivate()
	hit_scene.activate_hit(&"first_punch",0.01)
	hit_scene.activate_hit(&"second_punch",1.0)
	await create_timer(0.04).timeout
	check(hit_scene._active and hit_scene.current_hit_id == &"second_punch","Old timeout cancelled newer named strike")
	hit_scene.deactivate()
	hurt.free()
	hurt2.free()
	for actor in actors: actor.free()
	print("NAMED_HIT_TESTS checks=",checks," failures=",failures)
	quit(0 if failures == 0 else 1)
