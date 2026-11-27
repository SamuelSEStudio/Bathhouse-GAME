extends SceneTree
## Bake the prepared numerical layout to a normal editable .tscn.
## All generated meshes, CSG shells, collision and cameras are saved in the scene.

const OUTPUT := "res://Scenes/Levels/map_hill_walkable.tscn"
var scene: Node3D
var data: Dictionary
var materials: Dictionary = {}

func _initialize() -> void:
	call_deferred("run")

func adopt(parent: Node, child: Node, node_name: String) -> void:
	child.name = node_name
	parent.add_child(child)
	child.owner = scene

func group(node_name: String) -> Node3D:
	var node := Node3D.new()
	adopt(scene, node, node_name)
	return node

func mat(key: String, color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = key
	material.albedo_color = color
	material.roughness = 0.95
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	materials[key] = material
	return material

func vector(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])

func box(parent: Node, node_name: String, pos: Vector3, size: Vector3, material: Material, solid: bool = true) -> CSGBox3D:
	var node := CSGBox3D.new()
	adopt(parent, node, node_name)
	node.position = pos
	node.size = size
	node.material = material
	node.use_collision = solid
	return node

func surface(parent: Node, node_name: String, vertices: PackedVector3Array, indices: PackedInt32Array, material: Material, colors: PackedColorArray = PackedColorArray()) -> MeshInstance3D:
	# Godot uses clockwise winding. Every generated surface is a walking top.
	for i in range(0,indices.size(),3):
		var normal := (vertices[indices[i+1]]-vertices[indices[i]]).cross(vertices[indices[i+2]]-vertices[indices[i]])
		if normal.y > 0:
			var swap := indices[i+1]
			indices[i+1] = indices[i+2]
			indices[i+2] = swap
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	if not colors.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var st := SurfaceTool.new()
	st.create_from(mesh, 0)
	st.generate_normals()
	mesh = st.commit()
	mesh.surface_set_material(0, material)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	adopt(parent, node, node_name)
	var body := StaticBody3D.new()
	adopt(node, body, "Solid")
	var collider := CollisionShape3D.new()
	collider.shape = mesh.create_trimesh_shape()
	adopt(body, collider, "Collision")
	return node

func height_at(x: float, z: float) -> float:
	var xs: Array = data.xs
	var zs: Array = data.zs
	var u := clampf((x-float(xs[0]))/float(data.grid),0.0,xs.size()-1.00001)
	var v := clampf((z-float(zs[0]))/float(data.grid),0.0,zs.size()-1.00001)
	var ix := int(u)
	var iz := int(v)
	var fx := u-ix
	var fz := v-iz
	var a: float = data.heights[iz][ix]
	var b: float = data.heights[iz][ix+1]
	var c: float = data.heights[iz+1][ix]
	var d: float = data.heights[iz+1][ix+1]
	if fx+fz <= 1.0:
		return a+(b-a)*fx+(c-a)*fz
	return d+(c-d)*(1.0-fx)+(b-d)*(1.0-fz)

func grid_indices(width: int, depth: int) -> PackedInt32Array:
	var indices := PackedInt32Array()
	indices.resize((width-1)*(depth-1)*6)
	var cursor := 0
	for z in range(depth-1):
		for x in range(width-1):
			var a := z*width+x
			indices[cursor] = a
			indices[cursor+1] = a+width
			indices[cursor+2] = a+1
			indices[cursor+3] = a+1
			indices[cursor+4] = a+width
			indices[cursor+5] = a+width+1
			cursor += 6
	return indices

