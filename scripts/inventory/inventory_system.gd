extends Node
## 统一物品背包、五阶灵石换算钱包与动态供需交易系统 (InventorySystem)

const MAX_SLOTS: int = 36

# 灵石统一以“碎灵石当量”存储，并支持五阶自动换算及背包灵石实物兑换
var spirit_stones_chipped: int = 0
# 背包槽位数组: [{ "item_id": String, "count": int, "quality_bonus": String }]
var slots: Array = []


func reset_new_game() -> void:
	# 凡人开局：身无灵石、无法器、无功法！
	spirit_stones_chipped = 0
	slots.clear()
	EventBus.inventory_changed.emit()
	EventBus.currency_changed.emit(spirit_stones_chipped)


# =====================================================================
# 五阶灵石货币统一换算体系
# =====================================================================
func get_currency_breakdown(amount: int = -1) -> Dictionary:
	var val := spirit_stones_chipped if amount < 0 else amount
	var supreme := val / 10000000
	val %= 10000000
	var high := val / 100000
	val %= 100000
	var mid := val / 1000
	val %= 1000
	var low := val / 10
	var chipped := val % 10
	return {
		"supreme": supreme,
		"high": high,
		"mid": mid,
		"low": low,
		"chipped": chipped
	}


func format_currency(amount: int = -1) -> String:
	var val := spirit_stones_chipped if amount < 0 else amount
	if val <= 0:
		return "0 碎灵石"
	var b := get_currency_breakdown(val)
	var parts: Array[String] = []
	if b["supreme"] > 0:
		parts.append("%d极品" % b["supreme"])
	if b["high"] > 0:
		parts.append("%d上品" % b["high"])
	if b["mid"] > 0:
		parts.append("%d中品" % b["mid"])
	if b["low"] > 0:
		parts.append("%d下品" % b["low"])
	if b["chipped"] > 0:
		parts.append("%d碎" % b["chipped"])
	return " ".join(parts) + "灵石"


func add_currency(chipped_amount: int) -> void:
	spirit_stones_chipped = maxi(0, spirit_stones_chipped + chipped_amount)
	EventBus.currency_changed.emit(spirit_stones_chipped)


func spend_currency(chipped_amount: int) -> bool:
	if chipped_amount <= 0:
		return true
	# 若钱包余额不足但背包内有灵石物品，自动折算补足
	_auto_convert_bag_stones_if_needed(chipped_amount)
	if spirit_stones_chipped < chipped_amount:
		return false
	spirit_stones_chipped -= chipped_amount
	EventBus.currency_changed.emit(spirit_stones_chipped)
	return true


func _auto_convert_bag_stones_if_needed(needed: int) -> void:
	if spirit_stones_chipped >= needed:
		return
	for stone_id in ["stone_chipped", "stone_low", "stone_mid", "stone_high"]:
		var rate := int(DataManager.currency_rates.get(stone_id, 0))
		if rate <= 0:
			continue
		while spirit_stones_chipped < needed and get_item_count(stone_id) > 0:
			remove_item(stone_id, 1)
			spirit_stones_chipped += rate


func lose_percentage_currency(pct: float) -> int:
	var lost := int(floor(spirit_stones_chipped * clampf(pct, 0.0, 0.9)))
	spirit_stones_chipped = maxi(0, spirit_stones_chipped - lost)
	EventBus.currency_changed.emit(spirit_stones_chipped)
	return lost


# =====================================================================
# 背包增删查用与装备穿戴
# =====================================================================
func get_item_count(item_id: String) -> int:
	var total := 0
	for s in slots:
		if s["item_id"] == item_id:
			total += int(s["count"])
	return total


func has_items(requirements: Array) -> bool:
	for req in requirements:
		if get_item_count(req["item_id"]) < int(req["count"]):
			return false
	return true


