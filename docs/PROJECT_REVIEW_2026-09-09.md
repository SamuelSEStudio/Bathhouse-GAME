# Project review — 9 September 2026

The project has enough systems to support a small vertical slice. The next milestone should prove that those systems work together through one complete, repeatable experience. Combat animation and tuning are the right focus, but several correctness and wiring issues need to be addressed alongside that work so tuning measures the intended rules.

This is an assessment and implementation roadmap. No gameplay code, scenes, resources, or existing documentation were changed.

**Scope and evidence.** I read README and all four existing project documents, traced the main town/practice scenes, and reviewed the principal player, combat, enemy, encounter, dialogue, schedule, quest, service, inventory, saving, story-event, interaction, and UI paths and their relevant resources. I treated addon internals as dependencies rather than proposed refactor targets. Intent below is inferred from this material; the existing docs mainly describe architecture and an older implementation snapshot, rather than a formal game design specification.

I also ran short headless launches of the main scene and practice scene with the installed Godot 4.7.1, and temporary diagnostic probes of loaded animations, hit resolution, and blocking. These establish concrete wiring and code-path findings, not visual quality, performance, or a completed human playthrough. The environment reported a root certificate-store error and inability to open the existing save file, so save/load conclusions below come from code inspection, not a successful persistence test. No saves were deliberately written. An initial diagnostic harness had an autoload compilation-order issue; it was corrected and rerun. Findings below use the corrected probe and normal scene launches.

**What the project is building toward.** The strongest existing identity is a town exploration game with recurring characters, contextual conversations, small errands, and contained martial-arts encounters. NPC schedules and post-event dialogue make the town react to what the player does. The bathhouse supplies setting and social context; the reviewed service registry currently contains the store and vending machine, rather than a developed bathhouse simulation.

The present code fits a loop of exploration → conversation/inspection → quest → purchase or destination → fight → changed world/dialogue → save. That is a credible slice. A larger economy, full daily simulation, many enemy types, and additional camera modes are not prerequisites for proving it.

| Area | What exists now | Implication for the slice |
| --- | --- | --- |
| Exploration and interaction | Character controller, inspection camera, object previews, NPC interaction, service and fight interactables | Use one compact route with clear prompts and a consistent input map. |
| Dialogue and NPCs | Dialogic timelines, profiles, priority rules, dialogue memory, schedule contexts and cameras | Enough flexibility for recurring characters and a visible aftermath. Validate content routes before adding rules. |
| Quests and story | Three registered quests, progress events, money/item rewards, flags, queued story events and overlays | Build from the authored content; most basic infrastructure is already present. |
| Services and inventory | Actual buying, money deduction, item grants, limited stock, inventory and journal | Finish transaction ownership and persistence; selling is already disabled. |
| Combat | State machines, combo resources, hit/hurtboxes, reactions, guard, dodge and feedback | Most urgent work is making clips, collision and timing agree. |
| Enemy encounters | Two enemies, roles, attack permissions, soft lock, lane checks and multiple camera styles | Validate one enemy first, then the existing two-enemy encounter. Keep the useful coordinator boundaries. |
| Saving and outcomes | Save-point JSON persistence, world/quest/inventory restoration, victory flag and return-to-town path | Restoration ordering, retry, session reset and terminal UI need attention. |
| Presentation | Greybox town, animation libraries, health/UI, debug tools | Polish the route and important interactions after reliable completion is possible. |

The configured main scene resolves to `Scenes/Levels/3d_level.tscn`. The combat scene is `Scenes/Levels/world_park_practice.tscn`.

**The roadmap needs updating before it guides further implementation.**

[FUTURE_WORK.md](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/docs/FUTURE_WORK.md>) understates the current implementation:

- Purchases now spend money, grant items, decrement limited stock, and notify buy/spend quest events.
- Quest money and item rewards are implemented, as are quest-based schedule requirements.
- Location and NPC dialogue-completion event producers exist.
- Engagement checks now calculate distance, angle and ally screening; they are disabled by default.
- Dynamic encounter framing and an orbit camera implementation exist.
- Knockback toggles already exist on attack data and reaction states.

