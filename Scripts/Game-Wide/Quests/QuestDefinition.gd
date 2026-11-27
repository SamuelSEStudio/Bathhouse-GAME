class_name QuestDefinition
extends Resource

@export var quest_id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""

@export var quest_type: QuestEnums.QuestType = QuestEnums.QuestType.SIDE
@export var category: QuestEnums.QuestCategory = QuestEnums.QuestCategory.OPTIONAL

@export var objectives: Array[QuestObjectiveDefinition] = []
@export var rewards: Array[QuestRewardDefinition] = []

@export var auto_complete_when_objectives_done: bool = true
@export var repeatable: bool = false
@export var hidden_until_started: bool = false

@export var flags_set_on_start: Array[StringName] = []
@export var flags_set_on_complete: Array[StringName] = []

@export var story_events_to_queue_on_complete: Array[StoryEventQueueRequest] = []
