extends Node
class_name ThrowController
## One owner advances both animations. Captured fighters cannot be hit or grabbed
## by a third fighter; startup and missed-grab recovery remain punishable.

const ThrowStateScript = preload("res://Scripts/StateMachine/Attacks/throw_state.gd")
const Playback = preload("res://Scripts/Game-Wide/Combat/AttackPlaybackSettings.gd")

@export var w12: ThrowMoveSettings
@export var w09: ThrowMoveSettings
@export_node_path("State") var idle_state_path: NodePath
@export_group("Throw Defence")
@export_range(0.0, 1.0, 0.05) var ai_break_chance: float = 0.25
@export_range(0.05, 0.6, 0.01) var ai_break_delay: float = 0.15
@export_range(0.0, 2.0, 0.05) var regrab_protection: float = 0.6

signal grab_connected(target: Node)
signal throw_broken()
signal throw_finished()

var actor: CharacterBody3D
var combatant: Combatant
var machine: Node
var animator: AnimationPlayer
var model: Node3D
var idle_state: State
var attack_w12: State
var attack_w09: State
var victim_state: State
var move: ThrowMoveSettings
var partner: ThrowController
var leader: ThrowController
var phase: StringName = &""
var elapsed: float = 0.0
var source_time: float = 0.0
var protection_left: float = 0.0
var _direction := Vector3.FORWARD
var _origin := Vector3.ZERO
var _victim_origin := Vector3.ZERO
var _connected_at := 0.0
var _damage_applied := false
var _ai_break_at := INF
var _saved: Dictionary = {}
var _releasing := false
var _added_exception := false
var _other_added_exception := false

func _ready() -> void:
	actor = get_parent() as CharacterBody3D
	combatant = actor.get_node("Combatant") as Combatant
	machine = actor.get_node("controllers/state_machine")
	idle_state = get_node(idle_state_path) as State
	model = actor.get_node("Visuals").get_child(0) as Node3D
	animator = model.get_node("AnimationPlayer") as AnimationPlayer
	attack_w12 = _make_state("ThrowW12", w12, false)
	attack_w09 = _make_state("ThrowW09", w09, false)
	victim_state = _make_state("Thrown", null, true)

func _make_state(label: String, settings: ThrowMoveSettings, victim: bool) -> State:
	var state := ThrowStateScript.new()
	state.name = label
	state.controller = self
	state.move = settings
	state.is_victim = victim
	state.player = actor
	state.animation_name = String(settings.attacker_animation) if settings else ""
	machine.add_child(state)
	return state

func _physics_process(delta: float) -> void:
	protection_left = maxf(0.0, protection_left - delta)
	# UI/dialogue/encounter locks can stop an actor's state machine from ticking.
	if not phase.is_empty() and (not actor.is_inside_tree() or _externally_locked()):
		cancel()

func _externally_locked() -> bool:
	return actor is Player and (actor.is_input_locked() or actor.in_talk or not actor.can_move)

func is_neutral() -> bool:
	# Sibling AI nodes can query throws from _ready(), before this controller
	# and the parent fighter have initialized the state machine.
	if not is_instance_valid(machine) or machine.current_state == null:
		return false
	var state: State = machine.current_state
	return state is PracticeIdleState or state is PracticeForwardState or state is PracticeBackwardState \
		or state is PracticeSidestepState or state is PracticeGuardState \
		or state is EnemyPracticeIdleState or state is EnemyPracticeForwardState \
		or state is EnemyPracticeBackState or state is EnemyGuardState

func can_start() -> bool:
	return is_node_ready() and actor.is_node_ready() and phase.is_empty() and is_neutral() and actor.is_on_floor() \
		and combatant.can_fight() and combatant.can_move() and combatant.health > 0 and not _externally_locked()

func can_be_grabbed() -> bool:
	return can_start() and protection_left <= 0.0 and not combatant.has_i_frames

func try_start(use_w09: bool = false) -> bool:
	if not can_start():
		return false
	var selected := w09 if use_w09 else w12
	if selected == null or not selected.is_valid_for(animator, animator):
		return false
	machine.change_state(attack_w09 if use_w09 else attack_w12)
	return true

func handle_input(event: InputEvent) -> bool:
	if not event.is_action_pressed("Throw") or event.is_echo():
		return false
	if is_instance_valid(leader):
		request_break()
		return true
	if not phase.is_empty():
		return true
	var use_w09: bool = actor is Player and actor.player_combat._is_back_held()
	return try_start(use_w09)

func begin(settings: ThrowMoveSettings) -> void:
	move = settings
	phase = &"startup"
	elapsed = 0.0
	source_time = move.start_time
	_damage_applied = false
	partner = null
	leader = null
	actor.velocity = Vector3.ZERO
	combatant.set_blocking(false)
	Playback.clear_hitboxes(actor)
	if actor is ThugMid:
		actor.clear_attack_request()
		actor.clear_desired_lane_dir()
		actor.set_guarding(false)
	var target: Node3D = actor.combat_target
	_direction = model.global_basis.z.normalized()
	if is_instance_valid(target):
		_direction = target.global_position - actor.global_position
	_direction.y = 0.0
	_direction = _direction.normalized() if _direction.length_squared() > 0.001 else Vector3.FORWARD
	_face(_direction)
	_play_pose(move.attacker_animation, source_time)

