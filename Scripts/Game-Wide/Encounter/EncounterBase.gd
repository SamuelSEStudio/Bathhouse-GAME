extends Node
class_name EncounterBase

enum WinCondition {
	NONE,
	DEFEAT_ONE_ENEMY,
	DEFEAT_ALL_ENEMIES
}

enum LossCondition {
	NONE,
	PLAYER_KO
}

enum EncounterOutcome {
	NONE,
	GAME_OVER,
	RETRY_ENCOUNTER,
	RETURN_TO_MAP,
	LOAD_SCENE,
	CONTINUE,
	EXIT_TRAINING_FLOW
}

@export_group("Identity")
@export var encounter_id: StringName = &""
@export var auto_start: bool = true
@export var start_only_once: bool = true

@export_group("Combatants")
@export var player_combatant: Combatant
@export var enemy_combatants: Array[Combatant] = []

@export_group("Encounter Combat Direction")
@export var combat_director: EncounterCombatDirector

@export_group("Win / Loss")
@export var win_condition: WinCondition = WinCondition.NONE
@export var loss_condition: LossCondition = LossCondition.PLAYER_KO

@export var on_win: EncounterOutcome = EncounterOutcome.CONTINUE
@export var on_loss: EncounterOutcome = EncounterOutcome.GAME_OVER

@export_group("Story Flags")
@export var flags_set_on_win: Array[StringName] = []
@export var flags_set_on_loss: Array[StringName] = []

@export_group("Timelines")
@export var play_intro_timeline: bool = false
@export var intro_timeline: StringName = &""

@export var play_win_timeline: bool = false
@export var win_timeline: StringName = &""

@export var play_loss_timeline: bool = false
@export var loss_timeline: StringName = &""

@export_group("Outcome Scenes")
@export_file("*.tscn") var game_over_scene: String = ""
@export_file("*.tscn") var retry_scene: String = ""
@export_file("*.tscn") var return_scene: String = ""
@export_file("*.tscn") var load_scene_on_win: String = ""
@export_file("*.tscn") var load_scene_on_loss: String = ""

@export_group("Timing")
@export var result_delay: float = 1.5

var is_active: bool = false
var has_started: bool = false
var has_finished: bool = false
var defeated_enemies: Array[Combatant] = []


func _ready() -> void:
	_auto_find_combat_director_if_needed()
	_connect_combatants()

	if auto_start:
		start_encounter()


func start_encounter() -> void:
	if start_only_once and has_started:
		return

	has_started = true
	is_active = true
	has_finished = false
	defeated_enemies.clear()

	_start_encounter_combat_direction()

	if play_intro_timeline and intro_timeline != &"":
		await _play_timeline(intro_timeline)


func end_encounter() -> void:
	is_active = false
	has_finished = true

	_stop_encounter_combat_direction()


func _auto_find_combat_director_if_needed() -> void:
	if combat_director != null:
		return

	combat_director = get_node_or_null("EncounterCombatDirector") as EncounterCombatDirector


func _start_encounter_combat_direction() -> void:
	if combat_director == null:
		return

	combat_director.start_directing(player_combatant, enemy_combatants)


func _stop_encounter_combat_direction() -> void:
	if combat_director == null:
		return

	combat_director.stop_directing()


func _connect_combatants() -> void:
	if is_instance_valid(player_combatant):
		if not player_combatant.died.is_connected(_on_player_died):
			player_combatant.died.connect(_on_player_died)

	for enemy: Combatant in enemy_combatants:
		if not is_instance_valid(enemy):
			continue

		if not enemy.died.is_connected(_on_enemy_died.bind(enemy)):
			enemy.died.connect(_on_enemy_died.bind(enemy))


func _on_player_died() -> void:
	if not is_active or has_finished:
		return

	if loss_condition == LossCondition.PLAYER_KO:
		await _resolve_loss()


