class_name CinematicInteractable
extends InteractableObject

signal cinematic_started(player: Player)
signal cinematic_finished(player: Player)

@export_group("Player Alignment")
@export var align_player_to_marker: bool = false
@export_node_path("Marker3D") var player_marker_path: NodePath = ^"PlayerMarker"

@export_group("Camera")
@export var use_interaction_camera: bool = false
@export_node_path("Camera3D") var interaction_camera_path: NodePath = ^"InteractionCamera"

@export_group("Animation")
@export_node_path("AnimationPlayer") var object_animation_player_path: NodePath = ^"AnimationPlayer"
@export var object_animation: StringName = &""
@export var player_animation: StringName = &""
@export var finish_delay_override: float = -1.0

@export_group("Audio")
@export_node_path("AudioStreamPlayer3D") var audio_player_path: NodePath = ^"InteractionAudio"

var _active_player: Player = null
var _is_interacting: bool = false
var _owns_input_lock: bool = false
var _used_interaction_camera: bool = false


func can_interact(player: Player) -> bool:
	if _is_interacting:
		return false

	return super.can_interact(player)


func _perform_interaction(player: Player) -> bool:
	if _is_interacting:
		return false

	_is_interacting = true
	_active_player = player
	call_deferred("_run_interaction", player)
	return true


func _run_interaction(player: Player) -> void:
	if is_instance_valid(player) == false or player != _active_player:
		_reset_interaction_state()
		return

	if player.first_person:
		player.exit_inspect_mode()

	player.velocity = Vector3.ZERO
	player.lock_input()
	_owns_input_lock = true

	_align_player(player)
	_used_interaction_camera = _activate_interaction_camera()
	cinematic_started.emit(player)

	var object_player: AnimationPlayer = _play_object_animation()
	var player_animation_player: AnimationPlayer = _play_player_animation(player)
	_play_interaction_audio()

	await _wait_for_completion(object_player, player_animation_player)
	_finish_interaction()


func _align_player(player: Player) -> void:
	if align_player_to_marker == false:
		return

	var marker: Marker3D = get_node_or_null(player_marker_path) as Marker3D

	if marker == null:
		push_warning("%s has an invalid player marker path: %s" % [name, player_marker_path])
		return

	player.global_position = marker.global_position

	var player_rotation: Vector3 = player.global_rotation
	player_rotation.y = marker.global_rotation.y
	player.global_rotation = player_rotation
	player.camera_angle.x = rad_to_deg(player.rotation.y)


func _activate_interaction_camera() -> bool:
	if use_interaction_camera == false:
		return false

	var interaction_camera: Camera3D = get_node_or_null(interaction_camera_path) as Camera3D

	if interaction_camera == null:
		push_warning("%s has an invalid interaction camera path: %s" % [name, interaction_camera_path])
		return false

	interaction_camera.make_current()
	return true


func _play_object_animation() -> AnimationPlayer:
	if object_animation == &"":
		return null

	var animation_player: AnimationPlayer = get_node_or_null(
		object_animation_player_path
	) as AnimationPlayer

	if animation_player == null:
		push_warning(
			"%s has an invalid object AnimationPlayer path: %s"
			% [name, object_animation_player_path]
		)
		return null

	if animation_player.has_animation(object_animation) == false:
		push_warning("%s has no object animation named: %s" % [name, object_animation])
		return null

	animation_player.play(object_animation)
	return animation_player


func _play_player_animation(player: Player) -> AnimationPlayer:
	if player_animation == &"":
		return null

	var animation_player: AnimationPlayer = player.animation_player

	if animation_player == null:
		push_warning("%s could not find the player's AnimationPlayer." % name)
		return null

	if animation_player.has_animation(player_animation) == false:
		push_warning("Player has no interaction animation named: %s" % player_animation)
		return null

	animation_player.play(player_animation)
	return animation_player


func _play_interaction_audio() -> void:
	if String(audio_player_path) == "":
		return

	var audio_player: AudioStreamPlayer3D = get_node_or_null(
		audio_player_path
	) as AudioStreamPlayer3D

	if audio_player == null:
		push_warning("%s has an invalid audio player path: %s" % [name, audio_player_path])
		return

	if audio_player.stream != null:
		audio_player.play()


func _wait_for_completion(
	object_player: AnimationPlayer,
	player_animation_player: AnimationPlayer
) -> void:
	if finish_delay_override >= 0.0:
		if finish_delay_override > 0.0:
			await get_tree().create_timer(finish_delay_override).timeout
		else:
			await get_tree().process_frame
		return

	if _can_wait_for_animation(object_player, object_animation):
		await _wait_for_animation(object_player, object_animation)
		return

	if _can_wait_for_animation(player_animation_player, player_animation):
		await _wait_for_animation(player_animation_player, player_animation)
		return

	await get_tree().process_frame


func _can_wait_for_animation(
	animation_player: AnimationPlayer,
	animation_name: StringName
) -> bool:
	if animation_player == null or animation_name == &"":
		return false

	if animation_player.has_animation(animation_name) == false:
		return false

	var animation: Animation = animation_player.get_animation(animation_name)

	if animation == null:
		return false

	if animation.loop_mode != Animation.LOOP_NONE:
		push_warning(
			"%s animation '%s' loops; assign finish_delay_override to control interaction length."
			% [name, animation_name]
		)
		return false

	return true


func _wait_for_animation(
	animation_player: AnimationPlayer,
	animation_name: StringName
) -> void:
	while is_instance_valid(animation_player) and animation_player.is_playing():
		var finished_animation: StringName = await animation_player.animation_finished

		if finished_animation == animation_name:
			return


func _finish_interaction(emit_finished: bool = true) -> void:
	var player: Player = _active_player

	if is_instance_valid(player):
		if _used_interaction_camera:
			player.set_default_cam()

		if _owns_input_lock:
			player.unlock_input()

	_reset_interaction_state()

	if emit_finished and is_instance_valid(player):
		cinematic_finished.emit(player)


func _reset_interaction_state() -> void:
	_active_player = null
	_is_interacting = false
	_owns_input_lock = false
	_used_interaction_camera = false


func _exit_tree() -> void:
	if _is_interacting:
		_finish_interaction(false)
