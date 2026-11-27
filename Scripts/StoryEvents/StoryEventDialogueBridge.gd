class_name StoryEventDialogueBridge
extends Node

const ACTION_KEY: StringName = &"story_event_action"
const EVENT_ID_KEY: StringName = &"event_id"

@export var event_definitions: Array[StoryEventDefinition] = []
@export var print_debug: bool = true

var _definitions_by_id: Dictionary = {}


func _ready() -> void:
	_build_definition_lookup()

	if Dialogic.signal_event.is_connected(_on_dialogic_signal_event) == false:
		Dialogic.signal_event.connect(_on_dialogic_signal_event)


func _exit_tree() -> void:
	if Dialogic.signal_event.is_connected(_on_dialogic_signal_event):
		Dialogic.signal_event.disconnect(_on_dialogic_signal_event)


func _build_definition_lookup() -> void:
	_definitions_by_id.clear()

	for event_definition: StoryEventDefinition in event_definitions:
		if event_definition == null:
			continue

		if event_definition.event_id == &"":
			push_warning("StoryEventDialogueBridge ignored an event definition with no event_id.")
			continue

		if _definitions_by_id.has(event_definition.event_id):
			push_warning(
				"StoryEventDialogueBridge has a duplicate event_id: %s"
				% String(event_definition.event_id)
			)
			continue

		_definitions_by_id[event_definition.event_id] = event_definition


func _on_dialogic_signal_event(argument: Variant) -> void:
	if argument is not Dictionary:
		return

	var command: Dictionary = argument as Dictionary
	var has_action: bool = command.has(ACTION_KEY)
	var has_event_id: bool = command.has(EVENT_ID_KEY)

	if has_action == false and has_event_id == false:
		return

	if has_action == false:
		push_warning("Story event Dialogic command is missing story_event_action.")
		return

	if has_event_id == false:
		push_warning("Story event Dialogic command is missing event_id.")
		return

	var action: StringName = StringName(String(command[ACTION_KEY]).strip_edges().to_lower())
	var event_id: StringName = StringName(String(command[EVENT_ID_KEY]).strip_edges())

	if event_id == &"":
		push_warning("Story event Dialogic command has an empty event_id.")
		return

	var event_definition: StoryEventDefinition = _get_event_definition(event_id)

	if event_definition == null:
		push_warning("Story event Dialogic command used an unknown event_id: %s" % String(event_id))
		return

	var succeeded: bool = false

	match action:
		&"start":
			succeeded = StoryEventManager.start_event(event_definition)
		&"end":
			succeeded = StoryEventManager.end_event(event_id)
		&"toggle":
			succeeded = StoryEventManager.toggle_event(event_definition)
		_:
			push_warning("Story event Dialogic command used an unknown action: %s" % String(action))
			return

	if print_debug:
		print(
			"Dialogic story event command: %s %s (changed: %s)"
			% [String(action), String(event_id), str(succeeded)]
		)


func _get_event_definition(event_id: StringName) -> StoryEventDefinition:
	if _definitions_by_id.has(event_id) == false:
		return null

	return _definitions_by_id[event_id] as StoryEventDefinition
