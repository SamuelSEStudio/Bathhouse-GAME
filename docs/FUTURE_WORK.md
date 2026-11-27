# Future Work

This roadmap is based on explicit TODOs, placeholder names, skeleton modules, commented-out systems, and underdeveloped functions found in the current working tree. It excludes third-party addon internals. Empty base-class methods, such as the default methods in `State`, are treated as intentional extension points unless they appear in prototype scripts.

## Priority Next Steps

1. Stabilize combat blocking and hit reaction.
2. Finish the shop/economy basics.
3. Complete quest rewards and quest-driven schedule gating.
4. Expand encounter group combat with lane checks and wider camera framing.
5. Clean up obsolete prototype scripts, temporary scenes, and debug prints.

## Encounter Group Combat

Current state:

- `EnemyRoleCoordinator` assigns active attacker, pressure, hold-off, and opportunity attacker roles.
- `RECOVERING` exists as a reserved future role, but recovery is currently timer-based.
- `EnemyEngagementCoordinator` is wired as a v0.6.2 skeleton and currently returns `CLEAR` for every engagement lane result.
- `EncounterCameraCoordinator` is a v0.7a bridge that applies the soft-lock preferred target to the player and `FightCam2D`.
- `EncounterCombatProfile` already exposes future tuning fields for pressure spacing, secondary threats, engagement lane checks, and encounter camera framing.

Planned aspects:

- Implement actual engagement-lane checks in `EnemyEngagementCoordinator`.
- Use `ally_screen_half_angle_degrees` and `ally_screen_radius` to detect when an ally is between the attacking enemy and the player.
- Return meaningful lane results: `SCREENED_BY_ALLY`, `TOO_FAR`, `BAD_ANGLE`, or `NO_VALID_TARGET`.
- Feed lane-denial results into attack permission so enemies do not attack through each other.
- Implement wider camera framing in `EncounterCameraCoordinator`.
- Include nearby `PRESSURE` enemies, and optionally `HOLD_OFF` enemies, when `EncounterCombatProfile` enables those fields.
- Decide whether `RECOVERING` becomes a real role or remains internal timer state.

Basic next steps:

- Add the lane-check math first while leaving `use_engagement_lane_checks` disabled by default.
- Create a two-enemy test scene where one enemy screens the other.
- Enable lane checks on one encounter profile and tune the angle/radius.
- Add camera-framing logic after lane checks are stable.

## Combat And State Machine

Current state:

- `state_machine.gd` has a TODO noting that block state sometimes does not work.
- `HitReactState` applies knockback during reaction and has a TODO to make knockback a toggle.
- `Combatant.receive_hit_ctx()` routes to KO, block-hit, or normal hit states, with a comment noting future routing by different hit/guard-hit states.
- `StringComboState._apply_attack_move()` is intentionally empty because hitboxes currently carry `AttackData`.
- `Scripts/StateMachine/Combat_Movement/Combat.gd` is still a generated/empty prototype script.

Planned aspects:

- Diagnose block-hit reliability.
- Add an exported knockback toggle or per-attack knockback behavior.
- Expand hit routing for attack type, reaction id, direction, severity, or guard-hit variants.
- Decide whether the active combo state should set a current move on `Combatant`.
- Remove or implement empty combat movement prototype scripts.

Basic next steps:

- Reproduce the block-state failure in a minimal combat scene.
- Check whether `Combatant.is_blocking`, `block_hit_react`, state-machine payload routing, and guard input timing are all aligned.
- Add a `use_knockback` flag to hit reaction or move the decision into `AttackData`.
- Keep `StringComboState._apply_attack_move()` empty until there is a concrete need for current-move state.

## Shops, Services, And Economy

Current state:

- `ServiceManager` opens service definitions and service UI.
- `ServiceManager` currently expects service UI roots to use `PlaceholderShopUI`.
- `PlaceholderShopUI` can display stock and select rows.
- Buy and sell actions only print placeholder messages.
- `ShopStockEntry` supports price overrides, limited stock, and availability, but there is no purchase mutation path yet.
- `ShopDefinition.ui_scene` is currently a UI scene, with comments noting that it may later become a menu, vending machine interaction, shelf browsing scene, or custom service presentation.

