# Bathhouse-GAME (Copy)

Godot 4.6 3D practice project using the Forward Plus renderer. The project combines exploration, NPC dialogue, schedule-driven world state, service/shop interactions, quests, story events, saving, and a lane-style practice combat prototype.

## Project Snapshot

- Engine config: `project.godot`
- Main scene: `Menus/main_menu.tscn` (see [Main Menu](docs/MAIN_MENU.md) for editing maps and appearance)
- Dialogue plugin: Dialogic, with project timelines under `Dialogic_stuff/Timeline/`
- Core gameplay code: `Scripts/`
- Runtime singletons: `Autoloads/` plus selected manager scripts referenced from `project.godot`
- Scenes: `Scenes/`
- Data/resources: `Resources/`

## Documentation

- [Project Context](docs/PROJECT_CONTEXT.md) - architecture overview and runtime systems.
- [Code Index](docs/CODE_INDEX.md) - grouped index of important scripts, classes, and responsibilities.
- [Project Tree](docs/PROJECT_TREE.md) - curated tree of project-owned folders and key files.
- [Future Work](docs/FUTURE_WORK.md) - planned aspects, placeholders, TODOs, and next steps by system.

## Main Systems

- Player controller and combat input live in `Scripts/Player/` and `Scenes/Player/`.
- State-machine gameplay states live in `Scripts/StateMachine/`, with separate movement, combat movement, attack, and damage-state folders.
- NPC profiles, dialogue routing, and scheduling live in `Scripts/NPCS/` and `Resources/NPCprofiles/`.
- World state, saving, quests, story events, inventory, and collection tracking are handled by autoload services.
- Combat data, hitboxes, hurtboxes, encounters, and enemy behavior are split across `Scripts/Game-Wide/`, `Scripts/Enemys/`, `Resources/`, and `Scenes/Enemys/`.

## Notes

This documentation describes the current working tree. At the time it was created, the repository already contained uncommitted gameplay, scene, resource, and project setting changes.
