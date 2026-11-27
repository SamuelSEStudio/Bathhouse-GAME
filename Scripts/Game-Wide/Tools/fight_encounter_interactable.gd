class_name FightEncounterInteractable
extends InteractableObject

@export_group("Story Gate")
@export var required_story_flag: StringName = &"park_thug_encounter_unlocked"
@export var blocked_story_flag: StringName = &"park_thug_defeated"
@export var started_story_flag: StringName = &"park_thug_encounter_started"

@export_group("Encounter")
@export var entrance_id: StringName = &"park_thug_encounter_01"
@export_file("*.tscn") var practice_scene_path: String = "res://Scenes/Levels/world_park_practice.tscn"
@export var intro_timeline: StringName = &"thug"
@export_range(5.0, 1800.0, 1.0) var prompt_every_sec: float = 5.0

var _starting: bool = false


func _ready() -> void:
	_update_availability()

	var world_state: WorldState = _get_world_state()
	if world_state != null and world_state.story_flag_changed.is_connected(_on_story_flag_changed) == false:
		world_state.story_flag_changed.connect(_on_story_flag_changed)


func can_interact(player: Player) -> bool:
	if _starting:
		return false

	if _is_story_available() == false:
		return false

	if TrainingFlow.is_entrance_disabled(entrance_id):
		return false

	return super.can_interact(player)


func _perform_interaction(player: Player) -> bool:
	if can_interact(player) == false:
		return false

	_start_encounter(player)
	return true


func _start_encounter(player: Player) -> void:
	_starting = true
	_set_story_flag(started_story_flag)

	if intro_timeline != &"":
		Dialogic.start_timeline(String(intro_timeline))
		await Dialogic.timeline_ended

	if is_instance_valid(player) == false:
		_starting = false
		return

	TrainingFlow.enter_training(
		practice_scene_path,
		player.global_transform,
		prompt_every_sec,
		entrance_id
	)


func _on_story_flag_changed(_flag_name: StringName, _enabled: bool) -> void:
	_update_availability()


func _update_availability() -> void:
	var available: bool = _is_story_available() and TrainingFlow.is_entrance_disabled(entrance_id) == false
	visible = available
	is_interactable = available

	for child: Node in get_children():
		if child is CollisionShape3D:
			var collision_shape: CollisionShape3D = child as CollisionShape3D
			collision_shape.disabled = available == false


func _is_story_available() -> bool:
	var world_state: WorldState = _get_world_state()
	if world_state == null:
		return false

	if required_story_flag != &"" and world_state.has_story_flag(required_story_flag) == false:
		return false

	if blocked_story_flag != &"" and world_state.has_story_flag(blocked_story_flag):
		return false

	return true


func _set_story_flag(flag_name: StringName) -> void:
	if flag_name == &"":
		return

	var world_state: WorldState = _get_world_state()
	if world_state != null:
		world_state.set_story_flag(flag_name, true)


func _get_world_state() -> WorldState:
	return get_node_or_null("/root/World_State") as WorldState
