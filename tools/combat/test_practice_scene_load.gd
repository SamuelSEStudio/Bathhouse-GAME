extends SceneTree
## Exercise real scene startup, with combat targets already assigned in the scene.

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var controller = load("res://Scripts/Game-Wide/Combat/ThrowController.gd").new()
	assert(not controller.is_neutral(), "Uninitialized controller must not read a missing state machine")
	assert(not controller.can_start(), "Throws must wait for controller and fighter readiness")
	assert(not controller.can_be_grabbed(), "Uninitialized fighter cannot receive throws")
	controller.free()
	var scene: PackedScene = load("res://Scenes/Levels/world_park_practice.tscn")
	assert(scene != null, "Practice scene loads")
	var park := scene.instantiate()
	root.add_child(park)
	current_scene = park
	await process_frame
	var controllers := park.find_children("ThrowController", "", true, false)
	assert(controllers.size() >= 3, "Player and both thugs have throw controllers")
	for throws in controllers:
		assert(throws.is_node_ready() and throws.actor.is_node_ready(), "Fighter initialized")
		assert(throws.machine != null and throws.machine.current_state != null, "State machine initialized")
		assert(throws.attack_w12.player == throws.actor and throws.attack_w09.player == throws.actor, "Throw states initialized")
	# Let the active encounter/AI update after startup as well.
	for i in 120:
		await physics_frame
	print("PRACTICE_SCENE_LOAD_OK: ", controllers.size(), " initialized fighters")
	quit()
