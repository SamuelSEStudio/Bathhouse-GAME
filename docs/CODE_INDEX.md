# Code Index

## Autoload Services

- `Autoloads/game_manager.gd` - `GameManager`; coordinates active NPC dialogue, camera changes, practice mode, and animation helpers.
- `Autoloads/WorldState/world_state.gd` - `WorldState`; stores time block, story flags, NPC memory, dialogue-rule state, and world save data.
- `Autoloads/save_manager.gd` - `SaveManager`; handles manual saves, autosaves, load flow, save-point anchors, and restoration hooks.
- `Autoloads/QuestManager.gd` - `QuestManagerService`; starts quests, tracks objective progress, grants rewards, and serializes quest state.
- `Autoloads/service_manager.gd` - `ServiceManagerService`; opens services/shops from NPC profiles or service ids and manages service UI state.
- `Autoloads/Journal/player_inventory.gd` - `PlayerInventory`; tracks money and item counts.
- `Autoloads/Journal/player_collection.gd` - `PlayerCollection`; tracks unlocked collectibles.
- `Autoloads/Combat/Hitstop.gd` - `Hitstop`; combat freeze-frame feedback.
- `Autoloads/Combat/CameraShake.gd` - `CameraShake`; camera shake feedback.
- `Autoloads/Combat/CombatFX.gd` - `CombatFX`; combat visual/audio effect coordination.
- `Autoloads/Combat/training_flow.gd` - training/practice flow support.

## Player And UI

- `Scripts/Player/player.gd` - `Player`; main player controller.
- `Scripts/Player/player_combat.gd` - `ComboInput`; combo and combat input helper.
- `Scripts/Player/DefenseInterpreter.gd` - `DefenceInterpreter`; defensive/combat interpretation support.
- `Scenes/Player/knocked_out.gd` - `KOState`; player knocked-out state.
- `Scripts/health_display.gd` - `HealthDisplay`; UI health display bound to a combatant.
- `Scripts/Menu_UI/pause_menu_ui.gd` - `PauseMenuUI`; pause menu behavior.
- `Scripts/Menu_UI/training_prompt_ui.gd` - `TrainingPromptUI`; training prompt UI.
- `Scripts/UI/Journal/journal_menu_ui.gd` - `JournalMenuUI`; status, inventory, quests, and collection journal menu.

## State Machine And Player Combat

- `Scripts/StateMachine/StateClass.gd` - `State`; base state abstraction.
- `Scripts/StateMachine/state_machine.gd` - state machine controller.
- `Scripts/StateMachine/General Movement/` - normal movement states such as idle, move, jump, and fall.
- `Scripts/StateMachine/Combat_Movement/` - practice combat movement states: idle, forward, backward, sidestep, dodge, guard, jump, and fall.
- `Scripts/StateMachine/Attacks/` - player combat attack states: jab, straight, kick, front kick, back kick, and string combos.
- `Scripts/StateMachine/Damage_states/` - player hit and block-hit reaction states.

## Combat Data And Collision

- `Scripts/Game-Wide/Combat/Combatant.gd` - `Combatant`; health/combatant runtime component.
- `Scripts/Game-Wide/Combat/Attack_data.gd` - `AttackData`; attack data resource.
- `Scripts/Game-Wide/Combat/AttackAsset.gd` - `AttackAsset`; attack asset wrapper.
- `Scripts/Game-Wide/Combat/HitProfile.gd` - `HitProfile`; hit behavior data.
- `Scripts/Game-Wide/Combat/HurtboxProfile.gd` - `HurtProfile`; hurtbox profile data.
- `Scripts/Game-Wide/Combat/HitContext.gd` - `HitContext`; hit resolution context.
- `Scripts/Game-Wide/Combat/StringComboStep.gd` - `StringComboStep`; combo step data.
- `Scripts/Game-Wide/Hitboxes/` - hitbox runtime, dynamic applier, and auto setup.
- `Scripts/Game-Wide/HurtBoxes/` - hurtbox runtime, region specs, and auto setup.

## Enemies And Encounters

- `Scripts/Enemys/EnemyScripts/Thug_mid/` - `ThugMid`, `ThugMidAIBrain`, and `ThugAIProfile`.
- `Scripts/Enemys/Enemy-StateMachnines/THUG-m/` - enemy attack, movement, guard, dodge, hit-react, and block-hit states.
- `Scenes/Enemys/e_combat_knocked_out.gd` - `EnemyKOState`; enemy knocked-out state.
- `Scripts/Game-Wide/Encounter/EncounterBase.gd` - `EncounterBase`; base encounter behavior.
- `Scripts/Game-Wide/Encounter/practice_encounter.gd` - `Practice_Encounter`; practice encounter behavior.
- `Scripts/Game-Wide/Encounter/EncounterCombatDirector.gd` - `EncounterCombatDirector`; encounter combat orchestration.
- `Scripts/Game-Wide/Encounter/EnemyAttackCoordinator.gd` - `EnemyAttackCoordinator`; attack turn/permission coordination.
- `Scripts/Game-Wide/Encounter/EnemyEngagementCoordinator.gd` - `EnemyEngagementCoordinator`; enemy engagement coordination.
- `Scripts/Game-Wide/Encounter/EnemyRoleCoordinator.gd` - `EnemyRoleCoordinator`; enemy role assignment.
- `Scripts/Game-Wide/Encounter/EncounterCameraCoordinator.gd` - `EncounterCameraCoordinator`; encounter camera control.
- `Scripts/Game-Wide/Encounter/SoftLockCoordinator.gd` - `SoftLockCoordinator`; soft-lock targeting support.

