extends State
class_name EHitReactState


@export var idle_state: State
@export var total_time: float = 0.20  # Fallback if no AttackData/payload

# Anim names wired in the inspector
@export var default_anim: StringName = &"hit_generic"
@export var light_front_anim: StringName = &"hit_light_front"
@export var light_side_anim: StringName = &"hit_light_side"
@export var heavy_anim: StringName = &"hit_heavy"

@export var knockback_damping: float = 8.0  # How quickly knockback velocity eases to 0
@export var use_knockback: bool = true

var _t: float = 0.0
var _stun_time: float = 0.0
var _knockback_velocity: Vector3 = Vector3.ZERO
var _knockback_attack: AttackData
var _knockback_attacker: Node3D
var _current_reaction: StringName = &""


func enter(payload: Variant = null) -> void:
	_t = 0.0
	_current_reaction = &""
	_knockback_velocity = Vector3.ZERO
	_stun_time = total_time

	var attack: AttackData = null
	var attacker_node: Node3D = null

	# Read attack + attacker from payload (HitContext or Dictionary)
	if payload is HitContext:
		var ctx: HitContext = payload as HitContext
		attack = ctx.attack
		attacker_node = ctx.attacker
	elif typeof(payload) == TYPE_DICTIONARY:
		var dict: Dictionary = payload as Dictionary
		if dict.has("attack"):
			attack = dict["attack"] as AttackData
		if dict.has("attacker"):
			attacker_node = dict["attacker"] as Node3D

	_knockback_attack = attack
	_knockback_attacker = attacker_node

	if attack != null:
		# --- HITSTUN ---
		var fps: int = Engine.get_physics_ticks_per_second()
		_stun_time = float(attack.hitstun_frames) / float(fps)

		# --- ANIMATION CHOICE ---
		_current_reaction = attack.reaction_id
		_play_reaction_animation(_current_reaction)

		if use_knockback and attack.apply_knockback:
			var world_kb: Vector3 = attack.resolve_knockback(attacker_node, player)

			var stun: float = max(_stun_time, 0.001)
			_knockback_velocity = world_kb / stun
	else:
		# No payload / no attack -> fallback
		_stun_time = total_time
		_play_reaction_animation(&"")

	super(payload)


func process_physics(delta: float) -> State:
	# Apply knockback while reacting
	# Reaction motion replaces locomotion; never accumulate the impulse each tick.
	if _knockback_attack != null:
		_knockback_velocity = _knockback_attack.constrain_pull_velocity(
			_knockback_velocity, _knockback_attacker if is_instance_valid(_knockback_attacker) else null, player, delta
		)
	player.velocity.x = _knockback_velocity.x
	player.velocity.z = _knockback_velocity.z

	# Ease knockback velocity toward zero
	_knockback_velocity = _knockback_velocity.move_toward(
		Vector3.ZERO,
		knockback_damping * delta
	)

	# Gravity + slide
	player.velocity += player.get_gravity() * delta
	player.move_and_slide()

	_t += delta
	if _t >= _stun_time:
		return idle_state

	return null


func process_input(event: InputEvent) -> State:
	# Ignore input while reacting
	return null


func _play_reaction_animation(reaction_id: StringName) -> void:
	var anim: StringName = default_anim

	match reaction_id:
		&"HURT_LIGHT_FRONT":
			anim = light_front_anim
		&"HURT_LIGHT_SIDE":
			anim = light_side_anim
		&"HURT_HEAVY":
			anim = heavy_anim
		_:
			anim = default_anim
	animation_name = anim
