extends Node2D
## 《凡尘问仙》游戏主场景总入口：组装地图构建器、玩家实体、世界飘字特效层与统一东方仙侠 UI

const GameCursor := preload("res://scripts/ui/game_cursor.gd")

var world_builder: WorldMapBuilder
var player: PlayerController
var float_text_layer: Node2D
var ui_manager: UIManager


func _ready() -> void:
	GameCursor.install(get_tree())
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

	var all_args: Array[String] = []
	for a in OS.get_cmdline_args(): all_args.append(a)
	for a in OS.get_cmdline_user_args(): all_args.append(a)
	for arg in all_args:
		if arg.begins_with("--playtest-smoketest="):
			call_deferred("_run_playtest_smoketest", arg.substr("--playtest-smoketest=".length()).trim_prefix("\"").trim_suffix("\""))
			break


func _run_playtest_smoketest(out_dir: String) -> void:
	AudioManager.set_mute(true)
	await get_tree().process_frame
	GameState.start_new_game("试玩冒烟测试", "standard")
	await get_tree().process_frame
	await get_tree().physics_frame
	if ui_manager != null and ui_manager.has_method("_show_hud_only"):
		ui_manager.call("_show_hud_only")
	player.ui_blocking_input = false
	var start_pos: Vector2 = player.global_position
	Input.action_press("move_right")
	for _i in range(45):
		await get_tree().physics_frame
	Input.action_release("move_right")
	var end_pos: Vector2 = player.global_position
	DirAccess.make_dir_recursive_absolute(out_dir)
	var log_path: String = out_dir.path_join("smoketest_result.txt")
	var f := FileAccess.open(log_path, FileAccess.WRITE)
	if f != null:
		f.store_line("IS_TEMPLATE=%s" % str(OS.has_feature("template")))
		f.store_line("HAS_REV3_PLAYTEST_FEATURE=%s" % str(OS.has_feature("rev3_playtest")))
		f.store_line("SAVE_ISOLATED=%s" % str(SaveManager.is_playtest_isolated))
		f.store_line("ACTIVE_SAVE_DIR=%s" % SaveManager.active_save_dir)
		f.store_line("MAP_ID=%s" % GameState.current_map_id)
		f.store_line("QINGSHI_VER=%s" % world_builder.qingshi_map_version)
		f.store_line("MAP_SIZE=%s" % str(world_builder.map_size))
		f.store_line("WALK_START=%s" % str(start_pos.round()))
		f.store_line("WALK_END=%s" % str(end_pos.round()))
		f.store_line("WALK_MOVED_PX=%.1f" % start_pos.distance_to(end_pos))
		f.close()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("clean_dir_playtest_screenshot.png"))
	get_tree().quit(0)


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
