class_name QuestObjectiveState
extends Resource

var objective_id: StringName = &""
var current_amount: int = 0
var required_amount: int = 1
var completed: bool = false


func setup(new_objective_id: StringName, new_required_amount: int) -> void:
	objective_id = new_objective_id
	required_amount = maxi(new_required_amount, 1)
	current_amount = 0
	completed = false


func add_progress(amount: int) -> bool:
	if completed:
		return false

	var safe_amount: int = maxi(amount, 0)
	if safe_amount == 0:
		return false

	current_amount = mini(current_amount + safe_amount, required_amount)

	if current_amount >= required_amount:
		completed = true
		return true

	return false


func create_save_data() -> Dictionary:
	return {
		"objective_id": String(objective_id),
		"current_amount": current_amount,
		"required_amount": required_amount,
		"completed": completed,
	}


func load_save_data(data: Dictionary) -> void:
	objective_id = StringName(String(data.get("objective_id", "")))
	current_amount = int(data.get("current_amount", 0))
	required_amount = max(int(data.get("required_amount", 1)), 1)
	completed = bool(data.get("completed", current_amount >= required_amount))
	current_amount = clampi(current_amount, 0, required_amount)
