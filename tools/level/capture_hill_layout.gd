extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	change_scene_to_file("res://Scenes/Levels/map_hill_walkable.tscn")
	await process_frame
	await process_frame
	var player: Node = current_scene.get_node("Player")
	player.set_process(false)
	player.set_physics_process(false)
	var camera: Camera3D = current_scene.get_node("Inspection/ElevationCamera")
	camera.position = Vector3(300,310,340)
	camera.look_at(Vector3(5,8,-25))
	camera.size = 380
	camera.make_current()
	current_scene.get_node("Menus/PrototypeControls").hide()
	for i in range(15):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null or img.is_empty():
		push_error("Renderer did not supply an image")
		quit(1)
		return
	img.save_png("res://.godot/hill_overview.png")
	camera = current_scene.get_node("Inspection/PlanCamera")
	camera.size = 430
	camera.make_current()
	for i in range(5):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/hill_plan.png")
	camera = current_scene.get_node("Inspection/ElevationCamera")
	camera.position = Vector3(350,75,20)
	camera.look_at(Vector3(0,12,-25))
	camera.size = 350
	camera.make_current()
	for i in range(5):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/hill_elevation.png")
	camera.position = Vector3(220,110,90)
	camera.look_at(Vector3(100,10,-42))
	camera.size = 190
	for i in range(5):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/hill_rail_connections.png")
	camera.position = Vector3(-155,125,-42)
	camera.look_at(Vector3(-40,25,-130))
	camera.size = 165
	for i in range(5):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/hill_temple_stairs.png")
	print("HILL_CAPTURES_OK")
	quit()
