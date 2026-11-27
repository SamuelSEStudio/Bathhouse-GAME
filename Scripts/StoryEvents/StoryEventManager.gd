extends Node

signal story_event_started(event_id: StringName)
signal story_event_ended(event_id: StringName)

@export var story_event_search_paths: Array[String] = ["res://Resources/StoryEvents"]

var _active_events: Dictionary = {}
var _event_overlays: Dictionary = {}
var _event_definitions_by_id: Dictionary = {}
var _pending_story_event_requests: Array[Dictionary] = []


func _ready() -> void:
	_rebuild_event_definition_cache()

	var world_state: WorldState = _get_world_state()
	if world_state != null and world_state.time_block_changed.is_connected(_on_time_block_changed) == false:
		world_state.time_block_changed.connect(_on_time_block_changed)


func start_event(event_definition: StoryEventDefinition) -> bool:
	if _is_valid_definition(event_definition) == false:
		return false

	var event_id: StringName = event_definition.event_id

	if is_event_active(event_id):
		return false

	_active_events[event_id] = event_definition
	_apply_flags(event_definition.flags_to_clear_on_start, false)
	_apply_flags(event_definition.flags_to_set_on_start, true)
	_spawn_overlay(event_definition)
	_refresh_all_npc_schedules()
	print("STORY EVENT STARTED: %s" % String(event_id))
	story_event_started.emit(event_id)
	return true


func end_event(event_id: StringName) -> bool:
	if is_event_active(event_id) == false:
		return false

	var event_definition: StoryEventDefinition = _active_events[event_id] as StoryEventDefinition

	if event_definition == null:
		_active_events.erase(event_id)
		_remove_overlay(event_id)
		return false

	_apply_flags(event_definition.flags_to_clear_on_end, false)
	_apply_flags(event_definition.flags_to_set_on_end, true)

	if event_definition.remove_overlay_on_end:
		_remove_overlay(event_id)

	_active_events.erase(event_id)
	_refresh_all_npc_schedules()
	print("STORY EVENT ENDED: %s" % String(event_id))
	story_event_ended.emit(event_id)
	return true


func toggle_event(event_definition: StoryEventDefinition) -> bool:
	if _is_valid_definition(event_definition) == false:
		return false

	if is_event_active(event_definition.event_id):
		return end_event(event_definition.event_id)

	return start_event(event_definition)


func queue_story_event(request: StoryEventQueueRequest) -> bool:
	if request == null or request.story_event_id == &"":
		return false

	match request.trigger_mode:
		StoryEventQueueRequest.TriggerMode.IMMEDIATE:
			return _start_event_by_id(request.story_event_id)

		StoryEventQueueRequest.TriggerMode.NEXT_TIME_BLOCK:
			_pending_story_event_requests.append({
				"request": request,
				"has_time_advanced": false,
				"queued_time_block": _get_current_time_block(),
			})
			print("STORY EVENT QUEUED: %s" % String(request.story_event_id))
			return true

		StoryEventQueueRequest.TriggerMode.NEXT_DAY:
			_pending_story_event_requests.append({
				"request": request,
				"has_time_advanced": false,
				"queued_time_block": _get_current_time_block(),
			})
			print("STORY EVENT QUEUED FOR NEXT DAY: %s" % String(request.story_event_id))
			return true

		_:
			push_warning(
				"StoryEventManager queued unsupported trigger mode %s for event %s."
				% [str(request.trigger_mode), String(request.story_event_id)]
			)
			_pending_story_event_requests.append({
				"request": request,
				"has_time_advanced": false,
				"queued_time_block": _get_current_time_block(),
			})
			return true


func is_event_active(event_id: StringName) -> bool:
	return event_id != &"" and _active_events.has(event_id)


func refresh_event_overlays() -> void:
	_cleanup_invalid_overlay_references()

	for event_id_variant: Variant in _active_events:
		var event_id: StringName = StringName(String(event_id_variant))
		var event_definition: StoryEventDefinition = _active_events[event_id] as StoryEventDefinition

		if event_definition != null:
			_spawn_overlay(event_definition)


func create_save_data() -> Dictionary:
	var active_event_paths: Array[String] = []
	for event_id_variant: Variant in _active_events:
		var event_definition: StoryEventDefinition = _active_events[event_id_variant] as StoryEventDefinition
		if event_definition != null and event_definition.resource_path != "":
			active_event_paths.append(event_definition.resource_path)

	var pending_requests: Array[Dictionary] = []
	for queue_entry: Dictionary in _pending_story_event_requests:
		var request: StoryEventQueueRequest = queue_entry.get("request") as StoryEventQueueRequest
		if request == null:
			continue

		pending_requests.append({
			"request": _create_request_save_data(request),
			"has_time_advanced": bool(queue_entry.get("has_time_advanced", false)),
			"queued_time_block": int(queue_entry.get("queued_time_block", -1)),
		})

	return {
		"active_event_paths": active_event_paths,
		"pending_story_event_requests": pending_requests,
	}


