class_name DodgePlaybackSettings
extends Resource
## Non-destructive playback settings. Start/end times refer to the full clip.

@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var start_time: float = 0.0
## -1 uses the end of the animation.
@export_range(-1.0, 10.0, 0.01, "or_greater", "suffix:s") var end_time: float = -1.0
@export_range(0.05, 4.0, 0.05, "or_greater") var playback_speed: float = 1.0
@export_range(0.0, 1.0, 0.01, "suffix:s") var blend_time: float = 0.04
## -1 returns control when the chosen section finishes. A positive value overrides it.
@export_range(-1.0, 10.0, 0.01, "or_greater", "suffix:s") var duration_override: float = -1.0
## Gameplay seconds since entering the dodge, not source animation times.
@export_range(0.0, 2.0, 0.01, "or_greater", "suffix:s") var invincibility_start: float = 0.05
@export_range(0.0, 2.0, 0.01, "or_greater", "suffix:s") var invincibility_end: float = 0.20

const ForwardMotion = preload("res://Scripts/Game-Wide/Combat/PlaybackForwardMotion.gd")
@export var forward_motion: ForwardMotion = ForwardMotion.new()

func resolve(animation_length: float, player_speed: float = 1.0) -> Dictionary:
	var length := maxf(animation_length, 0.001)
	var start := clampf(start_time, 0.0, length - 0.001)
	var end := length if end_time < 0.0 else clampf(end_time, 0.0, length)
	if end <= start:
		end = length
	var speed := maxf(playback_speed, 0.05)
	var duration := duration_override if duration_override > 0.0 else (end - start) / (speed * maxf(absf(player_speed), 0.001))
	return {"start": start, "end": end, "speed": speed, "blend": maxf(blend_time, 0.0), "duration": duration}
