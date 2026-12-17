extends Node
## 核心角色、世界生态、个人洞府与难度风险状态中心 (GameState)

# 难度：casual(休闲) / standard(标准) / hardcore(硬核)
var difficulty: String = "standard"
var is_in_game: bool = false

# 角色基础档案
var player_name: String = "韩立凡"
var age_days: int = 16 * 60  # 初始 16 岁
var max_lifespan_years: int = 65

# 境界与灵根
var realm_id: String = "mortal"
var cultivation_exp: float = 0.0
var spirit_root_awakened: bool = false
var spirit_roots: Array = []          # 例: ["wood", "fire", "water"]
var spirit_root_tier_title: String = "未测灵根（凡胎）"

# 功法与技能
var learned_techniques: Array = []    # 例: ["basic_qi_art"]
var active_technique_id: String = ""
var unlocked_skills: Array = ["basic_slash"]
var equipped_spells: Array = ["", "", ""] # 对应按键 1, 2, 3

# 当前战斗资源与派生属性
var hp: int = 100
var mp: int = 0
var shield_hp: int = 0
var permanent_spirit_sense_bonus: int = 0
var pill_ningshen_used_count: int = 0

# 状态增益/减益
var breakthrough_pill_bonus: float = 0.0
var meridian_weakness_timer: float = 0.0 # 突破失败经脉受损倒计时(秒)
var speed_buff_mult: float = 0.0
var speed_buff_timer: float = 0.0

# 装备栏与词条加成
var equipment: Dictionary = {
	"weapon": "",
	"defense_artifact": "",
	"talisman": ""
}
var equipment_affixes: Dictionary = {
	"weapon": {},
	"defense_artifact": {}
}

# 当前地图与坐标
var current_map_id: String = "qingshi_village"
var player_pos: Vector2 = Vector2(240, 340)
var current_tile_qi_bonus: float = 0.0
var nearby_station: String = "" # "", "alchemy_furnace", "forging_anvil"

# 世界动态状态
var opened_chests: Dictionary = {}
var harvested_nodes: Dictionary = {}   # node_id -> respawn_day
var world_flags: Dictionary = {}       # "cave_puzzle_solved": true, "sect_member": true ...
var map_layout_versions: Dictionary = {} # map_id -> "rev3" 等布局版本号（防止旧档重复迁移）
var pending_save_load: bool = false    # 标记下一次 map_change_requested 来自读档
var cave_pillar_progress: int = 0      # 五行石碑解谜进度 0..5
var npc_affinities: Dictionary = {}
var shop_states: Dictionary = {}       # shop_id -> {last_refresh_day, stock:{item_id:count}, trade_volume:{item_id:net_bought}}
var craft_pity_bonus: Dictionary = {"alchemy": 0.0, "forging": 0.0, "talisman": 0.0}

# 个人洞府架构（长期特色：通关古修洞府后正式激活初阶个人洞府！）
var personal_abode: Dictionary = {
	"unlocked": false,
	"name": "太虚小筑",
	"level": 1,
	"spirit_array_level": 1,
	"herb_field_slots": 2,
	"alchemy_room": true,
	"forging_room": false,
	"talisman_desk": true,
	"defense_array_hp": 500,
	"residents": []
}


func _process(delta: float) -> void:
	if not is_in_game:
		return
	var changed := false
	if meridian_weakness_timer > 0.0:
		meridian_weakness_timer = maxf(0.0, meridian_weakness_timer - delta)
		if meridian_weakness_timer == 0.0:
			EventBus.push_notify("经脉受损已平复，灵力重归圆融。", "info")
			changed = true
	if speed_buff_timer > 0.0:
		speed_buff_timer = maxf(0.0, speed_buff_timer - delta)
		if speed_buff_timer == 0.0:
			speed_buff_mult = 0.0
			changed = true
	# 炼气修士缓慢自然回灵
	if get_realm_order() >= 1 and mp < get_max_mp():
		if Engine.get_process_frames() % 90 == 0:
			mp = mini(get_max_mp(), mp + 1 + get_realm_layer() / 3)
			changed = true
	if changed:
		EventBus.player_stats_changed.emit()


