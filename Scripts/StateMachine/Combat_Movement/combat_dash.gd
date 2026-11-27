extends State
## A grounded burst. Attack commands retain their directional history and can cancel it.
@export var idle_state: State
@export var fall_state: State
@export var combo_ref: ComboInput
@export_group("Dash")
@export_enum("Backward:-1", "Forward:1") var direction_sign: int = 1
@export_range(0.0, 4.0, 0.05, "suffix:m") var distance: float = 1.2
@export_range(0.05, 0.6, 0.01, "suffix:s") var duration: float = 0.18
var _elapsed: float = 0.0
var _direction: Vector3 = Vector3.ZERO

func enter(_payload: Variant = null) -> void:
	_elapsed = 0.0
	_direction = combo_ref._lane_axis() * direction_sign
	_direction.y = 0.0
	_direction = _direction.normalized()
	player.velocity.x = 0.0
	player.velocity.z = 0.0
	player.animation_player.play(animation_name, 0.06)

func process_input(event: InputEvent) -> State:
	if event.is_action_pressed("Punch"):
		combo_ref.push_punch()
		return combo_ref.resolve_attack(&"P")
	if event.is_action_pressed("Kick"):
		combo_ref.push_kick()
		return combo_ref.resolve_attack(&"K")
	return null

func process_physics(delta: float) -> State:
	if delta <= 0.0:
		return null
	var length := maxf(duration, 0.05)
	var from := clampf(_elapsed / length, 0.0, 1.0)
	_elapsed += delta
	var to := clampf(_elapsed / length, 0.0, 1.0)
	# Integrate an ease-out curve so distance is independent of physics tick rate.
	var travelled := distance * ((2.0 * to - to * to) - (2.0 * from - from * from))
	player.velocity.x = _direction.x * travelled / delta
	player.velocity.z = _direction.z * travelled / delta
	player.velocity += player.get_gravity() * delta
	player.move_and_slide()
	var p := player as Player
	if p != null:
		p.update_facing_to_combat_target()
	if not player.is_on_floor():
		return fall_state
	if _elapsed >= length:
		return idle_state
	return null

func exit() -> void:
	player.velocity.x = 0.0
	player.velocity.z = 0.0