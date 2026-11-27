extends Node

signal save_completed
signal save_failed(message: String)
signal load_completed
signal load_failed(message: String)

const SAVE_VERSION: int = 1
const SAVE_PATH: String = "user://savegame.json"

var last_scene_path: String = ""
var last_save_point_id: StringName = &""
var _autosave_queued: bool = false
var _is_busy: bool = false


func _ready() -> void:
	var world_state: WorldState = _get_world_state()
	if world_state != null and world_state.time_block_changed.is_connected(_on_time_block_changed) == false:
		world_state.time_block_changed.connect(_on_time_block_changed)
	_read_anchor_from_disk()


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_at_point(save_point: SavePoint) -> bool:
	if save_point == null or save_point.save_point_id == &"":
		return _fail_save("The save point has no stable ID.")
	var current_scene: Node = get_tree().current_scene
	if current_scene == null or current_scene.scene_file_path == "":
		return _fail_save("The current scene cannot be saved.")

	last_scene_path = current_scene.scene_file_path
	last_save_point_id = save_point.save_point_id
	return _write_save(false)


func autosave() -> bool:
	if last_scene_path == "" or last_save_point_id == &"":
		return false
	return _write_save(true)


func load_game() -> bool:
	if _is_busy:
		return false
	var data: Dictionary = _read_save_data()
	if data.is_empty():
		return false

	var location_value: Variant = data.get("location", {})
	if location_value is not Dictionary:
		return _fail_load("The save has no valid location data.")
	var location: Dictionary = location_value as Dictionary
	var scene_path: String = String(location.get("scene_path", ""))
	var save_point_id: StringName = StringName(String(location.get("save_point_id", "")))
	if scene_path == "" or save_point_id == &"" or ResourceLoader.exists(scene_path) == false:
		return _fail_load("The saved location is no longer available.")

	_is_busy = true
	last_scene_path = scene_path
	last_save_point_id = save_point_id

	# Reload even when it is the current scene so transient combat, dialogue, and
	# scripted-sequence state cannot leak across a load.
	var change_error: Error = get_tree().change_scene_to_file(scene_path)
	if change_error != OK:
		_is_busy = false
		return _fail_load("Could not open the saved scene.")
	await get_tree().scene_changed

	await get_tree().process_frame
	var world_value: Variant = data.get("world", {})
	var world_state: WorldState = _get_world_state()
	if world_state == null or world_value is not Dictionary:
		_is_busy = false
		return _fail_load("The saved world state is invalid.")
	var world_data: Dictionary = world_value as Dictionary
	if world_data.has("current_time_block") == false and data.has("world_time_block"):
		world_data["current_time_block"] = int(data.get("world_time_block", int(world_state.starting_time_block)))
	world_state.load_save_data(world_data)
	var story_manager: Node = get_tree().root.get_node_or_null("StoryEventManager")
	var story_events_value: Variant = data.get("story_events", {})
	if story_manager != null and story_manager.has_method("load_save_data") and story_events_value is Dictionary:
		story_manager.call("load_save_data", story_events_value as Dictionary)
	var quest_manager: Node = get_tree().root.get_node_or_null("QuestManager")
	var quests_value: Variant = data.get("quests", {})
	if quest_manager != null and quest_manager.has_method("load_save_data") and quests_value is Dictionary:
		quest_manager.call("load_save_data", quests_value as Dictionary)
	var inventory_value: Variant = data.get("inventory", {})
	var economy_value: Variant = data.get("economy", {})
	var player_inventory: PlayerInventoryService = _get_player_inventory()
	if player_inventory != null and player_inventory.has_method("load_save_data"):
		var inventory_data: Dictionary = {}
		if inventory_value is Dictionary:
			inventory_data = inventory_value as Dictionary
		if economy_value is Dictionary:
			inventory_data["money"] = int((economy_value as Dictionary).get("money", inventory_data.get("money", 0)))
		player_inventory.load_save_data(inventory_data)
	var collectables_value: Variant = data.get("collectables", {})
	var player_collection: PlayerCollectionService = _get_player_collection()
	if player_collection != null and player_collection.has_method("load_save_data") and collectables_value is Dictionary:
		player_collection.load_save_data(collectables_value as Dictionary)

	var save_point: SavePoint = _find_save_point(save_point_id)
	var player: Player = get_tree().get_first_node_in_group("player") as Player
	if save_point == null or player == null:
		_is_busy = false
		return _fail_load("The saved scene is missing its player or save point.")
	player.global_transform = save_point.get_spawn_transform()
	player.velocity = Vector3.ZERO
	player.set_default_cam()
	_refresh_scene_from_world_state()

	_is_busy = false
	load_completed.emit()
	return true


