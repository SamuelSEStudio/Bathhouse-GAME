extends SceneTree

var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)

func run() -> void:
	change_scene_to_file("res://Scenes/Levels/map_hill_walkable.tscn")
	await process_frame
	await process_frame
	for i in range(90):
		await physics_frame
	var scene: Node3D = current_scene
	var player: CharacterBody3D = scene.get_node("Player")
	check(player.is_on_floor(),"Player must settle on the temple terrace")
	check(player.position.y > 30.0,"Spawn must not fall through the terrain")
	var space := scene.get_world_3d().direct_space_state
	var route_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://.godot/hill_layout.json"))
	verify_original_plan(scene,route_data)
	var support_misses: Array[String] = []
	var obstacles: Array[String] = []
	var samples := 0
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.4
	for route: Dictionary in route_data.routes:
		var walk_samples: Array = route.get("walk_samples",route.points)
		for i in range(0,walk_samples.size(),4):
			var p: Array = walk_samples[i]
			var pos := Vector3(p[0],p[1],p[2])
			var ray := PhysicsRayQueryParameters3D.create(pos+Vector3.UP*0.6,pos-Vector3.UP*1.0,1)
			var hit := space.intersect_ray(ray)
			if hit.is_empty():
				support_misses.append("%s[%s] %s" % [route.name,i,pos])
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = capsule
			query.collision_mask = 1
			query.transform = Transform3D(Basis.IDENTITY,pos+Vector3.UP*1.1)
			var blocked := space.intersect_shape(query,4)
			if not blocked.is_empty():
				obstacles.append("%s[%s] %s by %s" % [route.name,i,pos,blocked[0].collider.get_path()])
			samples += 1
	check(support_misses.is_empty(),"Unsupported route samples: %s" % support_misses.size())
	check(obstacles.is_empty(),"Obstructed route samples: %s" % obstacles.size())
	var report := {"samples":samples,"support_misses":support_misses,"obstacles":obstacles,"spawn":str(player.position)}
	var output := FileAccess.open("res://.godot/hill_validation.json",FileAccess.WRITE)
	output.store_string(JSON.stringify(report,"  "))
	output.close()
	if not OS.get_cmdline_user_args().has("--skip-walk"):
		for route_name in ["Roads_CSGBox3D85","Roads_CSGBox3D38","Paths_CSGBox3D89","Paths_CSGBox3D13","Paths_CSGBox3D78","Paths_CSGBox3D25","Roads_CSGBox3D102","Railway_CurvedAlignment"]:
			await walk_route(scene,route_data,route_name)
		await walk_route(scene,route_data,"Paths_CSGBox3D89",true)
	# Verify camera inspection and return-to-menu without leaving input locked.
	scene._inspect(scene.get_node("Inspection/PlanCamera"))
	check(root.get_camera_3d() == scene.get_node("Inspection/PlanCamera"),"Plan camera selection")
	scene._walk()
	check(root.get_camera_3d() == player.default_cam,"Return to walking camera")
	var pause: Control = scene.get_node("Menus/PauseMenuUI")
	pause.pause_game()
	pause.exit_menu_button.pressed.emit()
	await process_frame
	await process_frame
	check(current_scene.scene_file_path=="res://Menus/main_menu.tscn" and not paused,"Return to main menu")
	print("HILL_VALIDATION samples=",samples," failures=",failures.size())
	quit(1 if not failures.is_empty() else 0)

