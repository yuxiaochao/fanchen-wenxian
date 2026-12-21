class_name NPCActor
extends CharacterBody2D
## 游戏内时辰驱动的动态修仙界/凡俗 NPC 实体（工作、巡逻、修炼、交易、任务交互）

var npc_id: String = ""
var cfg: Dictionary = {}

var _target_pos: Vector2 = Vector2.ZERO
var _current_activity: String = "驻足"
var _anim_timer: float = 0.0
var _facing_row: int = 0
var _directional_pose: bool = false

var sprite: Sprite2D
var name_label: Label
var quest_marker: Label


func setup(p_npc_id: String, pos_override: Dictionary = {}) -> void:
	npc_id = p_npc_id
	cfg = DataManager.get_npc(npc_id).duplicate(true)
	for k in ["spawn_pos", "work_pos", "patrol_pos"]:
		if pos_override.has(k):
			cfg[k] = pos_override[k]
	var sp: Array = cfg.get("spawn_pos", [300, 300])
	global_position = Vector2(float(sp[0]), float(sp[1]))
	_target_pos = global_position

	add_to_group("npcs")
	add_to_group("interactables")

	collision_layer = 2
	collision_mask = 1

	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 11.0
	col.shape = circle
	add_child(col)

	sprite = Sprite2D.new()
	var tex_path: String = cfg.get("sprite", "res://assets/characters/npc_villager.png")
	if ResourceLoader.exists(tex_path):
		sprite.texture = load(tex_path)
	_directional_pose = str(cfg.get("sprite_layout", "")) == "directional_pose" and sprite.texture != null
	sprite.hframes = 1 if _directional_pose else 4
	sprite.vframes = 4
	sprite.position = Vector2(0, -20 if _directional_pose else -18)
	add_child(sprite)

	name_label = Label.new()
	name_label.add_theme_font_size_override("font_size", 10)
	name_label.add_theme_color_override("font_color", Color(0.86, 0.92, 0.88))
	name_label.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.10, 0.95))
	name_label.add_theme_constant_override("outline_size", 3)
	name_label.position = Vector2(-60, -52)
	name_label.custom_minimum_size = Vector2(120, 14)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(name_label)

	quest_marker = Label.new()
	quest_marker.add_theme_font_size_override("font_size", 13)
	quest_marker.add_theme_color_override("font_color", Color(0.92, 0.78, 0.36))
	quest_marker.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.10, 1.0))
	quest_marker.add_theme_constant_override("outline_size", 4)
	quest_marker.position = Vector2(-12, -68)
	quest_marker.custom_minimum_size = Vector2(24, 18)
	quest_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(quest_marker)

	EventBus.shichen_changed.connect(_on_shichen_changed)
	EventBus.quest_updated.connect(_on_quest_changed)
	EventBus.quest_completed.connect(_on_quest_completed)
	_apply_schedule()
	_refresh_labels()


func _on_shichen_changed(_idx: int, _sname: String) -> void:
	_apply_schedule()
	_refresh_labels()


func _on_quest_changed(_qid: String) -> void:
	_refresh_labels()


func _on_quest_completed(_qid: String, _title: String) -> void:
	_refresh_labels()


func _apply_schedule() -> void:
	var slot := TimeManager.get_schedule_slot()
	var sched: Dictionary = cfg.get("schedule", {}).get(slot, {})
	_current_activity = sched.get("activity", "日常起居")
	var target_key: String = sched.get("target", "spawn")
	var arr: Array = cfg.get(target_key + "_pos", cfg.get("spawn_pos", [300, 300]))
	_target_pos = Vector2(float(arr[0]), float(arr[1]))


func _refresh_labels() -> void:
	name_label.text = str(cfg.get("world_name", "%s·%s" % [cfg.get("name", ""), _current_activity]))
	var turn_ins := QuestSystem.get_turn_in_quests_for_npc(npc_id)
	var avails := QuestSystem.get_available_quests_for_npc(npc_id)
	# 检查是否有进行中且需要对话的目标指向该 NPC
	var need_talk := false
	for qid in QuestSystem.active_quests.keys():
		var q := DataManager.get_quest(qid)
		var objectives: Array = q.get("objectives", [])
		var progress: Array = QuestSystem.active_quests[qid].get("progress", [])
		for i in range(objectives.size()):
			var obj: Dictionary = objectives[i]
			if obj.get("type", "") == "talk" and obj.get("target", "") == npc_id:
				if i < progress.size() and int(progress[i]) < int(obj.get("count", 1)):
					need_talk = true
	if not turn_ins.is_empty():
		quest_marker.text = "？"
		quest_marker.add_theme_color_override("font_color", Color(1.0, 0.88, 0.28))
	elif need_talk:
		quest_marker.text = "！"
		quest_marker.add_theme_color_override("font_color", Color(1.0, 0.88, 0.28))
	elif not avails.is_empty():
		quest_marker.text = "！"
		quest_marker.add_theme_color_override("font_color", Color(0.45, 0.98, 0.72))
	else:
		quest_marker.text = ""


func _physics_process(delta: float) -> void:
	var diff := _target_pos - global_position
	if diff.length() > 6.0:
		velocity = diff.normalized() * 38.0
		move_and_slide()
		_anim_timer += delta * 5.0
		if velocity.length_squared() > 0.01:
			_facing_row = _row_from_direction(velocity)
		if _directional_pose:
			sprite.frame = _facing_row
			# 四向站姿复用一个轻微的像素步幅起伏，不伪造额外的步行动作帧。
			sprite.position.y = -20.0 - (1.0 if int(_anim_timer) % 2 != 0 else 0.0)
		else:
			sprite.frame = _facing_row * 4 + (int(_anim_timer) % 4)
	else:
		velocity = Vector2.ZERO
		sprite.frame = _facing_row if _directional_pose else 0
		if _directional_pose:
			sprite.position.y = -20.0


func _row_from_direction(dir: Vector2) -> int:
	if absf(dir.x) > absf(dir.y):
		return 1 if dir.x < 0.0 else 2
	return 3 if dir.y < 0.0 else 0


func get_interact_prompt() -> String:
	return "按 E 与【%s】交谈" % cfg.get("name", "村民")


func interact() -> void:
	if _directional_pose:
		var approach := GameState.player_pos - global_position
		if approach.length_squared() > 1.0:
			_facing_row = _row_from_direction(approach)
			sprite.frame = _facing_row
	AudioManager.play_sfx("ui_click")
	QuestSystem.notify_npc_talked(npc_id)
	_refresh_labels()
	EventBus.dialogue_requested.emit(cfg)
