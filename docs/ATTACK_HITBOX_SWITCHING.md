# Per-attack hitbox switching

The player's AttackHitboxes component selects an AttackAsset from
Main_character.tres using the exact, case-sensitive move_id. Both combo steps and
standalone attack states select before animation playback, including a hit key
at the beginning of a trimmed section.

The selected asset supplies AttackData, Target World Size, Target World Offset,
and Show Debug Mesh. The collision box updates immediately. Only the selected
hitbox can activate. Ending/interruption disarms all boxes; a missing move, data,
bone, or built hitbox warns and leaves the attack unable to hit.

| Move ID | Shared hitbox | Gameplay data |
| --- | --- | --- |
| Jab | HitBox_Lefthand | Jab.tres |
| FrontHook | HitBox_Lefthand | FrontHook.tres |
| ShovelHook | HitBox_Lefthand | ShovelHook.tres |
| Straight | HitBox_R_hand | Straight.tres |
| Kick | HitBox_R_foot | whip_kick.tres |
| BackKick | HitBox_R_foot | Back_kick.tres |
| FrontKick | HitBox_R_foot | FrontKick.tres |

FrontKick starts with a copy of the neutral kick's gameplay values so it can be
tuned independently. The old dedicated back-kick hitbox has been consolidated
into the shared right-foot box and its animation track retargeted. Straight's
right-hand attachment and animation track use the canonical builder names.
Enemy actors without AttackHitboxes retain their previous behaviour.

## Add a new attack using an existing hitbox

1. Duplicate an AttackData resource under Resources/Attack_gameplay_data. Give it
   a distinct name and tune damage, stun, knockback and effects. Sharing one
   AttackData resource intentionally shares those gameplay values.
2. Duplicate an AttackAsset under Resources/Attack_info. Set Move to your new ID
   and Data to that resource. For a left punch use bone mixamorig_LeftHand and
   node HitBox_Lefthand; for a right kick use mixamorig_RightFoot and
   HitBox_R_foot. Set Target World Size and Target World Offset here. For example,
   (0.25, 0.15, 0.20) is a possible starting size to try, not a prescribed value.
3. Add the AttackAsset to the Attacks array in
   Resources/Character-MoveSet_Profiles/Main_character.tres. The player's
   HitboxAutoSetup and AttackHitboxes reference this same resource. Changing the
   profile assignment itself requires updating both nodes.
4. Set the combo step's Move ID, or the standalone attack state's Move ID, to
   exactly the asset's Move. Assign the animation and playback settings.
5. In that animation, add a Call Method track targeting the shared hitbox. At
   contact, call activate with a duration in seconds, for example activate(0.1).
   A left-hand track targets:
   %Skeleton3D/BA_HIT_mixamorig_LeftHand/HitBox_Lefthand
   A right-foot track targets:
   %Skeleton3D/BA_HIT_mixamorig_RightFoot/HitBox_R_foot
6. Put that method key inside the playback section. Trim and combo cancel times
   refer to original animation seconds. Test the transition into and out of the
   move, as well as interruptions. Enable Show Debug Mesh on the asset or use
   visible collision shapes to check geometry.

For an existing shared hitbox, no Build Selected operation is needed to change
per-move data or size. Do not tune only the saved hitbox node: the selected asset
overwrites those properties at attack entry. A zero offset now correctly resets
the previous offset.

For a new bone/node, add the asset to the profile, select its Move on
HitboxAutoSetup, and use Build Selected to create the node before using it.
Owner Combatant Path on the setup node is relative to that setup node; the
builder converts it to the correct relative path for the nested hitbox.
Build All may leave the last asset's values on a shared node in the editor;
runtime selection always applies the current move's values.

## Existing animation/timing gaps

Switching does not create contact keys or choose contact frames. At implementation
time, forward_hook_l_in_place, Shovel_hook, and Front_teep had no hitbox activation
method tracks in the player's assigned animations. Their data/geometry now
select correctly, but contact keys must be authored to make those clips hit.
Existing jab, straight, neutral kick, and back kick contact timings are preserved.

The jab combo cancel window (0.36–0.45) precedes its trim start (0.73); the hook
window (0.72–0.88) ends at its trim start (0.88). Retune those source-time windows
inside the played sections for normal early chaining. Buffered chaining at the
end of each attack continues to work. This change preserves those timing values.

## Verification

Run with your Godot executable from the project directory:

Godot --headless --path . --audio-driver Dummy --script tools/combat/test_attack_switching.gd --quit-after 600

Success prints ATTACK_SWITCHING_TESTS with failures=0. The test changes resource
copies only in memory. It checks data, geometry, zero offsets, actor isolation,
all player attack routes, shared kick nodes, migrated animation tracks,
first-frame activation, stale timers, interrupts and invalid configuration.
Warnings for UnknownMove, an empty ID and MissingBox are intentional test cases.