func _face(direction: Vector3) -> void:
	# These four clips face model +Z; the player's model has a local 180-degree yaw.
	var visuals := actor.get_node("Visuals") as Node3D
	visuals.global_rotation.y = atan2(direction.x, direction.z) - model.rotation.y

func _play_pose(key: StringName, time: float) -> void:
	animator.play(key, 0.0, 0.0)
	animator.advance(0.0)
	animator.seek(time, true, true)
	animator.pause()

func tick(delta: float, as_victim: bool) -> void:
	if phase.is_empty():
		return
	if as_victim:
		if not is_instance_valid(leader):
			cancel()
		return
	elapsed += delta
	if phase == &"startup":
		source_time = minf(move.contact_time, source_time + delta * move.playback_speed)
		animator.seek(source_time, true, true)
		actor.velocity = actor.get_gravity() * delta
		actor.move_and_slide()
		if source_time >= move.contact_time:
			if not _connect_target():
				phase = &"whiff"
				elapsed = 0.0
	elif phase == &"whiff":
		if elapsed >= move.whiff_recovery:
			_finish_single()
	elif phase == &"paired":
		if not is_instance_valid(partner) or partner.combatant.is_ko or combatant.is_ko or partner._externally_locked():
			cancel()
			return
		if elapsed - _connected_at >= _ai_break_at and _try_break(partner):
			return
		source_time = minf(move.end_time, source_time + delta * move.playback_speed)
		if not _move_victim(source_time):
			_start_recovery(false)
			return
		animator.seek(source_time, true, true)
		partner.animator.seek(source_time, true, true)
		if source_time >= move.impact_time and not _damage_applied:
			_damage_applied = true
			partner.combatant.apply_throw_damage(move.damage)
		if source_time >= move.end_time:
			_start_recovery(true)
	elif phase == &"recover":
		if elapsed >= move.get_up_duration:
			_release_pair()
	elif phase == &"break":
		if elapsed >= move.break_recovery:
			_release_pair()

func target_in_range(settings: ThrowMoveSettings) -> bool:
	var target: Node3D = actor.combat_target
	if not is_instance_valid(target):
		return false
	var receiver := target.get_node_or_null("ThrowController") as ThrowController
	if receiver == null or receiver == self or not receiver.can_be_grabbed() or receiver.combatant.team_id == combatant.team_id:
		return false
	var offset := target.global_position - actor.global_position
	if absf(offset.y) > 0.3:
		return false
	offset.y = 0.0
	if offset.length() > settings.grab_range or offset.length() < 0.05:
		return false
	var facing := _direction if phase == &"startup" else offset.normalized()
	if facing.dot(offset.normalized()) < cos(deg_to_rad(settings.grab_half_angle)):
		return false
	var query := PhysicsRayQueryParameters3D.create(actor.global_position + Vector3.UP, target.global_position + Vector3.UP)
	query.collision_mask = actor.collision_mask | receiver.actor.collision_mask
	query.exclude = [actor.get_rid(), receiver.actor.get_rid()]
	return actor.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _connect_target() -> bool:
	if not actor.is_on_floor() or not target_in_range(move):
		return false
	var target: Node3D = actor.combat_target
	var receiver := target.get_node("ThrowController") as ThrowController
	if not move.is_valid_for(animator, receiver.animator):
		return false
	partner = receiver
	_origin = actor.global_position
	_victim_origin = receiver.actor.global_position
	_added_exception = not actor.get_collision_exceptions().has(receiver.actor)
	_other_added_exception = not receiver.actor.get_collision_exceptions().has(actor)
	actor.add_collision_exception_with(receiver.actor)
	receiver.actor.add_collision_exception_with(actor)
	# Validate the full swept body path before committing to the paired animation.
	var safe := true
	var previous := receiver.actor.global_transform
	var sample := move.contact_time
	while sample <= move.end_time + 0.05:
		var destination := _victim_position(minf(sample, move.end_time))
		if receiver.actor.test_move(previous, destination - previous.origin):
			safe = false
			break
		previous.origin = destination
		if not _has_floor(receiver.actor, destination):
			safe = false
			break
		sample += 0.05
	if not safe:
		_remove_exceptions()
		partner = null
		return false
	phase = &"paired"
	_connected_at = elapsed
	receiver.leader = self
	receiver.move = move
	receiver.phase = &"victim"
	_capture()
	receiver._capture()
	receiver.machine.change_state(receiver.victim_state)
	receiver._face(-_direction)
	receiver._play_pose(move.victim_animation, source_time)
	_move_victim(source_time)
	_ai_break_at = INF
	if receiver.actor is ThugMid and receiver.actor.control_mode in [ThugMid.ControlMode.AI_PROFILE_1, ThugMid.ControlMode.AI_PROFILE_2, ThugMid.ControlMode.AI_PROFILE_3]:
		if randf() < receiver.ai_break_chance:
			_ai_break_at = receiver.ai_break_delay
	grab_connected.emit(receiver.actor)
	return true

