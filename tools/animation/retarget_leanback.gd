extends SceneTree
## Offline bake for the supplied Character Creator clip onto the existing player.
## Run with Godot --headless --path . --script tools/animation/retarget_leanback.gd
## No source model, player rest, skin, or existing animation is changed.

const SOURCE := "res://Assets/Anims/leanbacktest.glb"
const TARGET := "res://Scenes/Player/player.tscn"
const OUTPUT := "res://Assets/Anims/leanback_player.tres"
const FPS := 30.0
var mapping := {
	"Hips": "CC_Base_Pelvis", "Spine": "CC_Base_Waist",
	"Spine1": "CC_Base_Spine01", "Spine2": "CC_Base_Spine02",
	"Neck": "CC_Base_NeckTwist01", "Head": "CC_Base_Head",
}
var aiming := {
	"Hips": "Spine", "Spine": "Spine1", "Spine1": "Spine2",
	"Spine2": "Neck", "Neck": "Head",
}
var source_nodes: Dictionary = {}
var source_bones: Dictionary = {}
var source_rest: Dictionary = {}
var target_rest: Dictionary = {}
var corrections: Dictionary = {}
var skeleton: Skeleton3D
var model: Node3D

func _initialize() -> void:
	call_deferred("run")

func bake_clip(source_path: String, source_match: String, clip_name: String, yaw_degrees: float = 0.0) -> Dictionary:
	source_nodes.clear()
	source_bones.clear()
	source_rest.clear()
	target_rest.clear()
	corrections.clear()
	for side in ["Left", "Right"]:
		var prefix: String = "CC_Base_" + side.left(1) + "_"
		for pair in [["Shoulder", "Clavicle"], ["Arm", "Upperarm"], ["ForeArm", "Forearm"], ["Hand", "Hand"], ["UpLeg", "Thigh"], ["Leg", "Calf"], ["Foot", "Foot"], ["ToeBase", "ToeBase"]]:
			mapping[side + pair[0]] = prefix + pair[1]
		for chain in [["Shoulder", "Arm", "ForeArm", "Hand", "HandMiddle1"], ["UpLeg", "Leg", "Foot", "ToeBase"]]:
			for i in chain.size() - 1:
				aiming[side + chain[i]] = side + chain[i + 1]
		for pair in [["Thumb", "Thumb"], ["Index", "Index"], ["Middle", "Mid"], ["Ring", "Ring"], ["Pinky", "Pinky"]]:
			for digit in range(1, 4):
				var key: String = side + "Hand" + pair[0] + str(digit)
				mapping[key] = prefix + pair[1] + str(digit)
				if digit < 3:
					aiming[key] = side + "Hand" + pair[0] + str(digit + 1)
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	assert(document.append_from_file(source_path, state) == OK)
	var source := document.generate_scene(state)
	root.add_child(source)
	var source_player := source.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var source_key: StringName = &""
	for candidate in source_player.get_animation_list():
		if source_match.is_empty() or String(candidate).ends_with(source_match):
			assert(source_key == &"", "Ambiguous source animation: " + source_match)
			source_key = candidate
	assert(source_key != &"", "Source animation not found: " + source_match)
	var source_animation := source_player.get_animation(source_key)
	# Use glTF channel node indices, not imported names: Godot adds suffixes to
	# duplicate names when a file contains two copies of the same armature.
	var gltf: Dictionary = state.get_json()
	for original_animation in gltf.animations:
		if not String(original_animation.name).ends_with(source_match):
			continue
		for channel in original_animation.channels:
			var index := int(channel.target.node)
			var original_name: String = gltf.nodes[index].name
			var node := state.get_scene_node(index)
			assert(node is Node3D)
			assert(not source_nodes.has(original_name) or source_nodes[original_name] == node, "Ambiguous animated bone")
			source_nodes[original_name] = node
			if node is Skeleton3D:
				var bone_index: int = node.find_bone(original_name)
				assert(bone_index >= 0, "Missing imported source bone: " + original_name)
				source_bones[original_name] = bone_index
	assert(source_nodes.has("CC_Base_Pelvis"), "No animated Character Creator pelvis found")
	var rig_root: Node = source_nodes["CC_Base_Pelvis"]
	while rig_root.get_parent() != source:
		rig_root = rig_root.get_parent()
	# Remove a rig's layout offset (e.g. two armatures placed side by side in Blender).
	var source_origin: Vector3 = rig_root.global_position
	model = extract_model()
	root.add_child(model)
	skeleton = model.get_node("main/Skeleton3D")
	skeleton.reset_bone_poses()
	for key in mapping:
		assert(source_nodes.has(mapping[key]), "Missing source bone: " + mapping[key])
		var index := skeleton.find_bone("mixamorig_" + key)
		assert(index >= 0, "Missing target bone: " + key)
		var source_transform := get_source_transform(key, true)
		source_transform.origin -= source_origin
		source_rest[key] = source_transform
		target_rest[key] = skeleton.global_transform * skeleton.get_bone_global_rest(index)
	for key in mapping:
		var s: Transform3D = source_rest[key]
		var t: Transform3D = target_rest[key]
		var source_frame := s.basis.orthonormalized()
		var target_frame := t.basis.orthonormalized()
		if aiming.has(key):
			var next: String = aiming[key]
			var reference := Vector3.FORWARD
			if "Foot" in key:
				reference = Vector3.UP
			source_frame = direction_frame(source_rest[next].origin - s.origin, reference)
			target_frame = direction_frame(target_rest[next].origin - t.origin, reference)
		elif key == "Head":
			source_frame = direction_frame(s.origin - source_rest.Neck.origin, Vector3.FORWARD)
			target_frame = direction_frame(t.origin - target_rest.Neck.origin, Vector3.FORWARD)
		else:
			# Terminal finger/toe bones inherit the rest alignment of the parent.
			var bone := skeleton.find_bone("mixamorig_" + key)
			var parent_key := String(skeleton.get_bone_name(skeleton.get_bone_parent(bone))).trim_prefix("mixamorig_")
			if aiming.has(parent_key):
				var reference := Vector3.UP if "Toe" in key else Vector3.FORWARD
				source_frame = direction_frame(s.origin - source_rest[parent_key].origin, reference)
				target_frame = direction_frame(t.origin - target_rest[parent_key].origin, reference)
		corrections[key] = s.basis.orthonormalized().inverse() * source_frame * target_frame.inverse() * t.basis.orthonormalized()
	var source_height: float = source_rest.Hips.origin.y - minf(source_rest.LeftFoot.origin.y, source_rest.RightFoot.origin.y)
	var target_height: float = target_rest.Hips.origin.y - minf(target_rest.LeftFoot.origin.y, target_rest.RightFoot.origin.y)
	var ratio := target_height / source_height
	print("RIG_SCALE ", clip_name, " source_height=", source_height, " target_height=", target_height, " ratio=", ratio)
	assert(is_finite(ratio) and ratio > 0.5 and ratio < 2.0, "Unexpected rig scale")
	var animation := Animation.new()
	animation.resource_name = clip_name
	animation.length = source_animation.length
	animation.loop_mode = Animation.LOOP_NONE
	var rotation_tracks: Array[int] = []
	var position_tracks: Array[int] = []
	for bone in skeleton.get_bone_count():
		var path := NodePath("main/Skeleton3D:" + String(skeleton.get_bone_name(bone)))
		var rest := skeleton.get_bone_rest(bone)
		var pos := animation.add_track(Animation.TYPE_POSITION_3D)
		animation.track_set_path(pos, path)
		position_tracks.append(pos)
		if bone != 0:
			animation.position_track_insert_key(pos, 0, rest.origin)
		var rot := animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(rot, path)
		rotation_tracks.append(rot)
		var scale_track := animation.add_track(Animation.TYPE_SCALE_3D)
		animation.track_set_path(scale_track, path)
		animation.scale_track_insert_key(scale_track, 0, rest.basis.get_scale())
	var samples: Array = []
	var max_lean := 0.0
	source_player.play(source_key)
	for frame in range(int(ceil(animation.length * FPS)) + 1):
		var time := minf(frame / FPS, animation.length)
		source_player.seek(time, true)
		var desired: Array[Basis] = []
		for bone in skeleton.get_bone_count():
			var key := String(skeleton.get_bone_name(bone)).trim_prefix("mixamorig_")
			var parent := skeleton.get_bone_parent(bone)
			var parent_basis := skeleton.global_basis.orthonormalized() if parent < 0 else desired[parent]
			var basis: Basis
			if mapping.has(key):
				basis = (get_source_transform(key).basis.orthonormalized() * corrections[key]).orthonormalized()
			else:
				basis = parent_basis * skeleton.get_bone_rest(bone).basis.orthonormalized()
			desired.append(basis)
			var rotation := (parent_basis.inverse() * basis).get_rotation_quaternion().normalized()
			assert(rotation.is_finite())
			animation.rotation_track_insert_key(rotation_tracks[bone], time, rotation)
			skeleton.set_bone_pose_rotation(bone, rotation)
		var source_hip: Vector3 = get_source_transform("Hips").origin - source_origin
		var hip: Vector3 = target_rest.Hips.origin + (source_hip - source_rest.Hips.origin) * ratio
		skeleton.set_bone_pose_position(0, skeleton.global_transform.affine_inverse() * hip)
		# Match the source's lowest foot height, retaining the target limb lengths.
		var source_floor := INF
		var target_floor := INF
		for foot in ["LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase"]:
			source_floor = minf(source_floor, get_source_transform(foot).origin.y - source_origin.y - source_rest[foot].origin.y)
			var target_pos := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("mixamorig_" + foot)).origin
			target_floor = minf(target_floor, target_pos.y - target_rest[foot].origin.y)
		hip.y += source_floor * ratio - target_floor
		var local_hip := skeleton.global_transform.affine_inverse() * hip
		assert(local_hip.is_finite())
		animation.position_track_insert_key(position_tracks[0], time, local_hip)
		skeleton.set_bone_pose_position(0, local_hip)
		var head := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("mixamorig_Head")).origin
		max_lean = maxf(max_lean, absf(head.z - hip.z))
		if frame % 5 == 0:
			samples.append({"time": time, "hip": [hip.x, hip.y, hip.z], "head": [head.x, head.y, head.z]})
	var report := {"source": source_path, "source_sha256": FileAccess.get_sha256(source_path), "source_animation": source_key, "source_rig": String(rig_root.name), "target": TARGET, "clip": clip_name, "duration": animation.length, "fps": FPS, "mapped_bones": mapping.size(), "target_bones": skeleton.get_bone_count(), "tracks": animation.get_track_count(), "height_ratio": ratio, "max_head_hip_depth_m": max_lean, "bone_map": mapping.duplicate(), "samples": samples}
	apply_facing_yaw(animation, yaw_degrees)
	rotate_report_samples(report, yaw_degrees)
	source.free()
	return {"animation": animation, "report": report}