func add_item(item_id: String, count: int = 1, meta: Dictionary = {}) -> bool:
	if count <= 0:
		return false
	var cfg := DataManager.get_item(item_id)
	if cfg.is_empty():
		push_warning("未知物品 ID: " + item_id)
		return false

	# 灵石类同时入包（方便修炼直接消耗灵石，也可一键兑入灵石袋或自动抵扣）
	var stackable := bool(cfg.get("stackable", true))
	if stackable:
		for s in slots:
			if s["item_id"] == item_id:
				s["count"] = int(s["count"]) + count
				EventBus.inventory_changed.emit()
				QuestSystem.notify_item_collected(item_id)
				return true

	var to_add := 1 if stackable else count
	for _i in range(to_add):
		if slots.size() >= MAX_SLOTS:
			EventBus.push_notify("储物袋已满，无法装入【%s】！" % cfg.get("name", item_id), "warn")
			return false
		var entry := {
			"item_id": item_id,
			"count": count if stackable else 1
		}
		if not meta.is_empty():
			entry["meta"] = meta.duplicate(true)
		slots.append(entry)

	EventBus.inventory_changed.emit()
	QuestSystem.notify_item_collected(item_id)
	return true


func remove_item(item_id: String, count: int = 1) -> bool:
	if get_item_count(item_id) < count:
		return false
	var rem := count
	for i in range(slots.size() - 1, -1, -1):
		if slots[i]["item_id"] == item_id:
			var have := int(slots[i]["count"])
			if have <= rem:
				rem -= have
				slots.remove_at(i)
			else:
				slots[i]["count"] = have - rem
				rem = 0
			if rem <= 0:
				break
	EventBus.inventory_changed.emit()
	return true


func lose_one_unbound_item() -> String:
	var candidates: Array[int] = []
	for i in range(slots.size()):
		var cfg := DataManager.get_item(slots[i]["item_id"])
		if not bool(cfg.get("bound", false)) and cfg.get("type", "") != "quest_item":
			candidates.append(i)
	if candidates.is_empty():
		return ""
	var idx := candidates[randi() % candidates.size()]
	var item_id: String = slots[idx]["item_id"]
	var item_name: String = DataManager.get_item(item_id).get("name", item_id)
	remove_item(item_id, 1)
	return item_name


