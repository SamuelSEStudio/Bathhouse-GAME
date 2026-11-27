extends State
## Shared playback controls for player and enemy single attacks.

const PlaybackSettings = preload("res://Scripts/Game-Wide/Combat/AttackPlaybackSettings.gd")
const HitboxSwitching = preload("res://Scripts/Game-Wide/Hitboxes/HitboxDynamicApplier.gd")
## Exact AttackAsset.move in this actor's AttackHitboxes profile.
@export var move_id: StringName = &""
@export_group("Attack Playback")
@export var playback: PlaybackSettings = PlaybackSettings.new()

@export_group("Attack Follow Up")
## Optional fresh-button follow-up. Disabled preserves existing attack behaviour.
@export var follow_up_enabled: bool = false
## Another attack state under this same state machine.
@export var follow_up_state: State
## Select the Input Map action, not the P/K shorthand from combo sequences.
## Held buttons/repeats do not count. Kick works regardless of the move's name.
@export_enum("Punch", "Kick") var follow_up_button: String = "Punch"
## Source animation seconds, adjusted by Attack Playback Start Time and Speed.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var follow_up_open: float = 0.2
## Source animation seconds. A fresh press must occur at/before this timestamp.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var follow_up_close: float = 0.4
## Only an unblocked hit during this attack unlocks the follow-up. Misses, blocks,
## invulnerability, and hits from previous attacks do not qualify.
@export var require_hit_confirm: bool = false

var _attack_duration: float = 0.0
var _attack_section: Dictionary = {}
var _motion: PlaybackSettings.ForwardMotion
var _motion_direction := Vector3.ZERO
var _motion_elapsed := 0.0
var _motion_duration := 0.0
var _follow_up_active := false
var _follow_up_confirmed := false
var _follow_up_hitboxes: Array[HitBox] = []

func start_attack(legacy_duration: float) -> void:
	_disconnect_follow_up_hits()
	_follow_up_active = false
	_follow_up_confirmed = false
	_motion_elapsed = 0.0
	PlaybackSettings.clear_hitboxes(player)
	HitboxSwitching.prepare(player, move_id, StringName(animation_name))
	# Listen before play(), which may evaluate a hit key at the section start.
	if follow_up_enabled:
		for node in get_tree().get_nodes_in_group("HitBoxes"):
			var hit := node as HitBox
			if hit != null and player.is_ancestor_of(hit) and hit.activation_allowed:
				hit.hit_confirmed.connect(_on_follow_up_hit_confirmed)
				_follow_up_hitboxes.append(hit)
	_follow_up_active = true
	var settings := playback if playback != null else PlaybackSettings.new()
	_attack_section = settings.play(player.animation_player, StringName(animation_name), legacy_duration)
	_attack_duration = _attack_section.duration
	_motion = settings.forward_motion
	_motion_direction = PlaybackSettings.ForwardMotion.direction_for(player)
	_motion_elapsed = 0.0
	_motion_duration = (_attack_section.end - _attack_section.start) / _attack_section.rate

func move_attack(delta: float) -> void:
	if _motion != null:
		_motion.move_body(player, _motion_direction, _motion_elapsed, delta, _motion_duration, _attack_duration)
	else:
		PlaybackSettings.ForwardMotion.stop_body(player)
		player.velocity += player.get_gravity() * delta
		player.move_and_slide()
	_motion_elapsed += delta

func attack_cancel_window(open: float, close: float) -> Vector2:
	return PlaybackSettings.cancel_window(_attack_section, open, close)

func can_accept_combo_input() -> bool:
	# Both purple debug and input handling use this same read-only eligibility check.
	if not _follow_up_active or not follow_up_enabled:
		return false
	if not is_instance_valid(follow_up_state) or follow_up_state == self or follow_up_state.get_parent() != get_parent():
		return false
	if not InputMap.has_action(follow_up_button) or follow_up_close <= follow_up_open:
		return false
	if _attack_section.is_empty() or _motion_elapsed >= _attack_duration:
		return false
	if require_hit_confirm and not _follow_up_confirmed:
		return false
	var window := attack_cancel_window(follow_up_open, follow_up_close)
	# Vector2 window bounds use float32; avoid losing an exact boundary press
	# solely to conversion rounding against the float64 gameplay clock.
	return _motion_elapsed + 0.000001 >= window.x and _motion_elapsed <= window.y + 0.000001

func process_input(event: InputEvent) -> State:
	if can_accept_combo_input() and event.is_action_pressed(follow_up_button):
		# Consume once, even if several events arrive before the transition runs.
		_follow_up_active = false
		return follow_up_state
	return null

func _on_follow_up_hit_confirmed(hit: HitBox, _target: HurtBox, _context: HitContext) -> void:
	if _follow_up_active and follow_up_enabled and hit in _follow_up_hitboxes:
		_follow_up_confirmed = true

func _disconnect_follow_up_hits() -> void:
	for hit in _follow_up_hitboxes:
		if is_instance_valid(hit) and hit.hit_confirmed.is_connected(_on_follow_up_hit_confirmed):
			hit.hit_confirmed.disconnect(_on_follow_up_hit_confirmed)
	_follow_up_hitboxes.clear()

func exit() -> void:
	_follow_up_active = false
	_follow_up_confirmed = false
	_disconnect_follow_up_hits()
	PlaybackSettings.ForwardMotion.stop_body(player)
	# Retain the outgoing playback for the next state's crossfade.
	PlaybackSettings.hold_for_blend(player.animation_player)
	PlaybackSettings.clear_hitboxes(player)
	HitboxSwitching.finish(player)
