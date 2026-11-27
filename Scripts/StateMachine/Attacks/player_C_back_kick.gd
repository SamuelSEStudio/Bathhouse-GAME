extends "res://Scripts/StateMachine/Attacks/attack_playback_state.gd"
class_name AttackBackKickState

@export var idle_state: State
@export var combo_ref: ComboInput
@export var cancel_open_at: float = 0.12
@export var cancel_close_at: float = 0.32
@export var total_time: float = 1.20

var _t: float = 0.0

func enter(payload: Variant = null) -> void:
	_t = 0.0 
	start_attack(total_time)


func process_physics(delta: float) -> State:
	move_attack(delta)
	
	_t += delta
	if combo_ref and Input.is_action_just_pressed("Kick"):
		combo_ref.push_kick()  # make sure 'A' is in the buffer now
	if _t >= _attack_duration:
		return idle_state
	return null
