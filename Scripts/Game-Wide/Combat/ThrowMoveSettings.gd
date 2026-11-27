extends Resource
class_name ThrowMoveSettings
## Animation timestamps are source seconds; windows/recovery are gameplay seconds.

@export var attacker_animation: StringName
@export var victim_animation: StringName
@export_range(0.0, 10.0, 0.01) var start_time: float = 0.0
@export_range(0.0, 10.0, 0.01) var contact_time: float = 0.4
@export_range(0.0, 10.0, 0.01) var impact_time: float = 3.5
@export_range(0.0, 10.0, 0.01) var end_time: float = 5.8
@export_range(0.1, 4.0, 0.05) var playback_speed: float = 1.5
@export_range(0.05, 0.6, 0.01) var break_window: float = 0.22
@export_range(0.1, 2.0, 0.01) var whiff_recovery: float = 0.5
@export_range(0.1, 2.0, 0.01) var break_recovery: float = 0.4
@export_range(0.1, 2.0, 0.01) var get_up_duration: float = 0.8
@export var get_up_animation: StringName = &"animations_extra/Crouch_to_stand"
@export_range(1, 100, 1) var damage: int = 24
@export_range(0.2, 2.0, 0.01) var grab_range: float = 1.2
@export_range(5.0, 90.0, 1.0) var grab_half_angle: float = 55.0
## Each point is (source time, distance forward from attacker, distance right).
## The supplied clips are in place, so paired travel belongs to gameplay.
@export var victim_motion: PackedVector3Array = PackedVector3Array([
	Vector3(0.4, 0.7, 0.0), Vector3(2.5, 0.35, 0.0),
	Vector3(3.0, 0.0, 0.0), Vector3(3.5, -0.95, 0.1)
])

func offset_at(time: float) -> Vector2:
	if victim_motion.is_empty():
		return Vector2(0.7, 0.0)
	for i in range(1, victim_motion.size()):
		var a := victim_motion[i - 1]
		var b := victim_motion[i]
		if time <= b.x:
			var weight := clampf((time - a.x) / maxf(b.x - a.x, 0.001), 0.0, 1.0)
			return Vector2(a.y, a.z).lerp(Vector2(b.y, b.z), weight)
	var last := victim_motion[-1]
	return Vector2(last.y, last.z)

func is_valid_for(attacker: AnimationPlayer, victim: AnimationPlayer) -> bool:
	if not attacker.has_animation(attacker_animation) or not victim.has_animation(victim_animation):
		return false
	return start_time < contact_time and contact_time < impact_time and impact_time < end_time \
		and end_time <= minf(attacker.get_animation(attacker_animation).length, victim.get_animation(victim_animation).length) \
		and playback_speed > 0.0 and break_window < (impact_time - contact_time) / playback_speed