func _write_save(is_autosave: bool) -> bool:
	if _is_busy:
		return false
	var world_state: WorldState = _get_world_state()
	if world_state == null:
		return _fail_save("World_State is unavailable.")

	var save_data: Dictionary = {
		"version": SAVE_VERSION,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"is_autosave": is_autosave,
		"world_time_block": world_state.get_current_time_block(),
		"location": {
			"scene_path": last_scene_path,
			"save_point_id": String(last_save_point_id),
		},
		"world": world_state.create_save_data(),
		"story_events": _create_story_event_save_data(),
		"quests": _create_quest_save_data(),
		"inventory": _create_inventory_save_data(),
		"collectables": _create_collection_save_data(),
		"economy": {"money": _get_saved_money()},
	}

	_is_busy = true
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		_is_busy = false
		return _fail_save("Could not open the save file for writing.")
	file.store_string(JSON.stringify(save_data, "\t"))
	file.flush()
	file.close()
	_is_busy = false
	save_completed.emit()
	return true


func _read_save_data() -> Dictionary:
	if has_save() == false:
		_fail_load("No save file exists yet.")
		return {}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		_fail_load("Could not open the save file.")
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is not Dictionary:
		_fail_load("The save file is damaged.")
		return {}
	var data: Dictionary = parsed as Dictionary
	if int(data.get("version", 0)) != SAVE_VERSION:
		_fail_load("This save version is not supported.")
		return {}
	return data


func _read_anchor_from_disk() -> void:
	if has_save() == false:
		return
	var data: Dictionary = _read_save_data()
	var location_value: Variant = data.get("location", {})
	if location_value is Dictionary:
		var location: Dictionary = location_value as Dictionary
		last_scene_path = String(location.get("scene_path", ""))
		last_save_point_id = StringName(String(location.get("save_point_id", "")))


func _on_time_block_changed(_new_time_block: int) -> void:
	if _is_busy or _autosave_queued or last_save_point_id == &"":
		return
	_autosave_queued = true
	call_deferred("_perform_queued_autosave")


func _perform_queued_autosave() -> void:
	_autosave_queued = false
	autosave()


func _find_save_point(save_point_id: StringName) -> SavePoint:
	for node: Node in get_tree().get_nodes_in_group("save_points"):
		var point: SavePoint = node as SavePoint
		if point != null and point.save_point_id == save_point_id:
			return point
	return null


func _refresh_scene_from_world_state() -> void:
	for npc_node: Node in get_tree().get_nodes_in_group("npcs"):
		if npc_node.has_method("refresh_schedule"):
			npc_node.call("refresh_schedule")
	var story_manager: Node = get_tree().root.get_node_or_null("StoryEventManager")
	if story_manager != null and story_manager.has_method("refresh_event_overlays"):
		story_manager.call("refresh_event_overlays")


func _create_story_event_save_data() -> Dictionary:
	var story_manager: Node = get_tree().root.get_node_or_null("StoryEventManager")
	if story_manager != null and story_manager.has_method("create_save_data"):
		var result: Variant = story_manager.call("create_save_data")
		if result is Dictionary:
			return result as Dictionary
	return {}


func _create_quest_save_data() -> Dictionary:
	var quest_manager: Node = get_tree().root.get_node_or_null("QuestManager")
	if quest_manager != null and quest_manager.has_method("create_save_data"):
		var result: Variant = quest_manager.call("create_save_data")
		if result is Dictionary:
			return result as Dictionary
	return {}


func _create_inventory_save_data() -> Dictionary:
	var player_inventory: PlayerInventoryService = _get_player_inventory()
	if player_inventory != null and player_inventory.has_method("create_save_data"):
		var result: Variant = player_inventory.create_save_data()
		if result is Dictionary:
			return result as Dictionary
	return {}


func _create_collection_save_data() -> Dictionary:
	var player_collection: PlayerCollectionService = _get_player_collection()
	if player_collection != null and player_collection.has_method("create_save_data"):
		var result: Variant = player_collection.create_save_data()
		if result is Dictionary:
			return result as Dictionary
	return {}


func _get_saved_money() -> int:
	var player_inventory: PlayerInventoryService = _get_player_inventory()
	if player_inventory == null:
		return 0

	return player_inventory.get_money()


func _get_world_state() -> WorldState:
	return get_tree().root.get_node_or_null("World_State") as WorldState


func _get_player_inventory() -> PlayerInventoryService:
	return get_tree().root.get_node_or_null("PlayerInventory") as PlayerInventoryService


func _get_player_collection() -> PlayerCollectionService:
	return get_tree().root.get_node_or_null("PlayerCollection") as PlayerCollectionService


func _fail_save(message: String) -> bool:
	push_warning("Save failed: %s" % message)
	save_failed.emit(message)
	return false


func _fail_load(message: String) -> bool:
	push_warning("Load failed: %s" % message)
	load_failed.emit(message)
	return false
