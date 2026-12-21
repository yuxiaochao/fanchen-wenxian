extends Node2D
## Issue #1 第四章【坊市初行】首次出村、交付、商店交易与回村实机验收脚本
## 接着已解锁第四章的隔离试玩档（槽位 1），全程使用真实按键与界面按钮：
##   青石村 Rev3 西口 -> 临川城北口 -> 青云坊市 -> 钱万钧交付第四章 -> 万宝阁购入 1 件商品核对扣款与入包 -> 南下临川城 -> 东归回青石村 Rev3

const MAIN_SCENE: String = "res://scenes/main/main.tscn"
const OUT_DIR: String = "res://docs/screenshots/playtest_ch4_market"

var main_inst: Node2D
var wb: WorldMapBuilder
var pc: PlayerController
var ui: Node
var logs: Array[String] = []
var phys_ticks: int = 0
var passed: int = 0
var failed: int = 0


func _ready() -> void:
	AudioManager.set_mute(true)
	_ensure_actions()
	call_deferred("_run")


func _ensure_actions() -> void:
	var km: Dictionary = {
		"move_left": KEY_A, "move_right": KEY_D, "move_up": KEY_W, "move_down": KEY_S,
		"interact": KEY_E, "ui_cancel": KEY_ESCAPE
	}
	for act in km.keys():
		if not InputMap.has_action(act):
			InputMap.add_action(act)
			var ev := InputEventKey.new()
			ev.keycode = km[act]
			InputMap.action_add_event(act, ev)


func _log(msg: String) -> void:
	var line := "[t=%.2fs] %s" % [float(phys_ticks) / 60.0, msg]
	logs.append(line)
	print(line)


func _check(cond: bool, tag: String, detail: String = "") -> void:
	if cond: passed += 1
	else: failed += 1
	_log("[%s] %s | %s" % ["PASS" if cond else "FAIL", tag, detail])


func _tick_wait(n: int = 1) -> void:
	for _i in range(n):
		await get_tree().physics_frame
		phys_ticks += 1


func _tap_key(kc: int) -> void:
	var d := InputEventKey.new(); d.keycode = kc; d.pressed = true
	Input.parse_input_event(d)
	await _tick_wait(2)
	var u := InputEventKey.new(); u.keycode = kc; u.pressed = false
	Input.parse_input_event(u)
	await _tick_wait(2)


func _release_moves() -> void:
	for act in ["move_left", "move_right", "move_up", "move_down"]:
		if Input.is_action_pressed(act):
			Input.action_release(act)


func _press_dir(dir: Vector2) -> void:
	_release_moves()
	if dir.x < -0.22: Input.action_press("move_left", clampf(-dir.x, 0.25, 1.0))
	elif dir.x > 0.22: Input.action_press("move_right", clampf(dir.x, 0.25, 1.0))
	if dir.y < -0.22: Input.action_press("move_up", clampf(-dir.y, 0.25, 1.0))
	elif dir.y > 0.22: Input.action_press("move_down", clampf(dir.y, 0.25, 1.0))


func _walk_to(target: Vector2, max_ticks: int = 480, tol: float = 16.0) -> bool:
	for _i in range(max_ticks):
		var d: Vector2 = target - pc.global_position
		if d.length() <= tol:
			_release_moves()
			return true
		_press_dir(d.normalized())
		await _tick_wait(1)
	_release_moves()
	return (target - pc.global_position).length() <= tol


func _walk_path(wps: Array, tol: float = 16.0) -> bool:
	for wp in wps:
		if not await _walk_to(wp, 480, tol):
			return false
	return true


func _walk_to_npc(npc: NPCActor, max_ticks: int = 360, tol: float = 26.0) -> bool:
	for _i in range(max_ticks):
		var d: Vector2 = (npc.global_position + Vector2(0, 14)) - pc.global_position
		if d.length() <= tol:
			_release_moves()
			return true
		_press_dir(d.normalized())
		await _tick_wait(1)
	_release_moves()
	return npc.global_position.distance_to(pc.global_position) <= 50.0


func _find_button_containing(root: Node, substr: String) -> Button:
	if root is Button and (root as Button).is_visible_in_tree() and (root as Button).text.contains(substr):
		return root as Button
	for ch in root.get_children():
		var found := _find_button_containing(ch, substr)
		if found != null:
			return found
	return null


func _click_button_containing(substr: String) -> bool:
	var btn := _find_button_containing(ui, substr)
	if btn == null:
		return false
	btn.pressed.emit()
	await _tick_wait(4)
	return true


func _snap(filename: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT_DIR + "/" + filename))
	_log("SNAP: " + filename)


