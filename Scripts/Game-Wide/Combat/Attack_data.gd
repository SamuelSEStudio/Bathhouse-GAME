class_name AttackData
extends Resource

enum KnockbackMode { PUSH_AWAY, PULL_TOWARD }

## Descriptive name for this attack's gameplay data. This does not select an
## animation or wire the move; the Attack Asset's Move field handles selection.
@export var name: StringName = &""
## Health removed by an unblocked hit. Use non-negative values.
## The current Combatant applies 20% of this damage when blocking, rounded to an integer.
@export var damage: int = 10
## Defender reaction duration in physics frames, not animation frames.
## At 60 physics ticks per second, 18 frames = 0.3 seconds. Block reactions derive
## their duration from this value using the receiving state's block-stun settings.
@export var hitstun_frames: int = 18
## Legacy field: currently unused. Changing this does not change hitstop.
## Use Hitstop Sec and Hitstop Scale below for the active impact slowdown.
@export var hitstop_frames: int = 6
## Horizontal knockback strength is sqrt(X*X + Z*Z). X/Z signs do not choose the
## direction; Knockback Mode and Sideways Angle do. Y is currently ignored.
## Reaction states divide this strength by stun duration to obtain initial speed,
## then damp it, so this is not a guaranteed travel distance or a launch height.
@export var knockback: Vector3 = Vector3(0, 2.0, -3.5)
## Push Away moves the defender away from the attacker; Pull Toward draws them in.
## Direction comes from their horizontal positions when the reaction starts.
## Applies to both normal and blocked knockback when their respective toggles allow it.
@export var knockback_mode: KnockbackMode = KnockbackMode.PUSH_AWAY
## Pull Toward stops at this horizontal centre-to-centre distance in world units.
## Ignored for Push Away. The effective minimum is clamped to at least 0.05.
@export_range(0.05, 3.0, 0.05, "or_greater") var pull_min_distance: float = 0.8
## Rotates the knockback path sideways, in degrees, without changing its strength.
## Positive = right when looking from attacker to defender, in either mode;
## negative = left. 0 = straight push/pull; +/-90 = entirely sideways.
@export_range(-90.0, 90.0, 1.0) var knockback_sideways_angle_degrees: float = 0.0
## Allows movement from an unblocked hit if the defender's reaction state also
## enables Use Knockback. Blocked movement uses Apply Block Knockback separately.
@export var apply_knockback: bool = true
## Allows one hitbox to damage the same defender more than once during one activation,
## up to Max Hits Per Target. Requires fresh area-entered events; staying overlapped
## does not cause timed repeat damage. Reactivating a hitbox resets its hit counts.
@export var can_multi_hit: bool = false
## Maximum hits per defender, per hitbox activation, when Can Multi Hit is enabled.
## Values below 1 are treated as 1. With Can Multi Hit off, the limit is always 1.
## Separate hand/foot hitboxes track their hits independently.
@export var max_hits_per_target: int = 1	
## Legacy field: currently unused for team filtering. Hitboxes use their owning
## Combatant's Team ID and compare it with the target HurtBox's Owner Team.
@export var owner_team: int = 0

