class_name StoryEventRoot
extends Node3D


func _enter_tree() -> void:
	add_to_group("story_event_roots")


func _ready() -> void:
	StoryEventManager.refresh_event_overlays.call_deferred()
