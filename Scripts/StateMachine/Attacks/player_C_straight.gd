extends "res://Scripts/StateMachine/Attacks/attack_playback_state.gd"
class_name AttackStraightState

@export var idle_state: State
@export var total_time: float = 0.38

var _t: float = 0.0

# Called when the node enters the scene tree for the first time.
func enter(payload: Variant = null) -> void:
	_t = 0.0
	start_attack(total_time)


func process_physics(delta: float) -> State:
	move_attack(delta)

	_t += delta
	if _t >= _attack_duration:
		return idle_state
	return null