## NPCs, Dialogue, And Scheduling

- `Scripts/NPCS/NPC-base.gd` - `NPCBase`; NPC interaction, profile, dialogue camera, visual model, and schedule integration.
- `Scripts/NPCS/NPCProfile.gd` - `NPCProfile`; NPC data resource.
- `Scripts/NPCS/NPCDialogueRouter.gd` - `NPCDialogueRouter`; resolves which dialogue should play.
- `Scripts/NPCS/NPCDialogueRule.gd` - `NPCDialogueRule`; rule data for timeline selection.
- `Scripts/NPCS/Scheduling/NPCSchedule.gd` - `NPCSchedule`; schedule resource.
- `Scripts/NPCS/Scheduling/NPCSchedulePackage.gd` - `NPCSchedulePackage`; schedule package data.
- `Scripts/NPCS/Scheduling/NPCScheduleMarker.gd` - `NPCScheduleMarker`; world marker for NPC placement/scheduling.
- `Scripts/NPCS/Scheduling/TimeBlockDebug.gd` - `TimeBlockRuntimeDebug`; debug support for time blocks.

## Quests, Story Events, And Saving

- `Scripts/Game-Wide/Quests/` - quest definitions, objective definitions, reward definitions, registry, runtime state, and enum types.
- `Scripts/StoryEvents/StoryEventManager.gd` - story event queue/runtime manager autoload.
- `Scripts/StoryEvents/StoryEventDefinition.gd` - `StoryEventDefinition`; story event data resource.
- `Scripts/StoryEvents/StoryEventRoot.gd` - `StoryEventRoot`; scene root for story event behavior.
- `Scripts/StoryEvents/StoryEventDialogueBridge.gd` - `StoryEventDialogueBridge`; bridge between story events and dialogue.
- `Scripts/Game-Wide/StoryEvents/StoryEventQueueRequest.gd` - `StoryEventQueueRequest`; queued story event request data.
- `Scripts/Game-Wide/Save/save_point.gd` - `SavePoint`; save point interactable/runtime anchor.

## Services, Shops, And Interactables

- `Scripts/Service/ServiceDefinition.gd` - `ServiceDefinition`; service data.
- `Scripts/Service/ServiceRegistry.gd` - `ServiceRegistry`; service lookup registry.
- `Scripts/Service/ShopDefinition.gd` - `ShopDefinition`; shop data.
- `Scripts/Service/ShopItemDefinition.gd` - `ShopItemDefinition`; shop item data.
- `Scripts/Service/ShopStockEntry.gd` - `ShopStockEntry`; shop stock data.
- `Scripts/Menu_UI/placeholder_shop_ui.gd` - `PlaceholderShopUI`; current shop UI.
- `Scripts/Menu_UI/shop_item_row.gd` - `ShopItemRow`; individual shop row UI.
- `Scripts/Menu_UI/save_point_menu.gd` - `SavePointMenu`; save point menu UI.
- `Scripts/Game-Wide/Tools/interactable.gd` - `InteractableObject`; base interactable behavior.
- `Scripts/Game-Wide/Tools/simple_interactable.gd` - `SimpleInteractable`; simple interaction wrapper.
- `Scripts/Game-Wide/Tools/service_interactable.gd` - `ServiceInteractable`; service-opening interactable.
- `Scripts/Game-Wide/Tools/cinematic_interactable.gd` - `CinematicInteractable`; cinematic interaction trigger.
- `Scripts/Game-Wide/Tools/use_object.gd` - `UseObject`; object use behavior.

## Major Data Folders

- `Resources/Attack_gameplay_data/`, `Resources/Attack_info/`, `Resources/ComboSteps/` - attack and combo data.
- `Resources/Character-Hurtbox_Profiles/`, `Resources/Character-MoveSet_Profiles/` - character combat profile data.
- `Resources/EncounterProfiles/` - encounter combat data.
- `Resources/NPCprofiles/` - NPC profiles and dialogue rules.
- `Resources/Schedules/` - NPC schedules and packages.
- `Resources/Quests/` - quest registry and quest resources.
- `Resources/Services/`, `Resources/Shop/` - service/shop definitions, items, and stock.
- `Resources/StoryEvents/` - story event definitions.

## Dialogic Content

- `Dialogic_stuff/Characters/` - project dialogue character definitions.
- `Dialogic_stuff/Timeline/` - project timelines grouped by BathHouse, Construction, Player, StoreOwners, StoryEvents, Thugs, and Townspeople.
- `Dialogic_stuff/VN-style.tres` - Dialogic visual novel style used by the project.
