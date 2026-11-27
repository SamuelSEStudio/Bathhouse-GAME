extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene := load("res://Scenes/Player/player.tscn") as PackedScene
	var actor := scene.instantiate()
	var model: Node3D = actor.get_node("Visuals/bluebot-root")
	model.get_parent().remove_child(model)
	actor.free()
	root.add_child(model)
	model.transform = Transform3D.IDENTITY
	var animator: AnimationPlayer = model.get_node("AnimationPlayer")
	var throws := AnimationLibrary.new()
	for key in animator.get_animation_list():
		if String(key).begins_with("dodge/w"):
			throws.add_animation(String(key).trim_prefix("dodge/"), animator.get_animation(key))
	for library in animator.get_animation_library_list():
		animator.remove_animation_library(library)
	animator.add_animation_library("dodge", throws)
	var skeleton: Skeleton3D = model.get_node("main/Skeleton3D")
	for clip in ["w09_knee_strike", "w09_strike_and_lift_drop", "w12_hip_throw", "w12_slammed_face_down"]:
		var key: String = "dodge/" + clip
		var animation := animator.get_animation(key)
		print("CLIP ", clip, " LENGTH ", animation.length)
		animator.play(key, 0.0)
		animator.advance(0.0)
		animator.pause()
		for t in [0.0, 0.3, 0.6, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5, 4.0, 4.5, 5.0, animation.length]:
			if t > animation.length:
				continue
			animator.seek(t, true)
			skeleton.force_update_all_bone_transforms()
			var poses: Dictionary = {}
			for bone in ["Hips", "Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot"]:
				poses[bone] = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("mixamorig_" + bone)).origin
			print(t, " ", poses)
	model.free()
	quit()
