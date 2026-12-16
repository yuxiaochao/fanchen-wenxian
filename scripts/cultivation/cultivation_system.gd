extends Node
## 灵根觉醒、功法适配、打坐吐纳与破境突破核心系统 (CultivationSystem)

const BASE_MEDITATE_EXP_PER_SHICHEN: float = 16.0


# =====================================================================
# 1. 灵根随机生成与描述
# =====================================================================
func awaken_random_spirit_roots(forced_roots: Array = []) -> Dictionary:
	if not forced_roots.is_empty():
		GameState.spirit_roots = forced_roots.duplicate()
	else:
		var count := _roll_root_count()
		var basic_pool := ["gold", "wood", "water", "fire", "earth"]
		basic_pool.shuffle()
		var chosen: Array = []
		# 18% 概率变异出一枚特殊异灵根（单或双灵根时尤为惊艳）
		if count <= 2 and randf() < 0.22:
			var specials := ["wind", "thunder", "ice", "dark"]
			chosen.append(specials[randi() % specials.size()])
		while chosen.size() < count and not basic_pool.is_empty():
			var cand: String = basic_pool.pop_back()
			if not chosen.has(cand):
				chosen.append(cand)
		GameState.spirit_roots = chosen

	GameState.spirit_root_awakened = true
	var tier_cfg := get_root_count_tier_config()
	GameState.spirit_root_tier_title = tier_cfg.get("title", "普通灵根")
	var summary := get_spirit_root_summary()
	EventBus.spirit_root_awakened.emit(GameState.spirit_roots, GameState.spirit_root_tier_title)
	EventBus.player_stats_changed.emit()
	return {"roots": GameState.spirit_roots, "tier": GameState.spirit_root_tier_title, "summary": summary}


func _roll_root_count() -> int:
	var total_w := 0
	for k in DataManager.spirit_count_tiers.keys():
		total_w += int(DataManager.spirit_count_tiers[k].get("weight", 10))
	var roll := randi() % maxi(1, total_w)
	var acc := 0
	for c in [1, 2, 3, 4, 5]:
		acc += int(DataManager.spirit_count_tiers.get(str(c), {}).get("weight", 10))
		if roll < acc:
			return c
	return 3


func get_root_count_tier_config() -> Dictionary:
	var c := clampi(GameState.spirit_roots.size(), 1, 5)
	return DataManager.spirit_count_tiers.get(str(c), {"title": "三灵根", "cultivation_mult": 1.0, "breakthrough_bonus": 0.0, "pill_efficiency": 1.0, "hunyuan_synergy": 1.0})


func get_spirit_root_summary() -> String:
	if not GameState.spirit_root_awakened or GameState.spirit_roots.is_empty():
		return "未测灵根（凡胎）"
	var names: Array[String] = []
	for r in GameState.spirit_roots:
		var el: Dictionary = DataManager.spirit_elements.get(r, {})
		names.append(el.get("short", r))
	return "%s系 · %s" % ["".join(names), GameState.spirit_root_tier_title]


# =====================================================================
# 2. 功法参悟、切换与契合度计算
# =====================================================================
func can_learn_technique(tech_id: String) -> Dictionary:
	if not GameState.spirit_root_awakened:
		return {"ok": false, "msg": "尚未觉醒灵根，无法感应功法行气路线！（请先前往村东北古祠找玄尘道人测灵）"}
	var tech := DataManager.get_technique(tech_id)
	if tech.is_empty():
		return {"ok": false, "msg": "未知功法典籍。"}
	if GameState.learned_techniques.has(tech_id):
		return {"ok": false, "msg": "已参悟过%s，无需重复研习。" % tech.get("name", "")}

	var req_elems: Array = tech.get("required_elements", [])
	if not req_elems.is_empty():
		var matched := false
		for re in req_elems:
			if GameState.spirit_roots.has(re):
				matched = true
				break
		if not matched:
			return {"ok": false, "msg": "灵根属性不合！参悟%s需具备对应属性灵根。" % tech.get("name", "")}
	return {"ok": true, "msg": "可参悟"}


func learn_technique(tech_id: String) -> Dictionary:
	var chk := can_learn_technique(tech_id)
	if not chk["ok"]:
		return chk
	var tech := DataManager.get_technique(tech_id)
	GameState.learned_techniques.append(tech_id)
	set_active_technique(tech_id)
	QuestSystem.refresh_all_active()
	return {"ok": true, "msg": "成功参悟功法%s！已解锁对应行气路线与法术。" % tech.get("name", tech_id)}


func set_active_technique(tech_id: String) -> bool:
	if not GameState.learned_techniques.has(tech_id):
		return false
	GameState.active_technique_id = tech_id
	var tech := DataManager.get_technique(tech_id)
	for sk in tech.get("unlock_skills", []):
		if not GameState.unlocked_skills.has(sk):
			GameState.unlocked_skills.append(sk)
		# 自动填入空白法术快捷栏 1/2/3
		var sk_cfg := DataManager.get_skill(sk)
		if sk_cfg.get("type", "") in ["projectile", "buff"] and sk != "flying_sword_basic":
			if not GameState.equipped_spells.has(sk):
				for idx in range(GameState.equipped_spells.size()):
					if GameState.equipped_spells[idx] == "":
						GameState.equipped_spells[idx] = sk
						break
	GameState.recalculate_and_clamp_vitals(false)
	EventBus.technique_changed.emit(tech_id)
	EventBus.player_stats_changed.emit()
	return true


