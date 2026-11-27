extends Node
class_name EncounterCameraCoordinator

# =============================================================================
# v0.7b camera bridge
# =============================================================================
# SoftLockCoordinator chooses the preferred opponent.
# This module applies that target to the player and chooses side-on or dynamic
# encounter framing for the existing FightCam2D.

@export var fight_camera: FightCam2D
@export var orbit_camera: CombatOrbitCamera3D

var _is_running: bool = false
var _debug_enabled: bool = false
var _player_body: Player
var _role_coordinator: EnemyRoleCoordinator
var _soft_lock_coordinator: SoftLockCoordinator
var _registered_enemies: Array[Node] = []
var _camera_style: int = EncounterCombatProfile.CameraStyle.SIDE_ON_DUEL
var _frame_pressure_enemies: bool = true
var _frame_hold_off_enemies: bool = false
var _max_secondary_threats: int = 0


func _physics_process(_delta: float) -> void:
	if not _is_running:
		return

	if _camera_style == EncounterCombatProfile.CameraStyle.DYNAMIC_ENCOUNTER:
		var preferred_target: Node3D = null
		if _soft_lock_coordinator != null:
			preferred_target = _soft_lock_coordinator.get_preferred_target()

		_apply_framing_targets(preferred_target)

	if _camera_style == EncounterCombatProfile.CameraStyle.COMBAT_ORBIT_3D:
		var orbit_target: Node3D = null
		if _soft_lock_coordinator != null:
			orbit_target = _soft_lock_coordinator.get_preferred_target()

		_apply_orbit_targets(orbit_target)


func configure_from_profile(
	profile: EncounterCombatProfile,
	focus_target: Node3D,
	role_coordinator: EnemyRoleCoordinator,
	soft_lock_coordinator: SoftLockCoordinator,
	debug_enabled: bool
) -> void:
	_player_body = focus_target as Player
	_role_coordinator = role_coordinator
	_soft_lock_coordinator = soft_lock_coordinator
	_debug_enabled = debug_enabled

	if profile != null:
		_camera_style = profile.camera_style
		_frame_pressure_enemies = profile.frame_pressure_enemies
		_frame_hold_off_enemies = profile.frame_hold_off_enemies
		_max_secondary_threats = maxi(profile.max_secondary_threats, 0)

		if orbit_camera != null:
			orbit_camera.configure_from_profile(profile)

	if _soft_lock_coordinator != null:
		var callback: Callable = _on_preferred_target_changed
		if not _soft_lock_coordinator.preferred_target_changed.is_connected(callback):
			_soft_lock_coordinator.preferred_target_changed.connect(callback)


func start_coordinating() -> void:
	_is_running = true
	_apply_camera_activation()

	if _soft_lock_coordinator != null:
		_on_preferred_target_changed(_soft_lock_coordinator.get_preferred_target())

	_debug("Started encounter camera bridge")


func stop_coordinating() -> void:
	_is_running = false
	if orbit_camera != null:
		orbit_camera.set_active(false)
	_debug("Stopped encounter camera bridge")


func register_enemy_combatants(enemy_combatants: Array[Combatant]) -> void:
	_registered_enemies.clear()

	for combatant: Combatant in enemy_combatants:
		if is_instance_valid(combatant) and combatant.body != null:
			_registered_enemies.append(combatant.body)


func get_relevant_enemies_for_framing() -> Array[Node]:
	var enemies: Array[Node] = []

	if (
		_camera_style != EncounterCombatProfile.CameraStyle.DYNAMIC_ENCOUNTER
		and _camera_style != EncounterCombatProfile.CameraStyle.COMBAT_ORBIT_3D
	):
		return enemies

	var preferred_target: Node3D = null
	if _soft_lock_coordinator != null:
		preferred_target = _soft_lock_coordinator.get_preferred_target()

	if _max_secondary_threats <= 0:
		return enemies

	var candidates: Array[Node] = []
	for enemy: Node in _registered_enemies:
		if not is_instance_valid(enemy) or enemy == preferred_target:
			continue

		var enemy_3d: Node3D = enemy as Node3D
		if enemy_3d == null or _is_ko_enemy(enemy_3d):
			continue

		if not _should_frame_enemy(enemy):
			continue

		candidates.append(enemy)

	candidates.sort_custom(_sort_by_distance_to_player)

	var secondary_count: int = 0
	for enemy: Node in candidates:
		enemies.append(enemy)
		secondary_count += 1

		if secondary_count >= _max_secondary_threats:
			break

	return enemies


