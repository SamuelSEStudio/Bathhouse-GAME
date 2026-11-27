# Attack playback and button response

For attacks that use more than one limb, see [Multiple attack hitboxes](MULTIPLE_ATTACK_HITBOXES.md). Each hitbox retains its own animation activation keys.

All implemented single attack states and all combo steps expose **Attack Playback → Playback** in the Inspector. Each contains Start Time, End Time, Playback Speed, Blend Time and Duration Override. These settings play a section of the original animation without editing its keys.

## Where to edit

Open `Scenes/Player/player.tscn`:

| Input / move | Settings location |
|---|---|
| Neutral Punch and subsequent combo punches/kicks | `controllers/state_machine/String_combo_state` → **Steps** → expand the desired step resource → **Attack Playback → Playback** |
| Standalone jab | `controllers/state_machine/combat-jab` → **Attack Playback → Playback** |
| Forward Punch / straight | `controllers/state_machine/combat-straight` → **Attack Playback → Playback** |
| Neutral Kick | `controllers/state_machine/combat-kick` → **Attack Playback → Playback** |
| Forward Kick | `controllers/state_machine/combat-front_kick` → **Attack Playback → Playback** |
| Back Kick | `controllers/state_machine/combat-back_kick` → **Attack Playback → Playback** |

**Neutral Punch runs the combo. Editing the standalone jab state does not change that button's first punch.** The first step is also accessible directly in `Resources/ComboSteps/Punch_combo_step1.tres`. The step resources are shared with their saved references; the repeated jab step uses the same resource. Use Make Unique if a particular occurrence needs different settings.

Enemy attacks have the same controls in `Scenes/Enemys/thug_mid.tscn`, under `controllers/state_machine/E-Combat_Attack_light` and `E-Combat_Attack_Heavy`.

The head-kick and inside-leg-kick placeholder nodes currently have no attack script or assigned animation; they are not implemented attacks.

## Tune a move

1. Scrub the full clip in AnimationPlayer to find where useful movement begins.
2. Enter that source timestamp in **Start Time**. Set **End Time** to the recovery frame you want, or `-1` for the full ending.
3. Adjust **Playback Speed** (`1` normal, `1.25` faster). Try a small **Blend Time**, such as `0.04`, for a fast transition. `-1` preserves AnimationPlayer's existing blend rules.
4. Set **Duration Override** to `-1` to return control when the selected section ends. This is the easiest setting for a newly assigned clip.
5. Save the scene/resource and restart the running game to test the button response. Edit the base player scene to affect all instances; a level's overridden instance properties still take priority.

Example: Start `0.30`, End `0.90`, Speed `1.5`, Duration Override `-1` gives a `0.40` second attack at normal AnimationPlayer speed.

**Blend Time controls entry into this attack.** On exit, playback pauses with the outgoing pose retained so the next state's animation can crossfade from it. Returning to idle uses AnimationPlayer's blend settings (currently a `0.2` second default on the player), while a next combo step uses that step's Blend Time. Movement and hitboxes still stop immediately; the visual fade does not prolong their activity. Avoid calling `stop(true)` on state exit, since it discards the outgoing animation and prevents this blend.

Duration Override meanings:

| Value | State duration |
|---|---|
| `-1` | Selected animation section, adjusted for speed |
| `0` (default) | Existing Total Time / Attack Duration minus Start Time, adjusted for speed |
| Positive | Explicit gameplay seconds, independent of trim and speed |

Defaults preserve the existing timings. Setting a shorter End Time while keeping Duration Override at `0` can leave the final pose held until the existing state duration expires. Use `-1` to make the selected ending return control immediately.

## Forward movement for in-place clips

Expand **Attack Playback → Playback → Forward Motion** on a single attack, or the corresponding combo step's playback resource. Dodge playback resources also expose **Forward Motion**.

- **Distance:** metres to move the actual collision body. `0` disables added movement (the default, preserving existing moves).
- **Start Fraction / End Fraction:** the movement window within the selected animation section. `0` is its start; `1` is its end. For example, `0.2` to `0.6` moves during the middle 40% of the section.
- **Ease In Out:** smooth acceleration and deceleration; turn it off for constant speed during that window.

