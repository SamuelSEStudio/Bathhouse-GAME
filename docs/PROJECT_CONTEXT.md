# Project Context

## Overview

`Bathhouse-GAME (Copy)` is a Godot 4.6 project using Forward Plus rendering. The current project shape suggests a 3D bathhouse/town prototype with NPC dialogue, world-state progression, service/shop interactions, a journal, quests, story events, saving, and a practice combat system.

The project is built around Godot scenes and resources, with most gameplay behavior in GDScript. Dialogic is installed for dialogue timelines, and Mixamo animation retargeting is present as an addon.

## Runtime Architecture

The active runtime services are registered as autoloads in `project.godot`:

- `Dialogic` - Dialogic game handler from `addons/dialogic`.
- `GameManager` - broad runtime coordinator for dialogue state, practice mode, camera switching, and NPC dialogue helpers.
- `Hitstop_Loader`, `CameraShake_Loader`, `CombatFx_Loader` - combat feedback helpers.
- `TrainingFlow` - training/practice flow support.
- `World_State` - time block, story flags, NPC meeting/talk memory, dialogue-rule memory, and save/load state.
- `SaveManager` - save/load orchestration, save-point support, autosave hooks, and restoration of world/player systems.
- `QuestManager` - quest activation, objective progress, completion, rewards, and quest save/load state.
- `ServiceManager` - opens active NPC services, service definitions, shops, and service UI while managing player input locking.
- `StoryEventManager` - story event queue/runtime management.
- `PlayerInventory` - money and item counts.
- `PlayerCollection` - collectible unlock tracking.

## Gameplay Systems

Player behavior is centered on `Player`, `ComboInput`, and `DefenceInterpreter`, with scene wiring in `Scenes/Player/player.tscn`. Combat movement and attacks are modeled as state-machine states under `Scripts/StateMachine/`.

NPCs use `NPCBase`, `NPCProfile`, `NPCDialogueRouter`, `NPCDialogueRule`, and scheduling resources. Profiles and dialogue rules live under `Resources/NPCprofiles/`, while schedules and schedule packages live under `Resources/Schedules/`.

Combat data is resource-driven. Attack, hit, hurtbox, combo, encounter, and move-set data live under `Resources/`, while runtime combat components live under `Scripts/Game-Wide/Combat/`, `Scripts/Game-Wide/Hitboxes/`, and `Scripts/Game-Wide/HurtBoxes/`.

Story progression is split between world flags, quest definitions, story-event definitions, Dialogic timelines, and scene-level story event roots.

## Dialogue And Narrative Data

Dialogic configuration is stored in `project.godot`. Project dialogue content lives mainly in:

- `Dialogic_stuff/Characters/`
- `Dialogic_stuff/Timeline/BathHouse/`
- `Dialogic_stuff/Timeline/Construction/`
- `Dialogic_stuff/Timeline/Player/`
- `Dialogic_stuff/Timeline/StoreOwners/`
- `Dialogic_stuff/Timeline/StoryEvents/`
- `Dialogic_stuff/Timeline/Thugs/`
- `Dialogic_stuff/Timeline/Townspeople/`

Dialogic addon internals live under `addons/dialogic/` and should generally be treated as third-party/plugin code.

## Current Repository State

This documentation was created against the current working tree, not a clean commit. The repository already had uncommitted changes in project settings, scenes, scripts, resources, and newly added systems such as journal, quests, save, services, story events, and interactables.
