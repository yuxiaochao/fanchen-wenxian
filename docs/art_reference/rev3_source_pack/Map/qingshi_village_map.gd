class_name QingshiVillageMap
extends Node2D
## 阶段 C 正式青石村样板地图主脚本（1600x1024 / 50x32 瓦片，编辑器可直接编辑）

const MAP_PIXEL_SIZE: Vector2 = Vector2(1600, 1024)
const DEFAULT_SPAWN: Vector2 = Vector2(704, 520)

@onready var y_sort_objects: Node2D = $YSortObjects
@onready var player_anchor: Node2D = $YSortObjects/Player
@onready var npcs_root: Node2D = $YSortObjects/NPCs


func get_map_size() -> Vector2:
	return MAP_PIXEL_SIZE


func mount_player(player_node: Node2D, spawn_pos: Vector2 = DEFAULT_SPAWN) -> void:
	if player_node.get_parent() != null:
		player_node.get_parent().remove_child(player_node)
	player_anchor.add_child(player_node)
	player_node.position = spawn_pos
