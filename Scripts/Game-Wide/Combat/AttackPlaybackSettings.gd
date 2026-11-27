extends Resource
class_name AttackPlaybackSettings
## Non-destructive attack timing. Start/end use source clip seconds.

@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var start_time: float = 0.0
## -1 plays to the end of the source animation.
@export_range(-1.0, 10.0, 0.01, "or_greater", "suffix:s") var end_time: float = -1.0
@export_range(0.05, 4.0, 0.05, "or_greater") var playback_speed: float = 1.0
## -1 uses the AnimationPlayer's existing blend settings.
@export_range(-1.0, 1.0, 0.01, "suffix:s") var blend_time: float = -1.0
## -1: selected section length. 0: existing Total Time/Attack Duration, adjusted for trim/speed.
## Positive values: explicit gameplay seconds until control returns.
@export_range(-1.0, 10.0, 0.01, "or_greater", "suffix:s") var duration_override: float = 0.0

const ForwardMotion = preload("res://Scripts/Game-Wide/Combat/PlaybackForwardMotion.gd")
## Distance defaults to zero. Enable this for in-place clips that should advance the body.
@export var forward_motion: ForwardMotion = ForwardMotion.new()

func resolve(animation_length: float, legacy_duration: float, player_speed: float = 1.0) -> Dictionary:
	var length := maxf(animation_length, 0.001)
	var start := clampf(start_time, 0.0, length - 0.001)
	var end := length if end_time < 0.0 else clampf(end_time, 0.0, length)
	if end <= start:
		end = length
	var speed := maxf(playback_speed, 0.05)
	var rate := speed * maxf(absf(player_speed), 0.001)
	var duration := maxf(legacy_duration - start, 0.001) / rate
	if duration_override < 0.0:
		duration = (end - start) / rate
	elif duration_override > 0.0:
		duration = duration_override
	return {"start": start, "end": end, "speed": speed, "blend": maxf(blend_time, -1.0), "rate": rate, "duration": duration}

func play(animator: AnimationPlayer, animation_name: StringName, legacy_duration: float) -> Dictionary:
	if not animator.has_animation(animation_name):
		push_warning("Attack animation missing: %s" % animation_name)
		return {"start": 0.0, "end": INF, "rate": 1.0, "duration": legacy_duration}
	var section := resolve(animator.get_animation(animation_name).length, legacy_duration, animator.speed_scale)
	# Repeated attacks and repeated combo steps must restart, even on the same clip.
	if animator.current_animation == animation_name:
		animator.stop(true)
	animator.play_section(animation_name, section.start, section.end, section.blend, section.speed)
	animator.advance(0.0)
	return section

static func cancel_window(section: Dictionary, open: float, close: float) -> Vector2:
	if close < section.start or open > section.end:
		return Vector2(INF, INF)
	return Vector2(maxf(0.0, (open - section.start) / section.rate), minf(section.duration, (minf(close, section.end) - section.start) / section.rate))

static func clear_hitboxes(actor: Node) -> void:
	# A trimmed recovery or interrupted attack may skip its authored cleanup keys.
	for hitbox in actor.get_tree().get_nodes_in_group("HitBoxes"):
		if actor.is_ancestor_of(hitbox) and hitbox.has_method("deactivate"):
			hitbox.deactivate()

static func hold_for_blend(animator: AnimationPlayer) -> void:
	var key := animator.assigned_animation
	if key.is_empty() or not animator.has_animation(key):
		return
	var position := animator.current_animation_position
	var start := animator.get_section_start_time()
	var end := animator.get_section_end_time()
	# Keep an outgoing animation for crossfade, but freeze its timeline. A plain
	# pause is insufficient: play(next) advances outgoing blend tracks again.
	animator.play_section(key, start, end, 0.0, 0.0)
	animator.seek(position, true, true)
	animator.pause()
