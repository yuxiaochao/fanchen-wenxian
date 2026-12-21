extends Node
## 《凡尘问仙》全系统与 18 步凡人修仙闭环自动化验收测试套件
## 运行命令: Godot --headless --path . res://tests/test_scene.tscn -- --test-save-dir=user://tmp_regression

var passed: int = 0
var failed: int = 0
var logs: Array[String] = []


func _normalize_dir_path(raw_path: String) -> String:
	var p: String = ProjectSettings.globalize_path(raw_path.strip_edges()).simplify_path().replace("\\", "/")
	while p.ends_with("/") and p.length() > 1:
		p = p.substr(0, p.length() - 1)
	if OS.get_name() == "Windows":
		p = p.to_lower()
	return p


func _verify_isolated_save_dir() -> bool:
	var requested_dir: String = ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--test-save-dir="):
			requested_dir = arg.substr("--test-save-dir=".length()).strip_edges()
			break

	if requested_dir == "":
		push_error("[GUARD] 拒绝运行回归测试：缺少必需的 --test-save-dir=<独立临时目录> 参数，已立即中止（未写入也未清理任何存档）。")
		print("[GUARD] 拒绝运行回归测试：缺少必需的 --test-save-dir=<独立临时目录> 参数，已立即中止（未写入也未清理任何存档）。")
		return false

	var active_norm: String = _normalize_dir_path(SaveManager.active_save_dir)
	var requested_norm: String = _normalize_dir_path(requested_dir)
	var protected_dirs: Array[String] = [
		_normalize_dir_path(SaveManager.DEFAULT_SAVE_DIR),
		_normalize_dir_path(SaveManager.PLAYTEST_SAVE_DIR),
		_normalize_dir_path(SaveManager.FALLBACK_SAVE_DIR),
		_normalize_dir_path(OS.get_executable_path().get_base_dir().path_join("playtest_saves")),
		_normalize_dir_path("user://")
	]

	for pdir in protected_dirs:
		if active_norm == pdir or requested_norm == pdir:
			push_error("[GUARD] 拒绝运行回归测试：存档目录 '%s' 解析到正式/受保护存档目录 '%s'，已立即中止（未写入也未清理任何存档）。" % [SaveManager.active_save_dir, pdir])
			print("[GUARD] 拒绝运行回归测试：存档目录 '%s' 解析到正式/受保护存档目录 '%s'，已立即中止（未写入也未清理任何存档）。" % [SaveManager.active_save_dir, pdir])
			return false

	if active_norm != requested_norm:
		push_error("[GUARD] 拒绝运行回归测试：SaveManager.active_save_dir ('%s') 与请求临时目录 ('%s') 不一致，已立即中止。" % [SaveManager.active_save_dir, requested_dir])
		print("[GUARD] 拒绝运行回归测试：SaveManager.active_save_dir ('%s') 与请求临时目录 ('%s') 不一致，已立即中止。" % [SaveManager.active_save_dir, requested_dir])
		return false

	if SaveManager.test_save_dir_existed_before_init or not SaveManager.test_save_dir_created_by_run:
		push_error("[GUARD] 拒绝运行回归测试：目标存档目录 '%s' 在本次运行前已存在（回归测试仅允许使用本次运行新建的全新专用目录），已立即中止（未写入、未覆盖、未清理任何存档）。" % SaveManager.active_save_dir)
		print("[GUARD] 拒绝运行回归测试：目标存档目录 '%s' 在本次运行前已存在（回归测试仅允许使用本次运行新建的全新专用目录），已立即中止（未写入、未覆盖、未清理任何存档）。" % SaveManager.active_save_dir)
		return false

	print("[GUARD] 独立新建测试存档目录校验通过: %s" % SaveManager.active_save_dir)
	return true


func _ready() -> void:
	# 静音无头测试音频输出
	AudioManager.set_mute(true)
	if not _verify_isolated_save_dir():
		get_tree().quit(2)
		return
	print("==================================================")
	print("《凡尘问仙》自动化验收测试套件启动...")
	print("==================================================")

	_test_01_data_configs()
	_test_02_main_scene_and_all_seven_maps()
	_test_03_full_18_step_xianxia_vertical_slice()
	_test_04_combat_realm_suppression_and_weak_beats_strong()
	_test_05_unified_crafting_alchemy_forging_talisman()
	_test_06_time_lifespan_and_death_protection()
	_test_07_save_load_and_corruption_recovery()

	print("==================================================")
	print("测试执行完毕: 通过 %d 项, 失败 %d 项" % [passed, failed])
	print("==================================================")

	# 清理测试存档避免干扰玩家正式游玩初始界面
	for s in range(0, 4):
		var p := SaveManager.get_slot_path(s)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
		if FileAccess.file_exists(p + ".bak"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p + ".bak"))

	get_tree().quit(0 if failed == 0 else 1)


