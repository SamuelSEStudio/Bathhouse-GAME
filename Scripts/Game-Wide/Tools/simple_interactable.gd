class_name SimpleInteractable
extends UseObject

enum InteractionMode {
	CUSTOM_SIGNAL,
	DIALOGUE,
	INSPECT_3D,
}

@export_group("Behavior")
@export var interaction_mode: InteractionMode = InteractionMode.CUSTOM_SIGNAL

@export_group("Visual")
@export var visual_scene: PackedScene
@export_node_path("Node3D") var visual_mount_path: NodePath = ^"VisualMount"

@export_group("Dialogue")
@export var dialogue_timeline: StringName = &""

@export_group("3D Inspection")
@export var inspection_position: Vector3 = Vector3.ZERO
@export var inspection_rotation_degrees: Vector3 = Vector3.ZERO
@export_range(0.01, 100.0, 0.01, "or_greater") var inspection_scale: float = 1.0
@export_range(0.01, 2.0, 0.01, "or_greater") var mouse_rotation_sensitivity: float = 0.25
@export_range(1.0, 720.0, 1.0, "or_greater") var controller_rotation_speed: float = 120.0

@export_group("Inspection Story Hooks")
@export var flags_set_on_inspect: Array[StringName] = []
@export var quests_started_on_inspect: Array[StringName] = []

var visual_instance: Node3D = null

var _active_player: Player = null
var _inspection_preview: Node3D = null
var _inspection_rotation: Vector2 = Vector2.ZERO
var _is_inspecting: bool = false
var _inspection_input_armed: bool = false
var _owns_input_lock: bool = false
var _hidden_world_visuals: Array[VisualInstance3D] = []


func _ready() -> void:
	_instantiate_visual()
	set_process(false)
	set_process_input(false)


func can_interact(player: Player) -> bool:
	if _is_inspecting:
		return false

	return super.can_interact(player)


func _perform_interaction(player: Player) -> bool:
	var succeeded: bool = false

	match interaction_mode:
		InteractionMode.CUSTOM_SIGNAL:
			succeeded = true

		InteractionMode.DIALOGUE:
			succeeded = _start_dialogue(player)

		InteractionMode.INSPECT_3D:
			succeeded = _begin_inspection(player)

		_:
			push_warning("%s has an unsupported interaction mode." % name)

	if succeeded:
		used.emit(player)
		if interaction_mode != InteractionMode.INSPECT_3D:
			_notify_quest_use_object()

	return succeeded


func _instantiate_visual() -> void:
	if visual_scene == null:
		return

	if is_instance_valid(visual_instance):
		return

	var visual_mount: Node3D = get_node_or_null(visual_mount_path) as Node3D

	if visual_mount == null:
		push_warning("%s has an invalid visual mount path: %s" % [name, visual_mount_path])
		return

	var instance: Node = visual_scene.instantiate()
	var visual_node: Node3D = instance as Node3D

	if visual_node == null:
		push_warning("%s visual_scene root must inherit Node3D." % name)
		instance.free()
		return

	visual_mount.add_child(visual_node)
	visual_instance = visual_node


func _start_dialogue(player: Player) -> bool:
	if dialogue_timeline == &"":
		push_warning("%s has no dialogue_timeline assigned." % name)
		return false

	if player.first_person:
		player.exit_inspect_mode()

	Dialogic.start_timeline(String(dialogue_timeline))
	return true


func _begin_inspection(player: Player) -> bool:
	if visual_scene == null:
		push_warning("%s needs a visual_scene for 3D inspection." % name)
		return false

	if is_instance_valid(player.inspection_mount) == false:
		push_warning("%s could not find the player's InspectionMount." % name)
		return false

	var instance: Node = visual_scene.instantiate()
	var preview: Node3D = instance as Node3D

	if preview == null:
		push_warning("%s visual_scene root must inherit Node3D for 3D inspection." % name)
		instance.free()
		return false

	_active_player = player
	_inspection_preview = preview
	_is_inspecting = true
	_inspection_input_armed = false
	_inspection_rotation = Vector2(
		inspection_rotation_degrees.y,
		inspection_rotation_degrees.x
	)

	player.inspection_mount.add_child(preview)
	preview.position = inspection_position
	preview.rotation_degrees = inspection_rotation_degrees
	preview.scale = Vector3.ONE * inspection_scale
	preview.process_mode = Node.PROCESS_MODE_DISABLED

	_hide_world_visuals()
	player.velocity = Vector3.ZERO
	player.enter_inspect_mode()
	player.lock_input()
	_owns_input_lock = true

	set_process(true)
	set_process_input(true)
	call_deferred("_arm_inspection_input")
	return true


func _arm_inspection_input() -> void:
	if _is_inspecting:
		_inspection_input_armed = true