func load_save_data(data: Dictionary) -> void:
	for event_id_variant: Variant in _event_overlays.keys():
		_remove_overlay(StringName(String(event_id_variant)))
	_active_events.clear()
	_pending_story_event_requests.clear()

	var stored_paths: Variant = data.get("active_event_paths", [])
	if stored_paths is Array:
		for path_variant: Variant in stored_paths as Array:
			var resource_path: String = String(path_variant)
			var event_definition: StoryEventDefinition = load(resource_path) as StoryEventDefinition
			if event_definition == null or _is_valid_definition(event_definition) == false:
				continue
			_active_events[event_definition.event_id] = event_definition
			_spawn_overlay(event_definition)

	var stored_requests: Variant = data.get("pending_story_event_requests", [])
	if stored_requests is Array:
		for entry_variant: Variant in stored_requests as Array:
			if entry_variant is not Dictionary:
				continue

			var entry: Dictionary = entry_variant as Dictionary
			var request_data: Variant = entry.get("request", {})
			if request_data is not Dictionary:
				continue

			var request: StoryEventQueueRequest = _restore_request_save_data(request_data as Dictionary)
			if request == null:
				continue

			_pending_story_event_requests.append({
				"request": request,
				"has_time_advanced": bool(entry.get("has_time_advanced", false)),
				"queued_time_block": int(entry.get("queued_time_block", -1)),
			})

	_refresh_all_npc_schedules()


func _is_valid_definition(event_definition: StoryEventDefinition) -> bool:
	if event_definition == null:
		push_warning("StoryEventManager received an empty event definition.")
		return false

	if event_definition.event_id == &"":
		push_warning("StoryEventManager received an event with no event_id.")
		return false

	return true


func _start_event_by_id(event_id: StringName) -> bool:
	var event_definition: StoryEventDefinition = _get_event_definition(event_id)
	if event_definition == null:
		push_warning("StoryEventManager could not find story event: %s" % String(event_id))
		return false

	return start_event(event_definition)


func _get_event_definition(event_id: StringName) -> StoryEventDefinition:
	if event_id == &"":
		return null

	if _event_definitions_by_id.has(event_id) == false:
		_rebuild_event_definition_cache()

	return _event_definitions_by_id.get(event_id) as StoryEventDefinition


func _rebuild_event_definition_cache() -> void:
	_event_definitions_by_id.clear()

	for search_path: String in story_event_search_paths:
		_scan_story_event_directory(search_path)


func _scan_story_event_directory(directory_path: String) -> void:
	var directory: DirAccess = DirAccess.open(directory_path)
	if directory == null:
		return

	directory.list_dir_begin()
	var file_name: String = directory.get_next()
	while file_name != "":
		if directory.current_is_dir():
			if file_name != "." and file_name != "..":
				_scan_story_event_directory("%s/%s" % [directory_path, file_name])
		elif file_name.get_extension().to_lower() == "tres":
			var resource_path: String = "%s/%s" % [directory_path, file_name]
			var event_definition: StoryEventDefinition = load(resource_path) as StoryEventDefinition
			if event_definition != null and event_definition.event_id != &"":
				_event_definitions_by_id[event_definition.event_id] = event_definition

		file_name = directory.get_next()

	directory.list_dir_end()


func _create_request_save_data(request: StoryEventQueueRequest) -> Dictionary:
	return {
		"story_event_id": String(request.story_event_id),
		"trigger_mode": int(request.trigger_mode),
		"required_time_block": String(request.required_time_block),
		"required_scene_path": request.required_scene_path,
		"required_location_id": String(request.required_location_id),
		"priority": request.priority,
		"consume_after_trigger": request.consume_after_trigger,
	}


func _restore_request_save_data(data: Dictionary) -> StoryEventQueueRequest:
	var request: StoryEventQueueRequest = StoryEventQueueRequest.new()
	request.story_event_id = StringName(String(data.get("story_event_id", "")))
	if request.story_event_id == &"":
		return null

	request.trigger_mode = int(data.get("trigger_mode", StoryEventQueueRequest.TriggerMode.IMMEDIATE))
	request.required_time_block = StringName(String(data.get("required_time_block", "")))
	request.required_scene_path = String(data.get("required_scene_path", ""))
	request.required_location_id = StringName(String(data.get("required_location_id", "")))
	request.priority = int(data.get("priority", 0))
	request.consume_after_trigger = bool(data.get("consume_after_trigger", true))
	return request