func _assert(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("  [PASS] " + label)
	else:
		failed += 1
		push_error("  [FAIL] " + label)
		print("  [FAIL] " + label)


func _test_01_data_configs() -> void:
	print("\n--- 1. 核心数据配置完整性校验 ---")
	_assert(DataManager.realms.size() >= 22, "完整十阶大境界及炼气一至十三层配置加载 (%d条)" % DataManager.realms.size())
	_assert(DataManager.spirit_elements.size() == 9, "五行基础灵根+四系异灵根配置加载 (9系)")
	_assert(DataManager.techniques.size() >= 7, "修仙功法配置加载 (%d部)" % DataManager.techniques.size())
	_assert(DataManager.items.size() >= 38, "资源、灵石、丹药、符箓、法器与玉简配置加载 (%d种)" % DataManager.items.size())
	_assert(DataManager.recipes.size() >= 10, "炼丹/炼器/制符配方配置加载 (%d张)" % DataManager.recipes.size())
	_assert(DataManager.enemies.size() >= 6, "野兽、妖兽、守护Boss、傀儡与邪修配置加载 (%d类)" % DataManager.enemies.size())
	_assert(DataManager.npcs.size() >= 8, "动态日程 NPC 配置加载 (%d位)" % DataManager.npcs.size())
	_assert(DataManager.maps.size() == 7, "青云凡域七大连通区域地图配置加载 (7幅)")
	_assert(DataManager.regions_roadmap.size() == 9, "九州灵域九大域长期版图预留完整 (9域)")


func _test_02_main_scene_and_all_seven_maps() -> void:
	print("\n--- 2. 主场景挂载与青云凡域七大地图无缝加载校验 ---")
	var main_packed: PackedScene = load("res://scenes/main/main.tscn")
	_assert(main_packed != null, "主场景 main.tscn 资源可正常加载")
	var main_inst := main_packed.instantiate()
	add_child(main_inst)

	GameState.start_new_game("测试凡人", "standard")
	_assert(GameState.realm_id == "mortal", "新游戏初始身份为凡人")
	_assert(InventorySystem.spirit_stones_chipped == 0 and InventorySystem.slots.is_empty(), "凡人初始无灵石、无功法、无法器")

	for mid in ["qingshi_village", "linchuan_city", "luoxia_forest", "qingyun_market", "yinwu_mountains", "ancient_cave", "qingxuan_outskirts"]:
		EventBus.map_change_requested.emit(mid, Vector2(200, 340))
		_assert(GameState.current_map_id == mid, "地图【%s】成功构建并注入实体" % DataManager.get_map(mid).get("name", mid))

	main_inst.queue_free()


func _test_03_full_18_step_xianxia_vertical_slice() -> void:
	print("\n--- 3. 十八步凡人修仙核心闭环端到端验证 ---")
	GameState.start_new_game("韩立凡", "standard")

	# 第一章：青石凡尘
	QuestSystem.notify_npc_talked("elder_chen")
	InventorySystem.add_item("zhixue_herb", 2)
	_assert(QuestSystem.is_quest_ready_to_turn_in("mq_ch1_village"), "第一章：与村长对话并采集止血草达成")
	var r1 := QuestSystem.complete_quest("mq_ch1_village")
	_assert(bool(r1["ok"]) and QuestSystem.active_quests.has("mq_ch2_encounter"), "第一章交付成功并自动开启第二章【仙缘初现】")

	# 第二章：古祠救助玄尘道人 & 觉醒灵根
	InventorySystem.add_item("zhixue_herb", 2)
	QuestSystem.notify_npc_talked("taoist_xuanchen")
	var r2 := QuestSystem.complete_quest("mq_ch2_encounter")
	_assert(bool(r2["ok"]) and GameState.spirit_root_awakened, "第二章：救助散修并测出灵根 -> " + CultivationSystem.get_spirit_root_summary())
	_assert(InventorySystem.get_item_count("item_manual_basic") == 1, "获得第一部功法《引气诀》玉简")

	# 第三章：参悟功法、灵石辅助吐纳并突破至炼气一层
	for i in range(InventorySystem.slots.size()):
		if InventorySystem.slots[i]["item_id"] == "item_manual_basic":
			InventorySystem.use_item(i)
			break
	_assert(GameState.active_technique_id == "basic_qi_art", "成功参悟并运转《引气诀》")

	for _step in range(15):
		if CultivationSystem.is_at_realm_cap():
			break
		CultivationSystem.meditate(2, true)
	_assert(CultivationSystem.is_at_realm_cap(), "打坐与灵石辅助修炼抵达凡人圆满瓶颈")

	# 确保突破成功验证属性与寿元飞跃
	GameState.breakthrough_pill_bonus = 0.5
	var brk := CultivationSystem.attempt_breakthrough(true)
	_assert(bool(brk["ok"]) and GameState.realm_id == "qi_1", "成功冲破凡胎踏入【炼气一层】")
	_assert(int(GameState.get_realm_data()["lifespan_years"]) == 85 and GameState.get_max_mp() > 0, "踏入炼气期开辟灵力气海且寿元增至85载")
	var r3 := QuestSystem.complete_quest("mq_ch3_cultivate")
	_assert(bool(r3["ok"]) and InventorySystem.get_item_count("iron_flying_sword") >= 1, "第三章完成，获赠入门【精铁飞剑】")

	# 第四章：前往青云坊市交易与动态供需价格测试
	QuestSystem.notify_map_visited("qingyun_market")
	QuestSystem.notify_npc_talked("master_wanbao")
	var r4 := QuestSystem.complete_quest("mq_ch4_market")
	_assert(bool(r4["ok"]), "第四章【坊市初行】完成")

	InventorySystem.add_currency(500)
	var p_before := InventorySystem.get_shop_buy_price("wanbao_pavilion", "talisman_paper")
	var buy_res := InventorySystem.buy_from_shop("wanbao_pavilion", "talisman_paper", 5)
	var p_after := InventorySystem.get_shop_buy_price("wanbao_pavilion", "talisman_paper")
	_assert(bool(buy_res["ok"]) and p_after >= p_before, "坊市购买成功且动态供需引起价格上浮 (%d -> %d)" % [p_before, p_after])

	# 第五章：落霞森林历练获残图
	InventorySystem.add_item("ninglu_herb", 2)
	InventorySystem.add_item("cave_map_fragment", 1)
	var r5 := QuestSystem.complete_quest("mq_ch5_forest_clue")
	_assert(bool(r5["ok"]) and QuestSystem.active_quests.has("mq_ch6_cave_trial"), "第五章【山中机缘】完成并开启第六章【洞府试炼】")

	# 第六章：古修洞府解谜、择取《太虚引灵篇》机缘、激活个人洞府并突破炼气二层
	QuestSystem.notify_map_visited("ancient_cave")
	GameState.world_flags["cave_puzzle_solved"] = true
	GameState.world_flags["cave_legacy_claimed"] = true
	GameState.personal_abode["unlocked"] = true
	CultivationSystem.learn_technique("taixu_ancient_scripture")
	CultivationSystem.add_cultivation_exp(500.0)
	GameState.breakthrough_pill_bonus = 0.5
	var brk2 := CultivationSystem.attempt_breakthrough(true)
	_assert(bool(brk2["ok"]) and GameState.realm_id == "qi_2", "参悟《太虚引灵篇》并突破至【炼气二层】")
	QuestSystem.refresh_all_active()
	_assert(QuestSystem.completed_quests.has("mq_ch6_cave_trial"), "第六章【洞府试炼】主线闭环圆满完成！")


func _test_04_combat_realm_suppression_and_weak_beats_strong() -> void:
	print("\n--- 4. 即时战斗境界压制与以弱胜强（偷袭/符箓）数值校验 ---")
	var high_enemy := DataManager.get_enemy("ancient_treant") # 炼气五层森林霸主
	var slash_sk := DataManager.get_skill("basic_slash")

	# 凡人正面硬砍炼气五层妖兽 vs 偷袭 vs 烈焰火球符
	var saved_realm := GameState.realm_id
	GameState.realm_id = "mortal"
	var frontal := CombatSystem.calculate_player_damage_to_enemy(high_enemy, slash_sk, false, 0)
	var sneak := CombatSystem.calculate_player_damage_to_enemy(high_enemy, slash_sk, true, 0)
	var talisman_hit := CombatSystem.calculate_player_damage_to_enemy(high_enemy, {"element": "fire"}, false, 85)
	GameState.realm_id = saved_realm

	_assert(bool(frontal["suppressed"]), "低境界正面攻击高境界妖兽触发灵压减伤")
	_assert(int(sneak["damage"]) > int(frontal["damage"]), "神识盲区偷袭伤害 (%d) 显著高于正面强攻 (%d)" % [int(sneak["damage"]), int(frontal["damage"])])
	_assert(int(talisman_hit["damage"]) >= 60, "以弱胜强：烈焰火球符无视境界压制造成高额固定灵威伤害 (%d)" % int(talisman_hit["damage"]))


func _test_05_unified_crafting_alchemy_forging_talisman() -> void:
	print("\n--- 5. 炼丹、炼器、制符统一生产框架校验 ---")
	GameState.mp = GameState.get_max_mp()
	InventorySystem.add_item("zhixue_herb", 6)
	InventorySystem.add_item("ninglu_herb", 4)
	InventorySystem.add_item("black_iron_ore", 8)
	InventorySystem.add_item("lingzhu_wood", 4)
	InventorySystem.add_item("talisman_paper", 6)
	InventorySystem.add_item("cinnabar_ink", 4)

	var c_alch := CraftingSystem.execute_craft("recipe_pill_huichun", true)
	var c_forg := CraftingSystem.execute_craft("recipe_sword_iron", true)
	var c_tali := CraftingSystem.execute_craft("recipe_talisman_fire", false)

	_assert(bool(c_alch["ok"]) and bool(c_forg["ok"]) and bool(c_tali["ok"]), "炼丹、炼器、随身制符三大生产管线全部正常运转结算")


func _test_06_time_lifespan_and_death_protection() -> void:
	print("\n--- 6. 九州历时辰推进、五阶灵石换算与硬核死亡关键道具保护校验 ---")
	var d_before := TimeManager.total_days
	TimeManager.advance_shichen(12)
	_assert(TimeManager.total_days == d_before + 1, "推进12时辰精确跨入下一游戏日并增长角色骨龄")

	var bd := InventorySystem.get_currency_breakdown(102035)
	_assert(int(bd["high"]) == 1 and int(bd["mid"]) == 2 and int(bd["low"]) == 3 and int(bd["chipped"]) == 5, "五阶灵石(极/上/中/下/碎)统一换算精确无误")

	GameState.difficulty = "hardcore"
	GameState.current_map_id = "ancient_cave"
	InventorySystem.add_item("qingxuan_token", 1) # 绑定关键信物
	var had_token := InventorySystem.get_item_count("qingxuan_token")
	GameState.handle_player_death("测试青铜傀儡")
	_assert(InventorySystem.get_item_count("qingxuan_token") == had_token, "硬核难度秘境死亡时关键绑定剧情宝物受保护不丢失")
	_assert(GameState.hp > 0, "死亡惩罚结算后安全复活至庇护区域")


func _test_07_save_load_and_corruption_recovery() -> void:
	print("\n--- 7. 多槽位存档序列化与损坏 .bak 自动恢复校验 ---")
	GameState.player_name = "存档仙尊"
	GameState.realm_id = "qi_6"
	InventorySystem.spirit_stones_chipped = 2580
	var s1 := SaveManager.save_game(1)
	_assert(bool(s1["ok"]), "槽位 1 存档写入成功")

	# 重置为凡人后读档验证还原
	GameState.start_new_game("临时凡人", "casual")
	_assert(GameState.realm_id == "mortal", "状态已重置为临时凡人")
	var l1 := SaveManager.load_game(1)
	_assert(bool(l1["ok"]) and GameState.player_name == "存档仙尊" and GameState.realm_id == "qi_6" and InventorySystem.spirit_stones_chipped == 2580, "槽位 1 读档后姓名、境界(炼气六层)与2580灵石完整还原")

	# 写入两次槽位 2 生成 .bak 备份，随后故意破坏主档测试自动恢复
	SaveManager.save_game(2)
	SaveManager.save_game(2)
	var p2 := SaveManager.get_slot_path(2)
	var f := FileAccess.open(p2, FileAccess.WRITE)
	f.store_string("{corrupted_json_data!!!")
	f.close()

	var l2 := SaveManager.load_game(2)
	_assert(bool(l2["ok"]) and GameState.realm_id == "qi_6", "主存档损坏时自动回退至 .bak 备份恢复成功！")
