extends State
class_name StringComboState

const PlaybackSettings = preload("res://Scripts/Game-Wide/Combat/AttackPlaybackSettings.gd")
const HitboxSwitching = preload("res://Scripts/Game-Wide/Hitboxes/HitboxDynamicApplier.gd")

@export var idle_state: State
@export var steps: Array[StringComboStep] = []

# Optional: hook into your existing ComboInput so special inputs still record
@export var combo_ref: ComboInput

# How long after the step duration we still allow a queued late chain.
@export_range(0.0, 0.4, 0.01)
var late_chain_grace: float = 0.18

var _step_index: int = 0
var _t: float = 0.0
var _queued_button: StringName = &""
var _step_duration: float = 0.0
var _cancel_window := Vector2(INF, INF)
var _motion: PlaybackSettings.ForwardMotion
var _motion_direction := Vector3.ZERO
var _motion_duration := 0.0


func enter(payload: Variant = null) -> void:
	_step_index = 0
	_t = 0.0
	_queued_button = &""

	if steps.is_empty():
		return

	_play_current_step()


func exit() -> void:
	if _motion != null and _motion.distance > 0.0:
		PlaybackSettings.ForwardMotion.stop_body(player)
	# stop(true) discards the source of the next state's blend.
	PlaybackSettings.hold_for_blend(player.animation_player)
	PlaybackSettings.clear_hitboxes(player)
	HitboxSwitching.finish(player)


func process_input(event: InputEvent) -> State:
	if event.is_action_pressed("Punch"):
		_queued_button = &"P"
	elif event.is_action_pressed("Kick"):
		_queued_button = &"K"

	# Feed ComboInput history if you want to keep big input-combo logic working
	if combo_ref != null:
		if event.is_action_pressed("Punch"):
			combo_ref.push_punch()
		elif event.is_action_pressed("Kick"):
			combo_ref.push_kick()

	return null


func process_physics(delta: float) -> State:
	if steps.is_empty() or steps[_step_index] == null:
		return idle_state

	if _motion != null and _motion.distance > 0.0:
		_motion.move_body(player, _motion_direction, _t, delta, _motion_duration, _step_duration)
	_t += delta
	var step: StringComboStep = steps[_step_index]
	if _is_in_cancel_window() and _queued_button != &"":
		if _try_chain(step):
			return null

	if _t >= _step_duration:
		if _queued_button != &"" and _t <= _step_duration + late_chain_grace:
			if _try_chain(step):
				return null
		return idle_state

	return null


func _is_in_cancel_window() -> bool:
	return _t >= _cancel_window.x and _t <= _cancel_window.y


func _try_chain(step: StringComboStep) -> bool:
	var next_index := _get_next_index_for_button(step, _queued_button)
	if next_index >= 0 and next_index < steps.size():
		_advance_to_step(next_index)
		return true
	_queued_button = &""
	return false


func is_combo_window_open() -> bool:
	return get_combo_followup(&"P") >= 0 or get_combo_followup(&"K") >= 0


func can_accept_combo_input() -> bool:
	# Visual-only query: process_input buffers throughout the active step, and
	# process_physics can consume that input in the cancel window OR at completion.
	# A clipped/closed cancel window therefore does not prevent buffering a branch.
	if _t < 0.0 or _t >= _step_duration:
		return false
	return _get_valid_combo_branch(&"P") >= 0 or _get_valid_combo_branch(&"K") >= 0


func get_combo_followup(button: StringName) -> int:
	# Read-only debug query for the cancel window, not the input buffer.
	if not _is_in_cancel_window():
		return -1
	return _get_valid_combo_branch(button)


func _get_valid_combo_branch(button: StringName) -> int:
	if button != &"P" and button != &"K":
		return -1
	if _step_index < 0 or _step_index >= steps.size():
		return -1
	var step := steps[_step_index]
	if step == null:
		return -1
	var next := _get_next_index_for_button(step, button)
	if next >= 0 and next < steps.size() and steps[next] != null:
		return next
	return -1


func _get_next_index_for_button(step: StringComboStep, button: StringName) -> int:
	var forward: bool = false
	var back: bool = false

	if combo_ref != null:
		forward = combo_ref._is_forward_held()
		back = combo_ref._is_back_held()

	if button == &"P":
		if forward and step.next_on_p_forward >= 0:
			return step.next_on_p_forward
		if back and step.next_on_p_back >= 0:
			return step.next_on_p_back
		return step.next_on_p

	elif button == &"K":
		if forward and step.next_on_k_forward >= 0:
			return step.next_on_k_forward
		if back and step.next_on_k_back >= 0:
			return step.next_on_k_back
		return step.next_on_k

	return -1


func _advance_to_step(index: int) -> void:
	PlaybackSettings.hold_for_blend(player.animation_player)
	_step_index = index
	_t = 0.0
	_queued_button = &""
	_play_current_step()


func _play_current_step() -> void:
	if _motion != null and _motion.distance > 0.0:
		PlaybackSettings.ForwardMotion.stop_body(player)
	_motion = null
	var step: StringComboStep = steps[_step_index]
	PlaybackSettings.clear_hitboxes(player)
	if step == null:
		HitboxSwitching.finish(player)
		return
	# Must happen before play(), which evaluates keys at the section start.
	_apply_attack_move(step)
	var settings = step.playback if step.playback != null else PlaybackSettings.new()
	var section: Dictionary = settings.play(player.animation_player, step.animation_name, step.total_time)
	_step_duration = section.duration
	_motion = settings.forward_motion
	_motion_direction = PlaybackSettings.ForwardMotion.direction_for(player)
	_motion_duration = (section.end - section.start) / section.rate
	_cancel_window = PlaybackSettings.cancel_window(section, step.cancel_open, step.cancel_close)


func _apply_attack_move(step: StringComboStep) -> void:
	HitboxSwitching.prepare(player, step.move_id, step.animation_name)