func apply_facing_yaw(animation: Animation, yaw_degrees: float) -> void:
	var previous := float(animation.get_meta("retarget_yaw_degrees", 0.0))
	var delta := yaw_degrees - previous
	if is_zero_approx(delta):
		return
	# The imported skeleton is rotated/scaled: world UP is not its local Y.
	var local_up := (skeleton.global_basis.inverse() * Vector3.UP).normalized()
	var rotation := Quaternion(local_up, deg_to_rad(delta))
	var root_path := NodePath("main/Skeleton3D:" + String(skeleton.get_bone_name(0)))
	assert(skeleton.get_bone_parent(0) == -1)
	for track in animation.get_track_count():
		if animation.track_get_path(track) != root_path:
			continue
		for key in animation.track_get_key_count(track):
			if animation.track_get_type(track) == Animation.TYPE_ROTATION_3D:
				animation.track_set_key_value(track, key, (rotation * animation.track_get_key_value(track, key)).normalized())
			elif animation.track_get_type(track) == Animation.TYPE_POSITION_3D:
				animation.track_set_key_value(track, key, rotation * animation.track_get_key_value(track, key))
	animation.set_meta("retarget_yaw_degrees", yaw_degrees)

func rotate_report_samples(report: Dictionary, delta_degrees: float) -> void:
	if is_zero_approx(delta_degrees):
		return
	var rotation := Basis(Vector3.UP, deg_to_rad(delta_degrees))
	var max_depth := 0.0
	for sample in report.samples:
		for key in ["hip", "head"]:
			var values: Array = sample[key]
			var point := skeleton.global_position + rotation * (Vector3(values[0], values[1], values[2]) - skeleton.global_position)
			sample[key] = [point.x, point.y, point.z]
		max_depth = maxf(max_depth, absf(sample.head[2] - sample.hip[2]))
	report["yaw_degrees"] = float(report.get("yaw_degrees", 0.0)) + delta_degrees
	report["max_head_hip_depth_m"] = max_depth

