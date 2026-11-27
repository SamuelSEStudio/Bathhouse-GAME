class_name QuestRegistry
extends Resource

@export var quests: Array[QuestDefinition] = []


func get_quest(quest_id: StringName) -> QuestDefinition:
	if quest_id == &"":
		return null

	for quest: QuestDefinition in quests:
		if quest != null and quest.quest_id == quest_id:
			return quest

	return null