func _run() -> void:
	main_inst = (load(MAIN_SCENE) as PackedScene).instantiate()
	add_child(main_inst)
	wb = main_inst.get_node("WorldMapBuilder") as WorldMapBuilder
	pc = main_inst.get("player") as PlayerController
	ui = main_inst.get_node("UIManager")
	await _tick_wait(6)

	# 1. 从主菜单通过真实按钮「再 续 仙 缘（继续最近进度）」读取已解锁第四章的隔离试玩档
	var clicked_continue: bool = await _click_button_containing("再 续 仙 缘")
	await _tick_wait(12)
	pc.camera.position_smoothing_enabled = false
	_check(clicked_continue and GameState.current_map_id == "qingshi_village" and QuestSystem.active_quests.has("mq_ch4_market"),
		"CH4_01_LOAD_CH4_SAVE", "map=%s ver=%s pos=%s active=%s" % [GameState.current_map_id, wb.qingshi_map_version, str(pc.global_position.round()), str(QuestSystem.active_quests.keys())])
	_log("TRACKER_CH4_START: " + QuestSystem.get_tracked_quest_summary().replace("\n", " | "))

	# 2. 青石村 Rev3 正常步行出村：古祠 -> 下石阶 -> R7 -> 过石桥 -> 广场 -> R1 -> 西口传送门 (36, 546)
	var deck_pts: Array = wb._rev3_layer.mb_root["bridge_layers"]["walkable_deck_centerline_local"]
	var bridge_e2w: Array = []
	for i in range(deck_pts.size() - 1, -1, -1):
		var dp: Array = deck_pts[i]
		bridge_e2w.append(QingshiRev3MapLayer.BRIDGE_POS + Vector2(float(dp[0]), float(dp[1])))

	var exit_qingshi_route: Array = [
		Vector2(1372, 236), Vector2(1372, 308), Vector2(1312, 336), Vector2(1244, 416),
		Vector2(1232, 512), Vector2(1232, 580), Vector2(1152, 594)
	]
	exit_qingshi_route.append_array(bridge_e2w)
	exit_qingshi_route.append_array([
		Vector2(984, 594), Vector2(928, 568), Vector2(864, 540), Vector2(704, 540),
		Vector2(480, 536), Vector2(240, 550), Vector2(112, 550), Vector2(44, 546)
	])
	var ok_walk_west: bool = await _walk_path(exit_qingshi_route, 14.0)
	_log("AT_WEST_PORTAL: pos=%s prompt='%s'" % [str(pc.global_position.round()), pc.prompt_label.text])
	await _tap_key(KEY_E)
	await _tick_wait(8)
	_check(ok_walk_west and GameState.current_map_id == "linchuan_city",
		"CH4_02_EXIT_QINGSHI_TO_LINCHUAN", "map=%s pos=%s" % [GameState.current_map_id, str(pc.global_position.round())])

	# 3. 临川城步行北上至北口传送门 (512, 65) -> 往青云坊市
	var ok_walk_lc: bool = await _walk_path([Vector2(760, 340), Vector2(512, 340), Vector2(512, 160), Vector2(512, 78)], 22.0)
	_log("AT_LINCHUAN_NORTH_PORTAL: pos=%s prompt='%s'" % [str(pc.global_position.round()), pc.prompt_label.text])
	await _tap_key(KEY_E)
	await _tick_wait(8)
	_check(ok_walk_lc and GameState.current_map_id == "qingyun_market",
		"CH4_03_ENTER_QINGYUN_MARKET", "map=%s pos=%s" % [GameState.current_map_id, str(pc.global_position.round())])
	_log("TRACKER_IN_MARKET: " + QuestSystem.get_tracked_quest_summary().replace("\n", " | "))

	# 4. 青云坊市找到万宝阁主钱万钧并交付第四章
	var wanbao: NPCActor = null
	for n in get_tree().get_nodes_in_group("npcs"):
		if n is NPCActor and n.npc_id == "master_wanbao":
			wanbao = n as NPCActor
			break
	_check(wanbao != null, "CH4_04_FIND_MASTER_WANBAO", "pos=%s" % (str(wanbao.global_position.round()) if wanbao != null else "null"))
	if wanbao != null:
		await _walk_path([Vector2(512, 420), Vector2(420, 340)], 24.0)
		await _walk_to_npc(wanbao)
		await _tap_key(KEY_E)
		await _tick_wait(6)
		var turned_ch4: bool = await _click_button_containing("交付")
		await _tick_wait(8)
		await _snap("01_ch4_turnin_wanbao.png")
		_check(turned_ch4 and QuestSystem.completed_quests.has("mq_ch4_market") and QuestSystem.active_quests.has("mq_ch5_forest_clue"),
			"CH4_05_TURNIN_CH4_UNLOCK_CH5", "completed=%s active=%s stones=%d" % [
				str(QuestSystem.completed_quests.has("mq_ch4_market")), str(QuestSystem.active_quests.keys()), InventorySystem.spirit_stones_chipped
			])

		# 5. 开启万宝阁货架，动态取首行在售商品购入 1 件，核对精确扣款与入包
		var opened_shop: bool = await _click_button_containing("交易灵物")
		await _tick_wait(6)
		var stock_map: Dictionary = GameState.shop_states.get("wanbao_pavilion", {}).get("stock", {})
		var target_item: String = ""
		for k in stock_map.keys():
			if int(stock_map[k]) > 0:
				target_item = str(k)
				break
		var stones_before: int = InventorySystem.spirit_stones_chipped
		var cnt_before: int = InventorySystem.get_item_count(target_item)
		var expected_price: int = InventorySystem.get_shop_buy_price("wanbao_pavilion", target_item)
		var buy_btn: Button = _find_button_containing(ui, "购入")
		var bought_clicked: bool = false
		if buy_btn != null:
			var btn_rect: Rect2 = buy_btn.get_global_rect()
			var vis_rect: Rect2 = btn_rect
			var anc: Node = buy_btn.get_parent()
			while anc != null:
				if anc is Control and (anc as Control).clip_contents:
					vis_rect = vis_rect.intersection((anc as Control).get_global_rect())
				anc = anc.get_parent()
			var clipped_right: float = maxf(0.0, btn_rect.end.x - vis_rect.end.x)
			_log("SHOP_BUY_BTN_1280x720: text='%s' btn_rect=%s vis_rect=%s clipped_right_px=%.1f full_price_visible=%s" % [
				buy_btn.text, str(btn_rect), str(vis_rect), clipped_right, str(clipped_right < 1.0)
			])
			if vis_rect.size.x >= 4.0 and vis_rect.size.y >= 4.0:
				var click_pos: Vector2 = vis_rect.get_center()
				var mm := InputEventMouseMotion.new()
				mm.position = click_pos
				mm.global_position = click_pos
				get_viewport().push_input(mm)
				await _tick_wait(2)
				var md := InputEventMouseButton.new()
				md.button_index = MOUSE_BUTTON_LEFT
				md.pressed = true
				md.position = click_pos
				md.global_position = click_pos
				get_viewport().push_input(md)
				await _tick_wait(2)
				var mu := InputEventMouseButton.new()
				mu.button_index = MOUSE_BUTTON_LEFT
				mu.pressed = false
				mu.position = click_pos
				mu.global_position = click_pos
				get_viewport().push_input(mu)
				await _tick_wait(6)
				bought_clicked = true
				_log("SHOP_BUY_REAL_MOUSE_CLICK: pos=%s" % str(click_pos.round()))
		await _snap("02_ch4_shop_buy_verified.png")
		var stones_after: int = InventorySystem.spirit_stones_chipped
		var cnt_after: int = InventorySystem.get_item_count(target_item)
		_check(opened_shop and bought_clicked and (stones_after == stones_before - expected_price) and (cnt_after == cnt_before + 1),
			"CH4_06_SHOP_BUY_DEDUCT_AND_BAG", "item=%s price=%d stones=%d->%d count=%d->%d" % [
				target_item, expected_price, stones_before, stones_after, cnt_before, cnt_after
			])
		await _tap_key(KEY_ESCAPE)
		await _tick_wait(4)

	# 6. 原路返回：沿来路经中央大道 (420, 340) -> (512, 420) -> (512, 610) 南下至南口 -> 临川城 (512, 120) -> 临川城东口 (965, 340) -> 青石村 Rev3
	var ok_m_south: bool = await _walk_path([Vector2(420, 340), Vector2(512, 420), Vector2(512, 540), Vector2(512, 610)], 22.0)
	_log("AT_MARKET_SOUTH_PORTAL: pos=%s prompt='%s'" % [str(pc.global_position.round()), pc.prompt_label.text])
	await _tap_key(KEY_E)
	await _tick_wait(8)
	_check(ok_m_south and GameState.current_map_id == "linchuan_city",
		"CH4_07_RETURN_TO_LINCHUAN", "map=%s pos=%s" % [GameState.current_map_id, str(pc.global_position.round())])

	var ok_lc_east: bool = await _walk_path([Vector2(512, 280), Vector2(560, 280), Vector2(560, 340), Vector2(760, 340), Vector2(950, 340)], 22.0)
	_log("AT_LINCHUAN_EAST_PORTAL: pos=%s prompt='%s'" % [str(pc.global_position.round()), pc.prompt_label.text])
	await _tap_key(KEY_E)
	await _tick_wait(8)
	var unblocked_home: bool = (wb._rev3_layer != null) and (not wb._rev3_layer.is_position_blocked(pc.global_position, 9.5))
	await _snap("03_ch4_returned_qingshi_rev3.png")
	_check(ok_lc_east and GameState.current_map_id == "qingshi_village" and wb.qingshi_map_version == "rev3" and unblocked_home,
		"CH4_08_RETURNED_QINGSHI_REV3", "map=%s ver=%s land=%s unblocked=%s" % [
			GameState.current_map_id, wb.qingshi_map_version, str(pc.global_position.round()), str(unblocked_home)
		])

	_log("CH4_SUMMARY: PASSED=%d FAILED=%d ELAPSED=%.2fs" % [passed, failed, float(phys_ticks) / 60.0])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var f := FileAccess.open(ProjectSettings.globalize_path(OUT_DIR + "/playtest_ch4_log.txt"), FileAccess.WRITE)
	for l in logs: f.store_line(l)
	f.close()
	get_tree().quit(0 if failed == 0 else 1)
