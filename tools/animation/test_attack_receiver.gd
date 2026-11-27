extends Node
var receiver: SceneTree

func record_hit(time: float) -> void:
	receiver.record_hit(time)