Planned aspects:

- Replace placeholder shop behavior with real economy behavior.
- Implement buy checks: selected item, valid price, enough money, stock availability.
- On purchase, spend player money, add the item, decrement limited stock, notify quests, and refresh the UI.
- Implement sell behavior or hide/disable the sell button until selling is designed.
- Decouple `ServiceManager` from `PlaceholderShopUI` by using a small service UI interface method such as `setup_service`.
- Decide whether different services need custom scenes beyond shop UI.

Basic next steps:

- Implement purchase behavior in the existing placeholder UI first.
- Rename or replace `PlaceholderShopUI` once it performs real buy behavior.
- Add test stock entries for unlimited stock, limited stock, and unavailable stock.
- Add a simple insufficient-money path and visible feedback.

## Quest System

Current state:

- `QuestManager` supports starting quests, objective progress, auto-completion, save/load, flags on start/complete, and story-event queue requests.
- `QuestRewardDefinition` defines many reward types.
- Only `SET_FLAG` and `START_QUEST` rewards are implemented directly.
- Other reward types currently log `QUEST REWARD PLACEHOLDER`.
- `QuestEnums.ObjectiveType` already includes many objective categories, but only some producers are currently connected.

Planned aspects:

- Implement reward types for money, item, relationship, shop stock unlock, service unlock, location unlock, and custom rewards.
- Connect more objective event producers:
  - `SELL_ITEM`
  - `EARN_MONEY`
  - `SPEND_MONEY`
  - `REACH_LOCATION`
  - `TAKE_PHOTO`
  - `COMPLETE_DIALOGUE`
  - `WAIT_UNTIL_NEXT_DAY`
- Confirm quest story-event queue requests always reach `StoryEventManager`.
- Keep placeholder logging only as a fallback for unknown or intentionally custom rewards.

Basic next steps:

- Implement money and item rewards first because `PlayerInventory` already exists.
- Add buy/sell/money notifications when shop behavior is completed.
- Add dialogue-complete notifications from NPC/Dialogic bridge points.
- Add location/object triggers where scenes already have interactables.

## NPC Scheduling And Story Gating

Current state:

- `NPCSchedulePackage` supports time blocks, story flags, spawn modes, service availability, interaction availability, location markers, and schedule contexts.
- Story flag gating is implemented.
- Quest-state gating is represented by `required_quest_state` and `blocked_quest_state`, but `_matches_future_quest_state()` currently returns `true`.
- Encounter schedule hooks exist as `encounter_id` and `can_trigger_encounter`, but they are not connected.

Planned aspects:

- Implement quest-state checks through `QuestManager`.
- Define the format for `required_quest_state` and `blocked_quest_state`.
- Use schedule encounter fields to control whether an NPC/package can trigger an encounter.
- Keep story flags as the reliable immediate gating path until quest-state checks are implemented.

Basic next steps:

- Add a small helper on `QuestManager` to answer schedule-state queries.
- Support simple states first: active, completed, failed, or not_started.
- Validate existing schedule packages after adding quest-state filtering.
- Add one NPC schedule package that changes after a quest completes.

## Story Events

Current state:

- `StoryEventManager` starts and ends events, sets/clears flags, spawns overlays, saves active events, loads active events, and refreshes NPC schedules.
- `StoryEventRoot` provides the scene group target for overlays.
- `StoryEventRuntimeDebug` exists for testing Festival Day and emergency timelines.
- Story event timelines exist under `Dialogic_stuff/Timeline/StoryEvents/`.

Planned aspects:

- Validate Festival Day and store emergency event flow end to end.
- Keep adding event definitions and overlay scenes after the current event pipeline is proven.
- Move runtime debug helpers out of production scenes or gate them behind debug-only usage.
- Expand story-event dialogue bridge usage where timelines need to start/end events.

