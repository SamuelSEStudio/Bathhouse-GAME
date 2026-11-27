# Project Tree

Curated tree of project-owned folders and important files. This omits `.git/`, `.godot/`, generated `.uid` files, most `.import` files, and deep addon internals.

```text
bathhouse-game-(copy)/
|-- README.md
|-- LICENSE
|-- project.godot
|-- icon.svg
|-- addons/
|   |-- dialogic/                         # Dialogic plugin dependency
|   `-- mixamo_animation_retargeter/      # Mixamo retargeting plugin dependency
|-- Assets/
|   |-- models/
|   |   |-- building_square.glb
|   |   `-- levels.86-presolid2.glb
|   `-- textures/
|       `-- grids/                        # Prototype/grid textures
|-- Autoloads/
|   |-- game_manager.gd
|   |-- service_manager.gd
|   |-- save_manager.gd
|   |-- QuestManager.gd
|   |-- Combat/
|   |   |-- CameraShake.gd
|   |   |-- CombatFX.gd
|   |   |-- Hitstop.gd
|   |   `-- training_flow.gd
|   |-- Journal/
|   |   |-- player_collection.gd
|   |   `-- player_inventory.gd
|   `-- WorldState/
|       `-- world_state.gd
|-- Dialogic_stuff/
|   |-- Characters/                       # Dialogic character definitions
|   |-- Timeline/
|   |   |-- BathHouse/
|   |   |-- Construction/
|   |   |-- Player/
|   |   |-- StoreOwners/
|   |   |-- StoryEvents/
|   |   |-- Thugs/
|   |   `-- Townspeople/
|   `-- VN-style.tres
|-- Menus/
|   `-- pause_menu_ui.tscn
|-- Resources/
|   |-- Attack_gameplay_data/
|   |-- Attack_info/
|   |-- Character-Hurtbox_Profiles/
|   |-- Character-MoveSet_Profiles/
|   |-- ComboSteps/
|   |-- EncounterProfiles/
|   |-- NPCprofiles/
|   |   |-- BathhouseFolk/
|   |   |-- ConstructionWorkers/
|   |   |-- DialogueRules/
|   |   |-- Enemy Profiles/
|   |   |-- StoreOwners/
|   |   |-- Thugs/
|   |   `-- Townsfolk/
|   |-- Quests/
|   |-- Schedules/
|   |   `-- Packages/
|   |-- Services/
|   |-- Shop/
|   |   |-- Items/
|   |   `-- StockEntries/
|   `-- StoryEvents/
|-- Scenes/
|   |-- Cameras/
|   |   `-- fight_cam_2d.tscn
|   |-- CharacterNodes/
|   |   |-- AttackData.tscn
|   |   |-- combatant.tscn
|   |   |-- hit_box.tscn
|   |   `-- hurt_box.tscn
|   |-- Enemys/
|   |   |-- e_combat_knocked_out.gd
|   |   `-- thug_mid.tscn
|   |-- GameWide/
|   |   |-- Hitboxes/
|   |   `-- Hurtboxes/
|   |-- Interactables/
|   |   |-- cinematic_interactable_base.tscn
|   |   |-- save_point.tscn
|   |   |-- simple_interactable_base.tscn
|   |   `-- vending_machine.tscn
|   |-- Levels/
|   |   |-- 3d_level.tscn
|   |   |-- cameratest.tscn
|   |   |-- world_park_practice.gd
|   |   `-- world_park_practice.tscn
|   |-- Menus_UI/
|   |   |-- GAME_OVER.tscn
|   |   |-- HealthDisplay.tscn
|   |   |-- Placeholder_shop_ui.tscn
|   |   |-- save_point_menu.tscn
|   |   |-- shop_item_row.tscn
|   |   `-- training_prompt_ui.tscn
|   |-- NPCS/
|   |   |-- NPC_Generic.tscn
|   |   |-- PlacementMarker.tscn
|   |   |-- NPC_Visuals/
|   |   `-- misc/
|   |-- Player/
|   |   |-- animations_extra.tscn
|   |   |-- knocked_out.gd
|   |   `-- player.tscn
|   |-- Prototype-models/
|   |-- StoryEvents/
|   |   `-- FestivalDaySetup.tscn
|   `-- UI/
|       `-- Journal/
|-- Scripts/
|   |-- health_display.gd
|   |-- Enemys/
|   |   |-- Enemy-StateMachnines/
|   |   `-- EnemyScripts/
|   |-- Game-Wide/
|   |   |-- Combat/
|   |   |-- Encounter/
|   |   |-- Hitboxes/
|   |   |-- HurtBoxes/
|   |   |-- Quests/
|   |   |-- Save/
|   |   |-- StoryEvents/
|   |   `-- Tools/
|   |-- Menu_UI/
|   |-- NPCS/
|   |   `-- Scheduling/
|   |-- Player/
|   |-- Service/
|   |-- StateMachine/
|   |   |-- Attacks/
|   |   |-- Combat_Movement/
|   |   |-- Damage_states/
|   |   `-- General Movement/
|   |-- StoryEvents/
|   |-- TODO-Enemy/
|   `-- UI/
|       `-- Journal/
|-- export_templates/
|-- feature_profiles/
|-- script_templates/
`-- text_editor_themes/
```

## Dependency And Generated Folders

- `.godot/` is the local Godot editor/import cache and should not be treated as source documentation.
- `addons/dialogic/` and `addons/mixamo_animation_retargeter/` are plugin dependencies. Project-specific dialogue data is in `Dialogic_stuff/`.
- `.uid` and `.import` files are Godot metadata. They are useful to the editor but omitted from this human-facing tree.
