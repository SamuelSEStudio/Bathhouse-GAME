extends Camera3D
class_name CombatOrbitCamera3D

@export var player_ref: Node3D
@export var primary_target: Node3D

@export var distance: float = 3.6
@export var min_distance: float = 2.6
@export var max_distance: float = 5.4
@export var height: float = 1.35
@export var shoulder_offset: float = 0.45
@export var pitch_degrees: float = -8.0
@export var min_pitch_degrees: float = -25.0
@export var max_pitch_degrees: float = 12.0
@export var yaw_input_strength: float = 120.0
@export var pitch_input_strength: float = 85.0
@export var mouse_yaw_strength: float = 0.12
@export var mouse_pitch_strength: float = 0.09
@export var recenter_delay: float = 0.8
@export var recenter_speed: float = 5.0
@export var position_smooth_time: float = 0.12
@export var rotation_smooth_time: float = 0.08
@export_range(0.0, 1.0, 0.01) var target_focus_weight: float = 0.25
@export_range(0.0, 1.0, 0.01) var threat_focus_weight: float = 0.08
@export var max_extra_distance_from_threats: float = 1.0
@export var threat_distance_scale: float = 0.18

var _framing_targets: Array[Node3D] = []
var _is_active: bool = false
var _yaw_degrees: float = 0.0
var _time_since_input: float = 999.0
var _has_initialized: bool = false


func _ready() -> void:
	set_physics_process(false)
	set_process_unhandled_input(false)


func set_active(enabled: bool) -> void:
	_is_active = enabled
	set_physics_process(enabled)
	set_process_unhandled_input(enabled)

	if enabled:
		_initialize_angles()
		make_current()
		call_deferred("_make_current_if_active")


func configure_from_profile(profile: EncounterCombatProfile) -> void:
	if profile == null:
		return

	distance = profile.orbit_distance
	min_distance = profile.orbit_min_distance
	max_distance = profile.orbit_max_distance
	height = profile.orbit_height
	shoulder_offset = profile.orbit_shoulder_offset
	pitch_degrees = profile.orbit_default_pitch_degrees
	min_pitch_degrees = profile.orbit_min_pitch_degrees
	max_pitch_degrees = profile.orbit_max_pitch_degrees
	yaw_input_strength = profile.orbit_yaw_input_strength
	pitch_input_strength = profile.orbit_pitch_input_strength
	recenter_delay = profile.orbit_recenter_delay
	recenter_speed = profile.orbit_recenter_speed
	target_focus_weight = profile.orbit_target_focus_weight
	threat_focus_weight = profile.orbit_threat_focus_weight
	max_extra_distance_from_threats = profile.orbit_max_extra_distance_from_threats


func set_player(node: Node3D) -> void:
	if player_ref == node:
		return

	player_ref = node
	_has_initialized = false


func set_primary_target(node: Node3D) -> void:
	if primary_target == node:
		return

	primary_target = node
	_has_initialized = false


func set_framing_targets(targets: Array[Node3D]) -> void:
	_framing_targets.clear()

	for target: Node3D in targets:
		if target != null and not _framing_targets.has(target):
			_framing_targets.append(target)


func clear_framing_targets() -> void:
	_framing_targets.clear()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_active:
		return

	var mouse_motion: InputEventMouseMotion = event as InputEventMouseMotion
	if mouse_motion == null:
		return

	_yaw_degrees -= mouse_motion.relative.x * mouse_yaw_strength
	pitch_degrees = clampf(
		pitch_degrees - mouse_motion.relative.y * mouse_pitch_strength,
		min_pitch_degrees,
		max_pitch_degrees
	)
	_time_since_input = 0.0


func _physics_process(delta: float) -> void:
	if not _is_active or not is_instance_valid(player_ref):
		return

	if not _has_initialized:
		_initialize_angles()

	_apply_look_input(delta)
	_apply_recenter(delta)
	_update_camera_transform(delta)


func _apply_look_input(delta: float) -> void:
	var look_x: float = (
		Input.get_action_strength("look_right")
		- Input.get_action_strength("look_left")
	)
	var look_y: float = (
		Input.get_action_strength("look_down")
		- Input.get_action_strength("look_up")
	)

	if absf(look_x) > 0.01 or absf(look_y) > 0.01:
		_yaw_degrees -= look_x * yaw_input_strength * delta
		pitch_degrees = clampf(
			pitch_degrees + look_y * pitch_input_strength * delta,
			min_pitch_degrees,
			max_pitch_degrees
		)
		_time_since_input = 0.0
	else:
		_time_since_input += delta


