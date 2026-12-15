class_name SwapLevel
extends Node3D

## Put this on a level's root node. The Game autoload reads it for the HUD.

@export var level_name := "UNTITLED"
@export_multiline var hint := ""
## How many shots the player gets. Every shot counts, hit or miss. -1 = unlimited.
@export var shots := -1
