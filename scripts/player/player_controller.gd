class_name PlayerController
extends CharacterBody2D
## 玩家角色控制器：八向移动、凡人/修士双外观切换、交互检测、普攻/御剑/五行法术/符箓/法器护罩/遁术

const BASE_MOVE_SPEED: float = 132.0

var ui_blocking_input: bool = false
var facing_dir: Vector2 = Vector2.DOWN

var _skill_cooldowns: Dictionary = {}
var _anim_timer: float = 0.0
var _dash_timer: float = 0.0
var _dash_vel: Vector2 = Vector2.ZERO

var sprite: Sprite2D
var shield_sprite: Sprite2D
var meditate_sprite: Sprite2D
var prompt_label: Label
var camera: Camera2D

var _tex_mortal: Texture2D
var _tex_cultivator: Texture2D
var _nearest_interactable: Node = null


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1

	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 9.5
	col.shape = circle
	add_child(col)

	if ResourceLoader.exists("res://assets/characters/player_mortal.png"):
		_tex_mortal = load("res://assets/characters/player_mortal.png")
	if ResourceLoader.exists("res://assets/characters/player_cultivator.png"):
		_tex_cultivator = load("res://assets/characters/player_cultivator.png")

	meditate_sprite = Sprite2D.new()
	if ResourceLoader.exists("res://assets/effects/meditate_aura.png"):
		meditate_sprite.texture = load("res://assets/effects/meditate_aura.png")
	meditate_sprite.visible = false
	meditate_sprite.position = Vector2(0, -4)
	add_child(meditate_sprite)

	sprite = Sprite2D.new()
	sprite.texture = _tex_mortal
	sprite.hframes = 4
	sprite.vframes = 4
	sprite.position = Vector2(0, -18)
	add_child(sprite)

	shield_sprite = Sprite2D.new()
	if ResourceLoader.exists("res://assets/effects/shield_aura.png"):
		shield_sprite.texture = load("res://assets/effects/shield_aura.png")
	shield_sprite.visible = false
	shield_sprite.position = Vector2(0, -16)
	add_child(shield_sprite)

	prompt_label = Label.new()
	prompt_label.add_theme_font_size_override("font_size", 11)
	prompt_label.add_theme_color_override("font_color", Color(0.96, 0.90, 0.68))
	prompt_label.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.10, 0.95))
	prompt_label.add_theme_constant_override("outline_size", 4)
	prompt_label.position = Vector2(-95, -56)
	prompt_label.custom_minimum_size = Vector2(190, 16)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(prompt_label)

	camera = Camera2D.new()
	# 严格整数 2x 缩放：消除像素模糊，呈现 20x11.25 格开阔东方古典村落视野
	camera.zoom = Vector2(2.0, 2.0)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	add_child(camera)

	EventBus.realm_changed.connect(_on_realm_changed)
	EventBus.player_stats_changed.connect(_refresh_appearance)
	_refresh_appearance()


func set_camera_limits(map_size: Vector2) -> void:
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(map_size.x)
	camera.limit_bottom = int(map_size.y)


func _on_realm_changed(_rid: String, _rname: String) -> void:
	_refresh_appearance()
	# 突破金色灵光绽放动画
	meditate_sprite.visible = true
	meditate_sprite.scale = Vector2(0.6, 0.6)
	var tw := create_tween()
	tw.tween_property(meditate_sprite, "scale", Vector2(1.5, 1.5), 0.7)
	tw.tween_callback(func(): meditate_sprite.visible = false; meditate_sprite.scale = Vector2.ONE)


func _refresh_appearance() -> void:
	if sprite == null:
		return
	sprite.texture = _tex_cultivator if GameState.get_realm_order() >= 1 else _tex_mortal
	shield_sprite.visible = GameState.shield_hp > 0


