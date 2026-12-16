extends Node
## 修仙百艺统一生产系统：炼丹、炼器、制符共用可扩展管线 (CraftingSystem)

const QUALITY_TIERS: Array[Dictionary] = [
	{"name": "下品", "mult": 1.0, "weight": 48},
	{"name": "中品", "mult": 1.22, "weight": 34},
	{"name": "上品", "mult": 1.48, "weight": 14},
	{"name": "极品", "mult": 1.80, "weight": 4}
]

const FORGING_AFFIX_POOL: Array[Dictionary] = [
	{"label": "锋锐", "stat": "atk", "min": 3, "max": 8},
	{"label": "通灵", "stat": "spirit_sense", "min": 2, "max": 6},
	{"label": "凝元", "stat": "mp_max", "min": 15, "max": 35},
	{"label": "固本", "stat": "hp_max", "min": 20, "max": 50},
	{"label": "厚重", "stat": "def", "min": 3, "max": 7}
]


func get_recipes_by_category(category: String) -> Array:
	var list: Array = []
	for rid in DataManager.recipes.keys():
		var rc: Dictionary = DataManager.recipes[rid]
		if rc.get("category", "") == category:
			list.append(rc)
	return list


func calculate_success_rate(recipe_id: String) -> float:
	var rc: Dictionary = DataManager.recipes.get(recipe_id, {})
	if rc.is_empty():
		return 0.0
	var cat: String = rc.get("category", "alchemy")
	var base := float(rc.get("base_success_rate", 0.70))
	var sense_bonus := clampf(float(GameState.get_spirit_sense()) * 0.0025, 0.0, 0.22)
	var root_bonus := CultivationSystem.get_element_Bonus_for_craft(cat)
	var pity_bonus := float(GameState.craft_pity_bonus.get(cat, 0.0))
	return clampf(base + sense_bonus + root_bonus + pity_bonus, 0.15, 0.98)


func can_craft(recipe_id: String, ignore_station_check: bool = false) -> Dictionary:
	var rc: Dictionary = DataManager.recipes.get(recipe_id, {})
	if rc.is_empty():
		return {"ok": false, "msg": "未知丹方/图谱。"}

	if GameState.get_realm_order() < int(rc.get("min_realm_order", 1)):
		return {"ok": false, "msg": "凡人无体内灵火与神识，须先踏入【炼气期】方可研习修仙百艺！"}

	var req_station: String = rc.get("requires_station", "anywhere")
	if not ignore_station_check and req_station != "anywhere":
		var has_abode_station := (
			bool(GameState.personal_abode.get("unlocked", false))
			and GameState.current_map_id == "ancient_cave"
			and req_station == "alchemy_furnace"
		)
		if GameState.nearby_station != req_station and not has_abode_station:
			var st_name := "三足炼丹鼎" if req_station == "alchemy_furnace" else "地火炼器炉"
			return {"ok": false, "msg": "需靠近【%s】（青云坊市或古修洞府设有炉鼎）方可开炉！" % st_name}

	var mp_cost := int(rc.get("mp_cost", 15))
	if GameState.mp < mp_cost:
		return {"ok": false, "msg": "灵力不足（需 %d 灵力控火凝纹）！" % mp_cost}

	var ings: Array = rc.get("ingredients", [])
	if not InventorySystem.has_items(ings):
		return {"ok": false, "msg": "主辅灵材不足！"}

	return {"ok": true, "msg": "可以制作"}


func execute_craft(recipe_id: String, ignore_station_check: bool = false) -> Dictionary:
	var chk := can_craft(recipe_id, ignore_station_check)
	if not chk["ok"]:
		return chk

	var rc: Dictionary = DataManager.recipes[recipe_id]
	var cat: String = rc.get("category", "alchemy")

	# 扣除材料、灵力与推进游戏内时辰
	for req in rc.get("ingredients", []):
		InventorySystem.remove_item(req["item_id"], int(req["count"]))
	GameState.mp = maxi(0, GameState.mp - int(rc.get("mp_cost", 15)))
	TimeManager.advance_shichen(int(rc.get("shichen_cost", 1)))

	var chance := calculate_success_rate(recipe_id)
	var roll := randf()

	if roll <= chance:
		GameState.craft_pity_bonus[cat] = 0.0
		var quality := _roll_quality()
		var out_id: String = rc["output_item"]
		var out_cnt := int(rc.get("output_count", 1))
		if quality["name"] == "极品" and cat in ["alchemy", "talisman"]:
			out_cnt += 1 # 极品成丹/成符额外多出一枚！

		var meta := {}
		var affix_desc := ""
		if cat == "forging":
			meta = _roll_forging_affixes(quality["mult"])
			affix_desc = "（附加词条：%s）" % meta.get("summary", "精铸")

		InventorySystem.add_item(out_id, out_cnt, meta)
		AudioManager.play_sfx("craft")
		EventBus.player_stats_changed.emit()

		var item_name: String = DataManager.get_item(out_id).get("name", out_id)
		var msg := "【%s成功】凝出 %s品质【%s】x%d！%s" % [
			_cat_cn(cat), quality["name"], item_name, out_cnt, affix_desc
		]
		EventBus.push_notify(msg, "good")
		return {"ok": true, "success": true, "quality": quality["name"], "output_item": out_id, "count": out_cnt, "meta": meta, "msg": msg}
	else:
		# 失败补偿熟练度与残渣返还
		GameState.craft_pity_bonus[cat] = minf(0.30, float(GameState.craft_pity_bonus.get(cat, 0.0)) + 0.08)
		var fail_id: String = rc.get("fail_item", "")
		if fail_id != "":
			InventorySystem.add_item(fail_id, 1)
		AudioManager.play_sfx("hit")
		EventBus.player_stats_changed.emit()
		var fail_msg := "【%s失手】火候微差未能成器（下次成功率提升 +8%%）！" % _cat_cn(cat)
		EventBus.push_notify(fail_msg, "warn")
		return {"ok": true, "success": false, "msg": fail_msg}


func _roll_quality() -> Dictionary:
	var sense_boost := mini(20, GameState.get_spirit_sense() / 4)
	var weights: Array[int] = [
		QUALITY_TIERS[0]["weight"],
		QUALITY_TIERS[1]["weight"] + sense_boost / 2,
		QUALITY_TIERS[2]["weight"] + sense_boost / 3,
		QUALITY_TIERS[3]["weight"] + sense_boost / 5
	]
	var total := 0
	for w in weights:
		total += w
	var r := randi() % maxi(1, total)
	var acc := 0
	for i in range(QUALITY_TIERS.size()):
		acc += weights[i]
		if r < acc:
			return QUALITY_TIERS[i]
	return QUALITY_TIERS[0]


func _roll_forging_affixes(mult: float) -> Dictionary:
	var result := {}
	var count := 2 if mult >= 1.4 else 1
	var pool := FORGING_AFFIX_POOL.duplicate()
	pool.shuffle()
	var parts: Array[String] = []
	for i in range(count):
		var af: Dictionary = pool[i]
		var val := maxi(1, int(round(float(randi_range(int(af["min"]), int(af["max"]))) * mult)))
		var skey: String = af["stat"]
		result[skey] = int(result.get(skey, 0)) + val
		parts.append("%s+%d" % [af["label"], val])
	result["summary"] = " ".join(parts)
	return result


func _cat_cn(cat: String) -> String:
	match cat:
		"alchemy":
			return "炼丹"
		"forging":
			return "炼器"
		"talisman":
			return "制符"
	return "制作"