Some limitations are still current: the second-hit-block dummy falls back to block-all, several advanced reward types remain placeholders, services still require `PlaceholderShopUI`, and old training/prototype paths remain.

README describes Godot 4.6; project configuration declares 4.7 and the installed runtime is 4.7.1. The active `TrainingDuel.tres` selects dynamic encounter framing (`camera_style = 1`), inherits legacy side-view movement, and leaves engagement checks disabled. Its orbit values do not currently make the encounter use the orbit camera. Update these descriptions rather than rebuilding features already implemented.

**Combat findings to resolve before final balance.**

1. **Some attacks animate without an authored hit event. Confirmed from loaded animation resources.** The player's `anims_again/Shovel_hook` and `anims_again/Front_teep` contain no method tracks to activate a hitbox. The enemy's heavy attack plays `anims_again/Flying Kick`, which also has no activation events. The combo state's `move_id` does not supply an alternative activation path: `_apply_attack_move()` is empty. The main character's hit profile also omits the existing ShovelHook asset.

   Connect every reachable move to its correct hitbox and gameplay data. Merely choosing a more suitable animation will not make these moves functional. Evidence: [combo state](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Scripts/StateMachine/Attacks/string_combo_state.gd>), [main hit profile](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Resources/Character-MoveSet_Profiles/Main_character.tres>), [enemy attack wiring](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Scenes/Enemys/thug_mid.tscn:879>).

2. **Combo windows can interrupt attacks before their hit events. Confirmed timing mismatch; actual occurrence depends on input/update timing.** The first punch can chain from 0.36 seconds, but its hitbox activates at 0.38 seconds. An early queued punch can replace the animation before the strike occurs. Back kick has the same ordering problem when chaining is allowed. Clip length and state duration also differ substantially.

   The values below are current authored values, not proposed balance:

   | Player move | Clip length | State/step duration | Combo window | Hitbox activation |
   | --- | ---: | ---: | --- | --- |
   | Low jab, first combo step | 0.90 s | 0.61 s | 0.36–0.45 s | 0.38 s for 0.10 s |
   | Cross, combo step | 1.40 s | 0.93 s | 0.72–0.88 s | 0.733 s for 0.30 s |
   | Shovel hook, combo step | 1.267 s | 0.79 s | 0.52–0.64 s | None |
   | Kick, combo step | 1.633 s | 1.23 s | 0.65–0.79 s | 0.633 s for 0.30 s |
   | Back kick, combo step | 1.60 s | 1.41 s | 0.47–1.01 s | 0.50 s for 0.25 s |
   | Front teep, standalone | 1.50 s | 1.50 s | No chain in this state | None |

   Shortening recovery relative to a clip is not inherently wrong. It must be deliberate, and the visible strike, collision and next-action permission must stay aligned. Evidence: [combo resources](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Resources/ComboSteps/Punch_combo_step1.tres>), [player state wiring](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Scenes/Player/player.tscn:32179>).

3. **Enemy jab collision substantially outlasts its state. Confirmed authored values and code path.** The enemy jab starts its hitbox at approximately 0.533 seconds for **1.0 second**, while its attack state lasts **0.6 seconds**. No normal attack-state exit deactivates that hitbox. This permits active attack collision during subsequent movement/guard/recovery. The light attack permission also defaults to 0.75 seconds, so a limit of one committed attacker does not necessarily mean only one active damaging attack.

   End hitboxes on interruption and attack completion, protect against old timers deactivating newer activations, and make permission lifetime follow the actual attack. Retain a timeout as a fallback if useful. Evidence: [hitbox lifetime](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Scripts/Game-Wide/Hitboxes/hit_box.gd:81>), [enemy light state](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Scripts/Enemys/Enemy-StateMachnines/THUG-m/Attacks/e_C_attack_light.gd>).

