class_name QuestState
extends Resource

var quest_id: StringName = &""
var status: QuestEnums.QuestStatus = QuestEnums.QuestStatus.NOT_STARTED
var objective_states: Dictionary[StringName, QuestObjectiveState] = {}
var started_day: int = 0
var completed_day: int = -1


func setup_from_definition(quest: QuestDefinition, current_day: int = 0) -> void:
	if quest == null:
		return

	quest_id = quest.quest_id
	status = QuestEnums.QuestStatus.ACTIVE
	objective_states.clear()
	started_day = current_day
	completed_day = -1

	for objective: QuestObjectiveDefinition in quest.objectives:
		if objective == null:
			continue

		if objective.objective_id == &"":
			continue

		var state: QuestObjectiveState = QuestObjectiveState.new()
		state.setup(objective.objective_id, objective.required_amount)
		objective_states[objective.objective_id] = state


func are_required_objectives_complete(quest: QuestDefinition) -> bool:
	if quest == null:
		return false

	for objective: QuestObjectiveDefinition in quest.objectives:
		if objective == null or objective.optional:
			continue

		var state: QuestObjectiveState = objective_states.get(objective.objective_id) as QuestObjectiveState
		if state == null or state.completed == false:
			return false

	return true


func create_save_data() -> Dictionary:
	var saved_objectives: Dictionary = {}
	for objective_id_variant: Variant in objective_states:
		var objective_id: StringName = StringName(String(objective_id_variant))
		var state: QuestObjectiveState = objective_states[objective_id]
		if state != null:
			saved_objectives[String(objective_id)] = state.create_save_data()

	return {
		"quest_id": String(quest_id),
		"status": int(status),
		"objective_states": saved_objectives,
		"started_day": started_day,
		"completed_day": completed_day,
	}


func load_save_data(data: Dictionary) -> void:
	quest_id = StringName(String(data.get("quest_id", "")))
	status = int(data.get("status", QuestEnums.QuestStatus.NOT_STARTED))
	started_day = int(data.get("started_day", 0))
	completed_day = int(data.get("completed_day", -1))
	objective_states.clear()

	var saved_objectives: Variant = data.get("objective_states", {})
	if saved_objectives is not Dictionary:
		return

	for objective_id_variant: Variant in saved_objectives as Dictionary:
		var objective_data: Variant = (saved_objectives as Dictionary)[objective_id_variant]
		if objective_data is not Dictionary:
			continue

		var state: QuestObjectiveState = QuestObjectiveState.new()
		state.load_save_data(objective_data as Dictionary)
		objective_states[state.objective_id] = state
