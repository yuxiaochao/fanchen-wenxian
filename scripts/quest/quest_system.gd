extends Node
## 配置化主线/支线/隐藏/多结局任务系统 (QuestSystem)

# active_quests: quest_id -> { "progress": [int, int, ...] }
var active_quests: Dictionary = {}
var completed_quests: Dictionary = {} # quest_id -> chosen_branch_id or "done"


func reset_new_game() -> void:
	active_quests.clear()
	completed_quests.clear()
	for qid in DataManager.quests.keys():
		var q: Dictionary = DataManager.quests[qid]
		if bool(q.get("auto_start", false)):
			start_quest(qid, true)


func start_quest(quest_id: String, silent: bool = false) -> bool:
	if active_quests.has(quest_id) or completed_quests.has(quest_id):
		return false
	var q := DataManager.get_quest(quest_id)
	if q.is_empty():
		return false
	var objs: Array = q.get("objectives", [])
	var prog: Array = []
	for _i in range(objs.size()):
		prog.append(0)
	active_quests[quest_id] = {"progress": prog}
	_recheck_state_objectives(quest_id)
	EventBus.quest_updated.emit(quest_id)
	if not silent:
		EventBus.push_notify("新仙途纪事：【%s·%s】" % [q.get("chapter", "任务"), q.get("title", "")], "good")
	return true


func _recheck_state_objectives(quest_id: String) -> void:
	if not active_quests.has(quest_id):
		return
	var q := DataManager.get_quest(quest_id)
	var objs: Array = q.get("objectives", [])
	var prog: Array = active_quests[quest_id]["progress"]
	for i in range(objs.size()):
		var obj: Dictionary = objs[i]
		var otype: String = obj.get("type", "")
		var target: String = obj.get("target", "")
		match otype:
			"collect":
				prog[i] = mini(int(obj["count"]), InventorySystem.get_item_count(target))
			"learn_technique":
				if GameState.learned_techniques.has(target):
					prog[i] = 1
			"reach_realm_order":
				var min_layer := int(obj.get("min_layer", 1))
				if GameState.get_realm_order() > 1 or (GameState.get_realm_order() == 1 and GameState.get_realm_layer() >= min_layer):
					prog[i] = 1
			"visit_map":
				if GameState.current_map_id == target or bool(GameState.world_flags.get("visited_" + target, false)):
					prog[i] = 1
			"world_flag":
				if bool(GameState.world_flags.get(target, false)):
					prog[i] = 1
			"sect_qualify":
				if (GameState.get_realm_order() >= 1 and GameState.get_realm_layer() >= 4) or InventorySystem.get_item_count("qingxuan_token") > 0:
					prog[i] = 1


func refresh_all_active() -> void:
	var qids := active_quests.keys()
	for qid in qids:
		_recheck_state_objectives(qid)
		var q := DataManager.get_quest(qid)
		# 无交付 NPC 的任务（如第六章终极洞府试炼）达标后自动完结领奖
		if q.get("turn_in_npc", "") == "" and is_quest_ready_to_turn_in(qid):
			complete_quest(qid)
		else:
			EventBus.quest_updated.emit(qid)


func notify_npc_talked(npc_id: String) -> void:
	for qid in active_quests.keys():
		var q := DataManager.get_quest(qid)
		var objs: Array = q.get("objectives", [])
		var prog: Array = active_quests[qid]["progress"]
		for i in range(objs.size()):
			if objs[i].get("type", "") == "talk" and objs[i].get("target", "") == npc_id:
				# 若交付需要消耗道具，确认道具齐备才计为完成交付对话
				var req_items: Array = q.get("consume_items", [])
				if q.get("turn_in_npc", "") == npc_id and not req_items.is_empty():
					if InventorySystem.has_items(req_items):
						prog[i] = int(objs[i]["count"])
				else:
					prog[i] = int(objs[i]["count"])
		EventBus.quest_updated.emit(qid)


func notify_item_collected(_item_id: String) -> void:
	refresh_all_active()


func notify_enemy_killed(enemy_id: String) -> void:
	for qid in active_quests.keys():
		var q := DataManager.get_quest(qid)
		var objs: Array = q.get("objectives", [])
		var prog: Array = active_quests[qid]["progress"]
		for i in range(objs.size()):
			if objs[i].get("type", "") == "kill" and objs[i].get("target", "") == enemy_id:
				prog[i] = mini(int(objs[i]["count"]), int(prog[i]) + 1)
		EventBus.quest_updated.emit(qid)