func _physics_process(delta: float) -> void:
	for k in _skill_cooldowns.keys():
		_skill_cooldowns[k] = maxf(0.0, float(_skill_cooldowns[k]) - delta)

	if not GameState.is_in_game or ui_blocking_input:
		velocity = Vector2.ZERO
		prompt_label.text = ""
		return

	if _dash_timer > 0.0:
		_dash_timer -= delta
		velocity = _dash_vel
		move_and_slide()
		GameState.player_pos = global_position
		return

	var input_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var wind_bonus := 0.14 if GameState.spirit_roots.has("wind") else 0.0
	var spd := BASE_MOVE_SPEED * (1.0 + wind_bonus + GameState.speed_buff_mult)

	if input_vec.length_squared() > 0.01:
		facing_dir = input_vec.normalized()
		velocity = facing_dir * spd
		_anim_timer += delta * 8.0
		_update_sprite_frame(int(_anim_timer) % 4)
	else:
		velocity = Vector2.ZERO
		_update_sprite_frame(0)

	move_and_slide()
	GameState.player_pos = global_position
	_scan_nearby_context()
	_handle_combat_and_interact_inputs()


func _update_sprite_frame(col_idx: int) -> void:
	var row := 0
	if absf(facing_dir.x) > absf(facing_dir.y):
		row = 1 if facing_dir.x < 0.0 else 2
	else:
		row = 3 if facing_dir.y < 0.0 else 0
	sprite.frame = row * 4 + col_idx


func _scan_nearby_context() -> void:
	_nearest_interactable = null
	var best_dist := 54.0
	for node in get_tree().get_nodes_in_group("interactables"):
		if node is Node2D and node.visible:
			var raw_d := global_position.distance_to(node.global_position)
			if raw_d <= 54.0:
				# NPC 交互优先于同处附近的碑文/环境景物，避免交任务时误触石碑
				var score_d := raw_d - (14.0 if node is NPCActor else 0.0)
				if score_d < best_dist:
					best_dist = score_d
					_nearest_interactable = node

	if _nearest_interactable != null and _nearest_interactable.has_method("get_interact_prompt"):
		prompt_label.text = _nearest_interactable.get_interact_prompt()
	else:
		prompt_label.text = ""

	# 检测蒲团聚灵加成与炼丹/炼器炉鼎距离
	var qi_b := 0.0
	var station := ""
	for z in get_tree().get_nodes_in_group("context_zones"):
		if z is Node2D and global_position.distance_to(z.global_position) <= 58.0:
			qi_b = maxf(qi_b, float(z.get_meta("qi_bonus", 0.0)))
			var st := str(z.get_meta("station", ""))
			if st != "":
				station = st
	GameState.current_tile_qi_bonus = qi_b
	GameState.nearby_station = station


func _handle_combat_and_interact_inputs() -> void:
	if Input.is_action_just_pressed("interact") and _nearest_interactable != null:
		if _nearest_interactable.has_method("interact"):
			_nearest_interactable.interact()
		return

	if Input.is_action_just_pressed("attack"):
		_trigger_primary_attack()
	elif Input.is_action_just_pressed("skill_1"):
		_trigger_equipped_spell(0)
	elif Input.is_action_just_pressed("skill_2"):
		_trigger_equipped_spell(1)
	elif Input.is_action_just_pressed("skill_3"):
		_trigger_equipped_spell(2)
	elif Input.is_action_just_pressed("use_talisman"):
		_trigger_talisman()
	elif Input.is_action_just_pressed("defense_shield"):
		_trigger_defense_artifact()
	elif Input.is_action_just_pressed("dash"):
		_trigger_wind_dash()
	elif Input.is_action_just_pressed("quick_pill"):
		InventorySystem.use_quick_healing_item()


func _get_aim_direction() -> Vector2:
	var mouse_world := get_global_mouse_position()
	var diff := mouse_world - global_position
	if diff.length_squared() > 16.0:
		facing_dir = diff.normalized()
		_update_sprite_frame(0)
		return facing_dir
	return facing_dir


