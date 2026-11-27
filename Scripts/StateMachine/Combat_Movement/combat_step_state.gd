extends State
## Shared startup for combat walking. Brief command taps keep the idle pose.
@export_group("Movement Response")
@export_range(0.0, 0.25, 0.01, "suffix:s") var movement_start_delay: float = 0.06
@export_range(0.0, 0.5, 0.01, "suffix:s") var acceleration_time: float = 0.12
var _movement_elapsed: float = 0.0

func _begin_step(idle_animation: String) -> void:
	_movement_elapsed = 0.0
	player.velocity.x = 0.0
	player.velocity.z = 0.0
	play_state_animation(idle_animation if movement_start_delay > 0.0 else animation_name)

func _step_speed(delta: float, top_speed: float) -> float:
	_movement_elapsed += delta
	if _movement_elapsed <= movement_start_delay:
		return 0.0
	if acceleration_time <= 0.0:
		return top_speed
	return top_speed * clampf((_movement_elapsed - movement_start_delay) / acceleration_time, 0.0, 1.0)

func _step_animation(idle_animation: String) -> String:
	return idle_animation if _movement_elapsed < movement_start_delay else animation_name