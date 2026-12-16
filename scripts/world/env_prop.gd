class_name EnvProp
extends Node2D
## 正式地图可复用环境景物组件（乔木/竹林/山崖/古井/石碑/灯笼/围栏/农田/石桥）

@export var prop_id: String = ""
@export var texture_path: String = ""
@export var sprite_offset: Vector2 = Vector2.ZERO
@export var collision_rect: Rect2 = Rect2(0, 0, 0, 0)
@export var cast_shadow: bool = true
@export var shadow_radius: Vector2 = Vector2(20, 8)
@export var ground_z_override: int = 0


func _ready() -> void:
	if ground_z_override != 0:
		z_index = ground_z_override
	if get_child_count() == 0:
		rebuild_visuals()


func rebuild_visuals() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()

	if cast_shadow and shadow_radius.x > 0.0:
		var shadow := Polygon2D.new()
		shadow.name = "Shadow"
		var pts := PackedVector2Array()
		for i in range(16):
			var a: float = TAU * float(i) / 16.0
			pts.append(Vector2(cos(a) * shadow_radius.x + 3.0, sin(a) * shadow_radius.y + 1.0))
		shadow.polygon = pts
		shadow.color = Color(0.086, 0.125, 0.165, 0.30)
		shadow.z_index = -1
		add_child(shadow)

	if texture_path != "" and ResourceLoader.exists(texture_path):
		var sp := Sprite2D.new()
		sp.name = "Sprite"
		sp.texture = load(texture_path)
		sp.centered = false
		sp.offset = sprite_offset
		add_child(sp)

	if collision_rect.size.x > 0.0 and collision_rect.size.y > 0.0:
		var sb := StaticBody2D.new()
		sb.name = "Collision"
		sb.collision_layer = 1
		sb.collision_mask = 0
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = collision_rect.size
		col.shape = rect
		col.position = collision_rect.position + collision_rect.size * 0.5
		sb.add_child(col)
		add_child(sb)