func _trigger_primary_attack() -> void:
	var aim := _get_aim_direction()
	var weapon_id: String = GameState.equipment.get("weapon", "")
	var weapon_cfg := DataManager.get_item(weapon_id)
	var can_fly_sword := (
		GameState.get_realm_order() >= 1
		and bool(weapon_cfg.get("effects", {}).get("is_flying_sword", false))
	)

	if can_fly_sword:
		var sk := DataManager.get_skill("flying_sword_basic")
		if float(_skill_cooldowns.get("flying_sword_basic", 0.0)) > 0.0:
			return
		var cost := int(sk.get("mp_cost", 5))
		if GameState.mp >= cost:
			GameState.mp -= cost
			_skill_cooldowns["flying_sword_basic"] = float(sk.get("cooldown", 0.48))
			_spawn_player_projectile(aim, sk, 0)
			AudioManager.play_sfx("sword_fly")
			EventBus.player_stats_changed.emit()
			return

	# 凡武近战挥砍
	var msk := DataManager.get_skill("basic_slash")
	if float(_skill_cooldowns.get("basic_slash", 0.0)) > 0.0:
		return
	_skill_cooldowns["basic_slash"] = float(msk.get("cooldown", 0.42))
	AudioManager.play_sfx("attack")

	var arc := Sprite2D.new()
	if ResourceLoader.exists("res://assets/effects/slash_arc.png"):
		arc.texture = load("res://assets/effects/slash_arc.png")
	arc.global_position = global_position + aim * 20.0
	arc.rotation = aim.angle()
	get_parent().add_child(arc)
	var tw := arc.create_tween()
	tw.tween_property(arc, "modulate:a", 0.0, 0.16)
	tw.tween_callback(arc.queue_free)

	var reach := float(msk.get("range", 44.0))
	for en in get_tree().get_nodes_in_group("enemies"):
		if en is Node2D:
			var to_en: Vector2 = en.global_position - global_position
			if to_en.length() <= reach and (to_en.length() < 16.0 or to_en.normalized().dot(aim) > 0.2):
				en.receive_player_hit(msk, 0)


func _trigger_equipped_spell(slot_idx: int) -> void:
	if slot_idx < 0 or slot_idx >= GameState.equipped_spells.size():
		return
	var sk_id: String = GameState.equipped_spells[slot_idx]
	if sk_id == "":
		EventBus.push_notify("法术栏 [%d] 尚未装配五行法术（参悟五行功法或《太虚引灵篇》后自动解锁）。" % (slot_idx + 1), "info")
		return
	var sk := DataManager.get_skill(sk_id)
	if float(_skill_cooldowns.get(sk_id, 0.0)) > 0.0:
		return
	var cost := int(sk.get("mp_cost", 12))
	if GameState.mp < cost:
		EventBus.push_notify("灵力不足，无法施展【%s】！" % sk.get("name", ""), "warn")
		return

	GameState.mp -= cost
	_skill_cooldowns[sk_id] = float(sk.get("cooldown", 2.0))
	if sk.get("type", "") == "buff":
		var gain_shield := 55 + GameState.get_defense() * 2
		GameState.shield_hp = maxi(GameState.shield_hp, gain_shield)
		AudioManager.play_sfx("meditate")
		EventBus.spawn_float_text(global_position + Vector2(0, -26), "厚土灵甲+%d" % gain_shield, Color(0.95, 0.80, 0.45))
	else:
		var aim := _get_aim_direction()
		_spawn_player_projectile(aim, sk, 0)
		AudioManager.play_sfx("spell")
	EventBus.player_stats_changed.emit()


