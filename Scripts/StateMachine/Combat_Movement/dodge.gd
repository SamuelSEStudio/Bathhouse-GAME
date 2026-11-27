extends State
class_name PracticeDodgeState

const PlaybackSettings = preload("res://Scripts/Game-Wide/Combat/DodgePlaybackSettings.gd")
enum Direction { NEUTRAL, FORWARD, BACK, SIDE_IN, SIDE_OUT }

@export var idle_state: State
@export var forward_state: State
@export var sidestep_state: State
@export var fall_state: State

@export var dodge_duration: float = 0.25

@export var neutral_dodge_anim: StringName = &"dodge_neutral"
@export var forward_dodge_anim: StringName = &"dodge_forward"
@export var back_dodge_anim: StringName = &"dodge_back"
@export var side_in_dodge_anim: StringName = &"dodge_side_in"
@export var side_out_dodge_anim: StringName = &"dodge_side_out"

@export var invincibility_start: float = 0.05
@export var invincibility_end: float = 0.20

@export_group("Dodge Playback")
## Empty settings preserve full-clip playback and the shared duration above.
@export var neutral_playback: PlaybackSettings
@export var forward_playback: PlaybackSettings
@export var back_playback: PlaybackSettings
@export var side_in_playback: PlaybackSettings
@export var side_out_playback: PlaybackSettings

var _time_left: float = 0.0
var _elapsed: float = 0.0
var _combatant: Combatant = null
var _invincibility_start: float = 0.05
var _invincibility_end: float = 0.20
var _motion: PlaybackSettings.ForwardMotion
var _motion_direction := Vector3.ZERO
var _motion_duration := 0.0
var _state_duration := 0.0


func enter(payload: Variant = null) -> void:
	var direction := _get_dodge_direction()
	animation_name = String(_animation_for(direction))
	var settings := _settings_for(direction)
	_motion = null
	_time_left = dodge_duration
	_elapsed = 0.0
	_invincibility_start = invincibility_start
	_invincibility_end = invincibility_end
	var animator: AnimationPlayer = player.animation_player
	if settings != null and animator.has_animation(animation_name):
		var section := settings.resolve(animator.get_animation(animation_name).length, animator.speed_scale)
		_time_left = section.duration
		_motion = settings.forward_motion
		_motion_direction = PlaybackSettings.ForwardMotion.direction_for(player)
		_motion_duration = (section.end - section.start) / (section.speed * maxf(absf(animator.speed_scale), 0.001))
		_invincibility_start = settings.invincibility_start
		_invincibility_end = settings.invincibility_end
		# Repeated presses must start a fresh dodge, even when the clip matches.
		if animator.current_animation == animation_name:
			animator.stop(true)
		animator.play_section(animation_name, section.start, section.end, section.blend, section.speed)
		animator.advance(0.0)
	else:
		super(payload)

	player.velocity.x = 0.0
	player.velocity.z = 0.0
	_state_duration = _time_left

	if _combatant == null:
		_combatant = player.get_node_or_null("Combatant") as Combatant

	if _combatant != null:
		_combatant.has_i_frames = false


func exit() -> void:
	super()
	PlaybackSettings.ForwardMotion.stop_body(player)
	_time_left = 0.0
	_elapsed = 0.0

	if _combatant != null:
		_combatant.has_i_frames = false


func _get_dodge_animation() -> StringName:
	return _animation_for(_get_dodge_direction())


func _animation_for(direction: Direction) -> StringName:
	match direction:
		Direction.FORWARD: return forward_dodge_anim
		Direction.BACK: return back_dodge_anim
		Direction.SIDE_IN: return side_in_dodge_anim
		Direction.SIDE_OUT: return side_out_dodge_anim
	return neutral_dodge_anim


func _settings_for(direction: Direction) -> PlaybackSettings:
	match direction:
		Direction.FORWARD: return forward_playback
		Direction.BACK: return back_playback
		Direction.SIDE_IN: return side_in_playback
		Direction.SIDE_OUT: return side_out_playback
	return neutral_playback


func _get_dodge_direction() -> Direction:
	var left: bool = Input.is_action_pressed("Left")
	var right: bool = Input.is_action_pressed("Right")
	var fwd: bool = Input.is_action_pressed("Forward")
	var back: bool = Input.is_action_pressed("Backward")

	var has_lr: bool = left or right
	var has_fb: bool = fwd or back

	var p: Player = player as Player
	if p != null and p.is_orbit_target_relative_combat():
		if has_fb and (fwd != back):
			return Direction.FORWARD if fwd else Direction.BACK

		if has_lr and (left != right):
			return Direction.SIDE_IN if left else Direction.SIDE_OUT

		return Direction.NEUTRAL

	# Match C_idle movement routing:
	# Forward / Backward inputs are sidestep controls in combat.
	if has_fb and (fwd != back):
		return Direction.SIDE_IN if fwd else Direction.SIDE_OUT

	# Left / Right inputs are forward/back movement controls in combat.
	if has_lr and (left != right):
		return Direction.FORWARD if right else Direction.BACK

	return Direction.NEUTRAL


func _update_invincibility() -> void:
	if _combatant == null:
		return

	if _elapsed >= _invincibility_start and _elapsed <= _invincibility_end:
		_combatant.has_i_frames = true
	else:
		_combatant.has_i_frames = false


func process_physics(delta: float) -> State:
	if _motion != null:
		_motion.move_body(player, _motion_direction, _elapsed, delta, _motion_duration, _state_duration)
	else:
		player.velocity.x = 0.0
		player.velocity.z = 0.0
		player.velocity += player.get_gravity() * delta
		player.move_and_slide()
	_elapsed += delta
	_time_left -= delta

	_update_invincibility()

	if _time_left <= 0.0:
		if not player.is_on_floor():
			return fall_state

		# Use normal combat routing for the direction held NOW, not a fixed sidestep.
		# Mid-dodge input events have already passed and won't be replayed on entry.
		if idle_state != null and idle_state.has_method("get_movement_state"):
			var movement_state: State = idle_state.get_movement_state()
			if movement_state != null:
				return movement_state
		return idle_state

	return null
