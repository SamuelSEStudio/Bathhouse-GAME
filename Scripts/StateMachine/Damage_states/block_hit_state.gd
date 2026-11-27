extends State
class_name BlockHitState

@export var idle_state: State
@export var guard_state: State
@export var total_time: float = 0.12
# Anim(s) you can wire in the inspector
@export var default_block_anim: StringName = &"block_hit"
@export var heavy_block_anim: StringName = &"block_hit_heavy"
# How quickly knockback velocity eases to zero
@export var knockback_damping: float = 10.0
@export var use_knockback: bool = true
# How much of hitstun to use when blocking (0.5 = half as long as on hit)
@export var block_stun_scale: float = 0.5
@export var min_block_stun_sec: float = 0.06   # minimum blockstun

var _t: float = 0.0
var _stun_time: float = 0.0
var _knockback_velocity: Vector3 = Vector3.ZERO
var _knockback_attack: AttackData
var _knockback_attacker: Node3D


func _play_block_animation(hit_strength: int) -> void:
	# AttackData.hit_strength enum: 0=Light, 1=Medium, 2=Heavy, 3=Launcher
	var anim: StringName = default_block_anim

	if hit_strength >= 2 and heavy_block_anim != StringName():
		anim = heavy_block_anim

	animation_name = anim

func enter(payload: Variant = null) -> void:
	_t = 0.0
	_knockback_velocity = Vector3.ZERO
	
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
		# --- BLOCKSTUN ---
		var fps: int = Engine.get_physics_ticks_per_second()
		var base_stun: float = float(attack.hitstun_frames) / float(fps)
		var scaled_stun: float = base_stun * block_stun_scale

		_stun_time = max(scaled_stun, min_block_stun_sec)
		if total_time > 0.0:
			_stun_time = min(_stun_time, total_time)

		# --- ANIMATION ---
		_play_block_animation(attack.hit_strength)

		if use_knockback and attack.apply_block_knockback:
			var world_kb: Vector3 = attack.resolve_knockback(attacker_node, player) * attack.block_knockback_scale

			var stun: float = max(_stun_time, 0.001)
			_knockback_velocity = world_kb / stun
	else:
		# Fallback if no payload: fixed short block flinch
		_stun_time = total_time
		_play_block_animation(0)
		_knockback_velocity = Vector3.ZERO

	if payload is HitContext and player.animation_player.current_animation == animation_name:
		player.animation_player.stop(true)
	super(payload)


func process_physics(delta: float) -> State:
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

	# Gravity + move
	player.velocity += player.get_gravity() * delta
	player.move_and_slide()

	_t += delta
	if _t >= _stun_time:
		# After block impact, if still holding Guard, go back to Guard state
		var p: Player = player as Player
		if p != null and p.defence != null and guard_state != null:
			var d: DefenceInterpreter = p.defence
			if d.wants_guard:
				return guard_state

		return idle_state

	return null

func process_input(event: InputEvent) -> State:
	# Ignore inputs during the block impact
	return null
