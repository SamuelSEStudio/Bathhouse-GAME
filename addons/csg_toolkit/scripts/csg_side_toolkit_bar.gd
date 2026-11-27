@tool
class_name CSGSideToolkitBar
extends Control

@onready var config: CsgTkConfig:
	get:
		return get_tree().root.get_node_or_null(CsgToolkit.AUTOLOAD_NAME) as CsgTkConfig

var operation: CSGShape3D.Operation = CSGShape3D.OPERATION_UNION
var selected_material: BaseMaterial3D
var selected_shader: ShaderMaterial
var selected_custom_scene_path: String = ""
var custom_scene_materials: Dictionary = {}

@onready var picker_button: Button = $ScrollContainer/HBoxContainer/Material/MaterialPicker
@onready var custom_place_button: Button = $ScrollContainer/HBoxContainer/CSG/CustomPlace

func _enter_tree():
	EditorInterface.get_selection().selection_changed.connect(_on_selection_changed)

func _exit_tree():
	EditorInterface.get_selection().selection_changed.disconnect(_on_selection_changed)

func _on_selection_changed():
	if config == null:
		return

	if not config.auto_hide:
		return

	var selection = EditorInterface.get_selection().get_selected_nodes()
	if selection.any(func (node): return node is Node3D):
		show()
	else:
		hide()

func _ready():
	picker_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	custom_place_button.disabled = selected_custom_scene_path == ""
	# Connect material picker button if not connected via scene
	if not picker_button.pressed.is_connected(_on_material_picker_pressed):
		picker_button.pressed.connect(_on_material_picker_pressed)
	set_process_unhandled_key_input(true)

func _unhandled_key_input(event: InputEvent):
	# Shortcut: action_key + 1/2/3 to set operation (Union / Intersection / Subtraction)
	if not (event is InputEventKey):
		return
	var ev := event as InputEventKey
	if ev.pressed and not ev.echo:
		# Ensure action key is held (config.action_key)
		if Input.is_key_pressed(config.action_key):
			match ev.physical_keycode:
				KEY_1, KEY_KP_1:
					set_operation(0)
					_accept_shortcut_feedback("Union")
				KEY_2, KEY_KP_2:
					set_operation(1)
					_accept_shortcut_feedback("Intersection")
				KEY_3, KEY_KP_3:
					set_operation(2)
					_accept_shortcut_feedback("Subtraction")

func _accept_shortcut_feedback(label: String):
	# Provide lightweight visual/editor feedback. Avoid static call to non-existent get_status_bar in Godot 4.
	# Fallback: print to output.
	var ei = EditorInterface
	if ei:
		# Some editor builds expose status bar via base control's children - skip deep search for now.
		print("CSG Operation: %s" % label)
	else:
		print("CSG Operation: %s" % label)

func _on_box_pressed():
	create_csg(CSGBox3D)

func _on_cylinder_pressed():
	create_csg(CSGCylinder3D)

func _on_mesh_pressed():
	create_csg(CSGMesh3D)

func _on_polygon_pressed():
	create_csg(CSGPolygon3D)

func _on_sphere_pressed():
	create_csg(CSGSphere3D)

func _on_torus_pressed():
	create_csg(CSGTorus3D)


func _on_custom_pick_pressed() -> void:
	_request_custom_scene()


func _on_custom_place_pressed() -> void:
	create_custom_scene()


# Operation Toggle (accept optional arg for signal variations)
func _on_operation_pressed(val := 0):
	set_operation(val)

func _on_config_pressed():
	var config_view_scene = preload("res://addons/csg_toolkit/scenes/config_window.tscn")
	var config_view = config_view_scene.instantiate()
	config_view.close_requested.connect(func ():
		get_tree().root.remove_child(config_view)
		config_view.queue_free()
	)
	get_tree().root.add_child(config_view)