func notify_map_visited(map_id: String) -> void:
	GameState.world_flags["visited_" + map_id] = true
	refresh_all_active()


func is_quest_ready_to_turn_in(quest_id: String) -> bool:
	if not active_quests.has(quest_id):
		return false
	_recheck_state_objectives(quest_id)
	var q := DataManager.get_quest(quest_id)
	var objs: Array = q.get("objectives", [])
	var prog: Array = active_quests[quest_id]["progress"]
	for i in range(objs.size()):
		if int(prog[i]) < int(objs[i]["count"]):
			return false
	var req_items: Array = q.get("consume_items", [])
	if not req_items.is_empty() and not InventorySystem.has_items(req_items):
		return false
	return true


func get_available_quests_for_npc(npc_id: String) -> Array:
	var out: Array = []
	for qid in DataManager.quests.keys():
		if active_quests.has(qid) or completed_quests.has(qid):
			continue
		var q: Dictionary = DataManager.quests[qid]
		if q.get("giver_npc", "") == npc_id and not bool(q.get("auto_start", false)):
			# 主线章节按序解锁，支线/隐藏随时可接
			if q.get("category", "side") != "main":
				out.append(qid)
	return out


func get_turn_in_quests_for_npc(npc_id: String) -> Array:
	var out: Array = []
	for qid in active_quests.keys():
		var q := DataManager.get_quest(qid)
		if q.get("turn_in_npc", "") == npc_id and is_quest_ready_to_turn_in(qid):
			out.append(qid)
	return out


func complete_quest(quest_id: String, choice_id: String = "") -> Dictionary:
	if not is_quest_ready_to_turn_in(quest_id):
		return {"ok": false, "msg": "任务条件尚未达成。"}
	var q := DataManager.get_quest(quest_id)

	# 先移出进行中列表，防止发放奖励道具触发 notify_item_collected 时重入递归！
	active_quests.erase(quest_id)
	completed_quests[quest_id] = choice_id if choice_id != "" else "done"

	# 扣除交付物品
	for req in q.get("consume_items", []):
		InventorySystem.remove_item(req["item_id"], int(req["count"]))

	# 特殊剧情事件触发（如第二章灵根觉醒！）
	var special_note := ""
	if q.get("special_action", "") == "awaken_spirit_root":
		var res := CultivationSystem.awaken_random_spirit_roots()
		special_note = "【测灵古碑绽放华光：测得 %s！】" % res["summary"]

	# 发放基础奖励
	var rew: Dictionary = q.get("rewards", {})
	for it in rew.get("items", []):
		InventorySystem.add_item(it["item_id"], int(it["count"]))
	if int(rew.get("spirit_stones", 0)) > 0:
		InventorySystem.add_currency(int(rew["spirit_stones"]))
	if float(rew.get("exp", 0)) > 0:
		CultivationSystem.add_cultivation_exp(float(rew["exp"]), true)

	# 发放多结局分支奖励
	var choices: Array = q.get("choices", [])
	if not choices.is_empty():
		var picked: Dictionary = choices[0]
		for ch in choices:
			if ch.get("id", "") == choice_id:
				picked = ch
				break
		var crew: Dictionary = picked.get("rewards", {})
		for it in crew.get("items", []):
			InventorySystem.add_item(it["item_id"], int(it["count"]))
		if int(crew.get("spirit_stones", 0)) > 0:
			InventorySystem.add_currency(int(crew["spirit_stones"]))
		var turn_npc: String = q.get("turn_in_npc", "")
		if turn_npc != "" and crew.has("affinity"):
			GameState.npc_affinities[turn_npc] = int(GameState.npc_affinities.get(turn_npc, 15)) + int(crew["affinity"])

	if quest_id == "hq_qingxuan_gate":
		GameState.world_flags["qingxuan_outer_disciple"] = true
		special_note += " 获授【青玄宗外门客卿】身份！"

	AudioManager.play_sfx("craft")

	var title: String = q.get("title", quest_id)
	EventBus.quest_completed.emit(quest_id, title)
	EventBus.push_notify("完成【%s】！%s" % [title, special_note], "good")

	var next_q: String = q.get("next_quest", "")
	if next_q != "":
		start_quest(next_q)

	return {"ok": true, "msg": "已完成任务【%s】！%s" % [title, special_note]}