func walk_route(scene: Node3D, route_data: Dictionary, route_name: String, reverse: bool = false) -> void:
	var route: Dictionary
	for entry: Dictionary in route_data.routes:
		if entry.name == route_name:
			route = entry
	var points: Array = route.points.duplicate()
	if reverse: points.reverse()
	var probe := CharacterBody3D.new()
	probe.name = "WalkabilityProbe"
	probe.collision_layer = 0
	probe.collision_mask = 1
	probe.floor_snap_length = 0.35
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.334171
	capsule.height = 1.84935
	shape.shape = capsule
	shape.position.y = 0.915947
	probe.add_child(shape)
	scene.add_child(probe)
	var first: Array = points[0]
	probe.position = Vector3(first[0],first[1]+0.3,first[2])
	Engine.time_scale = 4.0
	var stuck := false
	for point: Array in points:
		var target := Vector3(point[0],point[1],point[2])
		var steps := 0
		while Vector2(probe.position.x-target.x,probe.position.z-target.z).length()>0.45:
			await physics_frame
			var direction := (target-probe.position)*Vector3(1,0,1)
			direction = direction.normalized()
			probe.velocity.x = direction.x*5.0
			probe.velocity.z = direction.z*5.0
			probe.velocity.y -= 20.0*probe.get_physics_process_delta_time()
			probe.move_and_slide()
			steps += 1
			if steps>90 or probe.position.y<target.y-4:
				check(false,"Walking probe %s stuck at %s toward %s" % [route_name,probe.position,target])
				stuck = true
				break
		if stuck: break
	Engine.time_scale = 1.0
	if not stuck:
		print("HILL_WALK_OK ",route_name," reverse=",reverse)
	probe.queue_free()
	await process_frame

func verify_original_plan(scene: Node3D, layout: Dictionary) -> void:
	# This independent check uses Godot's parser, not the Python matrix decoder.
	var source: Node3D = load("res://map hi;;.tscn").instantiate()
	var max_error := 0.0
	for b: Dictionary in layout.buildings:
		var original: CSGBox3D = source.get_node(b.source_path)
		var actual: CSGBox3D = scene.get_node(b.source_path)
		check(Vector2(actual.position.x,actual.position.z).distance_to(Vector2(original.position.x,original.position.z))<0.001,"Building plan position: "+b.name)
		check(actual.basis.is_equal_approx(original.basis) and actual.size.is_equal_approx(original.size),"Building rotation/size: "+b.name)
		var plot: CSGBox3D = scene.get_node("LevelBuildingPlots/"+b.name+"_Ground")
		check(absf(plot.position.y+plot.size.y/2.0-float(b.base))<0.001,"Ground must meet building base: "+b.name)
	for route: Dictionary in layout.routes:
		if route.kind == "rail": continue # Approved replacement is one curved alignment.
		var original: CSGBox3D = source.get_node(route.source_path)
		var guide: Path3D = scene.get_node("RouteCenterlines/"+route.name)
		for i in range(guide.curve.point_count):
			var fraction := float(i)/float(guide.curve.point_count-1)
			var expected := original.transform*Vector3(0,original.size.y/2.0,lerpf(-original.size.z/2.0,original.size.z/2.0,fraction))
			var actual := guide.curve.get_point_position(i)
			max_error = maxf(max_error,Vector2(expected.x,expected.z).distance_to(Vector2(actual.x,actual.z)))
		# All four saved mesh corners must match the projected source rectangle.
		var mesh: MeshInstance3D = scene.get_node("Routes/"+route.name)
		var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for x_sign in [-1.0,1.0]:
			for z_sign in [-1.0,1.0]:
				var expected := original.transform*(original.size*Vector3(x_sign,1,z_sign)/2.0)
				var nearest := INF
				for vertex: Vector3 in vertices:
					nearest = minf(nearest,Vector2(expected.x,expected.z).distance_to(Vector2(vertex.x,vertex.z)))
				max_error = maxf(max_error,nearest)
	check(max_error<0.001,"Road/path plan drift: %s metres" % max_error)
	# Iteration 3 intentionally grades the old terrain; validate the baked result
	# against the design data instead of requiring the old ungraded heights.
	var retained: Dictionary = layout
	var terrain: MeshInstance3D = scene.get_node("Terraces/ContinuousTerracedGround")
	var terrain_vertices: PackedVector3Array = terrain.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var max_height_error := 0.0
	for vertex: Vector3 in terrain_vertices:
		var ix := roundi((vertex.x-float(retained.xs[0]))/float(retained.grid))
		var iz := roundi((vertex.z-float(retained.zs[0]))/float(retained.grid))
		max_height_error = maxf(max_height_error,absf(vertex.y-float(retained.heights[iz][ix])))
	check(max_height_error<0.00001,"Baked terrain differs from graded design")
	source.free()
	print("HILL_PLAN_MATCH buildings=",layout.buildings.size()," routes=",layout.routes.size()," max_error_m=",max_error)