func _trigger_talisman() -> void:
	var tal_id: String = GameState.equipment.get("talisman", "")
	if tal_id == "" or InventorySystem.get_item_count(tal_id) <= 0:
		# 自动从背包寻找任意符箓
		tal_id = ""
		for cand in ["talisman_fireball", "talisman_jingang", "talisman_shenxing"]:
			if InventorySystem.get_item_count(cand) > 0:
				tal_id = cand
				GameState.equipment["talisman"] = cand
				break
	if tal_id == "":
		EventBus.push_notify("储物袋中暂无可用灵符！可在青云坊市购买或按 K 键自行绘制。", "warn")
		return

	var cfg := DataManager.get_item(tal_id)
	var eff: Dictionary = cfg.get("effects", {})
	InventorySystem.remove_item(tal_id, 1)

	if eff.has("talisman_damage"):
		var aim := _get_aim_direction()
		var p_sk := {
			"element": eff.get("element", "fire"),
			"projectile_speed": 340.0,
			"range": 250.0,
			"effect": "burn",
			"sprite": "res://assets/effects/talisman_proj.png"
		}
		_spawn_player_projectile(aim, p_sk, int(eff["talisman_damage"]))
		AudioManager.play_sfx("spell")
		EventBus.push_notify("激发【%s】！" % cfg.get("name", ""), "info")
	elif eff.has("speed_buff"):
		GameState.speed_buff_mult = float(eff["speed_buff"])
		GameState.speed_buff_timer = float(eff.get("duration", 15.0))
		AudioManager.play_sfx("sword_fly")
		EventBus.push_notify("激发【御风神行符】，身轻如燕！", "good")
	elif eff.has("grant_shield"):
		var sh := int(eff["grant_shield"])
		GameState.shield_hp += sh
		AudioManager.play_sfx("meditate")
		EventBus.push_notify("激发【金刚护身符】，获得 %d 点金刚护盾！" % sh, "good")
	EventBus.player_stats_changed.emit()


func _trigger_defense_artifact() -> void:
	var art_id: String = GameState.equipment.get("defense_artifact", "")
	if art_id == "":
		EventBus.push_notify("尚未佩带防御法器（如玄铁护心镜、八卦青玉佩）！", "warn")
		return
	if float(_skill_cooldowns.get("defense_artifact", 0.0)) > 0.0:
		EventBus.push_notify("防御法器灵纹回气冷却中……", "info")
		return
	var mp_need := 15
	if GameState.mp < mp_need:
		EventBus.push_notify("灵力不足，无法催动护身法器！", "warn")
		return
	var cfg := DataManager.get_item(art_id)
	var sh_val := int(cfg.get("effects", {}).get("active_shield", 75))
	GameState.mp -= mp_need
	GameState.shield_hp = maxi(GameState.shield_hp, sh_val)
	_skill_cooldowns["defense_artifact"] = 8.0
	AudioManager.play_sfx("meditate")
	EventBus.spawn_float_text(global_position + Vector2(0, -28), "法器护罩+%d" % sh_val, Color(0.55, 0.95, 1.0))
	EventBus.player_stats_changed.emit()


func _trigger_wind_dash() -> void:
	if float(_skill_cooldowns.get("wind_dash", 0.0)) > 0.0:
		return
	var is_cultivator := GameState.get_realm_order() >= 1
	var cost := 6 if is_cultivator else 0
	if is_cultivator and GameState.mp >= cost:
		GameState.mp -= cost
		_dash_vel = facing_dir * 380.0
		_dash_timer = 0.20
		_skill_cooldowns["wind_dash"] = 1.6
		AudioManager.play_sfx("sword_fly")
		EventBus.spawn_float_text(global_position + Vector2(0, -24), "御风遁", Color(0.65, 1.0, 0.88))
		EventBus.player_stats_changed.emit()
	else:
		# 凡人轻身闪避翻滚
		_dash_vel = facing_dir * 250.0
		_dash_timer = 0.16
		_skill_cooldowns["wind_dash"] = 2.2
		AudioManager.play_sfx("attack")


func _spawn_player_projectile(dir: Vector2, sk: Dictionary, talisman_dmg: int) -> void:
	var proj := ProjectileActor.new()
	get_parent().add_child(proj)
	proj.setup(global_position + Vector2(0, -6) + dir * 12.0, dir, true, sk, {}, talisman_dmg)
