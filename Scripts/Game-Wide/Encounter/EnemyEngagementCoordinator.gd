extends Node
class_name EnemyEngagementCoordinator

enum EngagementLaneResult {
	CLEAR,
	SCREENED_BY_ALLY,
	TOO_FAR,
	BAD_ANGLE,
	NO_VALID_TARGET,
}

# =============================================================================
# v0.6.2 skeleton
# =============================================================================
# This module is wired now so the attack coordinator has one stable place to ask
# spatial eligibility questions later. v0.6.1 deliberately returns CLEAR so it
# does not change gameplay before the lead-attacker feel pass is validated.

var _is_running: bool = false
var _debug_enabled: bool = false
var _registered_enemies: Array[Node] = []
var _focus_target: Node3D
var _use_lane_checks: bool = false
var _ally_screen_half_angle_degrees: float = 18.0
var _ally_screen_radius: float = 0.85
var _max_engagement_distance: float = 5.0
var _max_engagement_angle_degrees: float = 125.0


func configure_from_profile(
	profile: EncounterCombatProfile,
	focus_target: Node3D,
	debug_enabled: bool
) -> void:
	_focus_target = focus_target
	_debug_enabled = debug_enabled

	if profile == null:
		return

	_use_lane_checks = profile.use_engagement_lane_checks
	_ally_screen_half_angle_degrees = profile.ally_screen_half_angle_degrees
	_ally_screen_radius = profile.ally_screen_radius
	_max_engagement_distance = maxf(profile.max_engagement_distance, 0.0)
	_max_engagement_angle_degrees = clampf(profile.max_engagement_angle_degrees, 0.0, 180.0)


func start_coordinating() -> void:
	_is_running = true
	_debug("Started engagement-lane placeholder")


func stop_coordinating() -> void:
	_is_running = false
	_debug("Stopped engagement-lane placeholder")


func register_enemy_combatants(enemy_combatants: Array[Combatant]) -> void:
	_registered_enemies.clear()

	for combatant: Combatant in enemy_combatants:
		if is_instance_valid(combatant) and combatant.body != null:
			_registered_enemies.append(combatant.body)


func get_engagement_lane_result(enemy: Node) -> EngagementLaneResult:
	if not _is_running or not _use_lane_checks:
		return EngagementLaneResult.CLEAR

	var enemy_3d: Node3D = enemy as Node3D
	if enemy_3d == null or not is_instance_valid(enemy_3d) or _focus_target == null:
		return EngagementLaneResult.NO_VALID_TARGET

	var to_target: Vector3 = _focus_target.global_position - enemy_3d.global_position
	to_target.y = 0.0
	var target_distance: float = to_target.length()

	if target_distance <= 0.001:
		return EngagementLaneResult.NO_VALID_TARGET

	if _max_engagement_distance > 0.0 and target_distance > _max_engagement_distance:
		return EngagementLaneResult.TOO_FAR

	if _max_engagement_angle_degrees < 180.0 and not _is_enemy_facing_target(enemy_3d, to_target):
		return EngagementLaneResult.BAD_ANGLE

	if _is_screened_by_ally(enemy_3d, to_target, target_distance):
		return EngagementLaneResult.SCREENED_BY_ALLY

	return EngagementLaneResult.CLEAR


func has_clear_engagement_lane(enemy: Node) -> bool:
	if not _is_running or not _use_lane_checks:
		return true

	return get_engagement_lane_result(enemy) == EngagementLaneResult.CLEAR


func _debug(message: String) -> void:
	if _debug_enabled:
		print("EnemyEngagementCoordinator: ", message)


func _is_enemy_facing_target(enemy: Node3D, to_target: Vector3) -> bool:
	var forward: Vector3 = -enemy.global_transform.basis.z
	forward.y = 0.0

	if forward.length() <= 0.001:
		return true

	var angle: float = rad_to_deg(forward.normalized().angle_to(to_target.normalized()))
	return angle <= _max_engagement_angle_degrees


func _is_screened_by_ally(enemy: Node3D, to_target: Vector3, target_distance: float) -> bool:
	var lane_dir: Vector3 = to_target.normalized()
	var half_angle_rad: float = deg_to_rad(maxf(_ally_screen_half_angle_degrees, 0.0))
	var screen_radius: float = maxf(_ally_screen_radius, 0.0)

	for ally: Node in _registered_enemies:
		if ally == enemy or not is_instance_valid(ally):
			continue

		var ally_3d: Node3D = ally as Node3D
		if ally_3d == null:
			continue

		if _is_ko_enemy(ally_3d):
			continue

		var to_ally: Vector3 = ally_3d.global_position - enemy.global_position
		to_ally.y = 0.0
		var ally_distance: float = to_ally.length()

		if ally_distance <= 0.001 or ally_distance >= target_distance:
			continue

		var projected_distance: float = to_ally.dot(lane_dir)
		if projected_distance <= 0.0 or projected_distance >= target_distance:
			continue

		var lateral_distance: float = (to_ally - lane_dir * projected_distance).length()
		var angle: float = lane_dir.angle_to(to_ally.normalized())
		if angle <= half_angle_rad and lateral_distance <= screen_radius:
			_debug("%s screened by ally %s" % [enemy.name, ally_3d.name])
			return true

	return false


func _is_ko_enemy(enemy: Node3D) -> bool:
	var thug: ThugMid = enemy as ThugMid
	return thug != null and is_instance_valid(thug.combatant) and thug.combatant.is_ko
