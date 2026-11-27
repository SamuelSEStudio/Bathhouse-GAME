class_name StoryEventQueueRequest
extends Resource

enum TriggerMode {
	IMMEDIATE,
	NEXT_TIME_BLOCK,
	NEXT_DAY,
	ON_SCENE_LOADED,
	ON_LOCATION_ENTERED,
	ON_NPC_INTERACT,
	MANUAL,
}

@export var story_event_id: StringName = &""
@export var trigger_mode: TriggerMode = TriggerMode.IMMEDIATE

@export var required_time_block: StringName = &""
@export var required_scene_path: String = ""
@export var required_location_id: StringName = &""

@export var priority: int = 0
@export var consume_after_trigger: bool = true
