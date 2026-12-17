extends Node2D
## 合并前专项验证脚本（支持独立干净进程分步执行，绝不触碰真实存档）
## 支持参数：--step=save-rev3-shrine | load-rev2-walk-save | reload-rev2 | switch-back-rev3 | cushion-and-other-map | clean-perf

const MAIN_SCENE: String = "res://scenes/main/main.tscn"

var main_inst: Node2D
var wb: WorldMapBuilder
var pc: PlayerController
var passed: int = 0
var failed: int = 0


func _ready() -> void:
	AudioManager.set_mute(true)
	_ensure_actions()
	call_deferred("_dispatch")


func _ensure_actions() -> void:
	var km: Dictionary = {"move_left": KEY_A, "move_right": KEY_D, "move_up": KEY_W, "move_down": KEY_S, "interact": KEY_E}
	for act in km.keys():
		if not InputMap.has_action(act):
			InputMap.add_action(act)
			var ev := InputEventKey.new()
			ev.keycode = km[act]
			InputMap.action_add_event(act, ev)


func _check(cond: bool, tag: String, detail: String) -> void:
	if cond: passed += 1
	else: failed += 1
	print("[%s] %s | %s" % ["PASS" if cond else "FAIL", tag, detail])


func _boot_main() -> void:
	main_inst = (load(MAIN_SCENE) as PackedScene).instantiate()
	add_child(main_inst)
	wb = main_inst.get_node("WorldMapBuilder") as WorldMapBuilder
	pc = main_inst.get("player") as PlayerController
	await get_tree().process_frame


func _hide_title() -> void:
	if main_inst.has_node("UIManager"):
		var uim := main_inst.get_node("UIManager")
		if uim.has_method("_show_hud_only"):
			uim.call("_show_hud_only")
	pc.ui_blocking_input = false
	pc.camera.position_smoothing_enabled = false


func _dispatch() -> void:
	var step: String = ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--step="):
			step = arg.substr("--step=".length())

	await _boot_main()
	match step:
		"save-rev3-shrine":
			await _step_save_rev3_shrine()
		"load-rev2-walk-save":
			await _step_load_rev2_walk_save()
		"reload-rev2":
			await _step_reload_rev2()
		"switch-back-rev3":
			await _step_switch_back_rev3()
		"cushion-and-other-map":
			await _step_cushion_and_other_map()
		"clean-perf":
			await _step_clean_perf()
		_:
			print("[FAIL] UNKNOWN_STEP | step=%s" % step)
			failed += 1

	get_tree().quit(0 if failed == 0 else 1)


func _step_save_rev3_shrine() -> void:
	GameState.start_new_game("回退测试凡人", "standard")
	await get_tree().process_frame
	_hide_title()
	pc.global_position = Vector2(1372, 225)
	GameState.player_pos = Vector2(1372, 225)
	var sr: Dictionary = SaveManager.save_game(1)
	_check(bool(sr["ok"]) and wb.qingshi_map_version == "rev3" and GameState.map_layout_versions.get("qingshi_village", "") == "rev3",
		"MG1_SAVE_REV3_SHRINE", "ver=%s saved_pos=%s layout_vers=%s" % [wb.qingshi_map_version, str(GameState.player_pos), str(GameState.map_layout_versions)])


func _step_load_rev2_walk_save() -> void:
	var lr: Dictionary = SaveManager.load_game(1)
	await get_tree().process_frame
	await get_tree().physics_frame
	_hide_title()
	var land_pos: Vector2 = pc.global_position
	var in_bounds: bool = (land_pos.x >= 32.0 and land_pos.x <= 1248.0 and land_pos.y >= 32.0 and land_pos.y <= 768.0)
	var info: Dictionary = wb.last_migration_info

	# 用真实 InputMap 按键在 Rev2 地图内走动 30 物理帧验证无卡死
	Input.action_press("move_right", 1.0)
	for _i in range(30):
		await get_tree().physics_frame
	Input.action_release("move_right")
	var walked_pos: Vector2 = pc.global_position
	var moved_dist: float = land_pos.distance_to(walked_pos)

	var sr: Dictionary = SaveManager.save_game(1)
	_check(bool(lr["ok"]) and bool(sr["ok"]) and wb.qingshi_map_version == "rev2" and in_bounds and moved_dist >= 30.0 and GameState.map_layout_versions.get("qingshi_village", "") == "rev2",
		"MG2_LOAD_REV2_WALK_RESAVE", "land=%s walked=%s dist=%.1f mode=%s layout_vers=%s" % [
			str(land_pos.round()), str(walked_pos.round()), moved_dist, str(info.get("mode", "")), str(GameState.map_layout_versions)
		])


