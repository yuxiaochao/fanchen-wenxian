extends Node
## 全局事件总线与输入映射初始化器 (EventBus)

signal notification_pushed(message: String, color_type: String)
signal floating_text_requested(world_pos: Vector2, text: String, color: Color)

signal time_updated(time_dict: Dictionary)
signal shichen_changed(shichen_index: int, shichen_name: String)
signal day_changed(total_days: int)
signal weather_changed(weather_id: String, weather_name: String)

signal player_stats_changed()
signal spirit_root_awakened(roots: Array, tier_title: String)
signal realm_changed(new_realm_id: String, realm_name: String)
signal technique_changed(tech_id: String)

signal inventory_changed()
signal currency_changed(total_chipped: int)
signal equipment_changed()

signal quest_updated(quest_id: String)
signal quest_completed(quest_id: String, title: String)

signal map_change_requested(map_id: String, spawn_pos: Vector2)
signal map_loaded(map_id: String)

signal dialogue_requested(npc_data: Dictionary)
signal shop_requested(shop_id: String, npc_name: String)
signal crafting_requested(station_type: String)
signal legacy_altar_requested(altar_data: Dictionary)
signal danger_portal_confirm_requested(target_map: String, target_pos: Vector2, label: String)

signal enemy_defeated(enemy_id: String, world_pos: Vector2)
signal player_died(reason: String, penalty_summary: String)
signal game_started()
signal game_saved(slot: int)
signal game_loaded(slot: int)


func _ready() -> void:
	_setup_input_map()


func push_notify(msg: String, color_type: String = "info") -> void:
	notification_pushed.emit(msg, color_type)


func spawn_float_text(pos: Vector2, text: String, col: Color = Color.WHITE) -> void:
	floating_text_requested.emit(pos, text, col)


func _setup_input_map() -> void:
	var bindings := {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"interact": [KEY_E, KEY_SPACE],
		"attack": [KEY_J],
		"skill_1": [KEY_1],
		"skill_2": [KEY_2],
		"skill_3": [KEY_3],
		"use_talisman": [KEY_Q],
		"defense_shield": [KEY_R],
		"dash": [KEY_SHIFT],
		"quick_pill": [KEY_F],
		"toggle_cultivation": [KEY_C],
		"toggle_techniques": [KEY_G],
		"toggle_inventory": [KEY_B, KEY_I],
		"toggle_quests": [KEY_L],
		"toggle_map": [KEY_M],
		"toggle_crafting": [KEY_K],
		"pause_menu": [KEY_ESCAPE],
	}
	for action_name in bindings.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		InputMap.action_erase_events(action_name)
		for keycode in bindings[action_name]:
			var ev := InputEventKey.new()
			ev.physical_keycode = keycode
			ev.keycode = keycode
			InputMap.action_add_event(action_name, ev)

	# 鼠标左键绑定普通/飞剑攻击
	var mouse_atk := InputEventMouseButton.new()
	mouse_atk.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("attack", mouse_atk)
