# Named hits and counter hits

These options are on **Attack Asset**. Standard hitboxes, move commands, playback sections, and combo/cancel timings remain as authored. Existing `activate(duration)` keys still use the asset's main **Data**. No saved moves are automatically opted into counters or assigned new hit values.

## Configure individual strikes

Open the move's Attack Asset, expand **Named Hits → Hits**, and create a **New AttackHitDefinition** for each strike.

| Property | Meaning |
| --- | --- |
| Hit ID | Unique name within this move, such as `first_punch` or `second_punch`. |
| Normal Data | Complete Attack Data for this strike. Empty uses the asset's main Data. |
| Counter Hit Data | Optional replacement on an accepted, unblocked counter hit. Empty retains normal data. |

Duplicate your base Attack Data to separate resources before editing values that should differ between hits. Each can have its own damage, stun, knockback, Reaction ID, and effects. The main Data remains required.

On the animation's existing hitbox method track, select `activate_hit` and supply the Hit ID (String/StringName) and active duration in seconds:

```gdscript
activate_hit("first_punch", 0.15)
# Existing deactivate() keys still work.
activate_hit("second_punch", 0.20)
```

Both keys can target the same hand. The ID identifies an authored strike, not the count of successful contacts: missing the first does not renumber the second. Ordinary `activate(0.15)` returns to main Data even after a named strike.

Each activation starts fresh target tracking and rechecks already-overlapping hurtboxes, so the hand need not leave the enemy between punches. With normal single-hit settings, head/torso contacts count once per defender per hitbox activation. Different hitboxes still track independently: activating the same ID on two limbs does not merge them into one strike.

Unknown IDs stop that hitbox and warn. Empty/duplicate IDs or empty definition slots prevent that move's hitboxes from being prepared. They cannot silently reuse stale data.

## Configure counter-hit vulnerability

On the **defender's current Attack Asset**, expand **Counter-Hit Vulnerability**:

- **Can Be Counter Hit:** off by default; enable for moves that leave the performing fighter vulnerable.
- **Use Counter Window:** off means the whole selected move, including recovery. On restricts vulnerability to Counter Open/Close.
- **Counter Open / Counter Close:** original clip seconds. Open is inclusive; Close is exclusive and must be greater than Open. These do not alter combo/cancel or activation windows.

Example: with playback starting at 0.50 and playing at speed 2, a source window of 0.70–0.90 opens 0.10 gameplay seconds after entry and closes at 0.20 seconds, assuming AnimationPlayer Speed Scale is 1. A window skipped by trimming never opens. The live animation position handles speed and hitstop without a second clock.

Counter status is decided before damage callbacks or reaction transitions. Blocks, invulnerability, KO, and protected paired throws cannot become counter hits. Leaving the move clears vulnerability. After the first strike interrupts an attack, another strike normally hits someone already in hitstun and does not inherit the counter bonus.

The incoming named strike's Counter Hit Data supplies damage, reaction, stun, knockback, hitstop, sound, and effects for that contact. Without a replacement, the contact is still marked as a counter hit but uses normal values. Hit-count limits (`Can Multi Hit` / `Max Hits Per Target`) remain properties of the normal activation; a counter replacement does not change its contact limit.

Single attacks and string-combo steps using `AttackHitboxes` support these settings. Unmanaged legacy actors need an Attack Asset/runtime applier before their moves can opt into vulnerability. Legacy enemy hits can still counter-hit a vulnerable player, but retain normal values unless authored with named-hit data.

## Reactions and diagnostics

Normal/counter data use the existing Reaction IDs: `HURT_LIGHT_FRONT`, `HURT_LIGHT_SIDE`, `HURT_HEAVY`, or the defender's default for empty/unrecognised IDs. Assign those animations on each defender's hit state. New hits restart an already-playing reaction and refresh stun. A new knockdown or launcher behaviour still requires an appropriate reaction implementation; an extra ID alone does not create it.

`HitContext` carries Move ID, Hit ID, activation ID, normal/counter data references, resolved `attack`, actual damage, stun frames, and `was_counterhit`. Shared resources are never rewritten per target. Two defenders contacted by the same activation can receive different normal/counter results.

`hit_resolved(hitbox, target, context)` carries accepted contacts, including blocks, to effects. `hit_confirmed` remains unblocked confirmation for follow-ups. The legacy `hit_landed` signal remains available; rejected contacts no longer emit hit effects. Enable **Debug Hits** on a Combatant to log Move, Hit, Counter, Blocking, damage, and health.

## Validation

`tools/combat/test_named_hits.gd` uses temporary resources to verify named animation keys, same-hand strikes, reaction selection/restart, per-target counter results, default fallback, trimmed/sped counter windows, block/invulnerability/throw/KO exclusions, invalid IDs, real persistent overlaps, and old-timer cancellation. Existing multi-hitbox and paired-throw regression tests also run. No authored moveset resources are changed by the tests.