func _step_reload_rev2() -> void:
	var lr: Dictionary = SaveManager.load_game(1)
	await get_tree().process_frame
	await get_tree().physics_frame
	var info: Dictionary = wb.last_migration_info
	_check(bool(lr["ok"]) and wb.qingshi_map_version == "rev2" and str(info.get("mode", "")) == "already_rev2_skip",
		"MG3_RELOAD_REV2_PRESERVED", "pos=%s mode=%s layout_vers=%s" % [str(pc.global_position.round()), str(info.get("mode", "")), str(GameState.map_layout_versions)])


func _step_switch_back_rev3() -> void:
	var lr: Dictionary = SaveManager.load_game(1)
	await get_tree().process_frame
	await get_tree().physics_frame
	_hide_title()
	var land_pos: Vector2 = pc.global_position
	var info: Dictionary = wb.last_migration_info
	var did_check_migration: bool = str(info.get("mode", "")) in ["old_save_kept_valid", "old_save_migrated_safe"]
	var unblocked: bool = not wb._rev3_layer.is_position_blocked(land_pos, 9.5)

	Input.action_press("move_down", 1.0)
	for _i in range(25):
		await get_tree().physics_frame
	Input.action_release("move_down")
	var moved_dist: float = land_pos.distance_to(pc.global_position)

	_check(bool(lr["ok"]) and wb.qingshi_map_version == "rev3" and did_check_migration and unblocked and moved_dist >= 20.0 and GameState.map_layout_versions.get("qingshi_village", "") == "rev3",
		"MG4_SWITCH_BACK_REV3", "raw=%s land=%s walked=%s dist=%.1f mode=%s layout_vers=%s" % [
			str(info.get("raw_pos", Vector2.ZERO)), str(land_pos.round()), str(pc.global_position.round()), moved_dist, str(info.get("mode", "")), str(GameState.map_layout_versions)
		])


