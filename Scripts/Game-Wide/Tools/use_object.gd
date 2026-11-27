class_name UseObject
extends InteractableObject

signal used(player: Player)

@export_group("Quest")
@export var quest_objective_id: StringName = &""


func _perform_interaction(player: Player) -> bool:
	used.emit(player)
	_notify_quest_use_object()
	return true


func get_quest_objective_id() -> StringName:
	if quest_objective_id != &"":
		return quest_objective_id

	return StringName(name)


func _notify_quest_use_object() -> void:
	var target_id: StringName = get_quest_objective_id()
	if target_id == &"":
		return

	var quest_manager: Node = get_tree().root.get_node_or_null("QuestManager")
	if quest_manager != null and quest_manager.has_method("notify_event"):
		quest_manager.call(
			"notify_event",
			QuestEnums.ObjectiveType.USE_OBJECT,
			target_id,
			1
		)