Use **Duration Override = -1** to let the chosen section complete. Shorter explicit state durations or combo cancellations stop movement early and retain only the distance actually travelled. Movement follows playback speed: faster playback covers the same requested distance in less time. Gravity and `move_and_slide()` handle collisions; a wall can shorten the actual travel, and blocked travel is not applied later. Ending or interrupting an attack stops its horizontal velocity without restoring its starting position.

Direction is captured at entry toward the combat target, with facing as the fallback. It stays fixed for that attack/step. These controls do not extract an exact root-motion trajectory: tune the distance and movement window against foot placement to limit sliding. They solve body travel separately from pose animation; any residual pose offset in the source can still blend at transitions.

Five new clips are available as `dodge/forward_hook_l_in_place`, `dodge/forward_hook_r_in_place`, `dodge/forward_straight_punch_l_in_place`, `dodge/forward_straight_punch_r_in_place`, and `dodge/heavy_attack2_460313_in_place`.

Optional matching playback presets are in `Resources/AttackPlayback/InPlace/`, named after each clip. Use the Playback resource dropdown → **Load**, then choose the matching `.tres`; also set Animation Name to the matching `dodge/...` key. These presets use full-clip playback and approximate the old clips' removed travel (0.54–0.66 m). They are starting points, not exact trajectory matches. If you trim the clip, retune the fractions because they refer to the new selected section. They are not assigned to current controls automatically. New clips still need their own hitbox method tracks.

Measurements and estimation details are recorded in `actorcore_1011_motion_comparison.json`. `tools/animation/test_forward_motion.gd` checks distance at multiple speeds, interruption, fixed direction, wall collision, combo/dodge integration, and zero-distance defaults using actual physics bodies.

## Hits and combo timing

### Optional single-attack follow-up

Select an attack node under `Scenes/Player/player.tscn` → `controllers/state_machine` (for example `combat-back_hook`). All states using `attack_playback_state.gd`, including duplicates of `combat-straight`, expose **Attack Follow Up**:

| Setting | Meaning |
|---|---|
| Follow Up Enabled | Off by default. Turn on to allow this state's optional follow-up. |
| Follow Up State | Assign another attack node under the same state machine. Self references are rejected. |
| Follow Up Button | Dropdown selecting `Punch` or `Kick`. This selects one trigger; `P`/`K` combo shorthand is not an Input Map action. |
| Follow Up Open / Close | Source animation timestamps, using the same trim/speed conversion as standalone attack cancels. |
| Require Hit Confirm | Off: the follow-up also works on a miss. On: this attack must have landed an unblocked hit. |

Example: Start Time `0.73`, Speed `1`, Follow Up Open `1.03`, Close `1.18` accepts a fresh press 0.30–0.45 gameplay seconds after entry. At Speed `2`, that becomes 0.15–0.225 seconds. These values are not delays measured from the hit. The attack must still be active, and the configured window must intersect the played section. Open must be less than Close.

Only a fresh press while eligible triggers the transition; held buttons, releases and keyboard repeats do not. Early and late presses are not queued, and there is no automatic follow-up at completion. With hit confirmation on, a hit before the window is remembered until the window opens, but the button must still be pressed inside it. Blocking (including block-release grace), invulnerability and already defeated targets do not confirm; a finishing unblocked hit does. Confirmation resets on entry/exit and observes only this actor's selected attack hitbox. The existing `hit_landed` effects signal is unchanged; a separate `hit_confirmed` signal uses the defender's resolution result.

Purple uses exactly the same eligibility check as the new follow-up input. It requires the timing window and, when enabled, hit confirmation. The existing string combo keeps its own buffering behaviour and purple rules. With Follow Up Enabled on, this feature replaces the standalone jab/kick's legacy FF+P cancel; leaving it off preserves those existing cancels. Existing animation timing and saved attack assignments are unchanged.

Create the second attack as its own state with its own Animation Name, Move Id and Playback settings, then drag it into Follow Up State. That next state can optionally have its own follow-up. The saved back hook now targets `combat-back_hookstep2` (`dodge/lowcut_l`) with Punch selected and hit confirmation off. Its follow-up window is source 1.28–1.87, covering its current 0.59-second played section. Both attack assets are in the player profile, and the lowcut asset references `Resources/Attack_gameplay_data/Back_hook2.tres`. Lowcut still needs an animation `activate()` method key to deal damage. Timing-only follow-ups do not require a landed hit.

