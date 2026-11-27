class_name QuestManagerService
extends Node

signal quest_started(quest_id: StringName)
signal quest_updated(quest_id: StringName)
signal objective_completed(quest_id: StringName, objective_id: StringName)
signal quest_completed(quest_id: StringName)
signal reward_granted(quest_id: StringName, reward_id: StringName)

@export var quest_registry: QuestRegistry = preload("res://Resources/Quests/QuestRegistry.tres")

var active_quests: Dictionary[StringName, QuestState] = {}
var completed_quests: Dictionary[StringName, QuestState] = {}
var failed_quests: Dictionary[StringName, QuestState] = {}


func _ready() -> void:
	var world_state: WorldState = _get_world_state()
	if world_state != null and world_state.time_block_changed.is_connected(_on_world_time_block_changed) == false:
		world_state.time_block_changed.connect(_on_world_time_block_changed)

	call_deferred("_connect_player_inventory_signals")


func _connect_player_inventory_signals() -> void:
	var player_inventory: PlayerInventoryService = _get_player_inventory()
	if player_inventory != null and player_inventory.inventory_changed.is_connected(_on_inventory_changed) == false:
		player_inventory.inventory_changed.connect(_on_inventory_changed)
	_recheck_inventory_objectives()


func start_quest_by_id(quest_id: StringName) -> void:
	if quest_id == &"":
		push_warning("QuestManager could not start a quest with an empty quest_id.")
		return

	if quest_registry == null:
		push_warning("QuestManager has no QuestRegistry assigned.")
		return

	var quest: QuestDefinition = quest_registry.get_quest(quest_id)
	if quest == null:
		push_warning("QuestManager could not find quest_id: %s" % String(quest_id))
		return

	start_quest(quest)


func debug_start_quest_by_id(quest_id: StringName) -> bool:
	var quest: QuestDefinition = _get_quest_definition(quest_id)
	if quest == null:
		push_warning("QuestManager debug start could not find quest_id: %s" % String(quest_id))
		return false

	_set_debug_prerequisite_flags_for_quest(quest)

	if active_quests.has(quest.quest_id):
		quest_updated.emit(quest.quest_id)
		return true

	if completed_quests.has(quest.quest_id) and quest.repeatable == false:
		push_warning(
			"QuestManager debug start skipped completed non-repeatable quest: %s"
			% String(quest.quest_id)
		)
		return false

	start_quest(quest)
	return active_quests.has(quest.quest_id)


func debug_complete_quest_by_id(quest_id: StringName) -> bool:
	var quest: QuestDefinition = _get_quest_definition(quest_id)
	if quest == null:
		push_warning("QuestManager debug complete could not find quest_id: %s" % String(quest_id))
		return false

	if active_quests.has(quest.quest_id) == false:
		if debug_start_quest_by_id(quest.quest_id) == false:
			return false

	_set_debug_prerequisite_flags_for_quest(quest)

	var state: QuestState = active_quests.get(quest.quest_id) as QuestState
	if state == null:
		return false

	for objective: QuestObjectiveDefinition in quest.objectives:
		if objective == null or objective.optional:
			continue

		var objective_state: QuestObjectiveState = state.objective_states.get(
			objective.objective_id
		) as QuestObjectiveState
		if objective_state == null or objective_state.completed:
			continue

		_add_objective_progress_internal(
			quest,
			state,
			objective,
			objective_state.required_amount - objective_state.current_amount
		)

	quest_updated.emit(quest.quest_id)
	_try_auto_complete(quest, state)

	if active_quests.has(quest.quest_id):
		complete_quest(quest.quest_id)

	return completed_quests.has(quest.quest_id)


