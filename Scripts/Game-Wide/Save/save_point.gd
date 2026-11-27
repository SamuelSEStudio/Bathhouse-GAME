class_name SavePoint
extends InteractableObject

const SAVE_POINT_MENU: PackedScene = preload("res://Scenes/Menus_UI/save_point_menu.tscn")

@export_group("Save Point")
@export var save_point_id: StringName = &""
@export_node_path("Marker3D") var spawn_marker_path: NodePath = ^"SpawnMarker"

var _open_menu: SavePointMenu = null
var _active_player: Player = null


func _ready() -> void:
	add_to_group("save_points")


func can_interact(player: Player) -> bool:
	if is_instance_valid(_open_menu):
		return false
	return super.can_interact(player)


func _perform_interaction(player: Player) -> bool:
	if save_point_id == &"":
		push_warning("%s needs a unique save_point_id." % name)
		return false
	var menu_instance: Node = SAVE_POINT_MENU.instantiate()
	var menu: SavePointMenu = menu_instance as SavePointMenu
	if menu == null:
		menu_instance.queue_free()
		return false

	_active_player = player
	_active_player.velocity = Vector3.ZERO
	_active_player.lock_input()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_open_menu = menu
	get_tree().current_scene.add_child(_open_menu)
	_open_menu.setup(self)
	_open_menu.closed.connect(_on_menu_closed)
	return true


func get_spawn_transform() -> Transform3D:
	var marker: Marker3D = get_node_or_null(spawn_marker_path) as Marker3D
	if marker != null:
		return marker.global_transform
	return global_transform


func _on_menu_closed() -> void:
	if is_instance_valid(_active_player):
		_active_player.unlock_input()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_active_player = null
	_open_menu = null
