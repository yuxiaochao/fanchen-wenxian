class_name ProjectileActor
extends Area2D
## 飞剑、五行法术、符箓与妖兽远程投射物实体

var direction: Vector2 = Vector2.RIGHT
var speed: float = 320.0
var max_distance: float = 240.0
var traveled: float = 0.0
var is_player_owned: bool = true
var skill_cfg: Dictionary = {}
var enemy_cfg: Dictionary = {}
var fixed_talisman_dmg: int = 0
var pierce_left: int = 0

var _hit_targets: Dictionary = {}


func setup(
	pos: Vector2,
	dir: Vector2,
	player_owned: bool,
	p_skill_cfg: Dictionary,
	p_enemy_cfg: Dictionary = {},
	p_talisman_dmg: int = 0
) -> void:
	global_position = pos
	direction = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	is_player_owned = player_owned
	skill_cfg = p_skill_cfg
	enemy_cfg = p_enemy_cfg
	fixed_talisman_dmg = p_talisman_dmg

	speed = float(skill_cfg.get("projectile_speed", 290.0))
	max_distance = float(skill_cfg.get("range", 230.0))
	if skill_cfg.get("effect", "") == "pierce_light":
		pierce_left = 1

	var spr := Sprite2D.new()
	var tex_path: String = skill_cfg.get("sprite", "res://assets/effects/flying_sword.png")
	if ResourceLoader.exists(tex_path):
		spr.texture = load(tex_path)
	spr.rotation = direction.angle()
	add_child(spr)

	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 8.0
	col.shape = circle
	add_child(col)

	collision_layer = 0
	collision_mask = 1 | 2 | 4
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	var step := direction * speed * delta
	global_position += step
	traveled += step.length()
	if traveled >= max_distance:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body == null:
		return
	if is_player_owned:
		if body.is_in_group("enemies") and not _hit_targets.has(body.get_instance_id()):
			_hit_targets[body.get_instance_id()] = true
			body.receive_player_hit(skill_cfg, fixed_talisman_dmg)
			if pierce_left > 0:
				pierce_left -= 1
			else:
				queue_free()
		elif body is StaticBody2D:
			queue_free()
	else:
		if body.is_in_group("player"):
			CombatSystem.apply_damage_to_player(enemy_cfg, 1.0)
			queue_free()
		elif body is StaticBody2D:
			queue_free()