func start_quest(quest: QuestDefinition) -> void:
	if _is_valid_quest_definition(quest) == false:
		return

	if active_quests.has(quest.quest_id):
		push_warning("QuestManager tried to start an already active quest: %s" % String(quest.quest_id))
		return

	if completed_quests.has(quest.quest_id) and quest.repeatable == false:
		push_warning("QuestManager tried to restart completed non-repeatable quest: %s" % String(quest.quest_id))
		return

	var state: QuestState = QuestState.new()
	state.setup_from_definition(quest, _get_current_day())
	active_quests[quest.quest_id] = state

	for flag_name: StringName in quest.flags_set_on_start:
		_set_world_flag(flag_name)

	print("QUEST STARTED: %s" % String(quest.quest_id))
	quest_started.emit(quest.quest_id)
	_recheck_inventory_objectives_for_quest(quest.quest_id)
	quest_updated.emit(quest.quest_id)
	_refresh_all_npc_schedules()


func notify_event(
	objective_type: QuestEnums.ObjectiveType,
	target_id: StringName,
	amount: int = 1
) -> void:
	if target_id == &"":
		return

	var quest_ids: Array[StringName] = []
	for quest_id_variant: Variant in active_quests:
		quest_ids.append(StringName(String(quest_id_variant)))

	for quest_id: StringName in quest_ids:
		var quest: QuestDefinition = _get_quest_definition(quest_id)
		var state: QuestState = active_quests.get(quest_id) as QuestState

		if quest == null or state == null:
			continue

		var updated: bool = false
		for objective: QuestObjectiveDefinition in quest.objectives:
			if _objective_matches_event(objective, state, objective_type, target_id) == false:
				continue

			_add_objective_progress_internal(quest, state, objective, amount)
			updated = true

		if updated:
			quest_updated.emit(quest_id)
			_try_auto_complete(quest, state)


func add_objective_progress(
	quest_id: StringName,
	objective_id: StringName,
	amount: int = 1
) -> void:
	var quest: QuestDefinition = _get_quest_definition(quest_id)
	var state: QuestState = active_quests.get(quest_id) as QuestState

	if quest == null:
		push_warning("QuestManager could not update missing quest: %s" % String(quest_id))
		return

	if state == null:
		push_warning("QuestManager could not update inactive quest: %s" % String(quest_id))
		return

	var objective: QuestObjectiveDefinition = _get_objective_definition(quest, objective_id)
	if objective == null:
		push_warning(
			"QuestManager could not find objective '%s' for quest '%s'."
			% [String(objective_id), String(quest_id)]
		)
		return

	_add_objective_progress_internal(quest, state, objective, amount)
	quest_updated.emit(quest_id)
	_try_auto_complete(quest, state)


func complete_quest(quest_id: StringName) -> void:
	var quest: QuestDefinition = _get_quest_definition(quest_id)
	var state: QuestState = active_quests.get(quest_id) as QuestState

	if quest == null:
		push_warning("QuestManager could not complete missing quest: %s" % String(quest_id))
		return

	if state == null:
		push_warning("QuestManager could not complete inactive quest: %s" % String(quest_id))
		return

	active_quests.erase(quest_id)
	state.status = QuestEnums.QuestStatus.COMPLETED
	state.completed_day = _get_current_day()
	completed_quests[quest_id] = state

	for flag_name: StringName in quest.flags_set_on_complete:
		_set_world_flag(flag_name)

	for reward: QuestRewardDefinition in quest.rewards:
		_apply_reward(quest.quest_id, reward)

	for request: StoryEventQueueRequest in quest.story_events_to_queue_on_complete:
		_queue_story_event(request)

	print("QUEST COMPLETED: %s" % String(quest_id))
	quest_completed.emit(quest_id)
	_refresh_all_npc_schedules()


func is_quest_active(quest_id: StringName) -> bool:
	return quest_id != &"" and active_quests.has(quest_id)


func is_quest_completed(quest_id: StringName) -> bool:
	return quest_id != &"" and completed_quests.has(quest_id)


func is_quest_failed(quest_id: StringName) -> bool:
	return quest_id != &"" and failed_quests.has(quest_id)


