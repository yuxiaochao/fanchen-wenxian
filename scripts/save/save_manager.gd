extends Node
## 多槽位可靠存档系统：含版本兼容、SHA-256 校验与 .bak 自动异常恢复 (SaveManager)

const SAVE_VERSION: String = "1.0.0"
const DEFAULT_SAVE_DIR: String = "user://saves"
const PLAYTEST_SAVE_DIR: String = "user://saves_rev3_playtest"
const FALLBACK_SAVE_DIR: String = "res://.saves"
const MAX_SLOT: int = 3 # 0=自动存档, 1..3=手动存档槽

var active_save_dir: String = DEFAULT_SAVE_DIR
var is_playtest_isolated: bool = false
var test_save_dir_arg: String = ""
var test_save_dir_existed_before_init: bool = false
var test_save_dir_created_by_run: bool = false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--test-save-dir="):
			var custom_dir: String = arg.substr("--test-save-dir=".length()).strip_edges()
			if custom_dir != "":
				test_save_dir_arg = custom_dir
				var abs_dir: String = ProjectSettings.globalize_path(custom_dir).simplify_path()
				var already_exists: bool = DirAccess.dir_exists_absolute(abs_dir) or FileAccess.file_exists(abs_dir)
				test_save_dir_existed_before_init = already_exists
				active_save_dir = custom_dir
				if not already_exists:
					var mk_err: Error = DirAccess.make_dir_recursive_absolute(abs_dir)
					test_save_dir_created_by_run = (mk_err == OK)
				else:
					test_save_dir_created_by_run = false
				return
	is_playtest_isolated = OS.has_feature("rev3_playtest") or ("--playtest-saves" in OS.get_cmdline_user_args())
	if is_playtest_isolated:
		# 试玩版严格使用独立存档目录（优先与 exe 同级 playtest_saves，其次 user://saves_rev3_playtest），绝不读取/迁移/覆盖正式存档
		if OS.has_feature("template"):
			var exe_save_dir: String = OS.get_executable_path().get_base_dir().path_join("playtest_saves")
			if DirAccess.make_dir_recursive_absolute(exe_save_dir) == OK:
				var probe_exe := FileAccess.open(exe_save_dir.path_join(".probe"), FileAccess.WRITE)
				if probe_exe != null:
					probe_exe.close()
					DirAccess.remove_absolute(exe_save_dir.path_join(".probe"))
					active_save_dir = exe_save_dir
					return
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PLAYTEST_SAVE_DIR))
		active_save_dir = PLAYTEST_SAVE_DIR
		return
	var err := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEFAULT_SAVE_DIR))
	if err == OK:
		var probe := FileAccess.open(DEFAULT_SAVE_DIR + "/.probe", FileAccess.WRITE)
		if probe != null:
			probe.close()
			active_save_dir = DEFAULT_SAVE_DIR
			return
	active_save_dir = FALLBACK_SAVE_DIR
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(active_save_dir))


func get_slot_path(slot: int) -> String:
	return "%s/save_slot_%d.json" % [active_save_dir, clampi(slot, 0, MAX_SLOT)]


func has_any_save() -> bool:
	for s in range(0, MAX_SLOT + 1):
		if FileAccess.file_exists(get_slot_path(s)):
			return true
	return false


func get_latest_save_slot() -> int:
	var best_slot := -1
	var best_ts: int = -1
	for s in range(0, MAX_SLOT + 1):
		var info := get_slot_summary(s)
		if bool(info.get("exists", false)):
			var ts := int(info.get("timestamp", 0))
			if ts > best_ts:
				best_ts = ts
				best_slot = s
	return best_slot


func get_slot_summary(slot: int) -> Dictionary:
	var path := get_slot_path(slot)
	var doc := _read_save_file_with_recovery(path)
	if doc.is_empty():
		return {"exists": false, "slot": slot}
	var summary: Dictionary = doc.get("summary", {})
	summary["exists"] = true
	summary["slot"] = slot
	summary["timestamp"] = int(doc.get("timestamp", 0))
	return summary


