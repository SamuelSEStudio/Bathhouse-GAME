class_name StoryEventDefinition
extends Resource

@export_group("Event Identity")
@export var event_id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""

@export_group("Start Changes")
@export var flags_to_set_on_start: Array[StringName] = []
@export var flags_to_clear_on_start: Array[StringName] = []

@export_group("End Changes")
@export var flags_to_set_on_end: Array[StringName] = []
@export var flags_to_clear_on_end: Array[StringName] = []

@export_group("World Overlay")
@export var event_overlay_scene: PackedScene = null
@export var remove_overlay_on_end: bool = true