func is_quest_not_started(quest_id: StringName) -> bool:
	if quest_id == &"":
		return false

	return (
		active_quests.has(quest_id) == false
		and completed_quests.has(quest_id) == false
		and failed_quests.has(quest_id) == false
	)


func matches_quest_state_requirement(requirement: StringName) -> bool:
	if requirement == &"":
		return true

	var parts: PackedStringArray = String(requirement).split(":", false, 1)
	if parts.size() != 2:
		push_warning(
			"QuestManager expected quest-state requirement like 'quest_id:completed', got: %s"
			% String(requirement)
		)
		return false

	var quest_id: StringName = StringName(parts[0])
	var state_name: String = parts[1].strip_edges().to_lower()

	match state_name:
		"active":
			return is_quest_active(quest_id)
		"completed":
			return is_quest_completed(quest_id)
		"failed":
			return is_quest_failed(quest_id)
		"not_started":
			return is_quest_not_started(quest_id)
		_:
			push_warning("QuestManager does not know quest-state name: %s" % state_name)
			return false


func has_completed_objective(quest_id: StringName, objective_id: StringName) -> bool:
	var state: QuestState = active_quests.get(quest_id) as QuestState

	if state == null:
		state = completed_quests.get(quest_id) as QuestState

	if state == null:
		return false

	var objective_state: QuestObjectiveState = state.objective_states.get(objective_id) as QuestObjectiveState
	return objective_state != null and objective_state.completed


func create_save_data() -> Dictionary:
	return {
		"active_quests": _create_quest_state_save_data(active_quests),
		"completed_quests": _create_quest_state_save_data(completed_quests),
		"failed_quests": _create_quest_state_save_data(failed_quests),
	}


func load_save_data(data: Dictionary) -> void:
	active_quests = _restore_quest_states(data.get("active_quests", {}))
	completed_quests = _restore_quest_states(data.get("completed_quests", {}))
	failed_quests = _restore_quest_states(data.get("failed_quests", {}))

	for quest_id_variant: Variant in active_quests:
		quest_updated.emit(StringName(String(quest_id_variant)))

	_recheck_inventory_objectives()
	_refresh_all_npc_schedules()


func _is_valid_quest_definition(quest: QuestDefinition) -> bool:
	if quest == null:
		push_warning("QuestManager received an empty quest definition.")
		return false

	if quest.quest_id == &"":
		push_warning("QuestManager received a quest definition with no quest_id.")
		return false

	return true


func _get_quest_definition(quest_id: StringName) -> QuestDefinition:
	if quest_id == &"":
		return null

	if quest_registry == null:
		return null

	return quest_registry.get_quest(quest_id)


func _get_objective_definition(
	quest: QuestDefinition,
	objective_id: StringName
) -> QuestObjectiveDefinition:
	if quest == null or objective_id == &"":
		return null

	for objective: QuestObjectiveDefinition in quest.objectives:
		if objective != null and objective.objective_id == objective_id:
			return objective

	return null


func _objective_matches_event(
	objective: QuestObjectiveDefinition,
	state: QuestState,
	objective_type: QuestEnums.ObjectiveType,
	target_id: StringName
) -> bool:
	if objective == null:
		return false

	if objective.objective_type != objective_type:
		return false

	if objective.target_id != target_id:
		return false

	if _are_required_flags_met(objective.flags_required) == false:
		return false

	var objective_state: QuestObjectiveState = state.objective_states.get(
		objective.objective_id
	) as QuestObjectiveState

	if objective_state == null:
		return false

	return objective_state.completed == false