func _apply_flags(flag_names: Array[StringName], enabled: bool) -> void:
	var world_state: WorldState = _get_world_state()

	if world_state == null:
		push_warning("StoryEventManager could not find /root/World_State.")
		return

	for flag_name: StringName in flag_names:
		world_state.set_story_flag(flag_name, enabled)


func _on_time_block_changed(_new_time_block: int) -> void:
	process_queued_story_events()


func process_queued_story_events() -> void:
	if _pending_story_event_requests.is_empty():
		return

	var triggered_indexes: Array[int] = []

	for index: int in range(_pending_story_event_requests.size()):
		var queue_entry: Dictionary = _pending_story_event_requests[index]
		var request: StoryEventQueueRequest = queue_entry.get("request") as StoryEventQueueRequest
		if request == null:
			triggered_indexes.append(index)
			continue

		queue_entry["has_time_advanced"] = true
		print(
			"STORY EVENT QUEUE CHECK: %s at %s"
			% [String(request.story_event_id), String(_get_current_time_block_name())]
		)

		if _should_trigger_queued_request(request, queue_entry):
			if _start_event_by_id(request.story_event_id) and request.consume_after_trigger:
				triggered_indexes.append(index)

	for index_position: int in range(triggered_indexes.size() - 1, -1, -1):
		_pending_story_event_requests.remove_at(triggered_indexes[index_position])


func _should_trigger_queued_request(
	request: StoryEventQueueRequest,
	queue_entry: Dictionary
) -> bool:
	match request.trigger_mode:
		StoryEventQueueRequest.TriggerMode.NEXT_TIME_BLOCK:
			return _does_request_match_current_time_block(request)

		StoryEventQueueRequest.TriggerMode.NEXT_DAY:
			if bool(queue_entry.get("has_time_advanced", false)) == false:
				return false

			var queued_time_block: int = int(queue_entry.get("queued_time_block", -1))
			if queued_time_block == _get_current_time_block():
				return false

			return _does_request_match_current_time_block(request)

		_:
			return false


func _does_request_match_current_time_block(request: StoryEventQueueRequest) -> bool:
	if request.required_time_block == &"":
		return true

	var world_state: WorldState = _get_world_state()
	if world_state == null:
		return false

	return world_state.get_time_block_name() == request.required_time_block


func _spawn_overlay(event_definition: StoryEventDefinition) -> void:
	if event_definition.event_overlay_scene == null:
		return

	var event_id: StringName = event_definition.event_id

	if _event_overlays.has(event_id):
		var existing_overlay: Node = _event_overlays[event_id] as Node

		if is_instance_valid(existing_overlay):
			return

		_event_overlays.erase(event_id)

	var event_root: Node = get_tree().get_first_node_in_group("story_event_roots")

	if event_root == null:
		push_warning("StoryEventManager could not find a node in group 'story_event_roots'.")
		return

	var overlay: Node = event_definition.event_overlay_scene.instantiate()
	overlay.name = String(event_definition.event_id)
	event_root.add_child(overlay)
	_event_overlays[event_id] = overlay


func _remove_overlay(event_id: StringName) -> void:
	if _event_overlays.has(event_id) == false:
		return

	var overlay: Node = _event_overlays[event_id] as Node
	_event_overlays.erase(event_id)

	if is_instance_valid(overlay):
		if overlay.get_parent() != null:
			overlay.get_parent().remove_child(overlay)

		overlay.queue_free()


func _cleanup_invalid_overlay_references() -> void:
	var invalid_event_ids: Array[StringName] = []

	for event_id_variant: Variant in _event_overlays:
		var event_id: StringName = StringName(String(event_id_variant))
		var overlay: Node = _event_overlays[event_id] as Node

		if is_instance_valid(overlay) == false:
			invalid_event_ids.append(event_id)

	for event_id: StringName in invalid_event_ids:
		_event_overlays.erase(event_id)


func _refresh_all_npc_schedules() -> void:
	for npc_node: Node in get_tree().get_nodes_in_group("npcs"):
		var npc: NPCBase = npc_node as NPCBase

		if npc != null:
			npc.refresh_schedule()


func _get_world_state() -> WorldState:
	return get_node_or_null("/root/World_State") as WorldState


func _get_current_time_block() -> int:
	var world_state: WorldState = _get_world_state()
	if world_state == null:
		return -1

	return world_state.get_current_time_block()


func _get_current_time_block_name() -> StringName:
	var world_state: WorldState = _get_world_state()
	if world_state == null:
		return &"unknown"

	return world_state.get_time_block_name()
