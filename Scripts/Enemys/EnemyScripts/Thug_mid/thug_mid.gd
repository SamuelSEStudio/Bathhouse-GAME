extends CharacterBody3D
class_name ThugMid

enum ControlMode {
	PLAYER,
	DUMMY_IDLE,
	DUMMY_BLOCK_ALL,
	DUMMY_BLOCK_SECOND_HIT,
	AI_PROFILE_1,
	AI_PROFILE_2,
	AI_PROFILE_3,
	TRAINING,
}

enum MovementMode {
	LANE,
	ARENA,
}

enum TrainingMove { LIGHT, HEAVY, THROW_W12, THROW_W09 }

@export_group("Control")
@export var control_mode: ControlMode = ControlMode.AI_PROFILE_2
@export var movement_mode: MovementMode = MovementMode.LANE
@export var combat_target: Node3D
@export var invert_facing: bool = true
@export var lane_axis: Vector3 = Vector3.FORWARD

@export_group("Training")
## Only these attacks are used, in this order. Repeated entries are allowed.
@export var training_sequence: Array[TrainingMove] = [TrainingMove.LIGHT, TrainingMove.LIGHT, TrainingMove.HEAVY]
@export_range(0.0, 30.0, 0.05, "or_greater", "suffix:s") var training_initial_delay: float = 2.0
@export_range(0.0, 30.0, 0.05, "or_greater", "suffix:s") var training_delay_between_moves: float = 1.0
## Optional delay AFTER each matching sequence entry. Missing entries or -1 use the default.
@export var training_step_delays: Array[float] = [0.6, -1.0, 2.0]
@export var training_can_move: bool = false
@export var training_can_turn: bool = true
@export var training_repeat: bool = true
## Toggle in the Remote Inspector to play/pause. In-flight attacks finish normally.
@export var training_playing: bool = true
## Tick in the Remote Inspector to restart after the current attack; resets automatically.
@export var training_restart: bool = false
## Tick to perform one next attack, then pause; resets automatically.
@export var training_one_attack: bool = false
@export var training_show_status: bool = true

var training_status: String = "Ready"
var _training_active: bool = false
var _training_index: int = 0
var _training_remaining: float = 0.0
var _training_attack: State
var _training_delay_after: float = 0.0
var _training_single: bool = false
var _training_restart_pending: bool = false
var _training_finished: bool = false
var _training_saw_hitbox: bool = false
var _training_hitboxes: Array[HitBox] = []
var _training_label: Label3D

var encounter_combat_director: EncounterCombatDirector

var desired_lane_dir: float = 0.0
var pending_attack_role: StringName = &""
var wants_guard: bool = false

@onready var visuals: Node3D = $Visuals
@onready var animation_player: AnimationPlayer = $"Visuals/mixamo_base/AnimationPlayer"
@onready var state_machine: Node = $controllers/state_machine
@onready var combatant: Combatant = $Combatant
@onready var ai_brain: Node = $AI_brain


func _ready() -> void:
	add_to_group("enemy_attackers")
	state_machine.init(self)


func _physics_process(delta: float) -> void:
	if control_mode == ControlMode.TRAINING:
		if not _training_active:
			_training_active = true
			_training_reset()
			_training_hitboxes.clear()
			for node in find_children("*", "HitBox", true, false):
				_training_hitboxes.append(node as HitBox)
		_training_before(delta)
	elif _training_active:
		_training_active = false
		_training_attack = null
		clear_desired_lane_dir()
		clear_attack_request()
	state_machine.process_physics(delta)
	if control_mode == ControlMode.TRAINING:
		_training_after()


func _process(delta: float) -> void:
	state_machine.process_frame(delta)
	_training_update_label()


func _unhandled_input(event: InputEvent) -> void:
	if control_mode == ControlMode.PLAYER:
		var throws := get_node_or_null("ThrowController") as ThrowController
		if throws != null:
			throws.handle_input(event)


func bind_encounter_combat_director(new_director: EncounterCombatDirector) -> void:
	encounter_combat_director = new_director


func clear_encounter_combat_director() -> void:
	encounter_combat_director = null


func set_desired_lane_dir(dir: float) -> void:
	desired_lane_dir = clampf(dir, -1.0, 1.0)


func clear_desired_lane_dir() -> void:
	desired_lane_dir = 0.0


func update_facing_to_combat_target() -> void:
	if control_mode == ControlMode.TRAINING and not training_can_turn:
		return
	if combat_target == null or visuals == null:
		return

	var my_pos: Vector3 = visuals.global_transform.origin
	var t_pos: Vector3 = combat_target.global_transform.origin
	var look_target: Vector3 = Vector3(t_pos.x, my_pos.y, t_pos.z)

	visuals.look_at(look_target, Vector3.UP)

	if invert_facing:
		visuals.rotate_y(PI)


func request_attack_permission(role: StringName, lock_duration: float = -1.0) -> bool:
	if encounter_combat_director == null:
		return true

	return encounter_combat_director.request_attack_permission(self, role, lock_duration)


func release_attack_permission(mark_recovering: bool = true) -> void:
	if encounter_combat_director == null:
		return

	encounter_combat_director.release_attack_permission(self, mark_recovering)


func has_attack_permission() -> bool:
	if encounter_combat_director == null:
		return true

	return encounter_combat_director.has_attack_permission(self)


func get_enemy_role() -> EnemyRoleCoordinator.EnemyRole:
	if encounter_combat_director == null:
		return EnemyRoleCoordinator.EnemyRole.UNASSIGNED

	return encounter_combat_director.get_enemy_role(self)