func _add_objective_progress_internal(
	quest: QuestDefinition,
	state: QuestState,
	objective: QuestObjectiveDefinition,
	amount: int
) -> void:
	var objective_state: QuestObjectiveState = state.objective_states.get(
		objective.objective_id
	) as QuestObjectiveState

	if objective_state == null:
		push_warning(
			"QuestManager has no runtime state for objective '%s' in quest '%s'."
			% [String(objective.objective_id), String(quest.quest_id)]
		)
		return

	var newly_completed: bool = objective_state.add_progress(amount)

	if newly_completed:
		for flag_name: StringName in objective.flags_set_on_complete:
			_set_world_flag(flag_name)

		print(
			"QUEST OBJECTIVE COMPLETED: %s / %s"
			% [String(quest.quest_id), String(objective.objective_id)]
		)
		objective_completed.emit(quest.quest_id, objective.objective_id)


func _try_auto_complete(quest: QuestDefinition, state: QuestState) -> void:
	if quest.auto_complete_when_objectives_done == false:
		return

	if state.are_required_objectives_complete(quest):
		complete_quest(quest.quest_id)


func _on_inventory_changed() -> void:
	_recheck_inventory_objectives()


func _recheck_inventory_objectives() -> void:
	var quest_ids: Array[StringName] = []
	for quest_id_variant: Variant in active_quests:
		quest_ids.append(StringName(String(quest_id_variant)))

	for quest_id: StringName in quest_ids:
		_recheck_inventory_objectives_for_quest(quest_id)


func _recheck_inventory_objectives_for_quest(quest_id: StringName) -> void:
	var player_inventory: PlayerInventoryService = _get_player_inventory()
	if player_inventory == null:
		return

	var quest: QuestDefinition = _get_quest_definition(quest_id)
	var state: QuestState = active_quests.get(quest_id) as QuestState
	if quest == null or state == null:
		return

	var updated: bool = false
	for objective: QuestObjectiveDefinition in quest.objectives:
		if objective == null:
			continue

		if objective.objective_type != QuestEnums.ObjectiveType.BUY_ITEM:
			continue

		if _objective_matches_inventory(objective, state, player_inventory) == false:
			continue

		var objective_state: QuestObjectiveState = state.objective_states.get(
			objective.objective_id
		) as QuestObjectiveState
		_add_objective_progress_internal(
			quest,
			state,
			objective,
			objective_state.required_amount - objective_state.current_amount
		)
		updated = true

	if updated and active_quests.has(quest_id):
		quest_updated.emit(quest_id)
		_try_auto_complete(quest, state)


func _objective_matches_inventory(
	objective: QuestObjectiveDefinition,
	state: QuestState,
	player_inventory: PlayerInventoryService
) -> bool:
	if objective.target_id == &"":
		return false

	if _are_required_flags_met(objective.flags_required) == false:
		return false

	var objective_state: QuestObjectiveState = state.objective_states.get(
		objective.objective_id
	) as QuestObjectiveState
	if objective_state == null or objective_state.completed:
		return false

	return player_inventory.get_item_count(objective.target_id) >= objective.required_amount


func _are_required_flags_met(flag_names: Array[StringName]) -> bool:
	if flag_names.is_empty():
		return true

	var world_state: WorldState = _get_world_state()
	if world_state == null:
		return false

	for flag_name: StringName in flag_names:
		if world_state.has_story_flag(flag_name) == false:
			return false

	return true


func _set_debug_prerequisite_flags_for_quest(quest: QuestDefinition) -> void:
	if quest == null:
		return

	for objective: QuestObjectiveDefinition in quest.objectives:
		if objective == null:
			continue

		for flag_name: StringName in objective.flags_required:
			_set_world_flag(flag_name)


func _apply_reward(quest_id: StringName, reward: QuestRewardDefinition) -> void:
	if reward == null:
		return

	match reward.reward_type:
		QuestRewardDefinition.RewardType.MONEY:
			_apply_money_reward(reward.amount)

		QuestRewardDefinition.RewardType.ITEM:
			_apply_item_reward(reward.target_id, reward.amount)

		QuestRewardDefinition.RewardType.SET_FLAG:
			_set_world_flag(reward.target_id)

		QuestRewardDefinition.RewardType.START_QUEST:
			start_quest_by_id(reward.target_id)

		_:
			print(
				"QUEST REWARD PLACEHOLDER: quest=%s reward=%s type=%s target=%s amount=%s"
				% [
					String(quest_id),
					String(reward.reward_id),
					str(reward.reward_type),
					String(reward.target_id),
					str(reward.amount),
				]
			)

	reward_granted.emit(quest_id, reward.reward_id)