func get_technique_affinity_multiplier(tech_id: String = "") -> float:
	var tid := GameState.active_technique_id if tech_id == "" else tech_id
	if tid == "":
		return 0.0
	var tech := DataManager.get_technique(tid)
	if tech.is_empty():
		return 0.0
	var base_mult := float(tech.get("cultivation_speed_mult", 1.0))
	if bool(tech.get("is_hunyuan", false)):
		# 古修混元功法：四灵根/五灵根获得逆袭共鸣加成！
		var tier_cfg := get_root_count_tier_config()
		return base_mult * float(tier_cfg.get("hunyuan_synergy", 1.0))
	var elems: Array = tech.get("elements", ["all"])
	if elems.has("all"):
		return base_mult
	for e in elems:
		if GameState.spirit_roots.has(e):
			return base_mult * 1.12
	return float(tech.get("mismatch_mult", 0.85))


func get_pill_absorption_multiplier() -> float:
	var tier_cfg := get_root_count_tier_config()
	var mult := float(tier_cfg.get("pill_efficiency", 1.0))
	for r in GameState.spirit_roots:
		var el: Dictionary = DataManager.spirit_elements.get(r, {})
		mult += float(el.get("pill_absorb_bonus", 0.0)) * 0.5
	return clampf(mult, 0.8, 2.0)


func get_element_Bonus_for_craft(category: String) -> float:
	var bonus := 0.0
	for r in GameState.spirit_roots:
		var el: Dictionary = DataManager.spirit_elements.get(r, {})
		if category == "alchemy":
			bonus += float(el.get("alchemy_bonus", 0.0))
		elif category == "forging":
			bonus += float(el.get("forging_bonus", 0.0))
	return clampf(bonus, 0.0, 0.35)


# =====================================================================
# 3. 修炼效率计算、打坐吐纳与灵石辅助修炼
# =====================================================================
func calculate_cultivation_rate_per_shichen(use_spirit_stone: bool = false) -> Dictionary:
	if not GameState.spirit_root_awakened or GameState.active_technique_id == "":
		return {"rate": 0.0, "root_mult": 0.0, "tech_mult": 0.0, "env_qi": GameState.get_current_ambient_qi(), "stone_bonus": 0.0}

	var tier_cfg := get_root_count_tier_config()
	var root_mult := float(tier_cfg.get("cultivation_mult", 1.0))
	for r in GameState.spirit_roots:
		var el: Dictionary = DataManager.spirit_elements.get(r, {})
		root_mult += float(el.get("speed_bonus", 0.0)) * 0.5

	var tech_mult := get_technique_affinity_multiplier()
	var env_qi := GameState.get_current_ambient_qi()
	var stone_bonus := 0.65 if use_spirit_stone else 0.0
	var state_mult := 0.65 if GameState.meridian_weakness_timer > 0.0 else 1.0

	var rate := BASE_MEDITATE_EXP_PER_SHICHEN * root_mult * tech_mult * env_qi * (1.0 + stone_bonus) * state_mult
	return {
		"rate": maxf(1.0, rate),
		"root_mult": root_mult,
		"tech_mult": tech_mult,
		"env_qi": env_qi,
		"stone_bonus": stone_bonus,
		"state_mult": state_mult
	}


func meditate(shichen_count: int = 2, use_spirit_stone: bool = false) -> Dictionary:
	if not GameState.spirit_root_awakened:
		return {"ok": false, "msg": "尚未觉醒灵根，无法感应天地灵气！"}
	if GameState.active_technique_id == "":
		return {"ok": false, "msg": "尚未运转任何修仙功法，请先在储物袋参悟《引气诀》玉简！"}
	if is_at_realm_cap():
		return {"ok": false, "msg": "当前境界修为已臻圆满瓶颈，请准备冲击下一境界！"}

	var stones_consumed := 0
	if use_spirit_stone:
		# 每个时辰消耗 5 碎灵石当量（即 2 个时辰消耗 1 枚下品灵石）
		var cost := 5 * shichen_count
		if InventorySystem.spend_currency(cost):
			stones_consumed = cost
		elif InventorySystem.remove_item("stone_low", 1):
			stones_consumed = 10
		elif InventorySystem.remove_item("stone_chipped", cost):
			stones_consumed = cost
		else:
			use_spirit_stone = false

	var info := calculate_cultivation_rate_per_shichen(use_spirit_stone)
	var total_gain := float(info["rate"]) * float(shichen_count)

	TimeManager.advance_shichen(shichen_count)
	add_cultivation_exp(total_gain)
	# 打坐同时恢复气血与灵力
	GameState.hp = mini(GameState.get_max_hp(), GameState.hp + 18 * shichen_count)
	if GameState.get_realm_order() >= 1:
		GameState.mp = mini(GameState.get_max_mp(), GameState.mp + 25 * shichen_count)
	AudioManager.play_sfx("meditate")
	EventBus.player_stats_changed.emit()

	var stone_txt := "（灵石助修消耗 %d 碎灵石当量）" % stones_consumed if stones_consumed > 0 else ""
	var msg := "静坐吐纳 %d 个时辰%s，获得 %.0f 点修为，气血灵力有所恢复。" % [shichen_count, stone_txt, total_gain]
	EventBus.push_notify(msg, "good")
	return {"ok": true, "gain": total_gain, "msg": msg}