func get_role_spacing(role: EnemyRoleCoordinator.EnemyRole) -> Vector2:
	if encounter_combat_director == null:
		return Vector2.ZERO

	return encounter_combat_director.get_role_spacing(role)


func request_attack(role: StringName) -> void:
	pending_attack_role = role


func clear_attack_request() -> void:
	pending_attack_role = &""


func set_guarding(on: bool) -> void:
	wants_guard = on


func _training_reset() -> void:
	_training_index = 0
	_training_remaining = maxf(training_initial_delay, 0.0)
	_training_finished = false
	_training_restart_pending = false
	_training_single = false


func _training_before(delta: float) -> void:
	clear_attack_request()
	clear_desired_lane_dir()
	set_guarding(false)
	if training_restart:
		training_restart = false
		training_playing = true
		if _training_attack != null:
			_training_restart_pending = true
		else:
			_training_reset()
	if training_one_attack:
		training_one_attack = false
		if _training_attack == null:
			if _training_finished:
				_training_reset()
			training_playing = false
			_training_single = true
	if combatant.is_ko:
		training_playing = false
		_training_single = false
		training_status = "Knocked out"
		return
	if _training_attack != null:
		return
	if not training_playing and not _training_single:
		training_status = "Complete" if _training_finished else "Paused"
		return
	if training_sequence.is_empty():
		training_status = "Add moves to Training Sequence"
		return
	if _training_finished or _training_index >= training_sequence.size():
		_training_reset()
	if not is_instance_valid(combat_target):
		training_status = "Assign Combat Target"
		return
	var target_combatant := combat_target.get_node_or_null("Combatant") as Combatant
	if target_combatant != null and target_combatant.is_ko:
		training_playing = false
		_training_single = false
		training_status = "Target knocked out"
		return
	if not combatant.can_fight() or not combatant.can_move() or not _training_is_neutral() or _training_hitbox_active():
		training_status = "Waiting for recovery / combat unlock"
		return
	if training_can_move:
		var offset: Vector3 = combat_target.global_position - global_position
		offset.y = 0.0
		if movement_mode == MovementMode.ARENA and offset.length_squared() > 0.001:
			lane_axis = offset.normalized()
		var distance: float = offset.dot(lane_axis.normalized())
		if absf(distance) > 1.2:
			set_desired_lane_dir(signf(distance))
	_training_remaining = maxf(_training_remaining - delta, 0.0)
	training_status = "Next attack in %.2f s" % _training_remaining
	if _training_remaining > 0.0:
		return
	var attack: State = _training_state_for(_training_index)
	if attack == null or not animation_player.has_animation(attack.animation_name):
		training_status = "Sequence contains an unavailable attack"
		return
	_training_delay_after = maxf(training_delay_between_moves, 0.0)
	if _training_index < training_step_delays.size() and training_step_delays[_training_index] >= 0.0:
		_training_delay_after = training_step_delays[_training_index]
	clear_desired_lane_dir()
	update_facing_to_combat_target()
	_training_attack = attack
	_training_saw_hitbox = false
	state_machine.change_state(attack)


func _training_after() -> void:
	if _training_attack == null:
		return
	var active: bool = _training_hitbox_active()
	if state_machine.current_state == _training_attack:
		_training_saw_hitbox = _training_saw_hitbox or active
		var phase: String = "Active" if active else ("Recovery" if _training_saw_hitbox else "Attack")
		training_status = "%s: %s" % [_training_attack.animation_name.get_file(), phase]
		return
	if not _training_is_neutral():
		for hitbox in _training_hitboxes:
			if is_instance_valid(hitbox):
				hitbox.deactivate()
	elif active:
		training_status = "Waiting for active hitbox to finish"
		return
	_training_attack = null
	_training_remaining = _training_delay_after
	_training_index += 1
	_training_single = false
	if _training_restart_pending:
		_training_reset()
	elif _training_index >= training_sequence.size():
		if training_repeat:
			_training_index = 0
		else:
			_training_finished = true
			training_playing = false


func _training_is_neutral() -> bool:
	var state: State = state_machine.current_state
	return state is EnemyPracticeIdleState or state is EnemyPracticeForwardState or state is EnemyPracticeBackState


func _training_hitbox_active() -> bool:
	for hitbox in _training_hitboxes:
		if is_instance_valid(hitbox) and hitbox.monitoring:
			return true
	return false


func _training_state_for(index: int) -> State:
	var idle := state_machine.starting_state as EnemyPracticeIdleState
	if idle == null or index < 0 or index >= training_sequence.size():
		return null
	match training_sequence[index]:
		TrainingMove.LIGHT: return idle.attack_light_state
		TrainingMove.HEAVY: return idle.attack_heavy_state
		TrainingMove.THROW_W12: return get_node("ThrowController").attack_w12
		TrainingMove.THROW_W09: return get_node("ThrowController").attack_w09
	return null


func _training_update_label() -> void:
	var show_label: bool = control_mode == ControlMode.TRAINING and training_show_status
	if not show_label:
		if is_instance_valid(_training_label):
			_training_label.visible = false
		return
	if not is_instance_valid(_training_label):
		_training_label = Label3D.new()
		_training_label.position.y = 2.3
		_training_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_training_label.font_size = 32
		_training_label.no_depth_test = true
		add_child(_training_label)
	_training_label.visible = true
	var next_index: int = _training_index + (1 if _training_attack != null else 0)
	if next_index >= training_sequence.size() and training_repeat:
		next_index = 0
	var next_state: State = _training_state_for(next_index)
	var next_name: String = next_state.animation_name.get_file() if next_state != null else "—"
	_training_label.text = "Training · %s\nNext: %s" % [training_status, next_name]
