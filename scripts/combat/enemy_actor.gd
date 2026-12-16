class_name EnemyActor
extends CharacterBody2D
## 妖兽、傀儡与邪修即时战斗 AI 实体（支持巡逻、仇恨、偷袭判定、风筝与脱战、受洞府机关伤害）

var enemy_id: String = "wild_boar"
var cfg: Dictionary = {}
var home_pos: Vector2 = Vector2.ZERO

var hp: int = 60
var max_hp: int = 60
var has_aggro: bool = false
var is_returning: bool = false

var _atk_timer: float = 0.0
var _patrol_timer: float = 1.5
var _patrol_dir: Vector2 = Vector2.ZERO
var _anim_timer: float = 0.0
var _slow_timer: float = 0.0
var _burn_timer: float = 0.0
var _burn_tick: float = 0.0
var _armor_break_timer: float = 0.0

var sprite: Sprite2D
var hp_bar_fill: ColorRect
var title_label: Label


func setup(p_enemy_id: String, spawn_pos: Vector2) -> void:
	enemy_id = p_enemy_id
	cfg = DataManager.get_enemy(enemy_id).duplicate(true)
	home_pos = spawn_pos
	global_position = spawn_pos
	add_to_group("enemies")

	max_hp = int(cfg.get("hp", 70))
	hp = max_hp

	collision_layer = 4
	collision_mask = 1 | 2

	var cshape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 11.0
	cshape.shape = circle
	add_child(cshape)

	sprite = Sprite2D.new()
	var tex_path: String = cfg.get("sprite", "res://assets/monsters/monster_boar.png")
	if ResourceLoader.exists(tex_path):
		sprite.texture = load(tex_path)
	sprite.hframes = 4
	sprite.vframes = 1
	sprite.position = Vector2(0, -6)
	add_child(sprite)

	# 头顶境界名称与血条
	var realm_name: String = DataManager.get_realm(cfg.get("realm_id", "mortal")).get("name", "凡兽")
	title_label = Label.new()
	title_label.text = "%s [%s]" % [cfg.get("name", enemy_id), realm_name]
	title_label.add_theme_font_size_override("font_size", 10)
	title_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.72))
	title_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	title_label.add_theme_constant_override("outline_size", 3)
	title_label.position = Vector2(-46, -38)
	title_label.custom_minimum_size = Vector2(92, 14)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title_label)

	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0.12, 0.12, 0.14, 0.85)
	bar_bg.position = Vector2(-18, -23)
	bar_bg.size = Vector2(36, 4)
	add_child(bar_bg)

	hp_bar_fill = ColorRect.new()
	hp_bar_fill.color = Color(0.88, 0.26, 0.24, 0.95)
	hp_bar_fill.position = Vector2(-18, -23)
	hp_bar_fill.size = Vector2(36, 4)
	add_child(hp_bar_fill)


func _physics_process(delta: float) -> void:
	_atk_timer = maxf(0.0, _atk_timer - delta)
	if _slow_timer > 0.0:
		_slow_timer = maxf(0.0, _slow_timer - delta)
	if _armor_break_timer > 0.0:
		_armor_break_timer = maxf(0.0, _armor_break_timer - delta)
	if _burn_timer > 0.0:
		_burn_timer = maxf(0.0, _burn_timer - delta)
		_burn_tick += delta
		if _burn_tick >= 1.0:
			_burn_tick -= 1.0
			_apply_direct_damage(maxi(3, int(max_hp * 0.04)), "灼烧", Color(1.0, 0.55, 0.2))
			if hp <= 0:
				return

	var player_node := get_tree().get_first_node_in_group("player") as Node2D
	var move_spd := float(cfg.get("move_speed", 72.0)) * (0.52 if _slow_timer > 0.0 else 1.0)

	if is_returning:
		var to_home := home_pos - global_position
		if to_home.length() < 10.0:
			is_returning = false
			has_aggro = false
			hp = mini(max_hp, hp + int(max_hp * 0.25))
			_refresh_hp_bar()
			velocity = Vector2.ZERO
		else:
			velocity = to_home.normalized() * move_spd * 1.25
	elif player_node != null and GameState.is_in_game:
		var to_player := player_node.global_position - global_position
		var dist := to_player.length()
		var aggro_r := float(cfg.get("aggro_range", 125.0))
		var leash_r := float(cfg.get("leash_range", 250.0))

		if not has_aggro and dist <= aggro_r:
			has_aggro = true
			EventBus.spawn_float_text(global_position + Vector2(0, -32), "！警觉", Color(1.0, 0.45, 0.35))

		if has_aggro:
			if global_position.distance_to(home_pos) > leash_r:
				is_returning = true
				has_aggro = false
				EventBus.spawn_float_text(global_position + Vector2(0, -30), "脱战返巢", Color(0.75, 0.85, 0.95))
			else:
				var atk_range := float(cfg.get("attack_range", 32.0))
				if dist > atk_range * 0.88:
					velocity = to_player.normalized() * move_spd
				else:
					velocity = Vector2.ZERO
					if _atk_timer <= 0.0:
						_perform_attack(player_node.global_position)
		else:
			_update_patrol(delta, move_spd * 0.45)
	else:
		velocity = Vector2.ZERO

	move_and_slide()
	if velocity.x != 0.0:
		sprite.flip_h = velocity.x > 0.0
	if velocity.length_squared() > 4.0:
		_anim_timer += delta * 7.0
		sprite.frame = int(_anim_timer) % 4
	else:
		sprite.frame = 0


