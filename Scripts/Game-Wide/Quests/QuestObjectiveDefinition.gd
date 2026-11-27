class_name QuestObjectiveDefinition
extends Resource

@export var objective_id: StringName = &""
@export var display_text: String = ""

@export var objective_type: QuestEnums.ObjectiveType = QuestEnums.ObjectiveType.CUSTOM
@export var target_id: StringName = &""
@export var required_amount: int = 1

@export var optional: bool = false
@export var hidden_until_active: bool = false

@export var flags_required: Array[StringName] = []
@export var flags_set_on_complete: Array[StringName] = []
