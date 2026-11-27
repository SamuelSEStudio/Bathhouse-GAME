extends "res://Scripts/StateMachine/Attacks/attack_playback_state.gd"
class_name AttackKickState

@export var idle_state: State
@export var straight_state: State
@export var cancel_open_at: float = 0.12
@export var cancel_close_at: float = 0.32
@export var total_time: float = 0.32
@export var combo_ref: ComboInput

var _t: float = 0.0

func enter(payload: Variant = null) -> void:
	_t = 0.0 
	start_attack(total_time)


func process_physics(delta: float) -> State:
	move_attack(delta)
	
	_t += delta
	if combo_ref and Input.is_action_just_pressed("Kick"):
		combo_ref.push_kick()  # make sure 'A' is in the buffer now
	
	var window := attack_cancel_window(cancel_open_at, cancel_close_at)
	if not follow_up_enabled and combo_ref and _t >= window.x and _t <= window.y:
		if combo_ref.match([&"F", &"F", &"P"], combo_ref.tap_grace * 2.0):
			combo_ref.clear_recent(combo_ref.tap_grace * 2.0)
			return straight_state
	
	if _t >= _attack_duration:
		return idle_state
	return null