Basic next steps:

- Test start, save, load, and end for each active story event resource.
- Confirm overlays respawn correctly after load.
- Confirm NPC schedules refresh after event state changes.
- Document the Dialogic commands used to trigger event start/end.

## Enemy AI And Prototypes

Current state:

- `ThugMidAIBrain` is the active, developed enemy AI path.
- `DUMMY_BLOCK_SECOND_HIT` currently falls back to dummy block-all behavior.
- `Scripts/TODO-Enemy/Tset/OpBrain.gd` is an older opponent brain prototype.
- `Scripts/Enemys/EnemyScripts/Thug_balanced/ai_brain_thug_balanced.gd` is empty generated script scaffolding.

Planned aspects:

- Finish the second-hit block dummy profile for testing combo/block behavior.
- Decide whether `TODO-Enemy/Tset/OpBrain.gd` should be archived, deleted, or migrated into the current enemy AI stack.
- Remove or implement the empty `Thug_balanced` brain.
- Keep new enemy behavior work centered on `ThugMidAIBrain` and `ThugAIProfile` unless a new AI architecture is chosen.

Basic next steps:

- Add a clear archive note or remove the `TODO-Enemy` prototype once it is no longer referenced.
- Implement `DUMMY_BLOCK_SECOND_HIT` as a deterministic test behavior.
- Use the active `ThugMid` scene/profile stack for future enemy tuning.

## Training And Practice Flow

Current state:

- `TrainingFlow`, `practice_timer.gd`, `world_park_practice.gd`, `map.gd`, and `map-cameratest.gd` all relate to practice/training flow.
- `Scenes/Levels/training_loader.gd` is fully commented out.
- `Practice_Encounter` currently extends `EncounterBase` without additional behavior.

Planned aspects:

- Consolidate practice entry, practice timer, continue/stop prompts, and exit flow.
- Decide whether `training_loader.gd` is obsolete and remove/archive it if so.
- Decide whether map/camera test scripts remain useful or should be replaced by the newer practice flow.
- Expand `Practice_Encounter` only if practice encounters need behavior beyond `EncounterBase`.

Basic next steps:

- Choose one canonical practice-entry path.
- Test entering practice from the town/park scene, continuing training, stopping training, and returning to the main world.
- Remove old commented-out training loader code after the canonical flow is stable.

## Cleanup And Polish

Current state:

- Many systems still print debug output directly.
- There are temporary scene files such as `*.tmp`.
- Some script and folder names still indicate prototype or test status.
- The working tree contains uncommitted project changes, including new systems and documentation.

Planned aspects:

- Gate debug prints behind exported debug flags or remove them.
- Clean temporary files after confirming they are not referenced.
- Clarify which prototype folders are active, archived, or removable.
- Keep documentation updated as planned systems become implemented.

Basic next steps:

- Replace high-frequency combat and hitbox prints first.
- Add debug toggles to systems that still need runtime diagnostics.
- Run reference searches before removing any prototype or temp file.

## Suggested Test Scenarios

- Block hit enters block-hit state reliably.
- Normal hit enters hit reaction and applies expected knockback.
- KO locks movement/combat and emits death once.
- Player combo chains within cancel windows.
- Shop buy succeeds with enough money and fails with insufficient money.
- Limited stock decreases after purchase.
- Quest reward grants money/item and sets flags.
- Story event starts, spawns overlay, saves, loads, ends, and refreshes NPC schedules.
- NPC schedule changes based on time block and story flag.
- Two-enemy encounter denies screened attacks when lane checks are enabled.
- Encounter camera frames the soft-lock target and later relevant pressure enemies.

## Notes

- This roadmap describes planned work inferred from the current project state, not completed behavior.
- Third-party addon internals are intentionally excluded.
- Base extension methods with `pass` are not automatically future work.
- The highest-value implementation order is combat stability, shop/economy completion, quest reward completion, NPC quest-gated scheduling, then encounter group-combat expansion.