func _request_material():
	var dialog = EditorFileDialog.new()
	dialog.title = "Select Material"
	dialog.display_mode = EditorFileDialog.DISPLAY_LIST
	dialog.filters = ["*.tres, *.material, *.res"]
	dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	dialog.position = ((EditorInterface.get_base_control().size / 2) as Vector2i) - dialog.size
	dialog.close_requested.connect(func ():
		get_tree().root.remove_child(dialog)
		dialog.queue_free()
	)
	get_tree().root.add_child(dialog)
	dialog.show()
	var res_path = await dialog.file_selected
	var res = ResourceLoader.load(res_path)
	if res == null:
		return
	if res is BaseMaterial3D:
		update_material(res)
	elif res is ShaderMaterial:
		update_shader(res)
	else:
		return
	var previewer = EditorInterface.get_resource_previewer()
	previewer.queue_edited_resource_preview(res, self, "_update_picker_icon", null)


func _request_custom_scene() -> void:
	var dialog = EditorFileDialog.new()
	dialog.title = "Select Custom Shape"
	dialog.display_mode = EditorFileDialog.DISPLAY_LIST
	dialog.filters = ["*.glb, *.gltf, *.tscn ; Scene or model files"]
	dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	if DirAccess.dir_exists_absolute("res://Scenes/Prototype-models"):
		dialog.current_dir = "res://Scenes/Prototype-models"
	elif DirAccess.dir_exists_absolute("res://Assets/models/prototype_models"):
		dialog.current_dir = "res://Assets/models/prototype_models"
	dialog.position = ((EditorInterface.get_base_control().size / 2) as Vector2i) - dialog.size
	dialog.close_requested.connect(func ():
		get_tree().root.remove_child(dialog)
		dialog.queue_free()
	)
	get_tree().root.add_child(dialog)
	dialog.show()

	var res_path = await dialog.file_selected
	var loaded_scene = ResourceLoader.load(res_path)
	if loaded_scene is PackedScene == false:
		push_warning("Selected custom shape is not a scene: %s" % String(res_path))
		return

	selected_custom_scene_path = String(res_path)
	custom_place_button.disabled = false
	custom_place_button.tooltip_text = "Place %s" % selected_custom_scene_path.get_file()
	custom_place_button.text = selected_custom_scene_path.get_file().get_basename().left(3).to_upper()


func _update_picker_icon(path, preview, thumbnail, userdata):
	if preview:
		picker_button.icon = preview

func set_operation(val: int):
	match val:
		0: operation = CSGShape3D.OPERATION_UNION
		1: operation = CSGShape3D.OPERATION_INTERSECTION
		2: operation = CSGShape3D.OPERATION_SUBTRACTION
		_: operation = CSGShape3D.OPERATION_UNION

func update_material(material: BaseMaterial3D):
	selected_material = material
	selected_shader = null
	_store_selected_custom_material(material)

func update_shader(shader: ShaderMaterial):
	selected_material = null
	selected_shader = shader
	_store_selected_custom_material(shader)

func create_csg(type: Variant):
	var selection = EditorInterface.get_selection()
	var selected_nodes = selection.get_selected_nodes()
	if selected_nodes.is_empty() or !(selected_nodes[0] is CSGShape3D):
		push_warning("Select a CSGShape3D to add a new CSG node")
		return
	var selected_node: CSGShape3D = selected_nodes[0]
	var csg: CSGShape3D
	match type:
		CSGBox3D: csg = CSGBox3D.new()
		CSGCylinder3D: csg = CSGCylinder3D.new()
		CSGSphere3D: csg = CSGSphere3D.new()
		CSGMesh3D: csg = CSGMesh3D.new()
		CSGPolygon3D: csg = CSGPolygon3D.new()
		CSGTorus3D: csg = CSGTorus3D.new()

	csg.operation = operation
	if selected_material:
		csg.material = selected_material
	elif selected_shader:
		csg.material = selected_shader

	if (selected_node.get_owner() == null):
		return

	var parent: Node
	var add_as_child := false

	# Behavior inversion now uses secondary_action_key (e.g. Alt) instead of primary action key
	var invert := Input.is_key_pressed(config.secondary_action_key)
	if config.default_behavior == CsgTkConfig.CSGBehavior.SIBLING:
		add_as_child = invert
	else:
		add_as_child = !invert

	parent = selected_node if add_as_child else selected_node.get_parent()
	if parent == null:
		return

	# Try undo manager path if plugin provided one
	if CsgToolkit.undo_manager:
		var insert_index := parent.get_child_count()
		CsgToolkit.undo_manager.create_action("Add %s" % csg.get_class())
		# DO methods
		CsgToolkit.undo_manager.add_do_method(self, "_undoable_add_csg", parent, csg, selected_node.get_owner(), selected_node.global_position, insert_index)
		CsgToolkit.undo_manager.add_do_method(self, "_select_created_csg", csg)
		# UNDO methods
		CsgToolkit.undo_manager.add_undo_method(self, "_undoable_remove_csg", parent, csg)
		CsgToolkit.undo_manager.add_undo_method(self, "_clear_selection_if", csg)
		CsgToolkit.undo_manager.commit_action()
	else:
		parent.add_child(csg, true)
		csg.owner = selected_node.get_owner()
		csg.global_position = selected_node.global_position
		call_deferred("_select_created_csg", csg)