func use_item(slot_index: int) -> String:
	if slot_index < 0 or slot_index >= slots.size():
		return ""
	var slot_entry: Dictionary = slots[slot_index]
	var item_id: String = slot_entry["item_id"]
	var cfg := DataManager.get_item(item_id)
	var itype: String = cfg.get("type", "")
	var eff: Dictionary = cfg.get("effects", {})
	var iname: String = cfg.get("name", item_id)

	# 1. 灵石兑入随身灵石袋或直接吸收
	if itype == "currency":
		var rate := int(DataManager.currency_rates.get(item_id, 1))
		var cnt := int(slot_entry["count"])
		remove_item(item_id, cnt)
		add_currency(rate * cnt)
		AudioManager.play_sfx("pickup")
		var msg := "已将 %d 枚【%s】收入灵石袋（+%d 碎灵石当量）。" % [cnt, iname, rate * cnt]
		EventBus.push_notify(msg, "info")
		return msg

	# 2. 功法玉简参悟
	if itype == "manual" and eff.has("learn_technique"):
		var tech_id: String = eff["learn_technique"]
		var res := CultivationSystem.learn_technique(tech_id)
		if res["ok"]:
			remove_item(item_id, 1)
			AudioManager.play_sfx("meditate")
		EventBus.push_notify(res["msg"], "good" if res["ok"] else "warn")
		return res["msg"]

	# 3. 武器/飞剑、防御法器、快捷符箓装配
	if itype in ["weapon", "defense_artifact", "talisman"]:
		var equip_key := itype
		var old_id: String = GameState.equipment.get(equip_key, "")
		var new_meta: Dictionary = slot_entry.get("meta", {})
		if itype != "talisman":
			remove_item(item_id, 1)
			if old_id != "":
				add_item(old_id, 1, GameState.equipment_affixes.get(equip_key, {}))
			GameState.equipment[equip_key] = item_id
			GameState.equipment_affixes[equip_key] = new_meta
		else:
			# 符箓直接绑定快捷槽，消耗仍在释放时扣除
			GameState.equipment["talisman"] = item_id
		GameState.recalculate_and_clamp_vitals(false)
		EventBus.equipment_changed.emit()
		AudioManager.play_sfx("ui_click")
		var msg := "已装配【%s】。" % iname
		EventBus.push_notify(msg, "good")
		return msg

	# 4. 丹药、草药、功法残卷服用/吸收
	var applied := false
	var pill_mult := CultivationSystem.get_pill_absorption_multiplier() if itype == "pill" else 1.0
	var notes: Array[String] = []

	if eff.has("heal_hp"):
		var gain := int(round(float(eff["heal_hp"]) * pill_mult))
		GameState.hp = mini(GameState.get_max_hp(), GameState.hp + gain)
		notes.append("气血+%d" % gain)
		applied = true
	if eff.has("heal_mp") and GameState.get_realm_order() >= 1:
		var gain_mp := int(round(float(eff["heal_mp"]) * pill_mult))
		GameState.mp = mini(GameState.get_max_mp(), GameState.mp + gain_mp)
		notes.append("灵力+%d" % gain_mp)
		applied = true
	if eff.has("cultivation_exp"):
		if GameState.active_technique_id == "":
			var warn_msg := "尚未参悟修仙功法，无法炼化【%s】中的灵气！" % iname
			EventBus.push_notify(warn_msg, "warn")
			return warn_msg
		var gain_exp := float(eff["cultivation_exp"]) * pill_mult
		CultivationSystem.add_cultivation_exp(gain_exp)
		notes.append("修为+%.0f" % gain_exp)
		applied = true
	if eff.has("perm_spirit_sense"):
		if GameState.pill_ningshen_used_count < 3:
			var ss := int(eff["perm_spirit_sense"])
			GameState.permanent_spirit_sense_bonus += ss
			GameState.pill_ningshen_used_count += 1
			notes.append("神识永久+%d" % ss)
		applied = true
	if eff.has("breakthrough_buff"):
		GameState.breakthrough_pill_bonus = maxf(GameState.breakthrough_pill_bonus, float(eff["breakthrough_buff"]))
		notes.append("破境率+%d%%" % int(float(eff["breakthrough_buff"]) * 100.0))
		applied = true
	if bool(eff.get("cure_weakness", false)) and GameState.meridian_weakness_timer > 0.0:
		GameState.meridian_weakness_timer = 0.0
		notes.append("经脉伤势尽愈")
		applied = true

	if applied:
		remove_item(item_id, 1)
		AudioManager.play_sfx("pickup")
		EventBus.player_stats_changed.emit()
		var msg := "服用【%s】：%s" % [iname, "，".join(notes)]
		EventBus.push_notify(msg, "good")
		return msg

	var info_msg := "【%s】乃材料或信物，可在炼丹/炼器/任务中使用。" % iname
	EventBus.push_notify(info_msg, "info")
	return info_msg


func use_quick_healing_item() -> void:
	for pid in ["pill_huichun", "zhixue_herb", "ninglu_herb"]:
		for i in range(slots.size()):
			if slots[i]["item_id"] == pid:
				use_item(i)
				return
	EventBus.push_notify("储物袋中暂无回春丹或止血草！", "warn")


