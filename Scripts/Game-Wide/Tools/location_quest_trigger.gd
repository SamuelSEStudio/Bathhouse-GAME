class_name LocationQuestTrigger
extends Area3D

@export var location_id: StringName = &""
@export var required_story_flags: Array[StringName] = []
@export var blocked_story_flags: Array[StringName] = []
@export var trigger_once: bool = true

var _has_triggered: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	call_deferred("_check_overlapping_bodies")


func _check_overlapping_bodies() -> void:
	for body: Node3D in get_overlapping_bodies():
		_on_body_entered(body)


func _on_body_entered(body: Node) -> void:
	if trigger_once and _has_triggered:
		return

	if body is Player == false:
		return

	if _can_trigger() == false:
		return

	_has_triggered = true
	_notify_location_reached()


func _can_trigger() -> bool:
	if location_id == &"":
		return false

	var world_state: WorldState = get_node_or_null("/root/World_State") as WorldState
	if world_state == null:
		return required_story_flags.is_empty() and blocked_story_flags.is_empty()

	for flag_name: StringName in required_story_flags:
		if flag_name != &"" and world_state.has_story_flag(flag_name) == false:
			return false

	for flag_name: StringName in blocked_story_flags:
		if flag_name != &"" and world_state.has_story_flag(flag_name):
			return false

	return true


func _notify_location_reached() -> void:
	var quest_manager: Node = get_node_or_null("/root/QuestManager")
	if quest_manager != null and quest_manager.has_method("notify_event"):
		quest_manager.call(
			"notify_event",
			QuestEnums.ObjectiveType.REACH_LOCATION,
			location_id,
			1
		)
