class_name DialogueActionsService
extends Node


func start_quest(quest_id_value: Variant) -> void:
	var quest_id: StringName = StringName(String(quest_id_value))
	var quest_manager: QuestManagerService = _get_quest_manager()
	if quest_manager == null:
		push_warning("DialogueActions could not start quest because QuestManager was missing.")
		return

	quest_manager.start_quest_by_id(quest_id)


func set_story_flag(flag_id_value: Variant, enabled: bool = true) -> void:
	var flag_id: StringName = StringName(String(flag_id_value))
	if flag_id == &"":
		return

	var world_state: WorldState = _get_world_state()
	if world_state == null:
		push_warning("DialogueActions could not set story flag because World_State was missing.")
		return

	world_state.set_story_flag(flag_id, enabled)


func notify_quest_event(objective_type: int, target_id_value: Variant, amount: int = 1) -> void:
	var target_id: StringName = StringName(String(target_id_value))
	if target_id == &"":
		return

	var quest_manager: QuestManagerService = _get_quest_manager()
	if quest_manager == null:
		push_warning("DialogueActions could not notify quest event because QuestManager was missing.")
		return

	quest_manager.notify_event(objective_type, target_id, amount)


func start_quest_and_set_flag(quest_id_value: Variant, flag_id_value: Variant) -> void:
	var quest_id: StringName = StringName(String(quest_id_value))
	var flag_id: StringName = StringName(String(flag_id_value))
	set_story_flag(flag_id, true)
	start_quest(quest_id)


func _get_quest_manager() -> QuestManagerService:
	return get_tree().root.get_node_or_null("QuestManager") as QuestManagerService


func _get_world_state() -> WorldState:
	return get_tree().root.get_node_or_null("World_State") as WorldState
