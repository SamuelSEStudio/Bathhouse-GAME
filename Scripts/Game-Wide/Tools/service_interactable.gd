class_name ServiceInteractable
extends InteractableObject

@export_group("Service")
@export var service_id: StringName = &""
@export_node_path("Camera3D") var interaction_camera_path: NodePath

var _active_player: Player = null
var _used_interaction_camera: bool = false


func _ready() -> void:
	var service_manager: ServiceManagerService = _get_service_manager()

	if service_manager == null:
		return

	if service_manager.service_closed.is_connected(_on_service_closed) == false:
		service_manager.service_closed.connect(_on_service_closed)


func _perform_interaction(player: Player) -> bool:
	if service_id == &"":
		push_warning("%s has no service_id assigned." % name)
		return false

	var service_manager: ServiceManagerService = _get_service_manager()

	if service_manager == null:
		push_warning("%s could not find the ServiceManager autoload." % name)
		return false

	if player.first_person:
		player.exit_inspect_mode()

	if service_manager.open_service_by_id(service_id, self) == false:
		return false

	_active_player = player
	_used_interaction_camera = _activate_interaction_camera()
	return true


func _activate_interaction_camera() -> bool:
	if String(interaction_camera_path) == "":
		return false

	var interaction_camera: Camera3D = get_node_or_null(interaction_camera_path) as Camera3D

	if interaction_camera == null:
		push_warning(
			"%s has an invalid interaction camera path: %s"
			% [name, String(interaction_camera_path)]
		)
		return false

	interaction_camera.set_current(true)
	return true


func _on_service_closed(_service_type: int, closed_service_id: StringName) -> void:
	if closed_service_id != service_id:
		return

	if _used_interaction_camera and is_instance_valid(_active_player):
		_active_player.set_default_cam()

	_active_player = null
	_used_interaction_camera = false


func _get_service_manager() -> ServiceManagerService:
	return get_tree().root.get_node_or_null("ServiceManager") as ServiceManagerService
