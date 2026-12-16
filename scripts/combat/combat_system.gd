extends Node
## 2D 即时战斗数值计算、五行克制、境界压制与以弱胜强机制 (CombatSystem)


func get_element_counter_multiplier(atk_elem: String, def_elem: String) -> float:
	if atk_elem == "" or atk_elem == "none" or def_elem == "" or def_elem == "none":
		return 1.0
	var el_cfg: Dictionary = DataManager.spirit_elements.get(atk_elem, {})
	if el_cfg.get("counters", "") == def_elem:
		return 1.28
	var def_cfg: Dictionary = DataManager.spirit_elements.get(def_elem, {})
	if def_cfg.get("counters", "") == atk_elem:
		return 0.82
	return 1.0


func get_realm_gap_multiplier(
	atk_order: int,
	atk_layer: int,
	def_order: int,
	def_layer: int,
	is_talisman_or_trap: bool = false,
	is_sneak_attack: bool = false
) -> float:
	if is_talisman_or_trap:
		# 符箓与洞府机关蕴含固定天地灵威，几乎不受施术者低境界压制惩罚（以弱胜强核心手段！）
		return 1.0

	var order_diff := atk_order - def_order
	var layer_diff := atk_layer - def_layer
	var mult := 1.0

	if order_diff < 0:
		# 凡人攻击炼气修士：存在明显护体灵压减伤
		mult *= pow(0.58, abs(order_diff))
	elif order_diff > 0:
		mult *= (1.0 + 0.35 * float(order_diff))

	if order_diff == 0:
		if layer_diff < 0:
			# 每低 1 层减伤约 6%，跨大阶小瓶颈更明显
			mult *= maxf(0.38, 1.0 + float(layer_diff) * 0.06)
		elif layer_diff > 0:
			mult *= minf(1.65, 1.0 + float(layer_diff) * 0.05)

	if is_sneak_attack:
		# 偷袭敌人神识未觉察状态：大幅无视护体灵压并造成 1.75x 奇袭伤害！
		var dark_bonus := 0.25 if GameState.spirit_roots.has("dark") else 0.0
		mult = maxf(1.0, mult) * (1.75 + dark_bonus)

	return clampf(mult, 0.25, 3.0)


func calculate_player_damage_to_enemy(
	enemy_cfg: Dictionary,
	skill_cfg: Dictionary,
	is_sneak_attack: bool = false,
	fixed_talisman_dmg: int = 0
) -> Dictionary:
	var def_val := int(enemy_cfg.get("def", 5))
	var def_elem: String = enemy_cfg.get("element", "none")
	var def_order := int(enemy_cfg.get("major_order", 0))
	var def_layer := int(enemy_cfg.get("layer", 0))

	if fixed_talisman_dmg > 0:
		var elem_mult := get_element_counter_multiplier(skill_cfg.get("element", "fire"), def_elem)
		var raw_tal := float(fixed_talisman_dmg) * elem_mult - float(def_val) * 0.35
		return {
			"damage": maxi(8, int(round(raw_tal))),
			"is_crit": false,
			"is_sneak": is_sneak_attack,
			"suppressed": false
		}

	var atk_val := float(GameState.get_attack())
	var power_mult := float(skill_cfg.get("power_mult", 1.0))
	var atk_elem: String = skill_cfg.get("element", "none")

	# 灵根法术增幅
	var root_spell_bonus := 1.0
	if atk_elem != "none" and GameState.spirit_roots.has(atk_elem):
		var el_cfg: Dictionary = DataManager.spirit_elements.get(atk_elem, {})
		root_spell_bonus += float(el_cfg.get("spell_power_bonus", 0.10))
	for special_r in ["thunder", "fire", "gold"]:
		if GameState.spirit_roots.has(special_r) and atk_elem != "none":
			root_spell_bonus += 0.05

	var elem_mult := get_element_counter_multiplier(atk_elem, def_elem)
	var gap_mult := get_realm_gap_multiplier(
		GameState.get_realm_order(),
		GameState.get_realm_layer(),
		def_order,
		def_layer,
		false,
		is_sneak_attack
	)

	# 神识影响暴击率
	var crit_chance := clampf(0.05 + float(GameState.get_spirit_sense()) * 0.0025, 0.05, 0.35)
	if GameState.spirit_roots.has("thunder"):
		crit_chance += 0.08
	var is_crit := randf() < crit_chance
	var crit_mult := 1.55 if is_crit else 1.0

	var base_after_def := maxf(2.0, atk_val * power_mult * root_spell_bonus * elem_mult - float(def_val) * 0.55)
	var final_dmg := maxi(1, int(round(base_after_def * gap_mult * crit_mult)))

	return {
		"damage": final_dmg,
		"is_crit": is_crit,
		"is_sneak": is_sneak_attack,
		"suppressed": gap_mult < 0.78
	}


