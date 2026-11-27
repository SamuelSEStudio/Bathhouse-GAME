extends Resource
class_name MenuMap
## A map entry editable in the main menu's Inspector.

@export var display_name: String = "Map"
@export_file("*.tscn") var scene_path: String = ""
