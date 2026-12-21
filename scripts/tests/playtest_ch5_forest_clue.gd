extends Node2D
## 以第四章完成后的隔离槽位 0 为输入。只使用按键与界面操作，不改任务旗标或背包。

const QUEST := "mq_ch5_forest_clue"
const NEXT := "mq_ch6_cave_trial"
const HERB := "ninglu_herb"
const MAP_FRAGMENT := "cave_map_fragment"
const CELL := 16
const MOVES := ["move_left", "move_right", "move_up", "move_down"]

var player: PlayerController
var ui: UIManager
var ticks := 0
var out := OS.get_environment("FANCHEN_CH5_SCREENSHOTS")
var passed := 0
var min_hp := 2147483647


func _ready() -> void:
	var dir_ok := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--test-save-dir=user://tmp_ch5_") and arg.substr("--test-save-dir=user://".length()).is_valid_identifier():
			dir_ok = true
	if not dir_ok or not SaveManager.active_save_dir.begins_with("user://tmp_ch5_"):
		push_error("第五章试玩只允许使用 user://tmp_ch5_ 开头的隔离档")
		get_tree().quit(2)
		return
	AudioManager.set_mute(true)
	if not out.is_empty():
		DirAccess.make_dir_recursive_absolute(out)
	call_deferred("_run")


func _tick(count: int = 1) -> void:
	for i in range(count):
		await get_tree().physics_frame
		ticks += 1
		if GameState.is_in_game:
			min_hp = mini(min_hp, GameState.hp)


func _log(msg: String) -> void:
	print("[t=%.2fs] %s | %s pos=%s HP=%d" % [
		ticks / 60.0, msg, GameState.current_map_id, player.global_position.round(), GameState.hp
	])


func _check(ok: bool, what: String) -> bool:
	_log(("[PASS] " if ok else "[FAIL] ") + what)
	if not ok:
		_release_moves()
		get_tree().quit(1)
		return false
	passed += 1
	return true


func _snap(file: String) -> void:
	if out.is_empty():
		return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if get_viewport().get_texture().get_image().save_png(out.path_join(file)) != OK:
		push_warning("未能保存截图：" + file)


func _key(keycode: int) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.pressed = down
		Input.parse_input_event(event)
		await _tick(2)


func _find_button(root: Node, phrase: String) -> Button:
	if root is Button and root.is_visible_in_tree() and not root.disabled and root.text.contains(phrase):
		return root as Button
	for child in root.get_children():
		var button := _find_button(child, phrase)
		if button != null:
			return button
	return null


func _click(phrase: String) -> bool:
	var button := _find_button(ui, phrase)
	if button == null:
		_log("未找到按钮：" + phrase)
		return false
	if DisplayServer.get_name() == "headless":
		button.pressed.emit()
		await _tick(6)
		return true
	var point := button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		get_viewport().push_input(event)
		await _tick(3)
	return true


func _release_moves() -> void:
	for action in MOVES:
		Input.action_release(action)


func _walk_to(point: Vector2, tolerance: float) -> bool:
	var from_map := GameState.current_map_id
	for i in range(220):
		var delta := point - player.global_position
		if delta.length() <= tolerance:
			_release_moves()
			return true
		if GameState.current_map_id != from_map or not GameState.is_in_game:
			break
		var direction := delta.normalized()
		_release_moves()
		if absf(direction.x) > 0.1:
			Input.action_press("move_right" if direction.x > 0 else "move_left", absf(direction.x))
		if absf(direction.y) > 0.1:
			Input.action_press("move_down" if direction.y > 0 else "move_up", absf(direction.y))
		if i % 45 == 0 and GameState.hp < 65 and InventorySystem.get_item_count("pill_huichun") > 0:
			await _key(KEY_F)
		await _tick()
	_release_moves()
	_log("走不到 %s / 提示=%s" % [point, player.prompt_label.text])
	return false


func _direct(points: Array, tolerance: float = 15.0) -> bool:
	for p in points:
		if not await _walk_to(p, tolerance):
			return false
	return true


