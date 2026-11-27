extends State
class_name HitReactState

@export var idle_state: State
@export var total_time: float = 0.20  #fallback if no payload provided
#@export var combatant: Combatant      # set to this character's Combatant
#@export var fallback_state: State           # e.g., your Idle or Move state
#@export var blend_time: float = 0.05

# Optional: exported anim names so you can wire them in the inspector
@export var default_anim: StringName = &"hit_generic"
@export var light_front_anim: StringName = &"hit_light_front"
@export var light_side_anim: StringName = &"hit_light_side"
@export var heavy_anim: StringName = &"hit_heavy"

@export var knockback_damping: float = 8.0  # how quickly knockback velocity eases to 0
@export var use_knockback: bool = true

#var _combatant: Combatant
var _machine: Node                          # parent state machine (no type coupling)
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

	var attack: AttackData = null
	var attacker_node: Node3D = null
	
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
	# A new strike refreshes the reaction even if its animation is already playing.
	if payload is HitContext and player.animation_player.current_animation == animation_name:
		player.animation_player.stop(true)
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
	#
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
	# Assuming your base State has an 'animation_name' property
	animation_name = anim
#func _ready() -> void:
	## cache machine & combatant
	#_machine = get_parent()
#
	## subscribe to stun signals once
	#if _combatant != null:
		#if not _combatant.entered_hitstun.is_connected(_on_entered_hitstun):
			#_combatant.entered_hitstun.connect(_on_entered_hitstun)
		#if not _combatant.left_hitstun.is_connected(_on_left_hitstun):
			#_combatant.left_hitstun.connect(_on_left_hitstun)
#
#func _on_entered_hitstun(frames: int) -> void:
	## Tell the parent machine to switch into THIS state
	#if _machine != null and "change_state" in _machine:
		#_machine.change_state(self)
#
#func _on_left_hitstun() -> void:
	## If we're still the active state, ask the machine to go back
	#if _machine != null and "change_state" in _machine and fallback_state != null:
		#_machine.change_state(fallback_state)
#
## ---- normal State API ----
#
func process_input(event: InputEvent) -> State:
	#ignore player inputs while reacting
	return null