Validation: `tools/animation/test_attack_follow_up.gd` checks the saved state machine with an isolated existing hitbox asset, timing boundaries, trim/speed, both confirmation modes, actual defender hit/block/i-frame results, finishing hits, purple visibility, fresh button handling, transition/exit cleanup, and reset on re-entry. Run headlessly with a log file; success marker is `ATTACK_FOLLOW_UP_TESTS_OK`.

Existing animation method tracks follow the selected section and playback speed. A hit key at source time `0.50`, with Start `0.20` and Speed `2`, executes about `0.15` gameplay seconds after entering the attack (at normal AnimationPlayer speed).

Keys before Start Time or after End Time do not execute. Keep the hit activation key inside the selected range. The duration argument on a HitBox `activate()` key remains gameplay seconds; changing animation speed does not rescale that argument. Adjust that key's argument separately if its active window needs changing.

Combo step **Cancel Open/Close** values use source animation timestamps. Runtime subtracts Start Time and divides by playback rate, clipping to the selected section and state duration. Example: Start `0.73`, Cancel Open `1.03`, Cancel Close `1.18`, Speed `1` produces a cancel window 0.30-0.45 seconds after entry. At Speed `2` it becomes 0.15-0.225 seconds. A window wholly before the trimmed start is skipped.

Original input buffering is preserved: Punch/Kick stores the latest button, and the physics tick consumes a valid branch inside the cancel window. A queued button can also chain at completion if the tick is within Late Chain Grace (default 0.18 seconds). Without a valid queued branch the state returns to idle immediately; it does not wait for the entire grace period. Purple shows when a valid follow-up input can be buffered, including outside the cancel window. Direction is resolved when the queued branch is consumed.

Standalone attack states retain the same existing source-time conversion for their Cancel Open At/Cancel Close At checks.
Interrupted attacks and combo transitions deactivate the previous attack's hitboxes. Repeated attacks restart their clip, and old hitbox timers cannot deactivate a later activation.

The unwanted timing changes were reverted: the hook retains its original Cancel Open `0.72` and Cancel Close `0.88`, and the jab retains `0.30` and `0.45`. Their existing playback trims can exclude these source windows; buffering still behaves as before. Debug observes this without retuning any move.

The newly imported `dodge/…` clips can be assigned to any attack's Animation Name or combo step. They contain skeletal movement only: damage requires adding an appropriate HitBox activation method track. Playback settings do not create damage events or change button assignments.

## Validation

### Purple combo-window debug

Open **Runtime Debug → Combat → Show combo timing windows (purple)**. The selected attack hitbox turns purple while the active combo step can accept a valid Punch/Kick follow-up for the current direction. This includes buffering before or after the cancel window, because the existing combo code can consume the input at completion. It stays visible even if damage collision is inactive. It does not activate the collider or cause damage.

The checkbox works independently of overlap boxes and persists across scene changes during the run. When both are enabled, purple takes priority over a red contact flash; the existing blue/green hurtbox display remains unchanged. Purple ends when no valid follow-up can be accepted or the combo exits. Terminal steps without a valid follow-up do not turn purple.

The indicator calls the read-only `can_accept_combo_input()` query, which checks the active step duration and existing directional branches. Since the existing buffer accepts input throughout a step, purple can stay on for the entire attack. Cancel Open/Close still control when a queued input can interrupt the attack. No timings or input-handling rules are changed by the debug.

`tools/animation/test_combo_debug.gd` checks source timing with trim/speed, recovery visibility, selected hitbox filtering, purple/red priority, invalid/terminal windows, exit cleanup, independent toggles, persistence, and unchanged collision activation. `test_strict_combo_windows.gd` now checks restoration of the original buffered behaviour, saved hook values, and the pre-change recorded jab/hook cases, plus 48 comparisons of actual buffered Punch/Kick outcomes with purple across all six saved steps (filename retained for existing commands).
### Playback checks

`tools/animation/test_attack_playback.gd` exercises the saved player/enemy scenes, all seven attack states, all saved combo steps, default timings, trim/end/speed, repeats, combo chaining, hitbox cleanup, a new imported clip, method-track timing, invalid settings, resource save/reload, and stale hitbox timers. Run:

```text
Godot --headless --path . --audio-driver Dummy --script tools/animation/test_attack_playback.gd --quit-after 300
```

Success marker: `ATTACK_PLAYBACK_TESTS_OK`. Final feel still needs tuning in gameplay.

Saved wiring validation: tools/animation/test_back_hook_follow_up.gd checks the authored back-hook target, trim, window, profile data and transition to lowcut using both Punch and Kick keyboard bindings. It leaves the saved selection as Punch.

### Low Sweep and creating another single attack

Low Sweep is `Player/controllers/state_machine/combat-low_sweep_kick`, with move ID `LowSweep` and animation `anims_again/Leg_sweep`. Its AttackAsset is in `Main_character.tres` and selects `mixamorig_RightFoot/HitBox_R_foot`. The animation library used by this clip is embedded in `Scenes/Player/player.tscn`; editing the separate `Assets/Anims/anims_again.tres` does not edit this embedded copy.

- Command: forward, back, back, Kick. `Player-combat > Low Sweep Input Window` is the total command entry time, default 0.75 seconds. Other directional commands retain `FF Window`, default 0.5 seconds. These are separate from attack cancel/follow-up windows.
- Playback: `Resources/AttackPlayback/LowSweep.tres` has Duration Override = -1, so the state lasts for the selected animation section. Adjust Start Time/End Time there to trim recovery rather than inheriting the back-kick state's 1.2-second legacy duration.
- Hit events: the player's embedded `anims_again/Leg_sweep` calls right-foot `activate(0.45)` at source time 0.50 and `deactivate()` at 0.95. These are initial contact timings from the sweep poses. The activate argument is a gameplay-seconds timeout; review it along with the explicit cleanup key when slowing playback below 1x. State exit also disarms hitboxes.
- The player's AnimationPlayer Speed Scale is 1.0. Use each attack's Playback Speed for individual tuning. LowSweep attack data still uses its existing default damage and reaction settings; naming an attack a sweep does not create a knockdown reaction.

Duplicating a state node and sharing `player_C_straight.gd` is appropriate for ordinary single attacks. That script only starts the configured attack, applies shared movement, and returns to idle; it is not punch-specific. Give each new node its own animation name, move ID, and playback resource (Make Unique before changing a shared resource), plus an AttackAsset/AttackData entry and command route. Add the animation's hitbox method events as well. Shared script changes affect every node using it; exported node settings are individual. The copied back-kick script additionally records Kick presses, but its Cancel Open/Close fields are currently unused. Use the reusable Follow Up settings for optional second attacks, the string state for branching strings, and specialized scripts only for genuinely different behavior such as grabs or charge/release attacks.

Validation: `tools/animation/test_low_sweep.gd` covers command timing boundaries, selected hitbox/data, clip duration, activation/deactivation, repeat use and interruption at 1x/1.5x/2x. `tools/animation/test_low_sweep_input.gd` sends the directional input sequence through player input handling in both movement modes and checks the resulting state and animation.
### Left-foot hitbox

The player now has `Visuals/bluebot-root/main/Skeleton3D/BA_HIT_mixamorig_LeftFoot/HitBox_L_foot`, attached to `mixamorig_LeftFoot` and wired to the player's Combatant. It uses the same collision layers and base setup as `HitBox_R_foot`. The unused `BA_R_Foot_mixamorig_/HitBox` duplicate was removed; the named right-foot hitbox remains.

To select the left foot for an attack, set that move's AttackAsset **Bone Names** to `mixamorig_LeftFoot` and **Node Name** to `HitBox_L_foot`. Add/retarget its animation method track to `main/Skeleton3D/BA_HIT_mixamorig_LeftFoot/HitBox_L_foot` and call `activate` at contact (plus cleanup as appropriate). The runtime applier only permits the selected hitbox to activate, so an animation event alone does not select the left foot. No existing move was reassigned automatically.

`tools/combat/test_player_foot_hitboxes.gd` verifies the old duplicate is absent, both named feet are wired, collision shapes are independent, every authored move still resolves, and a temporary left-foot move deals damage once and cleans up correctly.
