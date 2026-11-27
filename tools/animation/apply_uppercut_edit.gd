extends "res://tools/animation/retarget_dodges.gd"
## Apply Blender's world-space arm correction without replacing any gameplay keys.
## Default validates/exports a candidate only. Add -- --apply --only-new to install.

const CLIP := "forward_uppercut_r"
const EDIT := "res://tools/animation/uppercut_edit/"
const ARM_BONES := ["mixamorig_RightArm", "mixamorig_RightForeArm", "mixamorig_RightHand"]

func pose(animation: Animation, time: float) -> void:
	for bone in skeleton.get_bone_count():
		skeleton.set_bone_pose_position(bone,animation.position_track_interpolate(bone*3,time))
		skeleton.set_bone_pose_rotation(bone,animation.rotation_track_interpolate(bone*3+1,time))
		skeleton.set_bone_pose_scale(bone,animation.scale_track_interpolate(bone*3+2,time))
	skeleton.force_update_all_bone_transforms()

func world(bone: int) -> Transform3D:
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone)

func without_arm_rotations(animation: Animation) -> String:
	var copy := animation.duplicate() as Animation
	for track in range(copy.get_track_count()-1,-1,-1):
		if copy.track_get_type(track) == Animation.TYPE_ROTATION_3D and String(copy.track_get_path(track).get_subname(0)) in ARM_BONES:
			copy.remove_track(track)
	return animation_fingerprint(copy)

func vector(values: Array) -> Vector3:
	return Vector3(values[0],values[1],values[2])

func run() -> void:
	var destination := "res://Assets/Anims/dodge_player.tres"
	var library := load(destination) as AnimationLibrary
	var original := load(EDIT + "original.tres") as Animation
	var current := library.get_animation(CLIP)
	var candidate := current.duplicate(true) as Animation
	var recipe: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(EDIT + "correction.json"))
	var input: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(EDIT + "input.json"))
	assert(animation_fingerprint(original) == input.fingerprint, "Original backup changed")
	assert(without_arm_rotations(original) == without_arm_rotations(current), "Non-arm animation changed since preparation; review before applying")
	model = extract_model()
	root.add_child(model)
	skeleton = model.get_node("main/Skeleton3D")
	var wrist := skeleton.find_bone(ARM_BONES[2])
	var max_error := 0.0
	var samples: Array = []
	var baked: Array = []
	for sample in recipe.samples:
		var time := float(sample.time)
		pose(original,time)
		var before_hand := world(wrist).origin
		assert(before_hand.distance_to(vector(sample.before_hand)) < 0.001, "Blender/Godot source mismatch t=%s Godot=%s Blender=%s" % [time,before_hand,vector(sample.before_hand)])
		var original_world: Dictionary = {}
		for name in ARM_BONES:
			original_world[name] = world(skeleton.find_bone(name)).basis.orthonormalized()
		for name in ARM_BONES:
			var bone := skeleton.find_bone(name)
			var rotation := skeleton.get_bone_pose_rotation(bone)
			if float(sample.weight) > 0.00000001:
				var values: Array = sample.rotations[name]
				var delta := Quaternion(values[0],values[1],values[2],values[3]).normalized()
				var desired: Basis = Basis(delta) * original_world[name]
				var parent_world := world(skeleton.get_bone_parent(bone)).basis.orthonormalized()
				rotation = (parent_world.inverse()*desired).orthonormalized().get_rotation_quaternion()
				skeleton.set_bone_pose_rotation(bone,rotation)
				skeleton.force_update_all_bone_transforms()
			var track := bone*3+1
			var key := candidate.track_find_key(track,time,Animation.FIND_MODE_APPROX)
			assert(key >= 0)
			candidate.track_set_key_value(track,key,rotation)
		pose(candidate,time)
		var after_hand := world(wrist).origin
		max_error = maxf(max_error,after_hand.distance_to(vector(sample.after_hand)))
		assert(max_error < 0.001, "Corrected Godot hand does not match Blender")
		assert(absf(before_hand.y-after_hand.y) < 0.001 and absf(before_hand.z-after_hand.z) < 0.001, "Upward/forward arc changed")
		samples.append({"time":time,"before_hand":[before_hand.x,before_hand.y,before_hand.z],"after_hand":[after_hand.x,after_hand.y,after_hand.z]})
		for name in ARM_BONES:
			var track := skeleton.find_bone(name)*3+1
			var before := original.rotation_track_interpolate(track,time)
			var after := candidate.rotation_track_interpolate(track,time)
			baked.append({"time":time,"bone":name,"original":[before.x,before.y,before.z,before.w],"corrected":[after.x,after.y,after.z,after.w]})
	assert(without_arm_rotations(candidate) == without_arm_rotations(current), "Unrelated animation tracks or events changed")
	validate_animation(candidate)
	candidate.set_meta("uppercut_central_edit", "tools/animation/uppercut_edit/correction.json")
	assert(ResourceSaver.save(candidate,EDIT + "corrected.tres") == OK)
	FileAccess.open(EDIT + "baked_arm_rotations.json",FileAccess.WRITE).store_string(JSON.stringify({"clip":CLIP,"length":candidate.length,"keys":baked},"\t"))
	FileAccess.open(EDIT + "validation.json",FileAccess.WRITE).store_string(JSON.stringify({"max_blender_godot_error_m":max_error,"unchanged_non_arm_tracks":true,"original_fingerprint":input.fingerprint,"corrected_fingerprint":animation_fingerprint(candidate),"samples":samples},"\t"))
	var compare := AnimationLibrary.new()
	compare.add_animation("original",original)
	compare.add_animation("central",candidate)
	save_preview(compare,"uppercut","res://.godot/uppercut_comparison.tscn","res://.godot/uppercut_comparison.glb","central")
	model.free()
	print("UPPERCUT_CANDIDATE_OK max_pose_error_m=",max_error)
	if "--apply" not in OS.get_cmdline_user_args():
		quit()
		return
	assert("--only-new" in OS.get_cmdline_user_args())
	assert(ResourceSaver.save(library,"res://.godot/dodge_before_uppercut_edit.tres") == OK)
	var before: Dictionary = {}
	for name in library.get_animation_list():
		before[name] = animation_fingerprint(library.get_animation(name))
	library.remove_animation(CLIP)
	library.add_animation(CLIP,candidate)
	assert(ResourceSaver.save(library,destination) == OK)
	var reload := ResourceLoader.load(destination,"AnimationLibrary",ResourceLoader.CACHE_MODE_IGNORE) as AnimationLibrary
	for name in before:
		assert(animation_fingerprint(reload.get_animation(name)) == (animation_fingerprint(candidate) if name == CLIP else before[name]), "Saved animation changed: "+name)
	print("UPPERCUT_INSTALLED_OK preserved_other_clips=",before.size()-1)
	super.run()