# =====================================================================
# 动态供需商店买卖逻辑
# =====================================================================
func get_shop_buy_price(shop_id: String, item_id: String) -> int:
	var item_cfg := DataManager.get_item(item_id)
	var base_price := int(item_cfg.get("price", 10))
	var shop_cfg: Dictionary = DataManager.shops.get(shop_id, {})
	var base_mult := 1.0
	for entry in shop_cfg.get("items", []):
		if entry["item_id"] == item_id:
			base_mult = float(entry.get("base_mult", 1.0))
			break
	var st: Dictionary = GameState.shop_states.get(shop_id, {})
	var vol_map: Dictionary = st.get("trade_volume", {})
	var net_bought := int(vol_map.get(item_id, 0))
	# 供需浮动：买得越多价格上浮（最高 +60%），卖给商人越多价格下探（最低 70%）
	var supply_demand_mult := clampf(1.0 + float(net_bought) * 0.05, 0.70, 1.60)
	return maxi(1, int(round(float(base_price) * base_mult * supply_demand_mult)))


func get_shop_sell_price(shop_id: String, item_id: String) -> int:
	var item_cfg := DataManager.get_item(item_id)
	var base_price := int(item_cfg.get("price", 4))
	var st: Dictionary = GameState.shop_states.get(shop_id, {})
	var vol_map: Dictionary = st.get("trade_volume", {})
	var net_bought := int(vol_map.get(item_id, 0))
	var supply_demand_mult := clampf(0.65 + float(net_bought) * 0.03, 0.35, 0.85)
	return maxi(1, int(round(float(base_price) * supply_demand_mult)))


func buy_from_shop(shop_id: String, item_id: String, count: int = 1) -> Dictionary:
	var st: Dictionary = GameState.shop_states.get(shop_id, {})
	var stock_map: Dictionary = st.get("stock", {})
	var cur_stock := int(stock_map.get(item_id, 0))
	if cur_stock < count:
		return {"ok": false, "msg": "商铺该灵物库存不足！"}
	var unit_price := get_shop_buy_price(shop_id, item_id)
	var total_cost := unit_price * count
	if not spend_currency(total_cost):
		return {"ok": false, "msg": "灵石不足（需 %s）！" % format_currency(total_cost)}
	if not add_item(item_id, count):
		add_currency(total_cost)
		return {"ok": false, "msg": "储物袋空间不足！"}

	stock_map[item_id] = cur_stock - count
	var vol_map: Dictionary = st.get("trade_volume", {})
	vol_map[item_id] = int(vol_map.get(item_id, 0)) + count
	AudioManager.play_sfx("pickup")
	var iname: String = DataManager.get_item(item_id).get("name", item_id)
	return {"ok": true, "msg": "购入【%s】x%d，花费 %s。" % [iname, count, format_currency(total_cost)]}


func sell_to_shop(shop_id: String, item_id: String, count: int = 1) -> Dictionary:
	var cfg := DataManager.get_item(item_id)
	if bool(cfg.get("bound", false)) or cfg.get("type", "") == "quest_item":
		return {"ok": false, "msg": "【%s】乃绑定仙缘或关键信物，不可出售！" % cfg.get("name", item_id)}
	if get_item_count(item_id) < count:
		return {"ok": false, "msg": "持有数量不足！"}

	var unit_price := get_shop_sell_price(shop_id, item_id)
	var gain := unit_price * count
	remove_item(item_id, count)
	add_currency(gain)

	var st: Dictionary = GameState.shop_states.get(shop_id, {})
	var stock_map: Dictionary = st.get("stock", {})
	stock_map[item_id] = int(stock_map.get(item_id, 0)) + count
	var vol_map: Dictionary = st.get("trade_volume", {})
	vol_map[item_id] = int(vol_map.get(item_id, 0)) - count
	AudioManager.play_sfx("pickup")
	return {"ok": true, "msg": "售出【%s】x%d，获 %s。" % [cfg.get("name", item_id), count, format_currency(gain)]}


func serialize() -> Dictionary:
	return {
		"spirit_stones_chipped": spirit_stones_chipped,
		"slots": slots.duplicate(true)
	}


func deserialize(data: Dictionary) -> void:
	spirit_stones_chipped = int(data.get("spirit_stones_chipped", 0))
	slots = data.get("slots", []).duplicate(true)
	EventBus.inventory_changed.emit()
	EventBus.currency_changed.emit(spirit_stones_chipped)