func _update_patrol(delta: float, spd: float) -> void:
	_patrol_timer -= delta
	if _patrol_timer <= 0.0:
		_patrol_timer = randf_range(1.4, 2.8)
		if global_position.distance_to(home_pos) > 48.0:
			_patrol_dir = (home_pos - global_position).normalized()
		elif randf() < 0.5:
			_patrol_dir = Vector2.ZERO
		else:
			var ang := randf() * TAU
			_patrol_dir = Vector2(cos(ang), sin(ang))
	velocity = _patrol_dir * spd


func _perform_attack(target_pos: Vector2) -> void:
	_atk_timer = float(cfg.get("attack_cooldown", 1.4))
	var style: String = cfg.get("ai_style", "melee_fast")
	if style in ["ranged_spitter", "cultivator_caster", "puppet_guard", "boss_guardian"] and global_position.distance_to(target_pos) > 38.0:
		var proj := ProjectileActor.new()
		var p_skill := {
			"projectile_speed": 230.0,
			"range": float(cfg.get("attack_range", 155.0)) + 30.0,
			"sprite": cfg.get("projectile_sprite", "res://assets/effects/spell_fire.png")
		}
		get_parent().add_child(proj)
		proj.setup(global_position + Vector2(0, -6), target_pos - global_position, false, p_skill, cfg)
		AudioManager.play_sfx("spell")
	else:
		CombatSystem.apply_damage_to_player(cfg, 1.0)


func receive_player_hit(skill_cfg: Dictionary, fixed_talisman_dmg: int = 0) -> void:
	var is_sneak := not has_aggro and not is_returning
	has_aggro = true
	is_returning = false

	var eff_cfg := cfg.duplicate()
	if _armor_break_timer > 0.0:
		eff_cfg["def"] = maxi(0, int(int(eff_cfg.get("def", 5)) * 0.6))

	var res := CombatSystem.calculate_player_damage_to_enemy(eff_cfg, skill_cfg, is_sneak, fixed_talisman_dmg)
	var dmg: int = int(res["damage"])

	# 附加五行法术状态
	match str(skill_cfg.get("effect", "")):
		"slow", "chill":
			_slow_timer = 3.5
		"burn":
			_burn_timer = 4.0
		"armor_break":
			_armor_break_timer = 5.0

	var prefix := ""
	var col := Color(1.0, 0.92, 0.50)
	if bool(res["is_sneak"]):
		prefix = "偷袭!"
		col = Color(0.68, 0.98, 0.72)
	elif bool(res["is_crit"]):
		prefix = "暴击!"
		col = Color(1.0, 0.62, 0.24)
	elif bool(res["suppressed"]):
		prefix = "灵压减伤 "
		col = Color(0.75, 0.78, 0.84)

	AudioManager.play_sfx("hit")
	_apply_direct_damage(dmg, prefix, col)


func take_trap_damage(raw_dmg: int) -> void:
	_apply_direct_damage(raw_dmg, "机关重创!", Color(1.0, 0.5, 0.2))


func _apply_direct_damage(dmg: int, prefix: String, col: Color) -> void:
	hp = maxi(0, hp - dmg)
	_refresh_hp_bar()
	EventBus.spawn_float_text(global_position + Vector2(0, -24), "%s-%d" % [prefix, dmg], col)
	# 受击闪白反馈
	sprite.modulate = Color(1.8, 1.4, 1.4, 1.0)
	var tw := create_tween()
	tw.tween_property(sprite, "modulate", Color.WHITE, 0.14)

	if hp <= 0:
		CombatSystem.roll_loot_and_grant(cfg, global_position)
		queue_free()


func _refresh_hp_bar() -> void:
	var ratio := clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	hp_bar_fill.size.x = 36.0 * ratio