func create_custom_scene() -> void:
	if selected_custom_scene_path == "":
		_request_custom_scene()
		return

	var packed_scene: PackedScene = ResourceLoader.load(selected_custom_scene_path) as PackedScene
	if packed_scene == null:
		push_warning("Could not load custom shape: %s" % selected_custom_scene_path)
		return

	var scene_root: Node = EditorInterface.get_edited_scene_root()
	if scene_root == null:
		push_warning("Open or create a scene before placing a custom shape.")
		return

	var selection = EditorInterface.get_selection()
	var selected_nodes = selection.get_selected_nodes()
	var selected_node: Node = selected_nodes[0] if selected_nodes.is_empty() == false else scene_root
	var parent: Node = _get_custom_scene_parent(selected_node, scene_root)
	if parent == null:
		return

	var instance: Node = packed_scene.instantiate()
	_apply_selected_material_to_custom_scene(instance)
	var owner_ref: Node = scene_root
	var insert_index := parent.get_child_count()
	var global_pos: Vector3 = _get_custom_scene_position(selected_node)

	if CsgToolkit.undo_manager:
		CsgToolkit.undo_manager.create_action("Place custom shape")
		CsgToolkit.undo_manager.add_do_method(
			self,
			"_undoable_add_custom_scene",
			parent,
			instance,
			owner_ref,
			global_pos,
			insert_index
		)
		CsgToolkit.undo_manager.add_do_method(self, "_select_created_csg", instance)
		CsgToolkit.undo_manager.add_undo_method(self, "_undoable_remove_csg", parent, instance)
		CsgToolkit.undo_manager.add_undo_method(self, "_clear_selection_if", instance)
		CsgToolkit.undo_manager.commit_action()
	else:
		_undoable_add_custom_scene(parent, instance, owner_ref, global_pos, insert_index)
		call_deferred("_select_created_csg", instance)


func _get_custom_scene_parent(selected_node: Node, scene_root: Node) -> Node:
	var add_as_child := false
	if config != null:
		var invert := Input.is_key_pressed(config.secondary_action_key)
		if config.default_behavior == CsgTkConfig.CSGBehavior.SIBLING:
			add_as_child = invert
		else:
			add_as_child = !invert

	if selected_node == scene_root:
		return scene_root

	if add_as_child and selected_node is Node3D:
		return selected_node

	var parent: Node = selected_node.get_parent()
	if parent != null:
		return parent

	return scene_root


func _get_custom_scene_position(selected_node: Node) -> Vector3:
	if selected_node is Node3D:
		return (selected_node as Node3D).global_position

	return Vector3.ZERO


func _undoable_add_custom_scene(
	parent: Node,
	instance: Node,
	owner_ref: Node,
	global_pos: Vector3,
	insert_index: int
) -> void:
	if instance.get_parent() != parent:
		parent.add_child(instance, true)
		if insert_index >= 0 and insert_index < parent.get_child_count():
			parent.move_child(instance, insert_index)

	_set_owner_recursive(instance, owner_ref)

	if instance is Node3D:
		(instance as Node3D).global_position = global_pos
		if _should_align_custom_scene_to_bounds():
			_align_node3d_bottom_center_to_global_position(instance as Node3D, global_pos)


func _set_owner_recursive(node: Node, owner_ref: Node) -> void:
	node.owner = owner_ref
	for child in node.get_children():
		_set_owner_recursive(child, owner_ref)