4. **One strike can damage one opponent multiple times through different hurtboxes. Reproduced with a synthetic contact probe.** The hit counter uses each hurtbox's RID. Passing two different hurtboxes belonging to the same defender through one activation reduced health **100 → 85 → 70** for a 15-damage attack configured for one hit per target. This directly verifies the resolution behavior; it does not measure how often real animation overlaps produce it.

   Count against the defending combatant for normal attacks. If an attack intentionally supports multiple regions or repeated hits, encode that explicitly. Evidence: [hit resolution](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Scripts/Game-Wide/Hitboxes/hit_box.gd:112>).

5. **Player block reaction has both an animation error and a guard-coverage gap. Reproduced.** The player scene sets `animation_name` to `animations_extra/Block_impact`, but the state overwrites it with its default `default_block_anim = block_hit`. That animation does not exist. Entering a blocked reaction produced the missing-animation error.

   In the same probe, leaving guard cleared blocking; block-hit did not restore it. Release grace was 0.06 seconds and blockstun was 0.12 seconds. Advancing the combatant's timer by 0.07 seconds left guard inactive while still in the block-hit state. The enemy block-hit state already explicitly enables blocking, so the two sides differ.

   Wire the correct default reaction and keep the intended guard coverage throughout blockstun. Replace the heavy reaction placeholders (`Gardening` on the player and `Cow_milking` on the enemy) with appropriate clips. Evidence: [player block reaction](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Scripts/StateMachine/Damage_states/block_hit_state.gd:23>), [scene properties](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Scenes/Player/player.tscn:32273>).

6. **Gameplay has overlapping update and input paths. Confirmed code.** Player calls `state_machine.process_frame(delta)` from both `_process` and `_physics_process`. Guard-release timing therefore advances through both clocks. ComboInput polls attacks in `_process`, while movement/attack/combo states also push the same buttons into its history.

   Choose one physics update for gameplay timers and defensive decisions; keep visual-only updates separate. Record each input once, then let states consume it. Preserve the current command mapping and sequence semantics initially. Also fix `late_chain_grace`: the combo returns to idle immediately when total time is reached without a queued input, so it does not actually wait through the advertised grace period. Evidence: [player updates](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Scripts/Player/player.gd:127>), [combo input](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Scripts/Player/player_combat.gd>), [string transition logic](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Scripts/StateMachine/Attacks/string_combo_state.gd:49>).

7. **Combat feedback has two owners. Confirmed code.** HitBox applies hitstop and shake itself, and CombatFX also subscribes to the same signal and applies those effects. Disabling CombatFX's toggles therefore does not suppress the direct HitBox calls. Also, `hit_landed` emits even when the defender ignores damage through invulnerability.

   Let hit resolution report whether the contact was hit, blocked or ignored, then have CombatFX own feedback once. Preserve the chosen feel while removing duplicate triggers. `hitstop_frames` is authored but the feedback path reads `hitstop_sec`; consolidate this after auditing references. Evidence: [direct effects](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Scripts/Game-Wide/Hitboxes/hit_box.gd:38>), [CombatFX](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Autoloads/Combat/CombatFX.gd:39>).

8. **Both enemies report a missing node during startup. Reproduced in the normal combat launch.** `thug_mid.gd` looks up `$AIBrain`; the scene node is `AI_brain`. Correct the reference or remove it if unused. The independently attached brain still runs, so this finding is a wiring error, not evidence that all enemy AI is disabled. Evidence: [enemy reference](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Scripts/Enemys/EnemyScripts/Thug_mid/thug_mid.gd:36>).

**Fight parameters need an explicit design contract.**

Keep the present punch/kick commands, combo branches, guard, dodge and enemy-role behavior. Make the following decisions visible in a small move sheet before tuning:

