extends Node2D
## 《凡尘问仙》游戏主场景总入口：组装地图构建器、玩家实体、世界飘字特效层与统一东方仙侠 UI

var world_builder: WorldMapBuilder
var player: PlayerController
var float_text_layer: Node2D
var ui_manager: UIManager


func _ready() -> void:
	world_builder = WorldMapBuilder.new()
	world_builder.name = "WorldMapBuilder"
	add_child(world_builder)

	player = PlayerController.new()
	player.name = "Player"

	float_text_layer = Node2D.new()
	float_text_layer.name = "FloatingTextLayer"
	float_text_layer.z_index = 50
	add_child(float_text_layer)

	ui_manager = UIManager.new()
	ui_manager.name = "UIManager"
	add_child(ui_manager)

	EventBus.map_change_requested.connect(_on_map_change_requested)
	EventBus.floating_text_requested.connect(_on_floating_text_requested)

	AudioManager.play_bgm("title")


func _exit_tree() -> void:
	if is_instance_valid(player) and player.get_parent() == null:
		player.free()
	UITheme._cached_theme = null


func _on_map_change_requested(map_id: String, spawn_pos: Vector2) -> void:
	world_builder.load_map(map_id, player, spawn_pos)
	# 跨区域切换时执行一次无感自动存档（槽位 0）
	if GameState.is_in_game:
		SaveManager.save_game(0)


func _on_floating_text_requested(world_pos: Vector2, text: String, col: Color) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.position = world_pos + Vector2(-40, -10)
	lbl.custom_minimum_size = Vector2(80, 16)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	float_text_layer.add_child(lbl)

	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 24.0, 0.75)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.75)
	tw.chain().tween_callback(lbl.queue_free)
