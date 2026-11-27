extends Resource
class_name HitContext

# Runtime-only payload; no exports needed (not authored in editor)
var attacker: Node3D
var attack: AttackData
## Authored normal data and optional counter replacement for this contact.
## attack is resolved by the defender; shared resources are never modified.
var normal_attack: AttackData
var counter_attack: AttackData
var move_id: StringName = &""
var hit_id: StringName = &""
var activation_id: int = 0
var damage: int = 0
var hitstun_frames: int = 0
var world_contact: Vector3 = Vector3.ZERO

# Set by the defender during hit resolution; contact alone is not confirmation.
var hit_accepted: bool = false
var was_blocked: bool = false

# Derived flags (set by Combatant.receive_hit)
var was_counterhit: bool = false
var defender_was_airborne: bool = false
var from_back: bool = false
