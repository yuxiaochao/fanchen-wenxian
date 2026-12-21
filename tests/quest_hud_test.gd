extends Node
## 运行：godot --headless --path . res://tests/quest_hud_test.tscn -- --test-save-dir=user://tmp_hud_test

var passes := 0
var failures := 0


func _ready() -> void:
	# 本测试会正常触发自动存档，不能接管已有目录。
	var requested := SaveManager.test_save_dir_arg
	if not requested.begins_with("user://tmp_hud_") or not requested.trim_prefix("user://").is_valid_identifier() or not SaveManager.test_save_dir_created_by_run:
		push_error("HUD 检查必须使用新建 user://tmp_hud_ 隔离目录")
		get_tree().quit(2)
		return
	call_deferred("_run")


func _run() -> void:
	AudioManager.set_mute(true)
	var world := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	add_child(world)
	var hud := (world.get_node("UIManager") as UIManager).hud
	GameState.start_new_game("HUD测试凡人", "standard")
	await get_tree().process_frame
	_check(hud.lbl_quest_tracker.text.contains("陈伯") and not hud.lbl_quest_tracker.text.contains("采"), "刚开局只显示找陈伯")
	_check(hud.autosave_badge.visible and not _toast_contains(hud, "自动存档"), "自动档只占角落，不占底部消息")
	_check(not _toast_contains(hud, "踏入【青石村】"), "普通入区信息不重复刷底部")
	await _snapshot("01-village-next-step.png")
	QuestSystem.notify_npc_talked("elder_chen")
	_check(hud.lbl_quest_tracker.text.contains("西南农田") and hud.lbl_quest_tracker.text.contains("0/2"), "与陈伯交谈后切到采药")
	_check(QuestSystem.get_tracked_quest_summary().contains("陈伯"), "完整任务记录仍保留")

	QuestSystem.active_quests.clear()
	QuestSystem.start_quest("mq_ch4_market", true)
	var portal := hud.minimap.get_route_portal()
	_check(portal != null and str(portal.get_meta("portal_destination", "")) == "linchuan_city", "去坊市先推荐临川城西口")
	_check(not hud.minimap.is_route_portal_near(), "远离出口不高亮")
	if portal != null:
		var before := GameState.player_pos
		GameState.player_pos = portal.global_position + Vector2(90, 0)
		_check(portal.global_position.x < 54.0 and hud.minimap.is_route_portal_near(), "接近 Rev3 实际出口坐标才高亮")
		GameState.player_pos = before

	QuestSystem.active_quests.clear()
	QuestSystem.start_quest("mq_ch5_forest_clue", true)
	EventBus.map_change_requested.emit("qingyun_market", Vector2(512, 560))
	_check(hud.lbl_quest_tracker.text.contains("东南山径") and hud.lbl_quest_tracker.text.contains("落霞森林"), "坊市阶段只指向入林出口")
	await _snapshot("02-market-next-exit.png")
	var forest_portal := hud.minimap.get_route_portal()
	if forest_portal != null and not OS.get_environment("FANCHEN_HUD_SCREENSHOTS").is_empty():
		# 截图夹具只改变落脚位置；真正跨地图路线由章节试玩另行验证。
		EventBus.map_change_requested.emit("qingyun_market", forest_portal.global_position + Vector2(-100, 0))
		await _snapshot("03-near-marked-exit.png")

	EventBus.map_change_requested.emit("luoxia_forest", Vector2(620, 120))
	_check(hud.lbl_quest_tracker.text.contains("凝露灵草") and hud.minimap.get_route_portal() == null, "进入森林后只显示采药")
	InventorySystem.add_item("ninglu_herb", 2)
	_check(hud.lbl_quest_tracker.text.contains("东北遗迹") and not hud.lbl_quest_tracker.text.contains("凝露灵草"), "采齐后切到残图")
	InventorySystem.add_item("cave_map_fragment", 1)
	_check(hud.lbl_quest_tracker.text.contains("北径") and hud.lbl_quest_tracker.text.contains("青云坊市"), "集齐后只指向回坊市的北口")
	EventBus.map_change_requested.emit("qingyun_market", Vector2(910, 340))
	_check(hud.lbl_quest_tracker.text.contains("钱万钧") and hud.minimap.get_route_portal() == null, "回坊市后只显示找钱万钧")
	EventBus.map_change_requested.emit("yinwu_mountains", Vector2(120, 360))
	_check(_toast_contains(hud, "高危区域警示"), "高危入区警示保留")
	var saved := SaveManager.save_game(1)
	_check(bool(saved.get("ok")) and _toast_contains(hud, "存档槽 1"), "手动存档仍有底部确认")
	print("QUEST_HUD: %d passed, %d failed" % [passes, failures])
	get_tree().quit(0 if failures == 0 else 1)


func _snapshot(file: String) -> void:
	var output := OS.get_environment("FANCHEN_HUD_SCREENSHOTS")
	if output.is_empty() or DisplayServer.get_name() == "headless":
		return
	for i in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_png(output.path_join(file))
	if err != OK:
		push_error("写入画面失败：" + file)


func _toast_contains(hud: HUDOverlay, text_value: String) -> bool:
	for panel in hud.toast_vbox.get_children():
		for child in panel.get_children():
			if child is Label and child.text.contains(text_value):
				return true
	return false


func _check(ok: bool, label: String) -> void:
	print(("[PASS] " if ok else "[FAIL] ") + label)
	if ok:
		passes += 1
	else:
		failures += 1