#----react typing-----
## Intended attack-height category: High, Mid, Low, or Sweep. Currently metadata
## only; it does not yet change guard rules, hitbox placement, or reaction choice.
@export_enum("High", "Mid", "Low", "Sweep") var hit_level: int = 1 #default mid
## Selects the defender's block-impact animation: Light/Medium use the default;
## Heavy/Launcher use the heavy block animation when assigned. This does not
## multiply damage, choose an unblocked reaction, or launch the defender upward.
@export_enum("Light","Medium","Heavy","Launcher") var hit_strength: int = 0
## Requests the defender's unblocked reaction: HURT_LIGHT_FRONT, HURT_LIGHT_SIDE,
## or HURT_HEAVY. These are reaction IDs, not animation names. Empty or unrecognised
## IDs use the receiving hit state's default animation.
@export var reaction_id: StringName = &""  # empty = use default hit reaction
## Multiplies knockback strength on a blocked hit: 0 = none, 0.5 = half, 1 = full.
## Use non-negative values. Only applies when blocked knockback is enabled;
## actual movement also depends on the defender's blockstun and damping settings.
@export var block_knockback_scale: float = 1.0
## Allows movement on a blocked hit if the defender's block reaction also enables
## Use Knockback. Uses Knockback, its direction settings, and Block Knockback Scale;
## independent of the unblocked Apply Knockback toggle above.
@export var apply_block_knockback: bool = true
#----hit effects-----
## Optional impact effect scene with a Node3D root, spawned at the hitbox's reported
## contact position by CombatFX when VFX is enabled. Empty uses its fallback VFX.
## Applies to hit-landed events, including blocks; the effect should clean itself up.
@export var vfx_scene: PackedScene
## Optional positional impact sound played by CombatFX when SFX is enabled.
## Empty uses its fallback sound. Applies to hit-landed events, including blocks.
@export var sfx: AudioStream
## Camera position shake magnitude in scene units; larger values shake more.
## Requires a registered camera. CombatFX uses its fallback magnitude when this
## is not positive, so zero is not a reliable global shake-disable switch.
@export var camera_shake_mag: float = 0.06
## Camera shake duration in gameplay seconds, fading to zero over that time.
## CombatFX uses its fallback duration when this is not positive.
@export var camera_shake_dur: float = 0.08
## Impact slowdown duration in real seconds, compensated for Hitstop Scale.
## This is the active duration setting; Hitstop Frames is unused. CombatFX uses
## its fallback duration when this is not positive. Overlapping hitstops do not stack.
@export var hitstop_sec: float = 0.06
## Global game speed during hitstop: 0.05 = 5% speed; 1 = normal speed.
## Use a value greater than 0 and at most 1 for slowdown. Zero can freeze the
## scaled recovery timer in the current hitstop implementation.
@export var hitstop_scale: float = 0.05


func resolve_knockback(attacker: Node3D, defender: Node3D) -> Vector3:
	# Called once on reaction entry; actor/camera rotations never define the motion.
	if not is_instance_valid(attacker) or not is_instance_valid(defender):
		return Vector3.ZERO
	var away: Vector3 = defender.global_position - attacker.global_position
	away.y = 0.0
	# No reliable away direction when the horizontal positions coincide.
	if away.length_squared() <= 0.000001:
		return Vector3.ZERO
	if knockback_mode == KnockbackMode.PULL_TOWARD and away.length() <= maxf(pull_min_distance, 0.05) + 0.00001:
		return Vector3.ZERO
	away = away.normalized()
	var right: Vector3 = away.cross(Vector3.UP)
	var angle: float = deg_to_rad(clampf(knockback_sideways_angle_degrees, -90.0, 90.0))
	var strength: float = Vector2(knockback.x, knockback.z).length()
	var radial_sign: float = -1.0 if knockback_mode == KnockbackMode.PULL_TOWARD else 1.0
	return (away * radial_sign * cos(angle) + right * sin(angle)) * strength


func constrain_pull_velocity(velocity: Vector3, attacker: Node3D, defender: Node3D, delta: float) -> Vector3:
	if knockback_mode != KnockbackMode.PULL_TOWARD:
		return velocity
	if delta <= 0.0 or not is_instance_valid(attacker) or not is_instance_valid(defender):
		return Vector3.ZERO
	var to_attacker: Vector3 = attacker.global_position - defender.global_position
	to_attacker.y = 0.0
	var available: float = to_attacker.length() - maxf(pull_min_distance, 0.05)
	if available <= 0.00001:
		return Vector3.ZERO
	# Keep the impact direction locked. Stop if the attacker crosses behind it.
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if horizontal.dot(to_attacker) < -0.00001:
		return Vector3.ZERO
	# Bound the entire step, including sideways motion, so even a large time step
	# cannot carry the defender through the minimum-radius circle.
	return horizontal.limit_length(available / delta)
