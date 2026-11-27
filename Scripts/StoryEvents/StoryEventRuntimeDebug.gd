class_name StoryEventRuntimeDebug
extends Node

@export var enabled: bool = true
@export var print_debug: bool = true
@export var festival_day_event: StoryEventDefinition = null
@export var toggle_festival_key: Key = KEY_F1
@export var emergency_start_key: Key = KEY_F2
@export var emergency_start_timeline: StringName = &"StoreEmergencyStart"


func _unhandled_input(event: InputEvent) -> void:
	if enabled == false:
		return

	var key_event: InputEventKey = event as InputEventKey

	if key_event == null or key_event.pressed == false or key_event.echo:
		return

	match key_event.keycode:
		toggle_festival_key:
			_toggle_festival_day()
			get_viewport().set_input_as_handled()

		emergency_start_key:
			_start_emergency_timeline()
			get_viewport().set_input_as_handled()


func _toggle_festival_day() -> void:
	if festival_day_event == null:
		push_warning("StoryEventRuntimeDebug has no Festival Day event assigned.")
		return

	StoryEventManager.toggle_event(festival_day_event)

	if print_debug:
		var is_active: bool = StoryEventManager.is_event_active(festival_day_event.event_id)
		print("Festival Day active: %s" % str(is_active))


func _start_emergency_timeline() -> void:
	if emergency_start_timeline == &"":
		push_warning("StoryEventRuntimeDebug has no emergency start timeline assigned.")
		return

	Dialogic.start_timeline(String(emergency_start_timeline))