func _apply_recenter(delta: float) -> void:
	if _time_since_input < recenter_delay:
		return

	var desired_yaw: float = _get_default_yaw_degrees()
	var weight: float = 1.0 - exp(-delta * recenter_speed)
	_yaw_degrees = rad_to_deg(lerp_angle(
		deg_to_rad(_yaw_degrees),
		deg_to_rad(desired_yaw),
		weight
	))


func _update_camera_transform(delta: float) -> void:
	var focus_center: Vector3 = _get_focus_center()
	var orbit_distance: float = clampf(
		_compute_required_distance(focus_center),
		min_distance,
		max_distance
	)
	var yaw_rad: float = deg_to_rad(_yaw_degrees)
	var pitch_rad: float = deg_to_rad(pitch_degrees)
	var flat_dir: Vector3 = Vector3(sin(yaw_rad), 0.0, cos(yaw_rad)).normalized()
	var up_offset: float = sin(-pitch_rad) * orbit_distance
	var back_distance: float = cos(pitch_rad) * orbit_distance
	var right: Vector3 = Vector3.UP.cross(flat_dir).normalized()

	var desired_position: Vector3 = focus_center
	desired_position += flat_dir * back_distance
	desired_position += Vector3.UP * (height + up_offset)
	desired_position += right * shoulder_offset

	var position_weight: float = 1.0 - exp(-delta / maxf(position_smooth_time, 0.001))
	global_position = global_position.lerp(desired_position, position_weight)

	var look_target: Vector3 = _get_look_target(focus_center)
	var desired_basis: Basis = Basis.looking_at((look_target - global_position).normalized(), Vector3.UP)
	var rotation_weight: float = 1.0 - exp(-delta / maxf(rotation_smooth_time, 0.001))
	global_basis = global_basis.slerp(desired_basis, rotation_weight).orthonormalized()


func _get_focus_center() -> Vector3:
	var center: Vector3 = player_ref.global_position

	if is_instance_valid(primary_target):
		center += (primary_target.global_position - player_ref.global_position) * target_focus_weight

	var threat_count: int = 0
	var threat_offset: Vector3 = Vector3.ZERO
	for target: Node3D in _framing_targets:
		if is_instance_valid(target) and target != player_ref and target != primary_target:
			threat_offset += target.global_position - player_ref.global_position
			threat_count += 1

	if threat_count > 0:
		center += (threat_offset / float(threat_count)) * threat_focus_weight

	return center


func _get_look_target(focus_center: Vector3) -> Vector3:
	var look_target: Vector3 = focus_center + Vector3.UP * height

	if is_instance_valid(primary_target):
		var target_look: Vector3 = primary_target.global_position + Vector3.UP * (height * 0.75)
		var look_weight: float = clampf(target_focus_weight + 0.25, 0.0, 0.65)
		look_target = look_target.lerp(target_look, look_weight)

	return look_target


func _compute_required_distance(center: Vector3) -> float:
	var max_spread: float = 0.0
	var positions: Array[Vector3] = []
	positions.append(player_ref.global_position)

	if is_instance_valid(primary_target):
		positions.append(primary_target.global_position)

	for target: Node3D in _framing_targets:
		if is_instance_valid(target):
			positions.append(target.global_position)

	for position: Vector3 in positions:
		var flat_offset: Vector3 = position - center
		flat_offset.y = 0.0
		max_spread = maxf(max_spread, flat_offset.length())

	var extra_distance: float = clampf(
		max_spread * threat_distance_scale,
		0.0,
		max_extra_distance_from_threats
	)
	return distance + extra_distance


func _initialize_angles() -> void:
	_yaw_degrees = _get_default_yaw_degrees()
	pitch_degrees = clampf(pitch_degrees, min_pitch_degrees, max_pitch_degrees)
	_time_since_input = recenter_delay
	_has_initialized = true


func _get_default_yaw_degrees() -> float:
	if not is_instance_valid(player_ref):
		return _yaw_degrees

	var target_position: Vector3 = player_ref.global_position + player_ref.global_transform.basis.z
	if is_instance_valid(primary_target):
		target_position = primary_target.global_position

	var away_from_target: Vector3 = player_ref.global_position - target_position
	away_from_target.y = 0.0

	if away_from_target.length() <= 0.001:
		away_from_target = player_ref.global_transform.basis.z
		away_from_target.y = 0.0

	if away_from_target.length() <= 0.001:
		return _yaw_degrees

	away_from_target = away_from_target.normalized()
	return rad_to_deg(atan2(away_from_target.x, away_from_target.z))


func _make_current_if_active() -> void:
	if _is_active:
		make_current()