| Decision | Current behavior or ambiguity | What to settle |
| --- | --- | --- |
| Damage and block damage | Damage is resource-driven; blocking hardcodes 20% damage and has no facing/height test in resolution | Specify whether omnidirectional guard and lethal chip are intended for this slice. Preserve them until deliberately changed. |
| Stun | Hitstun is physics frames; most durations and windows are seconds | Use one authoring convention or explicit conversion, at a fixed physics rate. |
| Knockback | Attack-local vector is transformed by the Combatant basis and divided by stun duration; character visuals rotate separately | Define vector units and the authoritative facing transform; test both sides and after target changes. |
| Dodge | Main player scene lasts 1.0 s, default invulnerability is 0.05–0.20 s; controller velocity is zeroed | Establish whether this is an evasive pose or a translating step. If it should move, author collision-body displacement to match the clip. |
| AI attack reach | AI ranges, hitbox geometry, animation reach and state timers are separate | Measure actual contact range per move before changing AI range bands. |
| Group pressure | One committed attacker by default, plus roles, recovery, gaps and local cooldowns | Tune these together after attacks terminate correctly. |
| Camera and controls | Active profile uses dynamic framing with legacy side-view movement | Finalize this pairing first. Keep the orbit mode available for a later comparison. |

For each move, record startup, active window, recovery, earliest legal chain, range, damage, hitstun, blockstun, knockback and interruption cleanup. Include player and enemy moves. Start with the current values, correct impossible/missing timing, then adjust feel one category at a time.

Do not finalize a universal balance number without playtesting. Measure time to defeat an idle opponent, time survived against one/two attackers, successful versus ignored inputs, unintended repeat damage, and whether a player can recognize and punish a heavy attack.

**Integration gaps beyond combat.**

