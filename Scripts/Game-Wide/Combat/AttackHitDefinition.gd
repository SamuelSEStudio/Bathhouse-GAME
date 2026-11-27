@tool
extends Resource
class_name AttackHitDefinition
## One authored strike, independent of the hand/foot used to deliver it.

## Unique within this Attack Asset. Use this exact name in activate_hit().
@export var hit_id: StringName = &""
## Complete normal-hit data. Empty uses the Attack Asset's main Data.
@export var normal_data: AttackData
## Optional complete replacement when this strike counter-hits a vulnerable move.
## Empty keeps normal data, while HitContext still records the counter-hit result.
@export var counter_hit_data: AttackData
