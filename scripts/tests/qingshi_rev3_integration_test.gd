extends Node2D
## 青石村 Rev3 正式接入全量回归与性能对比测试套件
## 严格实例化正式游戏入口 res://scenes/main/main.tscn，使用隔离临时测试存档目录（绝不覆盖真实存档）
## 运行：godot --path . --audio-driver Dummy --resolution 1280x720 res://scenes/tests/qingshi_rev3_integration_test.tscn

const MAIN_SCENE: String = "res://scenes/main/main.tscn"
const OUT_DIR: String = "res://docs/screenshots/qingshi_rev3_integration"

var main_inst: Node2D
var wb: WorldMapBuilder
var pc: PlayerController
var passed: int = 0
var failed: int = 0
var logs: Array[String] = []
var dialogue_hits: Array[String] = []


func _ready() -> void:
	AudioManager.set_mute(true)
	_ensure_actions()
	EventBus.dialogue_requested.connect(func(d: Dictionary): dialogue_hits.append(str(d.get("id", d.get("npc_id", "")))))
	call_deferred("_run_all")


func _ensure_actions() -> void:
	var km: Dictionary = {"move_left": KEY_A, "move_right": KEY_D, "move_up": KEY_W, "move_down": KEY_S, "interact": KEY_E}
	for act in km.keys():
		if not InputMap.has_action(act):
			InputMap.add_action(act)
			var ev := InputEventKey.new()
			ev.keycode = km[act]
			InputMap.action_add_event(act, ev)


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


func _walk_to(target: Vector2, max_ticks: int = 360, tol: float = 10.0) -> bool:
	for _i in range(max_ticks):
		var d: Vector2 = target - pc.global_position
		if d.length() <= tol:
			_release_moves()
			return true
		_press_dir(d.normalized())
		await get_tree().physics_frame
	_release_moves()
	return (target - pc.global_position).length() <= tol


func _walk_path(wps: Array, tol: float = 10.0) -> bool:
	for wp in wps:
		if not await _walk_to(wp, 360, tol):
			return false
	return true


func _push_dir(dir: Vector2, ticks: int = 45) -> Vector2:
	_press_dir(dir.normalized())
	for _i in range(ticks):
		await get_tree().physics_frame
	_release_moves()
	return pc.global_position


func _check(cond: bool, label: String, detail: String = "") -> void:
	var tag := "PASS" if cond else "FAIL"
	if cond: passed += 1
	else: failed += 1
	var line := "[%s] %s%s" % [tag, label, (" | " + detail) if detail != "" else ""]
	logs.append(line)
	print(line)


