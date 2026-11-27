extends Node
## Persistent enemy health labels driven by resolved combatant health.

const SETTING: StringName = &"combat_enemy_health_debug_enabled"
const HEAD_OFFSET: Vector3 = Vector3(0.0, 2.1, 0.0)

var enabled: bool = false
var _combatants: Dictionary = {}
var _labels: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	get_tree().node_added.connect(_on_node_added)
	set_enabled(bool(get_tree().get_meta(SETTING, false)))


func set_enabled(value: bool) -> void:
	enabled = value
	get_tree().set_meta(SETTING, value)
	set_process(value)
	if value:
		_collect_combatants.call_deferred(get_tree().root)
	else:
		_clear()


func _process(_delta: float) -> void:
	for combatant: Combatant in _combatants.values():
		_update_position(combatant)


func _on_node_added(node: Node) -> void:
	if enabled and node is Combatant:
		_register.call_deferred(node)


func _collect_combatants(node: Node) -> void:
	if not enabled or not is_instance_valid(node):
		return
	_register(node)
	for child: Node in node.get_children():
		_collect_combatants(child)


func _register(node: Node) -> void:
	if not enabled or not is_instance_valid(node) or not node is Combatant:
		return
	var combatant: Combatant = node as Combatant
	if combatant.if_player or not combatant.is_inside_tree() or _combatants.has(combatant.get_instance_id()):
		return
	var label := Label3D.new()
	label.font_size = 40
	label.outline_size = 10
	label.pixel_size = 0.005
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	add_child(label)
	_combatants[combatant.get_instance_id()] = combatant
	_labels[combatant.get_instance_id()] = label
	combatant.health_changed.connect(_update_health.bind(combatant))
	combatant.tree_exiting.connect(_unregister.bind(combatant))
	_update_health(combatant.health, combatant.max_health, combatant)
	_update_position(combatant)


func _update_health(current: int, max_health: int, combatant: Combatant) -> void:
	var label: Label3D = _labels.get(combatant.get_instance_id()) as Label3D
	if is_instance_valid(label):
		label.text = "%d/%d" % [current, max_health]


func _update_position(combatant: Combatant) -> void:
	if not is_instance_valid(combatant):
		return
	var label: Label3D = _labels.get(combatant.get_instance_id()) as Label3D
	var anchor: Node3D = combatant.body if is_instance_valid(combatant.body) else combatant
	if is_instance_valid(label):
		label.global_position = anchor.global_position + HEAD_OFFSET


func _unregister(combatant: Combatant) -> void:
	if not is_instance_valid(combatant):
		return
	var health_callback: Callable = _update_health.bind(combatant)
	var exit_callback: Callable = _unregister.bind(combatant)
	if combatant.health_changed.is_connected(health_callback):
		combatant.health_changed.disconnect(health_callback)
	if combatant.tree_exiting.is_connected(exit_callback):
		combatant.tree_exiting.disconnect(exit_callback)
	var label: Label3D = _labels.get(combatant.get_instance_id()) as Label3D
	if is_instance_valid(label):
		label.visible = false
		label.queue_free()
	_labels.erase(combatant.get_instance_id())
	_combatants.erase(combatant.get_instance_id())


func _clear() -> void:
	for combatant: Combatant in _combatants.values():
		_unregister(combatant)
	_combatants.clear()
	_labels.clear()


func _exit_tree() -> void:
	_clear()