func _apply_selected_material_to_custom_scene(root: Node) -> void:
	var material: Material = _get_material_for_custom_scene()
	if material == null:
		return

	if _object_has_property(root, "material"):
		root.set("material", material)

	var stack: Array[Node] = [root]
	while stack.is_empty() == false:
		var current: Node = stack.pop_back()
		if current is MeshInstance3D:
			var mesh_instance := current as MeshInstance3D
			mesh_instance.material_override = material

		for child in current.get_children():
			stack.append(child)


func _store_selected_custom_material(material: Material) -> void:
	if selected_custom_scene_path == "" or material == null:
		return

	custom_scene_materials[selected_custom_scene_path] = material


func _get_material_for_custom_scene() -> Material:
	if selected_custom_scene_path != "" and custom_scene_materials.has(selected_custom_scene_path):
		return custom_scene_materials[selected_custom_scene_path] as Material

	if selected_material != null:
		return selected_material

	return selected_shader


func _should_align_custom_scene_to_bounds() -> bool:
	var extension := selected_custom_scene_path.get_extension().to_lower()
	return extension == "glb" or extension == "gltf"


func _object_has_property(object: Object, property_name: String) -> bool:
	for property in object.get_property_list():
		if String(property.get("name", "")) == property_name:
			return true

	return false


func _align_node3d_bottom_center_to_global_position(node: Node3D, target_position: Vector3) -> void:
	var bounds: AABB = _get_node3d_visual_bounds(node)
	if bounds.size == Vector3.ZERO:
		return

	var anchor := Vector3(
		bounds.position.x + bounds.size.x * 0.5,
		bounds.position.y,
		bounds.position.z + bounds.size.z * 0.5
	)
	node.global_position += target_position - anchor


func _get_node3d_visual_bounds(root: Node3D) -> AABB:
	var bounds := AABB()
	var has_bounds := false
	var root_inverse := root.global_transform.affine_inverse()
	var stack: Array[Node] = [root]

	while stack.is_empty() == false:
		var current: Node = stack.pop_back()
		if current is MeshInstance3D:
			var mesh_instance := current as MeshInstance3D
			if mesh_instance.mesh != null:
				var local_transform: Transform3D = root_inverse * mesh_instance.global_transform
				var mesh_bounds: AABB = local_transform * mesh_instance.get_aabb()
				if has_bounds:
					bounds = bounds.merge(mesh_bounds)
				else:
					bounds = mesh_bounds
					has_bounds = true

		for child in current.get_children():
			stack.append(child)

	return bounds


func _deferred_select(csg: Node):
	call_deferred("_select_created_csg", csg)

func _undoable_add_csg(parent: Node, csg: CSGShape3D, owner_ref: Node, global_pos: Vector3, insert_index: int):
	if csg.get_parent() != parent:
		parent.add_child(csg, true)
		if insert_index >= 0 and insert_index < parent.get_child_count():
			parent.move_child(csg, insert_index)
	csg.owner = owner_ref
	csg.global_position = global_pos

func _undoable_remove_csg(parent: Node, csg: Node):
	if csg.get_parent() == parent:
		parent.remove_child(csg)
	# Intentionally do NOT free node so redo can re-add it. If you need memory, implement a recreate pattern instead.

func _clear_selection_if(csg: Node):
	var selection = EditorInterface.get_selection()
	if selection:
		var nodes: Array = selection.get_selected_nodes()
		if csg in nodes:
			selection.remove_node(csg)

func _select_created_csg(csg: Node):
	var selection = EditorInterface.get_selection()
	selection.clear()
	selection.add_node(csg)

func _add_as_child(selected_node: CSGShape3D, csg: CSGShape3D):
	selected_node.add_child(csg, true)
	csg.owner = selected_node.get_owner()
	csg.global_position = selected_node.global_position

func _add_as_sibling(selected_node: CSGShape3D, csg: CSGShape3D):
	selected_node.get_parent().add_child(csg, true)
	csg.owner = selected_node.get_owner()
	csg.global_position = selected_node.global_position

func _on_material_picker_pressed() -> void:
	_request_material()