func validate_animation(animation: Animation) -> void:
	# Existing clips may now contain user-authored hit events. Validate a pose-only copy.
	animation = animation.duplicate()
	for track in range(animation.get_track_count() - 1, -1, -1):
		if animation.track_get_type(track) not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			animation.remove_track(track)
	for track in animation.get_track_count():
		assert(skeleton.find_bone(animation.track_get_path(track).get_subname(0)) >= 0)
	var library := AnimationLibrary.new()
	library.add_animation("test", animation)
	var player := AnimationPlayer.new()
	model.add_child(player)
	player.add_animation_library("", library)
	# Verify the saved resource actually drives the reconstructed player skeleton.
	player.play("test")
	for time in [0.0, 0.5, 1.0, animation.length]:
		player.seek(time, true)
		for bone in skeleton.get_bone_count():
			var expected := animation.rotation_track_interpolate(bone * 3 + 1, time)
			assert(absf(expected.dot(skeleton.get_bone_pose_rotation(bone))) > 0.9999)
		assert(skeleton.get_bone_pose_position(0).distance_to(animation.position_track_interpolate(0, time)) < 0.001)
	player.stop()
	player.free()
	skeleton.reset_bone_poses()

func save_preview(library: AnimationLibrary, library_name: String, scene_path: String, glb_path: String, autoplay_clip: String) -> void:
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	player.autoplay = library_name + "/" + autoplay_clip
	model.add_child(player)
	player.add_animation_library(library_name, library)
	skeleton.reset_bone_poses()
	var document := GLTFDocument.new()
	var export_state := GLTFState.new()
	# The standalone pose preview has no gameplay hitboxes.
	var export_library := library.duplicate(true) as AnimationLibrary
	for key in export_library.get_animation_list():
		var animation := export_library.get_animation(key)
		for track in range(animation.get_track_count() - 1, -1, -1):
			if animation.track_get_type(track) == Animation.TYPE_METHOD:
				animation.remove_track(track)
	player.remove_animation_library(library_name)
	player.add_animation_library(library_name, export_library)
	assert(document.append_from_scene(model, export_state) == OK)
	assert(document.write_to_filesystem(export_state, glb_path) == OK)
	player.remove_animation_library(library_name)
	player.add_animation_library(library_name, library)
	add_preview_stage()
	set_owners(model, model)
	var preview := PackedScene.new()
	assert(preview.pack(model) == OK)
	assert(ResourceSaver.save(preview, scene_path) == OK)