# 只读查询碰撞，为测试选择可走的按键路径，不改角色位置或世界状态。
func _route_to(target: Vector2, interaction_range: float = 36.0) -> bool:
	var cfg := DataManager.get_map(GameState.current_map_id)
	var size: Array = cfg["size"]
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, int(size[0]) / CELL, int(size[1]) / CELL)
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = Vector2(CELL / 2.0, CELL / 2.0)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var shape := CircleShape2D.new()
	shape.radius = 12.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.collision_mask = 1
	query.exclude = [player.get_rid()]
	var space := player.get_world_2d().direct_space_state
	for y in range(grid.region.size.y):
		for x in range(grid.region.size.x):
			var cell := Vector2i(x, y)
			query.transform = Transform2D(0.0, grid.get_point_position(cell))
			if not space.intersect_shape(query, 1).is_empty():
				grid.set_point_solid(cell)
	var start := _nearest_open(grid, player.global_position)
	if start.x < 0:
		return false
	# 门或宝箱中心可能处在碰撞上；在交互范围里挑一个真正可达的落脚点。
	var candidates: Array[Vector2i] = []
	var center := Vector2i(target / CELL)
	for y in range(center.y - 3, center.y + 4):
		for x in range(center.x - 3, center.x + 4):
			var cell := Vector2i(x, y)
			if grid.region.has_point(cell) and not grid.is_point_solid(cell) and grid.get_point_position(cell).distance_to(target) <= interaction_range:
				candidates.append(cell)
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return grid.get_point_position(a).distance_squared_to(target) < grid.get_point_position(b).distance_squared_to(target)
	)
	var path := PackedVector2Array()
	for cell in candidates:
		path = grid.get_point_path(start, cell)
		if not path.is_empty():
			break
	if path.is_empty():
		_log("找不到通往 %s 的物理路径" % target)
		return false
	for point in path:
		if player.global_position.distance_to(target) <= interaction_range:
			return true
		if not await _walk_to(point, 9.0):
			return false
	return player.global_position.distance_to(target) <= interaction_range


func _nearest_open(grid: AStarGrid2D, point: Vector2) -> Vector2i:
	var base := Vector2i(point / CELL)
	var best := Vector2i(-1, -1)
	var distance := INF
	for y in range(base.y - 3, base.y + 4):
		for x in range(base.x - 3, base.x + 4):
			var p := Vector2i(x, y)
			if not grid.region.has_point(p) or grid.is_point_solid(p):
				continue
			var d := point.distance_squared_to(grid.get_point_position(p))
			if d < distance:
				distance = d
				best = p
	return best


func _portal(destination: String) -> bool:
	_log("使用出口：" + player.prompt_label.text)
	await _key(KEY_E)
	await _tick(12)
	return GameState.current_map_id == destination