func start_new_game(p_name: String = "韩立凡", diff: String = "standard") -> void:
	player_name = p_name if p_name.strip_edges() != "" else "韩立凡"
	difficulty = diff
	is_in_game = true

	age_days = 16 * TimeManager.DAYS_PER_YEAR
	realm_id = "mortal"
	cultivation_exp = 0.0
	spirit_root_awakened = false
	spirit_roots = []
	spirit_root_tier_title = "未测灵根（凡胎）"

	learned_techniques = []
	active_technique_id = ""
	unlocked_skills = ["basic_slash"]
	equipped_spells = ["", "", ""]

	permanent_spirit_sense_bonus = 0
	pill_ningshen_used_count = 0
	breakthrough_pill_bonus = 0.0
	meridian_weakness_timer = 0.0
	speed_buff_mult = 0.0
	speed_buff_timer = 0.0
	shield_hp = 0

	equipment = {"weapon": "", "defense_artifact": "", "talisman": ""}
	equipment_affixes = {"weapon": {}, "defense_artifact": {}}

	current_map_id = "qingshi_village"
	player_pos = Vector2(704, 520) if WorldMapBuilder.default_qingshi_version == "rev3" else Vector2(240, 340)
	current_tile_qi_bonus = 0.0
	nearby_station = ""

	opened_chests.clear()
	harvested_nodes.clear()
	world_flags.clear()
	map_layout_versions = {"qingshi_village": WorldMapBuilder.default_qingshi_version}
	pending_save_load = false
	cave_pillar_progress = 0
	craft_pity_bonus = {"alchemy": 0.0, "forging": 0.0, "talisman": 0.0}

	personal_abode = {
		"unlocked": false,
		"name": "太虚小筑",
		"level": 1,
		"spirit_array_level": 1,
		"herb_field_slots": 2,
		"alchemy_room": true,
		"forging_room": false,
		"talisman_desk": true,
		"defense_array_hp": 500,
		"residents": []
	}

	npc_affinities.clear()
	for npc_id in DataManager.npcs.keys():
		npc_affinities[npc_id] = int(DataManager.npcs[npc_id].get("affinity", 10))

	_init_shops()
	InventorySystem.reset_new_game()
	TimeManager.reset_new_game()
	recalculate_and_clamp_vitals(true)
	QuestSystem.reset_new_game()

	EventBus.game_started.emit()
	EventBus.map_change_requested.emit(current_map_id, player_pos)


func _init_shops() -> void:
	shop_states.clear()
	for sid in DataManager.shops.keys():
		_refresh_single_shop(sid, 1)


func _refresh_single_shop(shop_id: String, current_day: int) -> void:
	var cfg: Dictionary = DataManager.shops.get(shop_id, {})
	var stock_map: Dictionary = {}
	for entry in cfg.get("items", []):
		stock_map[entry["item_id"]] = int(entry["stock"])
	shop_states[shop_id] = {
		"last_refresh_day": current_day,
		"stock": stock_map,
		"trade_volume": {}
	}


func on_new_day(current_day: int) -> void:
	for sid in DataManager.shops.keys():
		var cfg: Dictionary = DataManager.shops[sid]
		var refresh_days := int(cfg.get("refresh_days", 5))
		var st: Dictionary = shop_states.get(sid, {})
		if current_day - int(st.get("last_refresh_day", 1)) >= refresh_days:
			_refresh_single_shop(sid, current_day)
			if sid == "wanbao_pavilion":
				EventBus.push_notify("青云坊市各大商铺新一批灵物已到货刷新。", "info")


# =====================================================================
# 统一角色属性聚合计算
# =====================================================================
func get_realm_data() -> Dictionary:
	return DataManager.get_realm(realm_id)


func get_realm_order() -> int:
	return int(get_realm_data().get("major_order", 0))


func get_realm_layer() -> int:
	return int(get_realm_data().get("layer", 0))


func get_age_years() -> float:
	return float(age_days) / float(TimeManager.DAYS_PER_YEAR)


func get_remaining_lifespan_years() -> float:
	max_lifespan_years = int(get_realm_data().get("lifespan_years", 65))
	return float(max_lifespan_years) - get_age_years()


func _get_bonus_stat(stat_key: String) -> int:
	var total: int = 0
	if active_technique_id != "":
		var tech := DataManager.get_technique(active_technique_id)
		var b: Dictionary = tech.get("bonus_stats", {})
		total += int(b.get(stat_key, 0))
	for slot in ["weapon", "defense_artifact"]:
		var item_id: String = equipment.get(slot, "")
		if item_id != "":
			var item := DataManager.get_item(item_id)
			var eff: Dictionary = item.get("effects", {})
			total += int(eff.get(stat_key, 0))
			var aff: Dictionary = equipment_affixes.get(slot, {})
			total += int(aff.get(stat_key, 0))
	return total