func _input(event: InputEvent) -> void:
	if _is_inspecting == false:
		return

	if event is InputEventMouseMotion:
		var mouse_motion: InputEventMouseMotion = event as InputEventMouseMotion
		_rotate_preview(
			mouse_motion.relative.x * mouse_rotation_sensitivity,
			mouse_motion.relative.y * mouse_rotation_sensitivity
		)
		get_viewport().set_input_as_handled()
		return

	if _inspection_input_armed and (
		event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel")
	):
		get_viewport().set_input_as_handled()
		_request_finish_inspection()


func _process(delta: float) -> void:
	if _is_inspecting == false:
		return

	var look_x: float = (
		Input.get_action_strength("look_right")
		- Input.get_action_strength("look_left")
	)
	var look_y: float = (
		Input.get_action_strength("look_down")
		- Input.get_action_strength("look_up")
	)

	if is_zero_approx(look_x) and is_zero_approx(look_y):
		return

	_rotate_preview(
		look_x * controller_rotation_speed * delta,
		look_y * controller_rotation_speed * delta
	)


func _rotate_preview(yaw_delta: float, pitch_delta: float) -> void:
	if is_instance_valid(_inspection_preview) == false:
		return

	_inspection_rotation.x += yaw_delta
	_inspection_rotation.y = clampf(
		_inspection_rotation.y + pitch_delta,
		-80.0,
		80.0
	)
	_inspection_preview.rotation_degrees = Vector3(
		_inspection_rotation.y,
		_inspection_rotation.x,
		inspection_rotation_degrees.z
	)


func _request_finish_inspection() -> void:
	if _is_inspecting == false or _inspection_input_armed == false:
		return

	_inspection_input_armed = false
	set_process_input(false)
	call_deferred("_finish_inspection")


func _finish_inspection() -> void:
	if _is_inspecting == false:
		return

	var player: Player = _active_player

	if is_instance_valid(_inspection_preview):
		_inspection_preview.queue_free()

	_restore_world_visuals()

	if is_instance_valid(player):
		player.exit_inspect_mode()

		if _owns_input_lock:
			player.unlock_input()

	_apply_inspection_story_hooks()
	_notify_quest_inspect_object()
	_reset_inspection_state()


func _apply_inspection_story_hooks() -> void:
	for flag_name: StringName in flags_set_on_inspect:
		_set_story_flag(flag_name)

	var quest_manager: QuestManagerService = get_tree().root.get_node_or_null("QuestManager") as QuestManagerService
	if quest_manager == null:
		if quests_started_on_inspect.is_empty() == false:
			push_warning("%s could not start inspect quests because QuestManager was missing." % name)
		return

	for quest_id: StringName in quests_started_on_inspect:
		if quest_id == &"":
			continue

		if quest_manager.is_quest_active(quest_id):
			continue

		if quest_manager.is_quest_completed(quest_id):
			continue

		quest_manager.start_quest_by_id(quest_id)


func _set_story_flag(flag_name: StringName) -> void:
	if flag_name == &"":
		return

	var world_state: WorldState = get_tree().root.get_node_or_null("World_State") as WorldState
	if world_state == null:
		push_warning("%s could not set inspect story flag because World_State was missing." % name)
		return

	world_state.set_story_flag(flag_name, true)


func _notify_quest_inspect_object() -> void:
	var target_id: StringName = get_quest_objective_id()
	if target_id == &"":
		return

	var quest_manager: Node = get_tree().root.get_node_or_null("QuestManager")
	if quest_manager != null and quest_manager.has_method("notify_event"):
		quest_manager.call(
			"notify_event",
			QuestEnums.ObjectiveType.INSPECT_OBJECT,
			target_id,
			1
		)


func _hide_world_visuals() -> void:
	_hidden_world_visuals.clear()

	if is_instance_valid(visual_instance) == false:
		return

	if visual_instance is VisualInstance3D:
		_hide_world_visual(visual_instance as VisualInstance3D)

	var descendants: Array[Node] = visual_instance.find_children(
		"*",
		"VisualInstance3D",
		true,
		false
	)

	for descendant: Node in descendants:
		var world_visual: VisualInstance3D = descendant as VisualInstance3D
		_hide_world_visual(world_visual)


func _hide_world_visual(world_visual: VisualInstance3D) -> void:
	if world_visual != null and world_visual.visible:
		world_visual.visible = false
		_hidden_world_visuals.append(world_visual)


func _restore_world_visuals() -> void:
	for world_visual: VisualInstance3D in _hidden_world_visuals:
		if is_instance_valid(world_visual):
			world_visual.visible = true

	_hidden_world_visuals.clear()


func _reset_inspection_state() -> void:
	_active_player = null
	_inspection_preview = null
	_inspection_rotation = Vector2.ZERO
	_is_inspecting = false
	_inspection_input_armed = false
	_owns_input_lock = false
	set_process(false)
	set_process_input(false)


func _exit_tree() -> void:
	if _is_inspecting:
		_finish_inspection()