func _run() -> void:
	var world := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	add_child(world)
	player = world.get("player") as PlayerController
	ui = world.get_node("UIManager") as UIManager
	await _tick(8)
	var loaded := await _click("再 续 仙 缘")
	await _tick(15)
	if not _check(loaded and GameState.current_map_id == "qingshi_village" and QuestSystem.active_quests.has(QUEST), "读取第四章已验收存档"):
		return

	if not await _direct([Vector2(44, 546)]) or not _check(await _portal("linchuan_city"), "青石村西口 → 临川城"):
		get_tree().quit(1)
		return
	if not await _direct([Vector2(760, 340), Vector2(512, 340), Vector2(512, 160), Vector2(512, 78)], 22.0) or not _check(await _portal("qingyun_market"), "临川城北口 → 青云坊市"):
		get_tree().quit(1)
		return
	var market_balance: int = InventorySystem.spirit_stones_chipped
	var herbs_before: int = InventorySystem.get_item_count(HERB)
	var low_stones_before: int = InventorySystem.get_item_count("stone_low")
	var fragments_before: int = InventorySystem.get_item_count(MAP_FRAGMENT)
	var guidance := QuestSystem.get_tracked_quest_summary()
	_log("任务指引：" + guidance.replace("\n", " | "))
	if not _check(guidance.contains("坊市东侧") and guidance.contains("林东北遗迹"), "HUD 明确显示入林方向和残图线索"):
		return
	await _snap("00-market-guidance.png")
	if not await _route_to(Vector2(965, 340)) or not _check(await _portal("luoxia_forest"), "坊市东口 → 落霞森林"):
		get_tree().quit(1)
		return
	await _snap("01-forest-entry.png")
	if not await _route_to(Vector2(480, 220), 26.0):
		get_tree().quit(1)
		return
	_log("第一株：" + player.prompt_label.text)
	await _key(KEY_E)
	if not _check(InventorySystem.get_item_count(HERB) == herbs_before + 1, "采得第一株凝露灵草"):
		return

	# 先以正常路线撤回坊市，再入林。离开重进不得重发已采集的药草。
	if not await _route_to(Vector2(640, 60), 48.0) or not _check(await _portal("qingyun_market"), "从森林北口安全撤回坊市"):
		get_tree().quit(1)
		return
	if not await _route_to(Vector2(965, 340)) or not _check(await _portal("luoxia_forest"), "从坊市再次进林"):
		get_tree().quit(1)
		return
	if not _check(InventorySystem.get_item_count(HERB) == herbs_before + 1 and int(GameState.harvested_nodes.get("lx_sherb_1", 0)) > TimeManager.total_days, "重新入林保留采集进度且第一株未刷新"):
		return

	if not await _route_to(Vector2(760, 580), 23.0):
		get_tree().quit(1)
		return
	_log("第二株：" + player.prompt_label.text)
	await _key(KEY_E)
	if not _check(InventorySystem.get_item_count(HERB) == herbs_before + 2, "采得第二株凝露灵草"):
		return
	await _snap("02-herbs.png")
	if not await _route_to(Vector2(1040, 175), 26.0):
		get_tree().quit(1)
		return
	_log("遗迹石匣：" + player.prompt_label.text)
	await _key(KEY_E)
	if not _check(InventorySystem.get_item_count(MAP_FRAGMENT) == fragments_before + 1 and QuestSystem.is_quest_ready_to_turn_in(QUEST), "开启遗迹石匣得到残图，可交付"):
		return
	await _snap("03-fragment.png")
	if not await _route_to(Vector2(640, 60), 48.0) or not _check(await _portal("qingyun_market"), "携带两株凝露草和残图回到坊市"):
		get_tree().quit(1)
		return
	var master: NPCActor
	for node in get_tree().get_nodes_in_group("npcs"):
		if node is NPCActor and node.npc_id == "master_wanbao":
			master = node as NPCActor
			break
	if master == null:
		get_tree().quit(1)
		return
	for attempt in range(3):
		if player.prompt_label.text.contains("钱万钧"):
			break
		if not await _route_to(master.global_position, 26.0):
			break
		await _tick(2)
	_log("交付前提示=%s / 店主=%s / 任务就绪=%s" % [player.prompt_label.text, master.global_position.round(), QuestSystem.is_quest_ready_to_turn_in(QUEST)])
	await _key(KEY_E)
	await _tick(6)
	_log("弹窗=%s / NPC=%s" % [ui.modals.visible, ui.modals._current_npc.get("id", "")])
	if not _check(await _click("交付") and QuestSystem.completed_quests.has(QUEST) and QuestSystem.active_quests.has(NEXT), "向钱万钧交付第五章，解锁第六章"):
		return
	var expected_wallet := market_balance + 50
	if not _check(InventorySystem.spirit_stones_chipped == expected_wallet and InventorySystem.get_item_count("stone_low") == low_stones_before + 2,
		"奖励正确：钱包 +50 碎灵石，石匣 +2 下品灵石入包"):
		return
	await _snap("04-ch6-unlocked.png")
	var closed_dialogue := await _click("拱手告辞")
	var opened_system := await _click("玉牒")
	if not _check(closed_dialogue and opened_system and await _click("自动保存并返回主菜单"), "使用游戏菜单保存并返回主界面"):
		return
	await _tick(8)
	var continued := await _click("再 续 仙 缘")
	await _tick(15)
	if not _check(continued and GameState.current_map_id == "qingyun_market" and QuestSystem.completed_quests.has(QUEST)
		and QuestSystem.active_quests.has(NEXT) and InventorySystem.spirit_stones_chipped == expected_wallet
		and InventorySystem.get_item_count("stone_low") == low_stones_before + 2, "主菜单续档后章节和奖励保持，无重复领取"):
		return
	_log("CH5_SUMMARY: PASSED=%d FAILED=0 MIN_HP=%d" % [passed, min_hp])
	get_tree().quit(0)
