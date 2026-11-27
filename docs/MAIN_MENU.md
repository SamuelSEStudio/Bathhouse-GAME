# Main menu

Run the project (F6 only runs the scene currently open; F5 uses the start scene) to open `Menus/main_menu.tscn`.

- **Village** opens a map list containing `map hi;;.tscn`, the separate **Hill Village - Walkable Prototype**, and `Scenes/Levels/3d_level.tscn`. See [Hill Village Prototype](HILL_VILLAGE_PROTOTYPE.md) for its inspection controls and editing notes.
- **Fight** opens a map list containing `Scenes/Levels/world_park_practice.tscn`.
- Select a map to load it. Back or Escape returns to the first menu.
- **Exit** closes the game. The shared pause menu's **Exit to Menu** returns to the main menu, including in `map hi;;`.

## Editing in Godot

Open `Menus/main_menu.tscn` and select **MainMenu**. Expand **Village Maps** or **Fight Maps** to edit, add, remove or reorder `MenuMap` resources. Each entry has a display name and a scene file picker. Use a new resource for each new map; use **Make Unique** when duplicating an entry you want to edit independently. Maps use file paths so opening the main menu does not load all of the maps into memory.

The root Inspector also exposes category headings, empty-list/error messages and the Back input action. Edit the **Title**, **VillageButton**, **FightButton**, **ExitButton** and **BackButton** nodes for their displayed text. Change **Background** for the background colour, **Content** and the containers for layout/spacing, and the root's **Theme** resource for fonts, button colours and focus styling. **MapButtonTemplate** is hidden and duplicated for map entries; edit it to change all map buttons.

The shared pause menu exposes **Main Menu Scene Path** if the menu is moved later. Update the project's Application > Run > Main Scene setting too.

Returning to the menu clears transient pause, slow motion, dialogue and training-return state. Existing world progression and saves are retained. Direct arena launches return to the main menu if the arena invokes its existing training-exit flow.