func apply_damage_to_player(enemy_cfg: Dictionary, raw_power_mult: float = 1.0, source_name_override: String = "") -> int:
	if not GameState.is_in_game:
		return 0
	var e_atk := float(enemy_cfg.get("atk", 12)) * raw_power_mult
	var e_order := int(enemy_cfg.get("major_order", 0))
	var e_layer := int(enemy_cfg.get("layer", 0))
	var is_trap := source_name_override != ""

	var gap_mult := get_realm_gap_multiplier(
		e_order,
		e_layer,
		GameState.get_realm_order(),
		GameState.get_realm_layer(),
		is_trap,
		false
	)
	var mitigated := maxf(2.0, e_atk - float(GameState.get_defense()) * 0.62)
	var dmg := maxi(1, int(round(mitigated * gap_mult)))

	# 优先扣除护身灵盾
	if GameState.shield_hp > 0:
		if GameState.shield_hp >= dmg:
			GameState.shield_hp -= dmg
			EventBus.spawn_float_text(GameState.player_pos + Vector2(0, -24), "护盾-%d" % dmg, Color(0.5, 0.9, 1.0))
			EventBus.player_stats_changed.emit()
			return 0
		else:
			dmg -= GameState.shield_hp
			GameState.shield_hp = 0

	GameState.hp = maxi(0, GameState.hp - dmg)
	AudioManager.play_sfx("hit")
	EventBus.spawn_float_text(GameState.player_pos + Vector2(0, -20), "-%d" % dmg, Color(1.0, 0.35, 0.32))
	EventBus.player_stats_changed.emit()

	if GameState.hp <= 0:
		var killer: String = source_name_override if source_name_override != "" else str(enemy_cfg.get("name", "妖兽"))
		GameState.handle_player_death(killer)
	return dmg


func roll_loot_and_grant(enemy_cfg: Dictionary, world_pos: Vector2) -> Array:
	var dropped_names: Array[String] = []
	for entry in enemy_cfg.get("loot", []):
		if randf() <= float(entry.get("chance", 0.5)):
			var cnt := randi_range(int(entry.get("min", 1)), int(entry.get("max", 1)))
			var item_id: String = entry["item_id"]
			if InventorySystem.add_item(item_id, cnt):
				var iname: String = DataManager.get_item(item_id).get("name", item_id)
				dropped_names.append("%sx%d" % [iname, cnt])
	var exp_rew := float(enemy_cfg.get("exp_reward", 10))
	if GameState.active_technique_id != "" and exp_rew > 0.0:
		CultivationSystem.add_cultivation_exp(exp_rew * 0.35)

	var enemy_id: String = enemy_cfg.get("id", "")
	QuestSystem.notify_enemy_killed(enemy_id)
	EventBus.enemy_defeated.emit(enemy_id, world_pos)
	if not dropped_names.is_empty():
		EventBus.push_notify("战利品收获：%s" % "、".join(dropped_names), "good")
	return dropped_names