func add_cultivation_exp(amount: float, allow_without_tech: bool = false) -> void:
	if amount <= 0.0:
		return
	if not allow_without_tech and GameState.active_technique_id == "":
		return
	var max_exp := float(GameState.get_realm_data().get("max_exp", 100))
	GameState.cultivation_exp = clampf(GameState.cultivation_exp + amount, 0.0, max_exp)
	EventBus.player_stats_changed.emit()


func is_at_realm_cap() -> bool:
	var max_exp := float(GameState.get_realm_data().get("max_exp", 100))
	return GameState.cultivation_exp >= max_exp - 0.01


# =====================================================================
# 4. 境界瓶颈与突破机制（含成功率与失败代价）
# =====================================================================
func calculate_breakthrough_chance(use_stone_guard: bool = false) -> float:
	var rdata := GameState.get_realm_data()
	var base := float(rdata.get("breakthrough_base_chance", 0.75))
	var tier_cfg := get_root_count_tier_config()
	var root_bonus := float(tier_cfg.get("breakthrough_bonus", 0.0))
	# 古修《太虚引灵篇》对杂灵根破境有额外扶持
	var tech := DataManager.get_technique(GameState.active_technique_id)
	var tech_bonus := 0.10 if bool(tech.get("is_hunyuan", false)) else 0.0
	var env_bonus := clampf((GameState.get_current_ambient_qi() - 1.0) * 0.08, -0.04, 0.18)
	var stone_bonus := 0.10 if use_stone_guard else 0.0
	var pill_bonus := GameState.breakthrough_pill_bonus
	var weak_penalty := -0.20 if GameState.meridian_weakness_timer > 0.0 else 0.0
	return clampf(base + root_bonus + tech_bonus + env_bonus + stone_bonus + pill_bonus + weak_penalty, 0.15, 1.0)


func attempt_breakthrough(use_stone_guard: bool = false) -> Dictionary:
	var rdata := GameState.get_realm_data()
	if not is_at_realm_cap():
		return {"ok": false, "msg": "修为尚未圆满（%.0f / %.0f），无法冲击下一境界！" % [GameState.cultivation_exp, float(rdata.get("max_exp", 100))]}
	if GameState.active_technique_id == "":
		return {"ok": false, "msg": "无功法护持经脉，强行冲关必遭反噬！请先参悟修仙功法。"}

	var next_id: String = rdata.get("next_realm_id", "")
	if next_id == "":
		return {"ok": false, "msg": "已臻至高境界！"}
	var next_data := DataManager.get_realm(next_id)
	if not bool(next_data.get("playable_in_v1", false)):
		return {"ok": false, "msg": "你已登临青云凡域【炼气十三层大圆满】极境！筑基大道将在后续九州篇章开启。"}

	if use_stone_guard:
		if not InventorySystem.spend_currency(20):
			use_stone_guard = false

	var chance := calculate_breakthrough_chance(use_stone_guard)
	TimeManager.advance_shichen(2)
	var roll := randf()
	GameState.breakthrough_pill_bonus = 0.0

	if roll <= chance:
		GameState.realm_id = next_id
		GameState.cultivation_exp = 0.0
		GameState.meridian_weakness_timer = 0.0
		GameState.recalculate_and_clamp_vitals(true)
		AudioManager.play_sfx("breakthrough")
		var new_name: String = next_data.get("name", next_id)
		var new_life: int = int(next_data.get("lifespan_years", 85))
		EventBus.realm_changed.emit(next_id, new_name)
		QuestSystem.refresh_all_active()
		var msg := "大道争锋，一朝破境！恭喜突破至【%s】，寿元上限增至 %d 载，气血灵力神识全面蜕变！" % [new_name, new_life]
		EventBus.push_notify(msg, "good")
		return {"ok": true, "msg": msg, "new_realm": new_name}
	else:
		# 突破失败代价：损耗 20% 当前修为，气血受损并进入短暂经脉虚弱
		var max_exp := float(rdata.get("max_exp", 100))
		GameState.cultivation_exp = maxf(0.0, max_exp * 0.80)
		GameState.hp = maxi(15, int(GameState.hp * 0.65))
		GameState.meridian_weakness_timer = 25.0
		AudioManager.play_sfx("hit")
		EventBus.player_stats_changed.emit()
		var fail_msg := "冲关受阻（成功率 %d%%）！灵力逆冲致经脉轻度受损，损失两成修为。建议寻高灵气洞天或服【破障灵丹】再试。" % int(chance * 100.0)
		EventBus.push_notify(fail_msg, "danger")
		return {"ok": false, "msg": fail_msg}