func _capture() -> void:
	_saved = {"movement": combatant.movement_locked, "combat": combatant.combat_locked}
	combatant.movement_locked = true
	combatant.combat_locked = true
	combatant.active_throw = self
	combatant.set_blocking(false)
	actor.velocity = Vector3.ZERO
	Playback.clear_hitboxes(actor)
	if actor is ThugMid:
		actor.clear_attack_request()
		actor.clear_desired_lane_dir()
		actor.set_guarding(false)

func _victim_position(time: float) -> Vector3:
	var offset := move.offset_at(time)
	var right := Vector3.UP.cross(_direction)
	return Vector3(_origin.x, _victim_origin.y, _origin.z) + _direction * offset.x + right * offset.y

func _has_floor(body: CharacterBody3D, position: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(position + Vector3.UP * 0.2, position - Vector3.UP * 0.35)
	query.collision_mask = body.collision_mask
	query.exclude = [actor.get_rid(), partner.actor.get_rid()]
	return not body.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _move_victim(time: float) -> bool:
	var destination := _victim_position(time)
	if partner.actor.test_move(partner.actor.global_transform, destination - partner.actor.global_position):
		return false
	partner.actor.global_position = destination
	partner.actor.velocity = Vector3.ZERO
	return true

func request_break() -> bool:
	return is_instance_valid(leader) and leader._try_break(self)

func _try_break(receiver: ThrowController) -> bool:
	if phase != &"paired" or receiver != partner or elapsed - _connected_at > move.break_window + 0.000001:
		return false
	_start_recovery(false)
	throw_broken.emit()
	return true

func _start_recovery(completed: bool) -> void:
	phase = &"recover" if completed else &"break"
	elapsed = 0.0
	# Keep the captured victim in its own state throughout recovery/KO.
	if is_instance_valid(partner) and partner.combatant.health > 0:
		var key := move.get_up_animation if completed else StringName(partner.idle_state.animation_name)
		if partner.animator.has_animation(key):
			var rate := partner.animator.get_animation(key).length / move.get_up_duration if completed else 1.0
			partner.animator.play(key, 0.15, rate)
	animator.play(idle_state.animation_name, 0.15)

func _restore() -> void:
	combatant.active_throw = null
	if not combatant.is_ko and not _saved.is_empty():
		combatant.movement_locked = _saved.movement
		combatant.combat_locked = _saved.combat
	_saved.clear()
	actor.velocity = Vector3.ZERO
	protection_left = regrab_protection
	phase = &""
	leader = null
	partner = null
	if actor is ThugMid:
		actor.clear_attack_request()
		actor.clear_desired_lane_dir()
		actor.set_guarding(false)
		actor.release_attack_permission()

func _remove_exceptions() -> void:
	if is_instance_valid(partner) and is_instance_valid(partner.actor):
		if _added_exception:
			actor.remove_collision_exception_with(partner.actor)
		if _other_added_exception:
			partner.actor.remove_collision_exception_with(actor)
	_added_exception = false
	_other_added_exception = false

func _release_pair(skip_actor: ThrowController = null) -> void:
	if _releasing:
		return
	_releasing = true
	var receiver := partner
	_remove_exceptions()
	_restore()
	if is_instance_valid(receiver):
		receiver._releasing = true
		receiver._restore()
		if receiver != skip_actor and receiver.actor.is_inside_tree():
			receiver._return_to_idle_or_ko()
		receiver._releasing = false
	if self != skip_actor and actor.is_inside_tree():
		_return_to_idle_or_ko()
	_releasing = false
	throw_finished.emit()

func _return_to_idle_or_ko() -> void:
	if combatant.health <= 0 and not combatant.is_ko:
		combatant.lock_ko()
		if combatant.ko_state != null:
			machine.change_state(combatant.ko_state, {"keep_throw_pose": true})
		combatant.died.emit()
	elif not combatant.is_ko and machine.current_state in [attack_w12, attack_w09, victim_state]:
		machine.change_state(idle_state)

func _finish_single() -> void:
	_releasing = true
	phase = &""
	if actor is ThugMid:
		actor.release_attack_permission()
	_return_to_idle_or_ko()
	_releasing = false

func state_exited() -> void:
	if not _releasing and not phase.is_empty():
		cancel(true)

func cancel(state_is_exiting: bool = false) -> void:
	if _releasing:
		return
	var skip := self if state_is_exiting else null
	if is_instance_valid(leader):
		leader._release_pair(skip)
	elif is_instance_valid(partner):
		_release_pair(skip)
	else:
		phase = &""
		if actor is ThugMid:
			actor.release_attack_permission()
		if not state_is_exiting and is_instance_valid(machine):
			_return_to_idle_or_ko()

func _exit_tree() -> void:
	if is_instance_valid(actor) and is_instance_valid(machine):
		cancel(true)