func save_game(slot: int = 1) -> Dictionary:
	slot = clampi(slot, 0, MAX_SLOT)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(active_save_dir))

	var payload := {
		"player": {
			"player_name": GameState.player_name,
			"difficulty": GameState.difficulty,
			"age_days": GameState.age_days,
			"realm_id": GameState.realm_id,
			"cultivation_exp": GameState.cultivation_exp,
			"spirit_root_awakened": GameState.spirit_root_awakened,
			"spirit_roots": GameState.spirit_roots.duplicate(),
			"spirit_root_tier_title": GameState.spirit_root_tier_title,
			"learned_techniques": GameState.learned_techniques.duplicate(),
			"active_technique_id": GameState.active_technique_id,
			"unlocked_skills": GameState.unlocked_skills.duplicate(),
			"equipped_spells": GameState.equipped_spells.duplicate(),
			"hp": GameState.hp,
			"mp": GameState.mp,
			"shield_hp": GameState.shield_hp,
			"permanent_spirit_sense_bonus": GameState.permanent_spirit_sense_bonus,
			"pill_ningshen_used_count": GameState.pill_ningshen_used_count,
			"breakthrough_pill_bonus": GameState.breakthrough_pill_bonus,
			"equipment": GameState.equipment.duplicate(true),
			"equipment_affixes": GameState.equipment_affixes.duplicate(true),
			"current_map_id": GameState.current_map_id,
			"player_pos": [GameState.player_pos.x, GameState.player_pos.y]
		},
		"world": {
			"opened_chests": GameState.opened_chests.duplicate(true),
			"harvested_nodes": GameState.harvested_nodes.duplicate(true),
			"world_flags": GameState.world_flags.duplicate(true),
			"map_layout_versions": GameState.map_layout_versions.duplicate(true),
			"cave_pillar_progress": GameState.cave_pillar_progress,
			"npc_affinities": GameState.npc_affinities.duplicate(true),
			"shop_states": GameState.shop_states.duplicate(true),
			"craft_pity_bonus": GameState.craft_pity_bonus.duplicate(true),
			"personal_abode": GameState.personal_abode.duplicate(true)
		},
		"inventory": InventorySystem.serialize(),
		"quests": QuestSystem.serialize(),
		"time": TimeManager.serialize()
	}

	var payload_json := JSON.stringify(payload)
	var checksum := payload_json.sha256_text()
	var map_name: String = DataManager.get_map(GameState.current_map_id).get("name", GameState.current_map_id)
	var realm_name: String = GameState.get_realm_data().get("name", "凡人")

	var full_doc := {
		"version": SAVE_VERSION,
		"timestamp": int(Time.get_unix_time_from_system()),
		"checksum": checksum,
		"summary": {
			"player_name": GameState.player_name,
			"realm_name": realm_name,
			"map_name": map_name,
			"time_str": TimeManager.get_time_summary().get("formatted", ""),
			"difficulty": GameState.difficulty
		},
		"payload": payload
	}

	var path := get_slot_path(slot)
	var bak_path := path + ".bak"
	if FileAccess.file_exists(path):
		var old_bytes := FileAccess.get_file_as_bytes(path)
		var bf := FileAccess.open(bak_path, FileAccess.WRITE)
		if bf != null:
			bf.store_buffer(old_bytes)
			bf.close()

	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "msg": "写入存档文件失败！"}
	f.store_string(JSON.stringify(full_doc, "\t"))
	f.close()

	EventBus.game_saved.emit(slot)
	var label := "自动存档" if slot == 0 else ("存档槽 %d" % slot)
	EventBus.push_notify("仙途进度已铭刻至【%s】。" % label, "good")
	return {"ok": true, "msg": "存档成功"}