func _step_cushion_and_other_map() -> void:
	GameState.start_new_game("蒲团与异图回归", "standard")
	await get_tree().process_frame
	await get_tree().physics_frame
	_hide_title()

	# 1. 古祠聚灵蒲团：觉醒灵根+运转引气诀+备足灵石后，实立于蒲团 (1372,224) 并按真实 KEY_E ("interact") 触发修炼
	GameState.spirit_root_awakened = true
	GameState.spirit_roots = ["wood"]
	GameState.learned_techniques = ["basic_qi_art"]
	GameState.active_technique_id = "basic_qi_art"
	InventorySystem.add_currency(20)
	var exp_before: float = GameState.cultivation_exp
	var shichen_before: int = TimeManager.total_days * 12 + TimeManager.shichen_index
	pc.global_position = Vector2(1372, 224)
	# 先运行 3 帧让 PlayerController._scan_nearby_context() 自动扫描到聚灵蒲团与 qi_bonus=0.45
	for _i in range(3):
		await get_tree().physics_frame
	var qi_detected: float = GameState.current_tile_qi_bonus
	var prompt_detected: String = pc.prompt_label.text

	# 发送真实按键事件 KEY_E 触发 interact 动作
	var ev_down := InputEventKey.new()
	ev_down.keycode = KEY_E
	ev_down.pressed = true
	Input.parse_input_event(ev_down)
	await get_tree().physics_frame
	var ev_up := InputEventKey.new()
	ev_up.keycode = KEY_E
	ev_up.pressed = false
	Input.parse_input_event(ev_up)
	await get_tree().physics_frame

	var exp_after: float = GameState.cultivation_exp
	var shichen_after: int = TimeManager.total_days * 12 + TimeManager.shichen_index
	_check(absf(qi_detected - 0.45) < 0.01 and exp_after > exp_before and shichen_after > shichen_before,
		"MG5_REV3_SHRINE_CUSHION_REAL_KEY_E", "qi_bonus=%.2f prompt='%s' exp=%.1f->%.1f shichen=%d->%d" % [qi_detected, prompt_detected, exp_before, exp_after, shichen_before, shichen_after])

	# 2. 另一张图（临川城 linchuan_city）共享采集点与宝箱回归（含宝箱二次交互不重复发放校验）
	EventBus.map_change_requested.emit("linchuan_city", Vector2(155, 220))
	await get_tree().process_frame
	await get_tree().physics_frame

	var qx_before: int = InventorySystem.get_item_count("qingxin_grass")
	var gather_ok: bool = false
	for inter in get_tree().get_nodes_in_group("interactables"):
		if inter is Node2D and inter.global_position.distance_to(Vector2(155, 220)) <= 40.0 and inter.has_method("get_interact_prompt") and str(inter.call("get_interact_prompt")).contains("采集"):
			inter.interact()
			gather_ok = true
			break
	await get_tree().process_frame
	var qx_after: int = InventorySystem.get_item_count("qingxin_grass")
	_check(gather_ok and qx_after == qx_before + 1 and GameState.harvested_nodes.has("lc_herb_1"),
		"MG6_OTHER_MAP_LINCHUAN_GATHER", "item=qingxin_grass(%d->%d) harvested=%s" % [qx_before, qx_after, str(GameState.harvested_nodes.has("lc_herb_1"))])

	# 临川城宝箱 chest_lc_inn (705, 225)：首次开启得 zhixue_herb x2 + stone_chipped x8；二次开启绝不重复发放！
	var zx0: int = InventorySystem.get_item_count("zhixue_herb")
	var sc0: int = InventorySystem.get_item_count("stone_chipped") + InventorySystem.spirit_stones_chipped
	var chest_node: Node2D = null
	for inter in get_tree().get_nodes_in_group("interactables"):
		if inter is Node2D and inter.global_position.distance_to(Vector2(705, 225)) <= 40.0 and inter.has_method("get_interact_prompt") and str(inter.call("get_interact_prompt")).contains("宝箱"):
			chest_node = inter
			break
	var ok_c1: bool = false
	var ok_c2: bool = false
	var zx1: int = zx0; var sc1: int = sc0
	var zx2: int = zx0; var sc2: int = sc0
	if chest_node != null:
		chest_node.interact()
		zx1 = InventorySystem.get_item_count("zhixue_herb")
		sc1 = InventorySystem.get_item_count("stone_chipped") + InventorySystem.spirit_stones_chipped
		ok_c1 = (zx1 == zx0 + 2 and sc1 == sc0 + 8 and bool(GameState.opened_chests.get("chest_lc_inn", false)))
		chest_node.interact()  # 第二次触发：不得重复发放！
		zx2 = InventorySystem.get_item_count("zhixue_herb")
		sc2 = InventorySystem.get_item_count("stone_chipped") + InventorySystem.spirit_stones_chipped
		ok_c2 = (zx2 == zx1 and sc2 == sc1)
	_check(ok_c1 and ok_c2, "MG7_OTHER_MAP_LINCHUAN_CHEST_NO_DUP", "1st=(zx:%d->%d,sc:%d->%d) 2nd=(zx:%d,sc:%d)" % [zx0, zx1, sc0, sc1, zx2, sc2])


func _step_clean_perf() -> void:
	var t0: int = Time.get_ticks_usec()
	GameState.start_new_game("干净进程性能采样", "standard")
	var load_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	await get_tree().process_frame
	await get_tree().physics_frame
	_hide_title()
	var nodes: int = get_tree().get_node_count()
	var ft_sum: float = 0.0
	var t_walk0: int = Time.get_ticks_usec()
	Input.action_press("move_right", 1.0)
	for _f in range(120):
		var f0: int = Time.get_ticks_usec()
		await get_tree().process_frame
		ft_sum += float(Time.get_ticks_usec() - f0) / 1000.0
	Input.action_release("move_right")
	var fps: float = 120.0 / maxf(0.001, float(Time.get_ticks_usec() - t_walk0) / 1000000.0)
	var avg_ms: float = ft_sum / 120.0
	var peak_mb: float = float(OS.get_static_memory_peak_usage()) / (1024.0 * 1024.0)
	print("CLEAN_PERF_%s: load_ms=%.2f walk_fps=%.1f avg_frame_ms=%.2f nodes=%d isolated_peak_mem_mb=%.1f" % [
		wb.qingshi_map_version.to_upper(), load_ms, fps, avg_ms, nodes, peak_mb
	])