- **Defeat currently terminates at a dead-end screen.** The practice encounter routes loss to `GAME_OVER.tscn`, which contains only a label. Add retry and return/load choices with explicit reset behavior. KOState also has its own delayed scene reload; its configured Combatant path is resolved from the player despite being authored like a state-relative path. Give encounter flow sole responsibility for outcomes. [game-over scene](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Scenes/Menus_UI/GAME_OVER.tscn>), [KO behavior](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Scenes/Player/knocked_out.gd>).
- **Practice and story combat share several owners.** GameManager mode, player flags, TrainingFlow, two entry components, PracticeTimer and EncounterBase all participate. The main scene contains both an interaction trigger and an overlapping area entry with the same entrance ID. Choose one canonical transition function, with thin entry adapters if both interaction styles are still needed.
- **Exiting training disables the entrance regardless of result.** This session-only dictionary is neither saved nor restored. Loading a pre-fight save after a victory can leave the entrance disabled in memory even when the restored world says the fight is available. Stopping the training prompt also disables the entrance without setting the victory flag. Make entry availability follow a clear, restorable result policy. [TrainingFlow](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Autoloads/Combat/training_flow.gd:31>).
- **Training parameters are split.** TrainingFlow receives a prompt interval, but PracticeTimer reads its own scene export (currently 1300 seconds). Its “freeze gameplay” implementation only locks player input; enemies continue processing. Consolidate interval ownership and freeze the intended simulation scope. [practice timer](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Scenes/Levels/practice_timer.gd>).
- **Save loading can evaluate partially restored state.** World load emits time/flag signals before story events and quests are restored. Quest load rechecks inventory before inventory is restored. Concrete risk: save with an incomplete purchase quest, buy the item, then load the earlier save; the restored quest can observe the later inventory and complete before inventory rolls back. Restore raw data with reactions suspended, then perform one final rebuild/reconciliation. Treat scene startup, overlays, root-level service UI and transient input/mode state as part of this process. [restore order](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Autoloads/save_manager.gd:83>), [quest restore and inventory reconciliation](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Autoloads/QuestManager.gd:300>).
- **Limited stock is mutated in resource definitions and omitted from saves.** Inventory/money are persisted; remaining stock is not. Separate authored stock from runtime counts keyed by shop/entry identity, and restore them together. Avoid a large economy framework; one transaction method and a small stock-state dictionary are enough. [purchase mutation](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Scripts/Menu_UI/placeholder_shop_ui.gd:128>), [save payload](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Autoloads/save_manager.gd:122>).
- **Quest names and semantics need alignment.** `BUY_ITEM` can complete merely by owning the item, including items acquired earlier or as rewards. The cola quest text mentions the morning rumour, but its purchase objective has no flag requirement enforcing that order. The flyer quest describes heading to the park, but that objective is optional; buying milk and completing the conversation can finish it first. Decide whether the intended requirement is purchase, possession, or arrival, then make text and resources agree.
- **“Next day” is not a full calendar.** WorldState has time blocks but no day counter; QuestManager falls back to day 0. A queued NEXT_DAY request made in morning with a morning requirement is excluded whenever the current block equals its queued block, so it cannot trigger on a later morning through this logic. Runtime time-setting producers found were debug controls. Either provide a simple player-facing advance-time action plus a real day counter, or keep the first slice within one block. [queued event trigger](<C:/Users/'/Desktop/Current_Projects/Game_Dev/Godot_Dev/3D-Practice/bathhouse-game-(copy)/Scripts/StoryEvents/StoryEventManager.gd:323>).
- **Input coverage and menu behavior need a deliberate release pass.** Guard and Dodge lack keyboard bindings; journal is keyboard-only. “Exit to Menu” currently quits, like “Exit Game.” Keep debug tools available for development but gate their controls for the external slice build.

**Where to streamline while keeping functionality.**

The useful architecture is already present: scene-based actors, resources for authored data, a shared State API, Combatant for health/hit resolution, and separate encounter coordination responsibilities. Retain these. Flattening all coordinators into one large manager or replacing the state machine would increase risk.

| Simplification | Smallest useful change | Preservation check |
| --- | --- | --- |
| Input and update ownership | One input recorder and one gameplay clock | Existing command sequences resolve once; guard/dodge timing is stable across render rates. |
| Repeated combat movement | Share target/camera basis calculation, guard speed and attack-input resolution; retain state nodes and exports initially | Forward/back/side movement works on both sides with both supported movement styles. |
| Attack/reaction duplication | Share lifecycle, payload parsing and hitbox cleanup; keep authored timing/animation differences as data | Normal hit, block, interruption, gravity and KO retain their intended differences. |
| AI profile copying | Resolve one effective profile, with a default profile when none is assigned | Current resources produce the same behavior; existing scene fallback overrides are migrated explicitly. |
| Feedback duplication | CombatFX owns presentation from accepted hit results | One effect per accepted hit; toggles work. |
| Mode/encounter flow | One owner for enter, exit, retry, player locking and camera restoration | Both practice and story entry return to the correct location/state. |
| Shop UI coupling | Move purchase mutation to a service method; define setup/close contract for service UIs | Existing store and vending interfaces keep their behavior. |
| Persistence | Staged load with one final reconciliation and explicit transient reset | Loading earlier/later saves restores the same world regardless of the current session. |
| Authoring clutter | Distinguish active and reserved profile fields; validate resource/animation/state references | Designers do not tune ignored values or select null states. |

The 951-line AI brain contains substantial duplicated fallback/profile configuration as well as actual behavior. Removing that duplication is more useful now than adopting a new AI architecture. The 602-line NPC base combines model/camera binding, dialogue lifecycle, quest notifications and schedules; extract a focused helper only when modifying that area, rather than splitting everything during the combat pass.

The player scene embeds extensive animation data. After wiring is stable, external animation libraries can make changes easier to review. Preserve custom method tracks and scene paths during extraction. Do not mass-rename assets or reimport animations as routine cleanup.

Keep the debug menu as a development aid. Archive old prototypes only after reference searches establish they are unused. Many addon and project files were already modified or untracked at review start; establish a recoverable baseline before refactoring, and keep dependency changes separate from gameplay changes.

**Recommended vertical slice and milestone order.**

Target a roughly **10–15 minute first-time playthrough** as a scope proposal, not an estimate of current content duration:

1. Arrive in a small, readable town/bathhouse area with movement and interaction prompts.
2. Meet Joe and the fisherman; use the existing “Ask Around Town” quest to earn the currently authored 100-money reward.
3. Buy the cola, or make the flyer/milk errand the chosen authored route. Select a clear primary route while preserving alternative content.
4. Reach the park and understand why the fight is available.
5. Fight the existing two thugs, after validating each mechanic in a single-enemy test setup.
6. Win, return near the entrance, and hear Joe's post-fight response.
7. Save and reload with the defeated encounter, quest state, inventory and world response preserved.
8. Lose and retry without restarting the application or using debug tools.

If the bathhouse is central to the game's identity, make the arrival or ending beat happen there. Reuse its existing conversation content before introducing another gameplay system.

| Milestone | Work | Done when |
| --- | --- | --- |
| 1. Establish a reliable baseline | Fix missing node/animation references, single-hit resolution, block continuity, update/input ownership, hitbox cleanup and duplicate feedback | Focused combat checks pass and entering the encounter produces no project runtime errors. |
| 2. Complete the move set | Wire all reachable strikes; replace reaction/dodge placeholders; align clip, hitbox, combo and permission timing | Every advertised move hits correctly or intentionally whiffs, chains as documented, and leaves no active collision on interruption. |
| 3. Tune one opponent | Measure ranges, startup/recovery, guard/chip, dodge, knockback and punish windows; provide deterministic dummy modes | A player can explain why they hit, missed, blocked or were punished without reading debug logs. |
| 4. Tune the two-enemy fight | Keep one committed attacker initially; tune role rotation/gaps; validate lane checks and dynamic framing | No residual overlapping attacks, persistent ally-screening stalls, abrupt target flips or unreadable threats. Check facing convention before enabling angle checks. |
| 5. Close the story loop | Choose the route, give clear quest prompts, implement retry/return, simplify entry/outcome ownership | Fresh start → quest → fight → aftermath works without debug actions, including defeat. |
| 6. Stabilize persistence | Stage restoration, persist stock and resolve entrance/transient reset behavior | Pre-fight and post-fight saves restore correctly from either current state and after an application restart. |
| 7. Package and playtest | Complete chosen device bindings, menu labels, hit sound/feedback, route art/audio and debug gating | An external tester can complete the exported slice with no developer explanation. |

Do milestones 1 and 2 together in small move-by-move changes. After the first functioning move, connect the simplest end-to-end route early; do not wait for all polish to discover flow problems. Return for broader fight tuning once that loop is reachable.

Preserve behavior during structural changes; separate intentional balance/animation changes into reviewable passes. Defer new enemy archetypes, additional group mechanics, advanced reward categories, selling, broad economy expansion, full schedule simulation, and further camera experimentation until this loop passes.

**Focused verification checklist.**

- One activation touching head and torso causes one intended hit; repeated hits occur only when authored.
- Hitbox ends on recovery, cancellation, hitstun and KO; reactivation is not ended by an older timer.
- All reachable player/enemy attacks have valid animation/hitbox/data references.
- Early, in-window and late combo inputs behave as documented; one physical press creates one input record.
- Guard remains valid through block impact; releasing guard has one predictable grace period.
- Invulnerable contact does not produce normal hit feedback; KO resolves once.
- Jab, kick and heavy reach match visuals and AI decisions, from either side and after a target switch.
- Fight retry restores health, state machines, targets, roles, cooldowns, hitboxes and camera.
- Pause/journal/training prompts cannot leave the player frozen while enemies attack unintentionally.
- Insufficient-money purchase changes nothing; successful purchase updates money/items/stock/progress exactly as intended.
- Load an earlier incomplete quest after obtaining its required item; it stays incomplete when the save lacks that item/progress.
- Load before and after victory in the same session and after restart; entry availability matches the save.
- Post-fight dialogue and schedules reflect the restored world; rewards are not duplicated.
- Complete one exported playthrough using each supported input device without debug controls.

The immediate implementation target is a complete, reliable combat exchange embedded in a short playable loop. The project already has most of the surrounding machinery; finishing and simplifying the connections will move it toward a vertical slice faster than adding more systems.