## 发言只依赖当前任务与交付状态，不改变任务进度。
func get_npc_story_context(npc_id: String) -> Dictionary:
	var qid := _tracked_quest_id()
	if qid.is_empty():
		return {}
	var q := DataManager.get_quest(qid)
	var lines: Dictionary = q.get("npc_dialogue", {}).get(npc_id, {})
	if q.get("turn_in_npc", "") == npc_id and is_quest_ready_to_turn_in(qid):
		var ready := str(lines.get("ready", ""))
		if not ready.is_empty():
			return {"line": ready}
	return {"line": str(lines.get("active", "")), "continue_action": str(lines.get("continue_action", ""))}


func _tracked_quest_id() -> String:
	for qid in active_quests:
		if DataManager.get_quest(qid).get("category", "") == "main":
			return str(qid)
	return str(active_quests.keys()[0]) if not active_quests.is_empty() else ""


## HUD 只读第一项未完成目标；完整任务清单仍由仙途纪事展示。
func get_hud_guidance() -> Dictionary:
	var qid := _tracked_quest_id()
	if qid.is_empty():
		return {}
	_recheck_state_objectives(qid)
	var q := DataManager.get_quest(qid)
	var title := "%s·%s" % [q.get("chapter", "任务"), q.get("title", "")]
	var objs: Array = q.get("objectives", [])
	var progress: Array = active_quests[qid]["progress"]
	for i in range(objs.size()):
		var objective: Dictionary = objs[i]
		var count := int(objective.get("count", 1))
		if int(progress[i]) >= count:
			continue
		var destination := str(objective.get("guide_map", ""))
		if destination.is_empty():
			match str(objective.get("type", "")):
				"visit_map":
					destination = str(objective.get("target", ""))
				"talk":
					destination = str(DataManager.get_npc(str(objective.get("target", ""))).get("home_map", ""))
		var step := str(objective.get("guide_label", objective.get("label", "")))
		if count > 1:
			step += "  %d/%d" % [int(progress[i]), count]
		return {"title": title, "step": step, "map": destination}
	var npc_id := str(q.get("turn_in_npc", ""))
	if not npc_id.is_empty():
		for item in q.get("consume_items", []):
			var item_id := str(item.get("item_id", ""))
			var need := int(item.get("count", 0))
			if InventorySystem.get_item_count(item_id) < need:
				return {"title": title, "step": "备齐交付物品：%s ×%d" % [DataManager.get_item(item_id).get("name", item_id), need]}
		var npc := DataManager.get_npc(npc_id)
		return {"title": title, "step": "找%s交付任务" % npc.get("name", npc_id), "map": npc.get("home_map", "")}
	return {"title": title, "step": "查看仙途纪事 [L]"}


func get_tracked_quest_summary() -> String:
	var target_qid := _tracked_quest_id()
	if target_qid.is_empty():
		return "当前无进行中任务 · 可自由探索青云凡域、突破更高炼气境界"
	_recheck_state_objectives(target_qid)
	var q := DataManager.get_quest(target_qid)
	var lines: Array[String] = ["【%s·%s】" % [q.get("chapter", "任务"), q.get("title", "")]]
	var objs: Array = q.get("objectives", [])
	var prog: Array = active_quests[target_qid]["progress"]
	var all_done: bool = true
	for i in range(objs.size()):
		var done := int(prog[i]) >= int(objs[i]["count"])
		if not done:
			all_done = false
		# 第一章分步引导：未见村长陈伯前先聚焦寻找陈伯，交谈后再指向西南农田东口采药
		if target_qid == "mq_ch1_village" and i > 0 and int(prog[0]) < int(objs[0]["count"]):
			continue
		var mark := "✓" if done else "○"
		lines.append(" %s %s (%d/%d)" % [mark, objs[i]["label"], int(prog[i]), int(objs[i]["count"])])
	if all_done:
		var tid: String = str(q.get("turn_in_npc", ""))
		if tid != "":
			var tname: String = str(DataManager.get_npc(tid).get("name", tid))
			lines.append(" → 前往【%s】处交付任务" % tname)
	return "\n".join(lines)


func serialize() -> Dictionary:
	return {
		"active_quests": active_quests.duplicate(true),
		"completed_quests": completed_quests.duplicate(true)
	}


func deserialize(data: Dictionary) -> void:
	active_quests = data.get("active_quests", {}).duplicate(true)
	completed_quests = data.get("completed_quests", {}).duplicate(true)
	refresh_all_active()