func _on_enemy_died(enemy: Combatant) -> void:
	if not is_active or has_finished:
		return

	if not defeated_enemies.has(enemy):
		defeated_enemies.append(enemy)
		_notify_quest_enemy_defeated(enemy)

	if _has_met_win_condition():
		await _resolve_win()


func _has_met_win_condition() -> bool:
	match win_condition:
		WinCondition.NONE:
			return false

		WinCondition.DEFEAT_ONE_ENEMY:
			return defeated_enemies.size() >= 1

		WinCondition.DEFEAT_ALL_ENEMIES:
			return defeated_enemies.size() >= enemy_combatants.size()

	return false


func _resolve_win() -> void:
	end_encounter()
	_notify_quest_encounter_won()
	_set_story_flags(flags_set_on_win)

	await _wait_result_delay()

	if play_win_timeline and win_timeline != &"":
		await _play_timeline(win_timeline)

	_apply_outcome(on_win, true)


func _resolve_loss() -> void:
	end_encounter()
	_set_story_flags(flags_set_on_loss)

	await _wait_result_delay()

	if play_loss_timeline and loss_timeline != &"":
		await _play_timeline(loss_timeline)

	_apply_outcome(on_loss, false)


func _wait_result_delay() -> void:
	if result_delay <= 0.0:
		return

	await get_tree().create_timer(result_delay).timeout


func _play_timeline(timeline: StringName) -> void:
	if timeline == &"":
		return

	Dialogic.start(timeline)
	await Dialogic.timeline_ended


func _apply_outcome(outcome: EncounterOutcome, was_win: bool) -> void:
	match outcome:
		EncounterOutcome.NONE:
			return

		EncounterOutcome.CONTINUE:
			print("You HAVE WON!!")
			return

		EncounterOutcome.EXIT_TRAINING_FLOW:
			TrainingFlow.exit_training()

		EncounterOutcome.GAME_OVER:
			_load_scene(game_over_scene)

		EncounterOutcome.RETRY_ENCOUNTER:
			_load_scene(retry_scene)

		EncounterOutcome.RETURN_TO_MAP:
			_load_scene(return_scene)

		EncounterOutcome.LOAD_SCENE:
			if was_win:
				_load_scene(load_scene_on_win)
			else:
				_load_scene(load_scene_on_loss)


func _load_scene(scene_path: String) -> void:
	if scene_path == "":
		push_warning("EncounterBase: No scene path set for outcome.")
		return

	get_tree().change_scene_to_file(scene_path)


func _set_story_flags(flag_names: Array[StringName]) -> void:
	if flag_names.is_empty():
		return

	var world_state: WorldState = get_tree().root.get_node_or_null("World_State") as WorldState
	if world_state == null:
		push_warning("EncounterBase: Could not find World_State to set encounter story flags.")
		return

	for flag_name: StringName in flag_names:
		if flag_name != &"":
			world_state.set_story_flag(flag_name, true)


func _notify_quest_enemy_defeated(enemy: Combatant) -> void:
	var enemy_id: StringName = _get_enemy_quest_id(enemy)
	if enemy_id == &"":
		return

	_notify_quest_event(QuestEnums.ObjectiveType.DEFEAT_ENEMY, enemy_id)


func _notify_quest_encounter_won() -> void:
	if encounter_id == &"":
		return

	_notify_quest_event(QuestEnums.ObjectiveType.WIN_ENCOUNTER, encounter_id)


func _notify_quest_event(
	objective_type: QuestEnums.ObjectiveType,
	target_id: StringName,
	amount: int = 1
) -> void:
	var quest_manager: Node = get_tree().root.get_node_or_null("QuestManager")
	if quest_manager != null and quest_manager.has_method("notify_event"):
		quest_manager.call("notify_event", objective_type, target_id, amount)


func _get_enemy_quest_id(enemy: Combatant) -> StringName:
	if enemy == null:
		return &""

	if enemy.has_method("get_quest_id"):
		return StringName(String(enemy.call("get_quest_id")))

	if enemy.body != null:
		return StringName(enemy.body.name)

	return StringName(enemy.name)
