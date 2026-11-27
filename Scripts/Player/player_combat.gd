extends Node
class_name ComboInput

var _camera_ref: Camera3D
var _player_ref: Player
var _combat_movement_style: int = EncounterCombatProfile.CombatMovementStyle.SIDE_VIEW_LEGACY
@export var debug_inputs: bool = false
@export var visuals: Node3D                         # player.visuals
enum AxisLocal { X = 0, Z_NEG = 1 }
@export var visuals_forward_axis: AxisLocal = AxisLocal.X
@export_range(0.1, 1.0, 0.05) var ff_window: float = 0.50
## Total time from the first forward tap to Kick for F, B, B + K.
@export_range(0.1, 1.0, 0.05) var low_sweep_input_window: float = 0.75
@export_range(0.1, 1.5, 0.05) var clear_window: float = 0.70
@export_range(0.1, 1.0, 0.05) var tap_grace: float = 0.35  # window for sequences
#--------Attack states--------#
#--------PUNCHES---------#
@export var jab_state: State                  # neutral Punch
@export var straight_state: State             # F Punch (karate combo (weak looking)
@export var hook_state: State                 # B + Punch (no fwd mvmnt)
@export var inside_punch_state: State         # FB + Punch (push)
@export var back_hook_state: State            # BF + Punch
@export var back_uppercut_state: State        # BB + Punch
@export var forward_punch_state:State         # FF + Punch
@export var punch_string_combo: State 
#---------KICKS--------#
@export var neutral_kick_state: State         # neutral Kick
@export var front_kick_state: State           # F Kick change
@export var back_kick_state: State            # B Kick
@export var snap_kick_state: State            # FF + Kick
@export var double_kick_state: State          # FB + Kick
@export var DB_kick_state: State            # BB + Kick
@export var BF_kick_state: State          # BF + Kick 
@export var lowSweep_kick_state: State         # FBB + Kick 

@export_group("Combat Dash")
@export var dash_enabled: bool = true
@export_range(0.1, 0.5, 0.01, "suffix:s") var dash_tap_window: float = 0.25
@export var dash_forward_state: State
@export var dash_backward_state: State
var _last_dash_direction: int = 0
var _last_dash_tap: float = -10.0
var _held_direction_actions: Dictionary = {}

# ring buffer of recent Inputs [(input, time)]
var _buf: Array[Dictionary] = []  # [{i: StringName, s: float}]


func _ready() -> void:
	_player_ref = get_parent() as Player
	if _player_ref != null:
		_combat_movement_style = _player_ref.combat_movement_style


func _process(_dt: float) -> void:
	# Prune old items
	var now: float = Time.get_ticks_msec() * 0.001
	for action in _held_direction_actions.keys():
		if not Input.is_action_pressed(action):
			_held_direction_actions.erase(action)
	for i in range(_buf.size() - 1, -1, -1):
		if now - float(_buf[i]["s"]) > 1.25:  # keep ~1.25s history
			_buf.remove_at(i)

	# Attack
	if Input.is_action_just_pressed("Punch"):
		if debug_inputs:
			print("P")
		_push_input(&"P")
		
	if Input.is_action_just_pressed("Kick"):
		if debug_inputs:
			print("K")
		_push_input(&"K")
		
func match(sequence:Array[StringName], within_seconds: float) -> bool:
	var now: float = Time.get_ticks_msec() * 0.001
	var idx: int = _buf.size() -1
	var si: int = sequence.size() -1
	
	while si >= 0 and idx >=0:
		var item := _buf[idx]
		var age : float = now - float(item["s"])
		if age > within_seconds:
			break
		if StringName(item["i"]) == sequence[si]:
			si -= 1
		idx -= 1
	return si < 0 
func clear_recent(seconds: float) -> void:
	var now: float = Time.get_ticks_msec() * 0.001
	for i in range(_buf.size() - 1, -1, -1):
		if now - float(_buf[i]["s"]) <= seconds:
			_buf.remove_at(i)
		
func set_camera(cam: Camera3D) -> void:
	_camera_ref = cam


func set_combat_movement_style(style: int) -> void:
	_combat_movement_style = style
	_held_direction_actions.clear()
	_last_dash_direction = 0
	
func resolve_attack(button: StringName) -> State:
	if button == &"K" and lowSweep_kick_state and match([&"F", &"B", &"B", button], low_sweep_input_window):
		clear_recent(maxf(clear_window, low_sweep_input_window))
		return lowSweep_kick_state
	if match([&"B", &"B", button], ff_window):
		clear_recent(clear_window)
		if button == &"P" and back_uppercut_state: return back_uppercut_state
		if button == &"K" and DB_kick_state: return DB_kick_state
	if match([&"F", &"B", button], ff_window):
		clear_recent(clear_window)
		if button == &"P" and inside_punch_state: return inside_punch_state
		if button == &"K" and double_kick_state: return double_kick_state 
	if match([&"B", &"F", button], ff_window):
		clear_recent(clear_window)
		if button == &"P" and back_hook_state: return back_hook_state
		if button == &"K" and DB_kick_state: return DB_kick_state
	if match([&"F", &"F", button], ff_window):
		clear_recent(clear_window)
		if button == &"P" and forward_punch_state: return forward_punch_state
		if button == &"K" and front_kick_state: return front_kick_state
	if _is_forward_held():
		if button == &"P" and straight_state: return straight_state
		if button == &"K" and snap_kick_state: return snap_kick_state
	if _is_back_held():
		if button == &"K" and back_kick_state: return back_kick_state
		if button == &"P" and hook_state: return hook_state
		
	if button == &"P" and jab_state: return punch_string_combo
	if button == &"K" and neutral_kick_state: return neutral_kick_state
	return null
	