func get_max_hp() -> int:
	var base := int(get_realm_data().get("hp_max", 100)) + _get_bonus_stat("hp_max")
	return maxi(20, base)


func get_max_mp() -> int:
	if get_realm_order() == 0:
		return 0
	return maxi(0, int(get_realm_data().get("mp_max", 0)) + _get_bonus_stat("mp_max"))


func get_spirit_sense() -> int:
	return int(get_realm_data().get("spirit_sense", 5)) + permanent_spirit_sense_bonus + _get_bonus_stat("spirit_sense")


func get_attack() -> int:
	var base := int(get_realm_data().get("atk", 10)) + _get_bonus_stat("atk")
	if meridian_weakness_timer > 0.0:
		base = int(base * 0.8)
	return maxi(1, base)


func get_defense() -> int:
	var base := int(get_realm_data().get("def", 4)) + _get_bonus_stat("def")
	if meridian_weakness_timer > 0.0:
		base = int(base * 0.8)
	return maxi(0, base)


func get_current_ambient_qi() -> float:
	var map_cfg := DataManager.get_map(current_map_id)
	var base_qi := float(map_cfg.get("ambient_qi", 0.5))
	var abode_bonus := 0.25 if personal_abode.get("unlocked", false) and current_map_id == "ancient_cave" else 0.0
	return base_qi + current_tile_qi_bonus + TimeManager.get_weather_qi_bonus() + abode_bonus


func recalculate_and_clamp_vitals(full_restore: bool = false) -> void:
	max_lifespan_years = int(get_realm_data().get("lifespan_years", 65))
	var mhp := get_max_hp()
	var mmp := get_max_mp()
	if full_restore:
		hp = mhp
		mp = mmp
	else:
		hp = clampi(hp, 1, mhp)
		mp = clampi(mp, 0, mmp)
	EventBus.player_stats_changed.emit()


# =====================================================================
# 死亡与三档难度惩罚机制
# =====================================================================
func handle_player_death(killer_name: String) -> void:
	var map_cfg := DataManager.get_map(current_map_id)
	var is_high_risk := bool(map_cfg.get("high_risk_warning", false))
	var penalty_msg := ""

	match difficulty:
		"casual":
			penalty_msg = "【休闲难度】福大命大，未损失灵石与随身物品。"
		"standard":
			var loss_pct := 0.25 if is_high_risk else 0.10
			var lost_stones := InventorySystem.lose_percentage_currency(loss_pct)
			penalty_msg = "【标准难度】重伤昏迷，遗失了 %d 碎灵石当量的钱财。" % lost_stones
		"hardcore":
			var loss_pct := 0.45 if is_high_risk else 0.20
			var lost_stones := InventorySystem.lose_percentage_currency(loss_pct)
			var dropped_item := ""
			if is_high_risk:
				dropped_item = InventorySystem.lose_one_unbound_item()
			if dropped_item != "":
				penalty_msg = "【硬核难度·险地陨落】遗失 %d 碎灵石当量，且遗落未绑定物品【%s】！（关键剧情与绑定宝物已受天道保护）" % [lost_stones, dropped_item]
			else:
				penalty_msg = "【硬核难度】遗失 %d 碎灵石当量（关键剧情物品未受损）。" % lost_stones

	# 安全复活回青石村或青云坊市医馆
	var safe_map := "qingyun_market" if get_realm_order() >= 1 and world_flags.get("visited_qingyun_market", false) else "qingshi_village"
	var safe_pos := Vector2(512, 520) if safe_map == "qingyun_market" else Vector2(240, 340)

	hp = maxi(20, int(get_max_hp() * 0.6))
	mp = int(get_max_mp() * 0.5)
	shield_hp = 0
	meridian_weakness_timer = 15.0
	TimeManager.advance_shichen(3)

	EventBus.player_died.emit(killer_name, penalty_msg)
	EventBus.push_notify("不敌【%s】重伤脱险！%s" % [killer_name, penalty_msg], "danger")
	EventBus.player_stats_changed.emit()
	EventBus.map_change_requested.emit(safe_map, safe_pos)