func _on_preferred_target_changed(new_target: Node3D) -> void:
	if _player_body != null:
		_player_body.combat_target = new_target

	if fight_camera != null:
		fight_camera.set_opponent(new_target)
		_apply_framing_targets(new_target)

	if orbit_camera != null:
		orbit_camera.set_primary_target(new_target)
		_apply_orbit_targets(new_target)

	if new_target != null:
		_debug("Applied camera/player target: %s" % new_target.name)


func _debug(message: String) -> void:
	if _debug_enabled:
		print("EncounterCameraCoordinator: ", message)


func _apply_framing_targets(primary_target: Node3D) -> void:
	if fight_camera == null:
		return

	if _camera_style != EncounterCombatProfile.CameraStyle.DYNAMIC_ENCOUNTER:
		fight_camera.clear_framing_targets()
		return

	var framing_targets: Array[Node3D] = []
	if primary_target != null:
		framing_targets.append(primary_target)

	for enemy: Node in get_relevant_enemies_for_framing():
		var enemy_3d: Node3D = enemy as Node3D
		if enemy_3d != null and not framing_targets.has(enemy_3d):
			framing_targets.append(enemy_3d)

	fight_camera.set_framing_targets(framing_targets)


func _apply_orbit_targets(primary_target: Node3D) -> void:
	if orbit_camera == null:
		return

	if _camera_style != EncounterCombatProfile.CameraStyle.COMBAT_ORBIT_3D:
		orbit_camera.clear_framing_targets()
		return

	orbit_camera.set_player(_player_body)
	orbit_camera.set_primary_target(primary_target)

	var framing_targets: Array[Node3D] = []
	if primary_target != null:
		framing_targets.append(primary_target)

	for enemy: Node in get_relevant_enemies_for_framing():
		var enemy_3d: Node3D = enemy as Node3D
		if enemy_3d != null and not framing_targets.has(enemy_3d):
			framing_targets.append(enemy_3d)

	orbit_camera.set_framing_targets(framing_targets)


func _apply_camera_activation() -> void:
	var use_orbit: bool = _camera_style == EncounterCombatProfile.CameraStyle.COMBAT_ORBIT_3D

	if orbit_camera != null:
		orbit_camera.set_active(use_orbit)

	if fight_camera != null:
		if use_orbit:
			fight_camera.current = false
		else:
			fight_camera.make_current()


func _should_frame_enemy(enemy: Node) -> bool:
	if _role_coordinator == null:
		return true

	match _role_coordinator.get_role(enemy):
		EnemyRoleCoordinator.EnemyRole.ACTIVE_ATTACKER:
			return true
		EnemyRoleCoordinator.EnemyRole.OPPORTUNITY_ATTACKER:
			return true
		EnemyRoleCoordinator.EnemyRole.PRESSURE:
			return _frame_pressure_enemies
		EnemyRoleCoordinator.EnemyRole.HOLD_OFF:
			return _frame_hold_off_enemies

	return false


func _is_ko_enemy(enemy: Node3D) -> bool:
	var thug: ThugMid = enemy as ThugMid
	return thug != null and is_instance_valid(thug.combatant) and thug.combatant.is_ko


func _sort_by_distance_to_player(a: Node, b: Node) -> bool:
	if _player_body == null:
		return false

	var a_3d: Node3D = a as Node3D
	var b_3d: Node3D = b as Node3D

	if a_3d == null or b_3d == null:
		return false

	return (
		a_3d.global_position.distance_squared_to(_player_body.global_position)
		< b_3d.global_position.distance_squared_to(_player_body.global_position)
	)
