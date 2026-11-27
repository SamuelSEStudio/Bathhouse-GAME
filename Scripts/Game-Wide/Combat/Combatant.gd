extends Node3D
class_name Combatant

@export var max_health: int = 100
@export var team_id: int = 0 
@export var if_player: bool = true # enemy has no state machine
@export var body_path: NodePath
@export var state_machine: Node
@export var hit_react_state: State
@export var block_hit_react: State
@export var ko_state: State
@export var block_release_grace_sec: float = 0.06
@export var debug_hits: bool = false

var body: CharacterBody3D
var health: int 
var hitstun_frames: int = 0
var is_blocking: bool:
	get:
		return _is_blocking
	set(value):
		if _is_blocking == value:
			return

		if _is_blocking and not value:
			_block_release_grace_remaining = block_release_grace_sec

		_is_blocking = value
var has_i_frames: bool = false
var is_ko: bool = false
var movement_locked: bool = false
var combat_locked: bool = false
## Set only while a paired throw owns this fighter (including recovery).
var active_throw: Node
var _is_blocking: bool = false
var _block_release_grace_remaining: float = 0.0

signal health_changed(current: int, max : int)
signal got_hit(damage: int)
signal died()
#signal entered_hitstun(frames: int)
#signal left_hitstun()

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	#state_machine = get_node_or_null(state_machine_path)
	body = get_node_or_null(body_path) as CharacterBody3D
	health = max_health
	
# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	if is_ko and body != null:
		body.velocity = Vector3.ZERO

	if _block_release_grace_remaining > 0.0:
		_block_release_grace_remaining = maxf(_block_release_grace_remaining - delta, 0.0)
		
	if hitstun_frames > 0:
		hitstun_frames -= 1
		if hitstun_frames == 0:
			emit_signal("left_hitstun")
			
func receive_hit_ctx(ctx: HitContext) -> void:
	# Expecting ctx.attack with damage/hitstun, plus attacker, etc.
	if ctx == null:
		return
	ctx.hit_accepted = false
	ctx.was_blocked = false
	ctx.was_counterhit = false
	if ctx.attack == null:
		return

	# Ignore hits during invincibility (e.g. dodge)
	if has_i_frames or is_instance_valid(active_throw) or is_ko or health <= 0:
		_debug("Ignoring hit due to i-frames")
		return

	# --- Block scaling ---
	var blocking: bool = is_blocking or _block_release_grace_remaining > 0.0
	# Decide before damage signals or reaction transitions can exit the current move.
	ctx.was_counterhit = not blocking and is_counter_vulnerable()
	if ctx.normal_attack == null:
		ctx.normal_attack = ctx.attack
	ctx.attack = ctx.counter_attack if ctx.was_counterhit and ctx.counter_attack != null else ctx.normal_attack
	var dmg: int = int(ctx.attack.damage)
	ctx.was_blocked = blocking
	ctx.hit_accepted = not is_ko and health > 0
	if blocking:
		dmg = roundi(float(dmg) * 0.2)
	ctx.damage = dmg
	ctx.hitstun_frames = ctx.attack.hitstun_frames

	# Clamp and apply
	health = maxi(0, health - dmg)

	# Signals are still useful for UI / SFX / debugging
	emit_signal("health_changed", health, max_health)
	emit_signal("got_hit", dmg)
	_debug("Received %s damage. Move: %s. Hit: %s. Counter: %s. Blocking: %s. Health: %s" % [dmg, ctx.move_id, ctx.hit_id, ctx.was_counterhit, blocking, health])

	# --- KO routing (any character) ---
	if health <= 0 and ko_state != null:
		lock_ko(true, false)
		_change_state_safe(ko_state, ctx)
		emit_signal("died")
		return

	# --- Blocked hit → BlockHitState, if available ---
	if blocking and block_hit_react != null:
		_change_state_safe(block_hit_react, ctx)
		return

	# --- Normal hit react ---
	if hit_react_state != null:
		_change_state_safe(hit_react_state, ctx)
		return

# TODO later: you can route to different hit/guard-hit states here if you want

func is_counter_vulnerable() -> bool:
	if not is_instance_valid(body):
		return false
	var applier := body.get_node_or_null("AttackHitboxes") as HitboxRuntimeApplier
	return applier != null and applier.is_counter_vulnerable()

func _change_state_safe(target: State, payload: Variant) -> void:
	if target == null or state_machine == null:
		return

	state_machine.change_state(target,payload)


func set_blocking(enabled: bool) -> void:
	is_blocking = enabled


func apply_throw_damage(damage: int) -> void:
	# Called once at impact by the paired controller. Guard does not reduce throws.
	# KO routing waits until the paired animation releases both actors.
	if not is_instance_valid(active_throw) or is_ko:
		return
	health = maxi(0, health - maxi(damage, 0))
	health_changed.emit(health, max_health)
	got_hit.emit(damage)


func is_guard_active() -> bool:
	return is_blocking or _block_release_grace_remaining > 0.0
	
func can_move() -> bool:
	return (not is_ko) and (not movement_locked)

func can_fight() -> bool:
	return (not is_ko) and (not combat_locked)

func lock_ko(disable_hit_areas: bool = true, disable_body_collisions: bool = false) -> void:
	if is_ko:
		return

	is_ko = true
	movement_locked = true
	combat_locked = true
	has_i_frames = true # optional, prevents further hits after KO

	if body != null:
		body.velocity = Vector3.ZERO

	if disable_hit_areas:
		_set_area_group_enabled(&"HitBoxes", false)
		_set_area_group_enabled(&"HurtBoxes", false)

	if disable_body_collisions and body != null:
		body.collision_layer = 0
		body.collision_mask = 0

func _set_area_group_enabled(group_name: StringName, enabled: bool) -> void:
	# Only affect this combatant subtree
	var stack: Array[Node] = [self]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		if n.is_in_group(group_name):
			var a: Area3D = n as Area3D
			if a != null:
				a.monitoring = enabled
				a.monitorable = enabled
		for c: Node in n.get_children():
			stack.push_back(c)


func _debug(message: String) -> void:
	if debug_hits:
		print("Combatant: ", message)


#func _apply_knockback(kb: Vector3)-> void:
	#if body:
		#body.velocity = kb

#func _enter_hitstun(frames: int)-> void:
	#hitstun_frames = max(hitstun_frames, frames)
	#emit_signal("entered_hitstun", hitstun_frames)