func _apply_money_reward(amount: int) -> void:
	if amount <= 0:
		return

	var player_inventory: PlayerInventoryService = _get_player_inventory()
	if player_inventory == null:
		push_warning("QuestManager could not grant money because PlayerInventory was missing.")
		return

	player_inventory.add_money(amount)
	notify_event(QuestEnums.ObjectiveType.EARN_MONEY, &"money", amount)


func _apply_item_reward(item_id: StringName, amount: int) -> void:
	if item_id == &"" or amount <= 0:
		return

	var player_inventory: PlayerInventoryService = _get_player_inventory()
	if player_inventory == null:
		push_warning("QuestManager could not grant item because PlayerInventory was missing.")
		return

	player_inventory.add_item(item_id, amount)
	notify_event(QuestEnums.ObjectiveType.COLLECT_ITEM, item_id, amount)


func _set_world_flag(flag_name: StringName) -> void:
	if flag_name == &"":
		return

	var world_state: WorldState = _get_world_state()
	if world_state == null:
		push_warning("QuestManager could not set story flag because World_State was missing.")
		return

	world_state.set_story_flag(flag_name, true)


func _queue_story_event(request: StoryEventQueueRequest) -> void:
	if request == null or request.story_event_id == &"":
		return

	var story_manager: Node = get_tree().root.get_node_or_null("StoryEventManager")
	if story_manager != null and story_manager.has_method("queue_story_event"):
		story_manager.call("queue_story_event", request)
		return

	print(
		"QUEST STORY EVENT QUEUE PLACEHOLDER: event=%s trigger=%s"
		% [String(request.story_event_id), str(request.trigger_mode)]
	)


func _create_quest_state_save_data(source: Dictionary[StringName, QuestState]) -> Dictionary:
	var result: Dictionary = {}

	for quest_id_variant: Variant in source:
		var quest_id: StringName = StringName(String(quest_id_variant))
		var state: QuestState = source[quest_id]
		if state != null:
			result[String(quest_id)] = state.create_save_data()

	return result


func _restore_quest_states(value: Variant) -> Dictionary[StringName, QuestState]:
	var result: Dictionary[StringName, QuestState] = {}

	if value is not Dictionary:
		return result

	var source: Dictionary = value as Dictionary
	for quest_id_variant: Variant in source:
		var state_data: Variant = source[quest_id_variant]
		if state_data is not Dictionary:
			continue

		var state: QuestState = QuestState.new()
		state.load_save_data(state_data as Dictionary)
		if state.quest_id != &"":
			result[state.quest_id] = state

	return result


func _get_current_day() -> int:
	var world_state: WorldState = _get_world_state()
	if world_state != null and world_state.has_method("get_current_day"):
		return int(world_state.call("get_current_day"))

	return 0


func _on_world_time_block_changed(_new_time_block: int) -> void:
	var world_state: WorldState = _get_world_state()
	if world_state == null:
		return

	notify_event(
		QuestEnums.ObjectiveType.WAIT_UNTIL_TIME_BLOCK,
		world_state.get_time_block_name()
	)


func _get_world_state() -> WorldState:
	return get_tree().root.get_node_or_null("World_State") as WorldState


func _get_player_inventory() -> PlayerInventoryService:
	return get_tree().root.get_node_or_null("PlayerInventory") as PlayerInventoryService


func _refresh_all_npc_schedules() -> void:
	for npc_node: Node in get_tree().get_nodes_in_group("npcs"):
		if npc_node.has_method("refresh_schedule"):
			npc_node.call("refresh_schedule")