func run() -> void:
	var result := bake_clip(SOURCE, "leaning-backward-dodge", "lean_back")
	var library := AnimationLibrary.new()
	assert(library.add_animation("lean_back", result.animation) == OK)
	assert(ResourceSaver.save(library, OUTPUT) == OK)
	var reload := ResourceLoader.load(OUTPUT, "AnimationLibrary", ResourceLoader.CACHE_MODE_IGNORE) as AnimationLibrary
	assert(reload != null and reload.has_animation("lean_back"))
	validate_animation(reload.get_animation("lean_back"))
	save_preview(reload, "leanback", "res://Scenes/Player/leanback_preview.tscn", "res://.godot/leanback_preview.glb", "lean_back")
	result.report["output"] = OUTPUT
	var file := FileAccess.open("res://docs/leanback_retarget_report.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(result.report, "\t"))
	file.close()
	print("RETARGET_OK ", result.report.clip)
	model.free()
	quit()

func direction_frame(direction: Vector3, reference: Vector3) -> Basis:
	var y := direction.normalized()
	var z := reference - y * y.dot(reference)
	if z.length_squared() < 0.001:
		z = Vector3.RIGHT - y * y.dot(Vector3.RIGHT)
	z = z.normalized()
	var x := y.cross(z).normalized()
	return Basis(x, y, x.cross(y)).orthonormalized()

func get_source_transform(key: String, rest: bool = false) -> Transform3D:
	var original_name: String = mapping[key]
	var node: Node3D = source_nodes[original_name]
	if node is Skeleton3D:
		var index: int = source_bones[original_name]
		var pose: Transform3D = node.get_bone_global_rest(index) if rest else node.get_bone_global_pose(index)
		return node.global_transform * pose
	return node.global_transform

func extract_model() -> Node3D:
	var packed := load(TARGET) as PackedScene
	var state := packed.get_state()
	var result := Node3D.new()
	result.name = "LeanbackPreview"
	var nodes := {".": result}
	var prefix := "Visuals/bluebot-root/"
	for i in state.get_node_count():
		var full := String(state.get_node_path(i)).trim_prefix("./")
		if not full.begins_with(prefix):
			continue
		var type := state.get_node_type(i)
		if type not in [&"Node3D", &"Skeleton3D", &"MeshInstance3D"]:
			continue
		var path := full.trim_prefix(prefix)
		var parent_path := path.get_base_dir()
		if parent_path.is_empty():
			parent_path = "."
		if not nodes.has(parent_path):
			continue
		var node := ClassDB.instantiate(type) as Node3D
		node.name = state.get_node_name(i)
		nodes[parent_path].add_child(node)
		nodes[path] = node
		if node is Skeleton3D:
			for p in state.get_node_property_count(i):
				var prop := String(state.get_node_property_name(i, p))
				if prop.begins_with("bones/") and prop.ends_with("/name"):
					node.add_bone(state.get_node_property_value(i, p))
		for p in state.get_node_property_count(i):
			var prop := String(state.get_node_property_name(i, p))
			if prop not in ["script", "unique_name_in_owner"]:
				node.set(prop, state.get_node_property_value(i, p))
	return result

func set_owners(node: Node, owner_node: Node) -> void:
	for child in node.get_children():
		child.owner = owner_node
		set_owners(child, owner_node)

func add_preview_stage() -> void:
	var camera := Camera3D.new()
	camera.name = "PreviewCamera"
	model.add_child(camera)
	camera.position = Vector3(3.2, 2.3, 4.5)
	camera.look_at(Vector3(0, 0.95, 0))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.5
	camera.current = true
	var light := DirectionalLight3D.new()
	light.name = "PreviewLight"
	light.rotation_degrees = Vector3(-45, -30, 0)
	light.light_energy = 1.2
	model.add_child(light)
	var environment := WorldEnvironment.new()
	environment.name = "PreviewEnvironment"
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.08, 0.10, 0.14)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.7, 0.8, 1.0)
	environment.environment.ambient_light_energy = 0.6
	model.add_child(environment)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "PreviewFloor"
	var plane := PlaneMesh.new()
	plane.size = Vector2(20, 20)
	floor_mesh.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.12, 0.14, 0.18)
	floor_mesh.material_override = material
	model.add_child(floor_mesh)
