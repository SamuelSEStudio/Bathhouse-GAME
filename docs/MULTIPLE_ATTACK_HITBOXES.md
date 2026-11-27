# Multiple hitboxes on one attack

For different damage and reactions on each strike, see [Named hits and counter hits](NAMED_HITS_AND_COUNTERS.md).

An Attack Asset can now prepare several hitboxes. Animation `activate()` and `deactivate()` method keys still control each hitbox independently. Preparing a move does not activate its hitboxes.

## Right kick followed by left kick

1. Open your attack's Attack Asset resource.
2. Expand **Multiple Hitboxes → Hitboxes** and set the array size to **2**.
3. Create **New AttackHitboxSettings** in each slot, then expand each resource.
4. Configure the entries below. Set each entry's size, offset, and debug visibility as needed.

| Entry | Bone Names (one element) | Node Name |
| --- | --- | --- |
| 0: right foot | `mixamorig_RightFoot` | `HitBox_R_foot` |
| 1: left foot | `mixamorig_LeftFoot` | `HitBox_L_foot` |

Both foot nodes already exist on the player. For a new bone/node, **HitboxAutoSetup → Selected Move → Build Selected** now builds every entry for that move. Build All and removal also understand the list.

Keep assigning the Attack Asset to the actor's hit profile, and use its **Move** ID in your attack state as usual. The two entries default to the Attack Asset's **Data**. Named activations can select separate per-strike data without changing these hitbox settings.

Use the usual animation method tracks:

- Right foot: `main/Skeleton3D/BA_HIT_mixamorig_RightFoot/HitBox_R_foot`
- Left foot: `main/Skeleton3D/BA_HIT_mixamorig_LeftFoot/HitBox_L_foot`

Activate the right foot during the first kick, then deactivate it. Activate the left foot during the second kick, then deactivate it. Each foot keeps its own per-activation hit tracking, so the second kick can hit the same enemy with the normal single-hit setting. Exiting/interruption disarms both. Hit-confirm follow-ups accept hits from either selected foot. Purple combo debug includes both selected feet when the existing state reports that input is accepted; combo timing was not changed.

## Existing attacks

Leave **Hitboxes empty** to use the existing **Single Hitbox** fields. Saved attacks do not need migration. A populated list replaces those fields completely; it does not add to them. **Bone Names** within an entry is still a fallback list for rig aliases: use separate Hitboxes entries for separate limbs.

Null entries, missing nodes, duplicate references to the same hitbox, or invalid sizes prevent the move's hitboxes from being armed, with a diagnostic warning. The first selected box remains available through `active_hitbox` for legacy callers; `active_hitboxes` contains the complete selection.

## Verification

`tools/combat/test_multi_hitboxes.gd` exercises resource save/reload, configured legacy assets, per-foot geometry, actual animation method timing, two hits against one defender, hit-confirm on the second foot, purple debug, interruption cleanup, invalid configurations, and editor build/remove helpers. It uses temporary in-memory attack assets and does not change the authored moveset.
