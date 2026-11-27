extends Resource
class_name PlaybackForwardMotion
## Moves the collision body, leaving the travelled distance in place after playback.

@export_range(0.0, 5.0, 0.01, "or_greater", "suffix:m") var distance: float = 0.0
## Fractions of the selected animation section. 0 = section start, 1 = section end.
@export_range(0.0, 1.0, 0.01) var start_fraction: float = 0.0
@export_range(0.0, 1.0, 0.01) var end_fraction: float = 1.0
## Smooth acceleration/deceleration; disabled gives constant speed in the window.
@export var ease_in_out: bool = true

func travelled_at(elapsed: float, section_duration: float) -> float:
	if distance <= 0.0 or not is_finite(section_duration) or section_duration <= 0.0:
		return 0.0
	var first := clampf(start_fraction, 0.0, 0.999)
	var start := first * section_duration
	var end := clampf(end_fraction, first + 0.001, 1.0) * section_duration
	var progress := clampf((elapsed - start) / maxf(end - start, 0.001), 0.0, 1.0)
	if ease_in_out:
		progress = progress * progress * (3.0 - 2.0 * progress)
	return maxf(distance, 0.0) * progress

func velocity_for(elapsed: float, delta: float, section_duration: float, state_duration: float) -> float:
	if delta <= 0.0 or elapsed >= state_duration:
		return 0.0
	return (travelled_at(minf(elapsed + delta, state_duration), section_duration) - travelled_at(elapsed, section_duration)) / delta

static func direction_for(actor: CharacterBody3D) -> Vector3:
	# Lock direction once on entry; the lunge does not steer or chase a moving target.
	var target = actor.get("combat_target")
	if is_instance_valid(target) and target is Node3D:
		var offset: Vector3 = target.global_position - actor.global_position
		offset.y = 0.0
		if offset.length_squared() > 0.0001:
			return offset.normalized()
	if actor.has_method("_get_player_facing_lane"):
		return actor._get_player_facing_lane().normalized()
	var visuals := actor.get_node_or_null("Visuals") as Node3D
	var forward := -visuals.global_basis.z if visuals != null else -actor.global_basis.z
	if actor.get("invert_facing") == true:
		forward = -forward
	forward.y = 0.0
	return forward.normalized()

func move_body(actor: CharacterBody3D, direction: Vector3, elapsed: float, delta: float, section_duration: float, state_duration: float) -> void:
	var speed := velocity_for(elapsed, delta, section_duration, state_duration)
	actor.velocity.x = direction.x * speed
	actor.velocity.z = direction.z * speed
	actor.velocity += actor.get_gravity() * delta
	actor.move_and_slide()

static func stop_body(actor: CharacterBody3D) -> void:
	actor.velocity.x = 0.0
	actor.velocity.z = 0.0
