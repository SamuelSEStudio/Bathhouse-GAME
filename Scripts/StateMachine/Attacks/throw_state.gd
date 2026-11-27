extends State
## The controller owns the shared clock. Both actors remain in their state machines.

var controller: Node
var move: Resource
var is_victim: bool = false

func enter(_payload: Variant = null) -> void:
	if not is_victim:
		controller.begin(move)

func process_physics(delta: float) -> State:
	controller.tick(delta, is_victim)
	return null

func process_input(event: InputEvent) -> State:
	if is_victim and event.is_action_pressed("Throw") and not event.is_echo():
		controller.request_break()
	return null

func exit() -> void:
	controller.state_exited()