func _snap(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	img.save_png(ProjectSettings.globalize_path(OUT_DIR + "/" + name))


func _run_all() -> void:
	# 隔离临时测试存档目录（绝不触碰真实存档）
	var orig_save_dir: String = SaveManager.active_save_dir
	var tmp_save_dir: String = "user://tmp_rev3_integration_saves"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(tmp_save_dir))
	SaveManager.active_save_dir = tmp_save_dir

	# ============================================================
	# 1. 正式游戏主入口进 Rev3 + 实测切回 Rev2 + 性能同机对比
	# ============================================================
	var main_packed: PackedScene = load(MAIN_SCENE)
	main_inst = main_packed.instantiate()
	add_child(main_inst)
	wb = main_inst.get_node("WorldMapBuilder") as WorldMapBuilder
	pc = main_inst.get("player") as PlayerController
	await get_tree().process_frame

	# 1A. 正式入口进 Rev3
	wb.set_qingshi_map_version("rev3")
	var t0_rev3: int = Time.get_ticks_usec()
	GameState.start_new_game("接入测试凡人", "standard")
	var rev3_load_ms: float = float(Time.get_ticks_usec() - t0_rev3) / 1000.0
	await get_tree().process_frame
	await get_tree().physics_frame
	# 隐藏标题页（若仍可见）确保正式游戏视野与 UI 清晰
	if main_inst.has_node("UIManager"):
		var ui_m := main_inst.get_node("UIManager")
		if ui_m.has_method("_show_hud_only"):
			ui_m.call("_show_hud_only")
	pc.ui_blocking_input = false
	pc.camera.position_smoothing_enabled = false

	_check(GameState.current_map_id == "qingshi_village" and wb.qingshi_map_version == "rev3" and wb.map_size == Vector2(1600, 1024),
		"1A_FORMAL_ENTRY_REV3", "map=%s ver=%s size=%s pos=%s load=%.2fms" % [GameState.current_map_id, wb.qingshi_map_version, str(wb.map_size), str(pc.global_position.round()), rev3_load_ms])
	await _snap("01_formal_entry_rev3.png")

	# Rev3 走动性能采样 (120 帧)
	var rev3_nodes: int = get_tree().get_node_count()
	var rev3_ft_sum: float = 0.0
	var rev3_t_start: int = Time.get_ticks_usec()
	_press_dir(Vector2.RIGHT)
	for _f in range(120):
		var f0: int = Time.get_ticks_usec()
		await get_tree().process_frame
		rev3_ft_sum += float(Time.get_ticks_usec() - f0) / 1000.0
	_release_moves()
	var rev3_fps: float = 120.0 / maxf(0.001, float(Time.get_ticks_usec() - rev3_t_start) / 1000000.0)
	var rev3_avg_ms: float = rev3_ft_sum / 120.0
	var rev3_peak_mb: float = float(OS.get_static_memory_peak_usage()) / (1024.0 * 1024.0)

	# 1B. 实测切回 Rev2 回退入口 + Rev2 性能采样
	wb.set_qingshi_map_version("rev2")
	var t0_rev2: int = Time.get_ticks_usec()
	EventBus.map_change_requested.emit("qingshi_village", Vector2(240, 340))
	var rev2_load_ms: float = float(Time.get_ticks_usec() - t0_rev2) / 1000.0
	await get_tree().process_frame
	await get_tree().physics_frame
	_check(wb.qingshi_map_version == "rev2" and wb.map_size == Vector2(1280, 800),
		"1B_FALLBACK_TO_REV2", "ver=%s size=%s pos=%s load=%.2fms" % [wb.qingshi_map_version, str(wb.map_size), str(pc.global_position.round()), rev2_load_ms])
	await _snap("02_fallback_rev2.png")

	var rev2_nodes: int = get_tree().get_node_count()
	var rev2_ft_sum: float = 0.0
	var rev2_t_start: int = Time.get_ticks_usec()
	_press_dir(Vector2.RIGHT)
	for _f in range(120):
		var f0: int = Time.get_ticks_usec()
		await get_tree().process_frame
		rev2_ft_sum += float(Time.get_ticks_usec() - f0) / 1000.0
	_release_moves()
	var rev2_fps: float = 120.0 / maxf(0.001, float(Time.get_ticks_usec() - rev2_t_start) / 1000000.0)
	var rev2_avg_ms: float = rev2_ft_sum / 120.0
	var rev2_peak_mb: float = float(OS.get_static_memory_peak_usage()) / (1024.0 * 1024.0)

	logs.append("PERF_REV2: load_ms=%.2f walk_fps=%.1f avg_frame_ms=%.2f nodes=%d peak_mem_mb=%.1f" % [rev2_load_ms, rev2_fps, rev2_avg_ms, rev2_nodes, rev2_peak_mb])
	logs.append("PERF_REV3: load_ms=%.2f walk_fps=%.1f avg_frame_ms=%.2f nodes=%d peak_mem_mb=%.1f" % [rev3_load_ms, rev3_fps, rev3_avg_ms, rev3_nodes, rev3_peak_mb])
	print(logs[logs.size() - 2])
	print(logs[logs.size() - 1])

	# 切回 Rev3 开始旧档迁移与全实体回归
	wb.set_qingshi_map_version("rev3")
	EventBus.map_change_requested.emit("qingshi_village", Vector2(704, 520))
	await get_tree().process_frame
	await get_tree().physics_frame

	# ============================================================
	# 2. 旧存档迁移专项（使用隔离测试存档副本）
	# ============================================================
	# Case A: 旧档合法无障碍坐标 (500, 540) -> 必须原样保留！
	GameState.player_pos = Vector2(500, 540)
	GameState.map_layout_versions.clear()  # 模拟无版本号的旧档
	SaveManager.save_game(1)
	var r_a: Dictionary = SaveManager.load_game(1)
	await get_tree().process_frame
	var info_a: Dictionary = wb.last_migration_info
	_check(bool(r_a["ok"]) and pc.global_position.distance_to(Vector2(500, 540)) < 1.0 and not bool(info_a.get("migrated", true)),
		"2A_OLD_SAVE_VALID_POS_KEPT", "raw=(500,540) final=%s mode=%s" % [str(pc.global_position.round()), str(info_a.get("mode", ""))])

	# Case B: 旧档落入障碍内（水磨坊地基内 (958, 460)）-> 必须迁移至安全点！
	GameState.player_pos = Vector2(958, 460)
	GameState.map_layout_versions.clear()
	SaveManager.save_game(2)
	var r_b: Dictionary = SaveManager.load_game(2)
	await get_tree().process_frame
	var info_b: Dictionary = wb.last_migration_info
	var migrated_pos_b: Vector2 = pc.global_position
	_check(bool(r_b["ok"]) and bool(info_b.get("migrated", false)) and not wb._rev3_layer.is_position_blocked(migrated_pos_b, 9.5),
		"2B_OLD_SAVE_BLOCKED_BUILDING_MIGRATED", "raw=(958,460) safe=%s mode=%s" % [str(migrated_pos_b.round()), str(info_b.get("mode", ""))])

	# Case C: 旧档落入灵溪水面内 (1072, 720) -> 必须迁移至陆地安全点！
	GameState.player_pos = Vector2(1072, 720)
	GameState.map_layout_versions.clear()
	SaveManager.save_game(3)
	var r_c: Dictionary = SaveManager.load_game(3)
	await get_tree().process_frame
	var info_c: Dictionary = wb.last_migration_info
	_check(bool(r_c["ok"]) and bool(info_c.get("migrated", false)) and not wb._rev3_layer.is_position_blocked(pc.global_position, 9.5),
		"2C_OLD_SAVE_BLOCKED_WATER_MIGRATED", "raw=(1072,720) safe=%s mode=%s" % [str(pc.global_position.round()), str(info_c.get("mode", ""))])

	# Case D: 保存已迁移存档后连续读档两次 -> 第二次不再重复迁移！
	GameState.player_pos = migrated_pos_b
	GameState.map_layout_versions["qingshi_village"] = "rev3"
	SaveManager.save_game(2)
	SaveManager.load_game(2)
	await get_tree().process_frame
	var pos_read1: Vector2 = pc.global_position
	var mode_read1: String = str(wb.last_migration_info.get("mode", ""))
	SaveManager.load_game(2)
	await get_tree().process_frame
	var pos_read2: Vector2 = pc.global_position
	var mode_read2: String = str(wb.last_migration_info.get("mode", ""))
	_check(pos_read1 == pos_read2 and mode_read1 == "already_rev3_skip" and mode_read2 == "already_rev3_skip",
		"2D_SAME_SAVE_DOUBLE_LOAD_NO_REMIGRATION", "read1=%s(%s) read2=%s(%s)" % [str(pos_read1.round()), mode_read1, str(pos_read2.round()), mode_read2])

	# ============================================================
	# 3. 全清单逐项走达并实际触发交互：3 NPC、4 采集点、1 宝箱、2 村落物件、8 门前、2 跨图传送口(去程+回程)
	# ============================================================
	GameState.start_new_game("全实体交互测试", "standard")
	wb.set_qingshi_map_version("rev3")
	EventBus.map_change_requested.emit("qingshi_village", Vector2(704, 520))
	await get_tree().process_frame
	await get_tree().physics_frame
	pc.ui_blocking_input = false

	# 3A. 3 位 NPC 逐一走到并实际触发 interact()
	var npc_ids: Array = ["elder_chen", "villager_ahu", "taoist_xuanchen"]
	for nid in npc_ids:
		var target_npc: Node2D = null
		for n in get_tree().get_nodes_in_group("npcs"):
			if n is NPCActor and n.npc_id == nid:
				target_npc = n
				break
		var ok_n: bool = false
		var detail_n: String = "not_found"
		if target_npc != null:
			# 定位到对应区域主路后实走到 NPC 旁触发交互
			if nid == "elder_chen": pc.global_position = Vector2(760, 480)
			elif nid == "villager_ahu": pc.global_position = Vector2(1280, 580)
			elif nid == "taoist_xuanchen": pc.global_position = Vector2(1372, 308)
			await _walk_to(target_npc.global_position + Vector2(0, 18), 320, 28.0)
			dialogue_hits.clear()
			target_npc.interact()
			await get_tree().process_frame
			ok_n = (nid in dialogue_hits) and (pc.global_position.distance_to(target_npc.global_position) <= 54.0)
			detail_n = "npc_pos=%s player_pos=%s dialogue_fired=%s" % [str(target_npc.global_position.round()), str(pc.global_position.round()), str(nid in dialogue_hits)]
			# 关闭正式 UI 打开的对话弹窗，恢复角色移动输入
			if main_inst.has_node("UIManager"):
				var uim := main_inst.get_node("UIManager")
				if uim.has_method("_close_all_modals"):
					uim.call("_close_all_modals")
			pc.ui_blocking_input = false
		_check(ok_n, "3A_NPC_INTERACT_" + nid, detail_n)

	# 3B. 4 处采集点逐一走达并实际触发采集（校验背包数量 + harvested_nodes 记录）
	var gather_specs: Array = [
		["qs_herb_1", "zhixue_herb", Vector2(384, 768), [Vector2(352, 768), Vector2(280, 748)]],
		["qs_herb_2", "zhixue_herb", Vector2(280, 748), [Vector2(280, 812)]],
		["qs_herb_3", "qingxin_grass", Vector2(752, 664), [Vector2(704, 784), Vector2(748, 856)]],
		["qs_herb_4", "ninglu_herb", Vector2(1248, 580), [Vector2(1280, 704), Vector2(1404, 792), Vector2(1380, 880)]],
	]
	for gs in gather_specs:
		var gid: String = gs[0]
		var iid: String = gs[1]
		var before_cnt: int = InventorySystem.get_item_count(iid)
		pc.global_position = gs[2]
		var reached: bool = await _walk_path(gs[3], 22.0)
		var triggered: bool = false
		for inter in get_tree().get_nodes_in_group("interactables"):
			if inter is Node2D and inter.global_position.distance_to(pc.global_position) <= 56.0 and inter.has_method("get_interact_prompt") and str(inter.call("get_interact_prompt")).contains("采集"):
				inter.interact()
				triggered = true
				break
		var after_cnt: int = InventorySystem.get_item_count(iid)
		var ok_g: bool = reached and triggered and (after_cnt == before_cnt + 1) and GameState.harvested_nodes.has(gid)
		_check(ok_g, "3B_GATHER_" + gid, "reached=%s triggered=%s item=%s(%d->%d)" % [str(reached), str(triggered), iid, before_cnt, after_cnt])

	# 3C. 古祠宝箱 chest_qs_shrine 实走上阶并实际开启（校验 opened_chests 及奖励物品入包：stone_chipped x6 + qingxin_grass x2）
	var qx_before: int = InventorySystem.get_item_count("qingxin_grass")
	var sc_before: int = InventorySystem.get_item_count("stone_chipped") + InventorySystem.spirit_stones_chipped
	pc.global_position = Vector2(1372, 308)
	var reached_chest: bool = await _walk_path([Vector2(1372, 224), Vector2(1410, 224)], 22.0)
	var chest_trig: bool = false
	for inter in get_tree().get_nodes_in_group("interactables"):
		if inter is Node2D and inter.global_position.distance_to(pc.global_position) <= 56.0 and inter.has_method("get_interact_prompt") and str(inter.call("get_interact_prompt")).contains("宝箱"):
			inter.interact()
			chest_trig = true
			break
	var qx_after: int = InventorySystem.get_item_count("qingxin_grass")
	var sc_after: int = InventorySystem.get_item_count("stone_chipped") + InventorySystem.spirit_stones_chipped
	var ok_ch: bool = reached_chest and chest_trig and bool(GameState.opened_chests.get("chest_qs_shrine", false)) and (qx_after == qx_before + 2) and (sc_after == sc_before + 6)
	_check(ok_ch, "3C_CHEST_chest_qs_shrine", "reached=%s triggered=%s stone_chipped=%d->%d qingxin=%d->%d" % [str(reached_chest), str(chest_trig), sc_before, sc_after, qx_before, qx_after])

	# 3D. 村井饮水 (+20 HP) 与村碑铭文交互
	GameState.hp = 50
	pc.global_position = Vector2(760, 504)
	var ok_well_walk: bool = await _walk_to(Vector2(820, 504), 200, 24.0)
	for inter in get_tree().get_nodes_in_group("interactables"):
		if inter is Node2D and inter.global_position.distance_to(pc.global_position) <= 56.0 and inter.has_method("get_interact_prompt") and str(inter.call("get_interact_prompt")).contains("古井"):
			inter.interact()
			break
	_check(ok_well_walk and GameState.hp == 70, "3D_INTERACT_VILLAGE_WELL", "hp=50->%d" % GameState.hp)

	# 3E. 八栋建筑门前逐一实走抵达
	var door_routes: Array = [
		["PlayerHouse", Vector2(352, 544), [Vector2(342, 430), Vector2(304, 356), Vector2(254, 318)]],
		["GeneralStore", Vector2(240, 552), [Vector2(258, 502)]],
		["MedicalHall", Vector2(486, 536), [Vector2(494, 444), Vector2(500, 366)]],
		["ElderHouse", Vector2(834, 434), [Vector2(844, 386), Vector2(848, 344)]],
		["Blacksmith", Vector2(448, 538), [Vector2(448, 672), Vector2(416, 744), Vector2(488, 773), Vector2(560, 773), Vector2(602, 752), Vector2(602, 726)]],
		["Watermill", Vector2(928, 568), [Vector2(920, 526), Vector2(932, 496)]],
		["VillagerHouseAhu", Vector2(1248, 580), [Vector2(1344, 570), Vector2(1344, 542)]],
		["AncientShrine", Vector2(1248, 580), [Vector2(1248, 416), Vector2(1312, 336), Vector2(1372, 308), Vector2(1372, 220)]],
	]
	for dr in door_routes:
		pc.global_position = dr[1]
		var ok_d: bool = await _walk_path(dr[2], 10.0)
		_check(ok_d, "3E_DOOR_" + str(dr[0]), "end=%s" % str(pc.global_position.round()))

	# 3F. 跨图传送口：西口（往临川城 -> 回青石村）+ 东口（往落霞森林 -> 回青石村）双向实测
	# 西口去程
	pc.global_position = Vector2(120, 546)
	var ok_pw_walk: bool = await _walk_to(Vector2(44, 546), 200, 22.0)
	for inter in get_tree().get_nodes_in_group("interactables"):
		if inter is Node2D and inter.global_position.distance_to(pc.global_position) <= 56.0 and inter.has_method("get_interact_prompt") and str(inter.call("get_interact_prompt")).contains("临川城"):
			inter.interact()
			break
	await get_tree().process_frame
	var ok_pw_go: bool = ok_pw_walk and (GameState.current_map_id == "linchuan_city")
	# 临川城回程
	for inter in get_tree().get_nodes_in_group("interactables"):
		if inter is Node2D and inter.has_method("get_interact_prompt") and str(inter.call("get_interact_prompt")).contains("青石村"):
			inter.interact()
			break
	await get_tree().process_frame
	var ok_pw_back: bool = (GameState.current_map_id == "qingshi_village") and (not wb._rev3_layer.is_position_blocked(pc.global_position, 9.5)) and (pc.global_position.distance_to(Vector2(68, 546)) < 2.0)
	_check(ok_pw_go and ok_pw_back, "3F_PORTAL_WEST_LINCHUAN_ROUNDTRIP", "go=%s back=%s land=%s" % [str(ok_pw_go), str(ok_pw_back), str(pc.global_position.round())])

	# 东口去程
	pc.global_position = Vector2(1460, 576)
	var ok_pe_walk: bool = await _walk_to(Vector2(1552, 576), 200, 22.0)
	for inter in get_tree().get_nodes_in_group("interactables"):
		if inter is Node2D and inter.global_position.distance_to(pc.global_position) <= 56.0 and inter.has_method("get_interact_prompt") and str(inter.call("get_interact_prompt")).contains("落霞森林"):
			inter.interact()
			break
	await get_tree().process_frame
	var ok_pe_go: bool = ok_pe_walk and (GameState.current_map_id == "luoxia_forest")
	# 落霞森林回程
	for inter in get_tree().get_nodes_in_group("interactables"):
		if inter is Node2D and inter.has_method("get_interact_prompt") and str(inter.call("get_interact_prompt")).contains("青石村"):
			inter.interact()
			break
	await get_tree().process_frame
	var ok_pe_back: bool = (GameState.current_map_id == "qingshi_village") and (not wb._rev3_layer.is_position_blocked(pc.global_position, 9.5)) and (pc.global_position.distance_to(Vector2(1520, 576)) < 2.0)
	_check(ok_pe_go and ok_pe_back, "3F_PORTAL_EAST_LUOXIA_ROUNDTRIP", "go=%s back=%s land=%s" % [str(ok_pe_go), str(ok_pe_back), str(pc.global_position.round())])

	# 3G. 正式地图内核心通道回归：石桥双向、农田东口与上下段、古祠石阶上下与斜切
	var deck_pts: Array = wb._rev3_layer.mb_root["bridge_layers"]["walkable_deck_centerline_local"]
	var bw2e: Array = [Vector2(968, 594)]
	for dp in deck_pts: bw2e.append(QingshiRev3MapLayer.BRIDGE_POS + Vector2(float(dp[0]), float(dp[1])))
	bw2e.append(Vector2(1176, 594))
	pc.global_position = Vector2(968, 594)
	var ok_bw: bool = await _walk_path(bw2e, 7.0)
	var be2w: Array = bw2e.duplicate(); be2w.reverse()
	var ok_be: bool = await _walk_path(be2w, 7.0)
	_check(ok_bw and ok_be, "3G_REGRESSION_BRIDGE_BIDIR", "w2e=%s e2w=%s" % [str(ok_bw), str(ok_be)])

	pc.global_position = Vector2(382, 718); var fu: Vector2 = await _push_dir(Vector2.LEFT, 40)
	pc.global_position = Vector2(382, 826); var fl: Vector2 = await _push_dir(Vector2.LEFT, 40)
	pc.global_position = Vector2(384, 768); var fg: bool = await _walk_path([Vector2(352, 768), Vector2(280, 768), Vector2(384, 768)], 8.0)
	_check(fu.x >= 356.0 and fl.x >= 356.0 and fg, "3G_REGRESSION_FARM_EAST_GATE_AND_FENCES", "upper_x=%.1f lower_x=%.1f gate=%s" % [fu.x, fl.x, str(fg)])

	pc.global_position = Vector2(1372, 308); var su: bool = await _walk_to(Vector2(1372, 220), 220, 8.0)
	var sd: bool = await _walk_to(Vector2(1372, 308), 220, 8.0)
	pc.global_position = Vector2(1344, 308); var sdb: bool = await _walk_to(Vector2(1372, 266), 180, 8.0)
	pc.global_position = Vector2(1400, 224); var sdt: bool = await _walk_to(Vector2(1372, 266), 180, 8.0)
	_check(su and sd and sdb and sdt, "3G_REGRESSION_SHRINE_STAIRS", "up=%s dn=%s diagB=%s diagT=%s" % [str(su), str(sd), str(sdb), str(sdt)])

	# 清理临时测试存档并恢复真实存档目录
	for s in range(0, 4):
		var sp: String = SaveManager.get_slot_path(s)
		if FileAccess.file_exists(sp): DirAccess.remove_absolute(ProjectSettings.globalize_path(sp))
		if FileAccess.file_exists(sp + ".bak"): DirAccess.remove_absolute(ProjectSettings.globalize_path(sp + ".bak"))
	SaveManager.active_save_dir = orig_save_dir

	logs.append("SUMMARY: PASSED=%d FAILED=%d" % [passed, failed])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var out_f := FileAccess.open(ProjectSettings.globalize_path(OUT_DIR + "/integration_results.txt"), FileAccess.WRITE)
	for l in logs:
		out_f.store_line(l)
	out_f.close()
	print("INTEGRATION_SUMMARY: PASSED=%d FAILED=%d" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)