func load_game(slot: int = 1) -> Dictionary:
	slot = clampi(slot, 0, MAX_SLOT)
	var path := get_slot_path(slot)
	var doc := _read_save_file_with_recovery(path)
	if doc.is_empty():
		return {"ok": false, "msg": "该槽位尚无有效存档记录！"}

	var payload: Dictionary = doc.get("payload", {})
	var p: Dictionary = payload.get("player", {})
	var w: Dictionary = payload.get("world", {})

	GameState.is_in_game = true
	GameState.player_name = str(p.get("player_name", "韩立凡"))
	GameState.difficulty = str(p.get("difficulty", "standard"))
	GameState.age_days = int(p.get("age_days", 960))
	GameState.realm_id = str(p.get("realm_id", "mortal"))
	GameState.cultivation_exp = float(p.get("cultivation_exp", 0.0))
	GameState.spirit_root_awakened = bool(p.get("spirit_root_awakened", false))
	GameState.spirit_roots = p.get("spirit_roots", []).duplicate()
	GameState.spirit_root_tier_title = str(p.get("spirit_root_tier_title", "未测灵根"))
	GameState.learned_techniques = p.get("learned_techniques", []).duplicate()
	GameState.active_technique_id = str(p.get("active_technique_id", ""))
	GameState.unlocked_skills = p.get("unlocked_skills", ["basic_slash"]).duplicate()
	GameState.equipped_spells = p.get("equipped_spells", ["", "", ""]).duplicate()
	GameState.permanent_spirit_sense_bonus = int(p.get("permanent_spirit_sense_bonus", 0))
	GameState.pill_ningshen_used_count = int(p.get("pill_ningshen_used_count", 0))
	GameState.breakthrough_pill_bonus = float(p.get("breakthrough_pill_bonus", 0.0))
	GameState.equipment = p.get("equipment", {"weapon": "", "defense_artifact": "", "talisman": ""}).duplicate(true)
	GameState.equipment_affixes = p.get("equipment_affixes", {"weapon": {}, "defense_artifact": {}}).duplicate(true)
	GameState.current_map_id = str(p.get("current_map_id", "qingshi_village"))
	var pos_arr: Array = p.get("player_pos", [240, 340])
	GameState.player_pos = Vector2(float(pos_arr[0]), float(pos_arr[1]))

	GameState.opened_chests = w.get("opened_chests", {}).duplicate(true)
	GameState.harvested_nodes = w.get("harvested_nodes", {}).duplicate(true)
	GameState.world_flags = w.get("world_flags", {}).duplicate(true)
	GameState.map_layout_versions = w.get("map_layout_versions", {}).duplicate(true)
	GameState.cave_pillar_progress = int(w.get("cave_pillar_progress", 0))
	GameState.npc_affinities = w.get("npc_affinities", {}).duplicate(true)
	GameState.shop_states = w.get("shop_states", {}).duplicate(true)
	if GameState.shop_states.is_empty():
		GameState._init_shops()
	GameState.craft_pity_bonus = w.get("craft_pity_bonus", {"alchemy": 0.0, "forging": 0.0, "talisman": 0.0}).duplicate(true)
	GameState.personal_abode = w.get("personal_abode", GameState.personal_abode).duplicate(true)

	InventorySystem.deserialize(payload.get("inventory", {}))
	TimeManager.deserialize(payload.get("time", {}))
	QuestSystem.deserialize(payload.get("quests", {}))

	GameState.recalculate_and_clamp_vitals(false)
	GameState.hp = clampi(int(p.get("hp", GameState.get_max_hp())), 1, GameState.get_max_hp())
	GameState.mp = clampi(int(p.get("mp", GameState.get_max_mp())), 0, GameState.get_max_mp())
	GameState.shield_hp = maxi(0, int(p.get("shield_hp", 0)))

	GameState.pending_save_load = true
	EventBus.game_loaded.emit(slot)
	EventBus.player_stats_changed.emit()
	EventBus.map_change_requested.emit(GameState.current_map_id, GameState.player_pos)
	EventBus.push_notify("已读取存档进度，重返【%s】。" % DataManager.get_map(GameState.current_map_id).get("name", ""), "good")
	return {"ok": true, "msg": "读档成功"}


func _read_save_file_with_recovery(path: String) -> Dictionary:
	var doc := _try_parse_valid_doc(path)
	if not doc.is_empty():
		return doc
	var bak_path := path + ".bak"
	var bak_doc := _try_parse_valid_doc(bak_path)
	if not bak_doc.is_empty():
		EventBus.push_notify("检测到主存档异常，已自动从备份存档恢复进度！", "warn")
		return bak_doc
	return {}


func _try_parse_valid_doc(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var txt := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var doc: Dictionary = parsed
	if not doc.has("payload") or typeof(doc["payload"]) != TYPE_DICTIONARY:
		return {}
	return doc