#----------------------Helpers------------------------#
func _push_input(input: StringName) -> void:
	_buf.append({"i": input, "s": Time.get_ticks_msec() * 0.001})

func _lane_axis() -> Vector3:
	if (
		_combat_movement_style == EncounterCombatProfile.CombatMovementStyle.ORBIT_TARGET_RELATIVE
		and _player_ref != null
	):
		return _player_ref.get_orbit_combat_lane_dir(null, Vector3.RIGHT)

	if _player_ref != null and is_instance_valid(_player_ref.combat_target):
		var to_target: Vector3 = _player_ref.combat_target.global_position - _player_ref.global_position
		to_target.y = 0.0
		if to_target.length() > 0.0001:
			return to_target.normalized()

	if _camera_ref:
		var r := _camera_ref.global_transform.basis.x
		var v := Vector3(r.x,0.0,r.z)
		return v.normalized() if v.length() > 0.0001 else Vector3.RIGHT
	return Vector3.RIGHT
	
func _facing_sign_by_camera() -> float:
	var local_f := (Vector3.RIGHT if visuals_forward_axis == AxisLocal.X else Vector3.FORWARD)
	var world_f := (visuals.global_basis * local_f).normalized()
	return 1.0 if world_f.dot(_lane_axis()) >= 0.0 else -1.0

func _lane_input_to_fb() -> int:
	if _combat_movement_style == EncounterCombatProfile.CombatMovementStyle.ORBIT_TARGET_RELATIVE:
		var fwd := Input.is_action_pressed("Forward")
		var back := Input.is_action_pressed("Backward")
		if fwd == back: return 0
		return 1 if fwd else -1

	var left := Input.is_action_pressed("Left")
	var right := Input.is_action_pressed("Right")
	if left == right: return 0
	var facing := _facing_sign_by_camera()
	return 1 if ((right and facing > 0.0) or (left and facing < 0.0)) else -1

func _is_forward_held() -> bool:
	return _lane_input_to_fb() > 0 
func _is_back_held() -> bool:
	return _lane_input_to_fb() < 0
func push_punch() -> void:
	_push_input(&"P")
func push_kick() -> void:
	_push_input(&"K")


func _is_forward_back_tap_pressed() -> bool:
	if _combat_movement_style == EncounterCombatProfile.CombatMovementStyle.ORBIT_TARGET_RELATIVE:
		return Input.is_action_just_pressed("Forward") or Input.is_action_just_pressed("Backward")

	return Input.is_action_just_pressed("Left") or Input.is_action_just_pressed("Right")

func movement_state_for_event(event: InputEvent, current: State) -> State:
	# Record taps before state input handling, including taps followed by an attack
	# in the same render frame. Never consume attack history when starting a dash.
	var orbit := _combat_movement_style == EncounterCombatProfile.CombatMovementStyle.ORBIT_TARGET_RELATIVE
	var first: StringName = &"Forward" if orbit else &"Right"
	var second: StringName = &"Backward" if orbit else &"Left"
	for action in [first, second]:
		if event.is_action_released(action):
			_held_direction_actions.erase(action)
	var eligible := current is PracticeIdleState or current is PracticeForwardState or current is PracticeBackwardState
	if not eligible or event.is_action_pressed("Punch") or event.is_action_pressed("Kick"):
		_last_dash_direction = 0
	if not (event.is_action_pressed(first) or event.is_action_pressed(second)):
		return null
	var action: StringName = first if event.is_action_pressed(first) else second
	if _held_direction_actions.has(action):
		return null
	_held_direction_actions[action] = true
	var direction := _lane_input_to_fb()
	if direction == 0:
		_last_dash_direction = 0
		return null
	_push_input(&"F" if direction > 0 else &"B")
	if debug_inputs:
		print("F" if direction > 0 else "B")
	if not dash_enabled or not eligible or _player_ref == null or not _player_ref.is_on_floor() or _player_ref.is_guarding():
		_last_dash_direction = 0
		return null
	var now := Time.get_ticks_msec() * 0.001
	var double_tap := direction == _last_dash_direction and now - _last_dash_tap <= dash_tap_window
	_last_dash_direction = direction
	_last_dash_tap = now
	if double_tap:
		_last_dash_direction = 0
		return dash_forward_state if direction > 0 else dash_backward_state
	return null