func run() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://.godot/hill_layout.json"))
	if data.is_empty():
		push_error("Run build_hill_layout.py first")
		quit(1)
		return
	scene = Node3D.new()
	scene.name = "HillVillagePrototype"
	scene.set_script(load("res://Scripts/Levels/hill_prototype.gd"))
	mat("Ground", Color("899584")).vertex_color_use_as_albedo = true
	mat("Building", Color("bcb9b0"))
	mat("Foundation", Color("85887e"))
	mat("road", Color("4c5357"))
	mat("path", Color("91b4bc"))
	mat("rail", Color("304e68"))
	mat("bridge", Color("b8c1c0"))
	mat("crossing", Color("a6bcc0"))
	mat("RailSteel", Color("8997a1"))
	mat("RailSleeper", Color("566670"))
	mat("Water", Color("497e99"))
	mat("Portal", Color("7d8984"))
	mat("Dark", Color("202c32"))
	mat("Accent", Color("cab485"))
	var terrain := group("Terraces")
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	for z in range(data.zs.size()):
		for x in range(data.xs.size()):
			var h: float = data.heights[z][x]
			vertices.append(Vector3(data.xs[x],h,data.zs[z]))
			var tone := 0.93 + 0.07 * fmod(floor(h/6.0), 2.0)
			colors.append(Color(tone,tone,tone,1))
	surface(terrain,"ContinuousTerracedGround",vertices,grid_indices(data.xs.size(),data.zs.size()),materials.Ground,colors)
	var houses := group("Buildings")
	var foundations := group("FoundationPads")
	var plots := group("LevelBuildingPlots")
	for b: Dictionary in data.buildings:
		var building := box(houses,b.name,vector(b.pos),vector(b.size),materials.Building)
		var rows: Array = b.basis
		building.basis = Basis(Vector3(rows[0][0],rows[1][0],rows[2][0]),Vector3(rows[0][1],rows[1][1],rows[2][1]),Vector3(rows[0][2],rows[1][2],rows[2][2]))
		var pad_height := maxf(0.25,float(b.base)+0.3)
		var pad := box(foundations,b.name+"_Pad",Vector3(b.pos[0],float(b.base)-pad_height/2.0,b.pos[2]),Vector3(float(b.size[0]),pad_height,float(b.size[2])),materials.Foundation)
		pad.rotation.y = b.yaw
		# A precise, level ground cap meets the light building base, even where
		# the coarse terrain grid cannot represent a narrow adjacent stair cut.
		var plot := box(plots,b.name+"_Ground",Vector3(b.pos[0],float(b.base)-0.13,b.pos[2]),Vector3(float(b.size[0])+0.6,0.26,float(b.size[2])+0.6),materials.Ground)
		plot.rotation.y = b.yaw
	var paths := group("Routes")
	var markers := group("RouteCenterlines")
	markers.visible = false
	var route_index := 0
	for route: Dictionary in data.routes:
		vertices = PackedVector3Array()
		for row: Array in route.rows:
			for p: Array in row:
				vertices.append(vector(p))
		var material: Material = materials[route.kind]
		var route_surface := surface(paths,route.name,vertices,grid_indices(route.points.size(),route.rows.size()),material)
		# Only the visible surface is biased: coplanar original rectangles must
		# not fight for depth at junctions. Collision stays at the tested height.
		route_index += 1
		route_surface.position.y = route_index*0.0005
		route_surface.get_node("Solid").position.y = -route_surface.position.y
		if route.get("stairs",false):
			# Keep the uninterrupted ramp collider, but render only landings.
			# The normal CSG tread boxes supply the visible stair flights.
			var arrays: Array = route_surface.mesh.surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var source_indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var landing_indices := PackedInt32Array()
			for i in range(0,source_indices.size(),3):
				var a: Vector3 = points[source_indices[i]]
				var b: Vector3 = points[source_indices[i+1]]
				var c: Vector3 = points[source_indices[i+2]]
				if maxf(a.y,maxf(b.y,c.y))-minf(a.y,minf(b.y,c.y)) < 0.0001:
					landing_indices.append(source_indices[i])
					landing_indices.append(source_indices[i+1])
					landing_indices.append(source_indices[i+2])
			arrays[Mesh.ARRAY_INDEX] = landing_indices
			var visible_mesh := ArrayMesh.new()
			visible_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			visible_mesh.surface_set_material(0,material)
			route_surface.mesh = visible_mesh
		var path := Path3D.new()
		path.curve = Curve3D.new()
		for p: Array in route.points:
			path.curve.add_point(vector(p))
		adopt(markers,path,route.name)
	var details := group("PlanningLandmarks")
	# The courtyard uses the original Paths/CSGBox3D90 surface above.
	# A simple bridge with supports and edge kerbs; the rail bed stays underneath.
	var bridge_y := 8.04
	for x in [91.5,119.0]:
		for z in [-18.4,-12.6]:
			box(details,"BridgePier",Vector3(x,bridge_y/2.0,z),Vector3(1.0,bridge_y,1.0),materials.Foundation)
	box(details,"BridgeDeck",Vector3(105.5,bridge_y-0.25,-15.5),Vector3(29,0.45,6.5),materials.bridge)
	for z in [-18.9,-12.1]:
		box(details,"BridgeEdge",Vector3(105.5,bridge_y+0.3,z),Vector3(29,0.6,0.25),materials.bridge)
	# A genuinely open, two-ended tunnel under terraced mountain mass.
	var rail: Dictionary = data.rail_design
	var tunnel_x: float = data.tunnel_x
	var tunnel_z: float = rail.tunnel_z
	var tunnel_length: float = rail.tunnel_length
	var ceiling: float = float(rail.level)+float(rail.clearance)
	for x in [tunnel_x-7.25,tunnel_x+7.25]:
		box(details,"TunnelWall",Vector3(x,ceiling/2.0,tunnel_z-tunnel_length/2.0),Vector3(3,ceiling,tunnel_length),materials.Portal)
	for i in range(3):
		var roof_top := 24.0+i*4.0
		box(details,"MountainTunnelTerrace",Vector3(tunnel_x,(roof_top+ceiling)/2.0,tunnel_z-(i+0.5)*tunnel_length/3.0),Vector3(18,roof_top-ceiling,tunnel_length/3.0),materials.Ground)
	for z in [tunnel_z,tunnel_z-tunnel_length]:
		box(details,"TunnelLintel",Vector3(tunnel_x,ceiling+0.5,z),Vector3(17.5,1.0,1.0),materials.Portal)
	# Station placeholders from pass one crossed the corrected street plan.
	# Railway indication is deliberately schematic, without trains or gameplay.
	var railway := group("RailwayGuide")
	for route: Dictionary in data.routes:
		if route.kind != "rail": continue
		for i in range(0,route.points.size()-1,2):
			var a := vector(route.points[i])
			var b := vector(route.points[mini(i+2,route.points.size()-1)])
			var delta := b-a
			var cross := Vector3(-delta.z,0,delta.x).normalized()
			for offset in [-1.7,1.7]:
				var steel := box(railway,"Rail",(a+b)/2.0+cross*offset+Vector3.UP*0.09,Vector3(0.11,0.12,delta.length()+0.04),materials.RailSteel,false)
				steel.rotation.y = atan2(delta.x,delta.z)
			var sleeper := box(railway,"Sleeper",a+Vector3.UP*0.025,Vector3(4.3,0.05,0.32),materials.RailSleeper,false)
			sleeper.rotation.y = atan2(delta.x,delta.z)
	# River remains a non-walkable planning surface, outside the retained layout.
	box(details,"RiverPlanningSurface",Vector3(204,-1.6,-20),Vector3(47,0.3,390),materials.Water,false)
	make_stairs(group("StairFlights"))
	add_world()
	var player: Node3D = load("res://Scenes/Player/player.tscn").instantiate()
	adopt(scene,player,"Player")
	player.position = Vector3(-45,height_at(-45,-177)+1.0,-177)
	player.floor_snap_length = 0.35
	var layer := CanvasLayer.new()
	adopt(scene,layer,"Menus")
	var pause: Control = load("res://Menus/pause_menu_ui.tscn").instantiate()
	adopt(layer,pause,"PauseMenuUI")
	var hint := Label.new()
	hint.text = "HILL VILLAGE / PROTOTYPE\nF2 Plan   F3 Elevation   F4 Walk   L Area labels\nInspection: WASD pan / wheel zoom   |   Esc Pause"
	hint.position = Vector2(20,16)
	hint.add_theme_font_size_override("font_size",16)
	hint.add_theme_color_override("font_shadow_color",Color(0,0,0,0.9))
	hint.add_theme_constant_override("shadow_offset_x",1)
	hint.add_theme_constant_override("shadow_offset_y",1)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	adopt(layer,hint,"PrototypeControls")
	var labels := group("AreaLabels")
	for info: Array in [["TEMPLE TERRACE",Vector3(-24,46,-164)],["UPPER VILLAGE",Vector3(35,33,-116)],["MID TERRACES",Vector3(35,25,-61)],["LOWER TOWN",Vector3(40,12,117)],["RAIL / STATION",Vector3(90,12,55)]]:
		var label := Label3D.new()
		label.text = info[0]
		label.position = info[1]
		label.font_size = 50
		label.pixel_size = 0.08
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		adopt(labels,label,str(info[0]).replace(" / ","_"))
	var packed := PackedScene.new()
	var error := packed.pack(scene)
	if error == OK:
		error = ResourceSaver.save(packed,OUTPUT)
	print("HILL_BAKE_RESULT ",error," ",OUTPUT)
	scene.free()
	quit(error)

func make_stairs(parent: Node) -> void:
	# Visible flat treads over smooth, solid route collision. This keeps stairs
	# usable by the existing player controller without changing it globally.
	for entry: Dictionary in data.stairs:
		var pos := vector(entry.pos)-Vector3.UP*0.045
		var size := vector(entry.size)+Vector3.UP*0.09
		var step := box(parent,entry.route+"_Step",pos,size,materials.path,false)
		step.rotation.y = entry.yaw

func add_world() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("c6d3d4")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e3e8e1")
	env.ambient_light_energy = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	world.environment = env
	adopt(scene,world,"WorldEnvironment")
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-28,0)
	sun.light_color = Color("fff0d7")
	sun.light_energy = 0.65
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 600
	adopt(scene,sun,"Sun")
	var inspection := group("Inspection")
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 430
	camera.far = 1500
	adopt(inspection,camera,"PlanCamera")
	camera.position = Vector3(5,430,-20)
	camera.rotation_degrees = Vector3(-90,0,0)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 430
	camera.far = 1500
	adopt(inspection,camera,"ElevationCamera")
	camera.position = Vector3(330,110,260)
	camera.transform = camera.transform.looking_at(Vector3(5,12,-25),Vector3.UP)
