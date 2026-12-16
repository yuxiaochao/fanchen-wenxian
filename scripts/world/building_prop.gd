class_name BuildingProp
extends StaticBody2D
## 正式地图可复用建筑组件：底部锚点 Y-Sort、地基碰撞、柔和接触投影、灯笼/炉火独立暖光点、可选水磨坊旋转水车

@export var building_id: String = ""
@export var display_name: String = ""
@export var texture_path: String = ""
@export var sprite_offset: Vector2 = Vector2.ZERO
@export var collision_rect: Rect2 = Rect2(-64, -48, 128, 44)
@export var light_points: Array = []
@export var water_chute_path: String = ""
@export var wheel_texture_path: String = ""
@export var wheel_mount_offset: Vector2 = Vector2.ZERO
@export var wheel_speed: float = 1.15

var _rotating_wheel: Sprite2D = null
var _water_chute: Sprite2D = null
var _chute_phase: float = 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	if get_child_count() == 0:
		rebuild_visuals()
	else:
		_rotating_wheel = get_node_or_null("RotatingWheel") as Sprite2D
		_water_chute = get_node_or_null("WaterChute") as Sprite2D


func _process(delta: float) -> void:
	if _rotating_wheel != null:
		_rotating_wheel.rotation += delta * wheel_speed
	if _water_chute != null:
		_chute_phase += delta * 5.5
		_water_chute.modulate.a = 0.88 + 0.12 * sin(_chute_phase)


func rebuild_visuals() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()

	# 1. 柔和建筑底部接触投影（低饱和冷墨蓝 #16202A，克制贴地）
	var shadow := Polygon2D.new()
	shadow.name = "ContactShadow"
	var sx: float = collision_rect.size.x * 0.54
	var sy: float = max(10.0, collision_rect.size.y * 0.24)
	var sc := Vector2(collision_rect.position.x + collision_rect.size.x * 0.5 + 4.0, collision_rect.position.y + collision_rect.size.y - 2.0)
	var pts := PackedVector2Array()
	for i in range(18):
		var a: float = TAU * float(i) / 18.0
		pts.append(sc + Vector2(cos(a) * sx, sin(a) * sy))
	shadow.polygon = pts
	shadow.color = Color(0.086, 0.125, 0.165, 0.30)
	shadow.z_index = -1
	add_child(shadow)

	# 2. 主建筑精灵（严格 1:1 逻辑像素密度，底部锚点参与 Y-Sort）
	if texture_path != "" and ResourceLoader.exists(texture_path):
		var sp := Sprite2D.new()
		sp.name = "Sprite"
		sp.texture = load(texture_path)
		sp.centered = false
		sp.offset = sprite_offset
		add_child(sp)

	# 3. 地基碰撞箱
	if collision_rect.size.x > 0.0 and collision_rect.size.y > 0.0:
		var col := CollisionShape2D.new()
		col.name = "FoundationCollision"
		var rect := RectangleShape2D.new()
		rect.size = collision_rect.size
		col.shape = rect
		col.position = collision_rect.position + collision_rect.size * 0.5
		add_child(col)

	# 4. 可选独立流水层（水磨坊）
	if water_chute_path != "" and ResourceLoader.exists(water_chute_path):
		_water_chute = Sprite2D.new()
		_water_chute.name = "WaterChute"
		_water_chute.texture = load(water_chute_path)
		_water_chute.centered = false
		_water_chute.offset = sprite_offset
		_water_chute.z_index = 1
		add_child(_water_chute)

	# 5. 可选独立旋转水车（水磨坊）
	if wheel_texture_path != "" and ResourceLoader.exists(wheel_texture_path):
		_rotating_wheel = Sprite2D.new()
		_rotating_wheel.name = "RotatingWheel"
		_rotating_wheel.texture = load(wheel_texture_path)
		_rotating_wheel.centered = true
		_rotating_wheel.position = wheel_mount_offset
		_rotating_wheel.z_index = 2
		add_child(_rotating_wheel)

	# 6. 克制的灯笼/炉火独立暖光点
	for i in range(light_points.size()):
		var lp: Dictionary = light_points[i]
		var glow := _make_warm_glow(Color(str(lp.get("color", "#FFB44C"))), float(lp.get("radius", 42.0)))
		glow.name = "WarmGlow_%d" % i
		var off: Array = lp.get("offset", [0, -50])
		glow.position = Vector2(float(off[0]), float(off[1]))
		add_child(glow)


func _make_warm_glow(c: Color, radius: float) -> Sprite2D:
	var gtex := GradientTexture2D.new()
	gtex.width = int(radius * 2.0)
	gtex.height = int(radius * 2.0)
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(0.5, 0.0)
	var grad := Gradient.new()
	grad.set_color(0, Color(c.r, c.g, c.b, 0.28))
	grad.set_color(1, Color(c.r, c.g, c.b, 0.0))
	gtex.gradient = grad
	var sp := Sprite2D.new()
	sp.texture = gtex
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sp.material = mat
	sp.z_index = 3
	return sp
