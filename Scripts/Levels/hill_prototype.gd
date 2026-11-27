extends Node3D
## Inspection controls belong only to the polished prototype copy.

@export var overview_size: float = 430.0
@export var elevation_size: float = 430.0
@export var pan_speed: float = 90.0
@export var minimum_zoom: float = 70.0
@export var maximum_zoom: float = 600.0
@export var show_area_labels: bool = false

@onready var player: Node3D = $Player
@onready var overview: Camera3D = $Inspection/PlanCamera
@onready var elevation: Camera3D = $Inspection/ElevationCamera
@onready var labels: Node3D = $AreaLabels

var _inspecting: bool = false

func _ready() -> void:
	overview.size = overview_size
	elevation.size = elevation_size
	labels.visible = show_area_labels

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_F2:
				_inspect(overview)
			KEY_F3:
				_inspect(elevation)
			KEY_F4:
				_walk()
			KEY_L:
				labels.visible = not labels.visible
			_:
				return
		get_viewport().set_input_as_handled()
	if _inspecting and event is InputEventMouseButton and event.pressed:
		var camera := get_viewport().get_camera_3d()
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.size = maxf(minimum_zoom, camera.size * 0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.size = minf(maximum_zoom, camera.size * 1.1)

func _process(delta: float) -> void:
	if not _inspecting:
		return
	var direction := Vector3(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		0.0,
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	)
	get_viewport().get_camera_3d().position += direction * pan_speed * delta
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _inspect(camera: Camera3D) -> void:
	if not _inspecting:
		player.call("lock_input")
	_inspecting = true
	camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _walk() -> void:
	if _inspecting:
		player.call("unlock_input")
	_inspecting = false
	player.call("set_default_cam")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
