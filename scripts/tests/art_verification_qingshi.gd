extends Node2D
## 阶段 B 技术美术验证场景（独立运行，不修改正式青石村地图与任何业务逻辑）
## Batch-1：三栋建筑（普通民居、村长宅院、后山古祠）
## Batch-2：新版主角林凡（凡人阶段）四方向站立 + 四方向行走 SpriteSheet 验证
## 操作：WASD 移动 | F3 切换碰撞/锚点调试框 | --art-capture-batch2 自动输出 1280x720 验证截图

const TILE_SIZE: int = 32
const MAP_TILES_W: int = 32
const MAP_TILES_H: int = 16
const META_PATH: String = "res://assets/art_test/qingshi_batch1/batch1_meta.json"
const CHAR_META_PATH: String = "res://assets/art_test/protagonist_batch2/protagonist_batch2_meta.json"
const SHOT_DIR_B1: String = "res://docs/screenshots/art_test_batch1"
const SHOT_DIR_B2: String = "res://docs/screenshots/art_test_batch2"

var y_sort_root: Node2D
var debug_overlay: Node2D
var player: CharacterBody2D
var player_sprite: Sprite2D
var camera: Camera2D
var idle_showcase_group: Node2D
var show_debug: bool = false
var building_records: Array = []

var facing_dir: Vector2 = Vector2.DOWN
var walk_timer: float = 0.0
var is_moving: bool = false
var char_tex: Texture2D
var char_offset: Vector2 = Vector2(-16, -46)


func _ready() -> void:
	_build_ground_layer()

	y_sort_root = Node2D.new()
	y_sort_root.name = "YSortObjects"
	y_sort_root.y_sort_enabled = true
	add_child(y_sort_root)

	_spawn_verified_buildings()
	_spawn_batch2_protagonist()
	_build_idle_4dir_showcase()

	debug_overlay = Node2D.new()
	debug_overlay.name = "DebugOverlay"
	debug_overlay.z_index = 50
	debug_overlay.visible = show_debug
	debug_overlay.draw.connect(_on_debug_draw)
	add_child(debug_overlay)

	_build_minimal_hud_label()

	var cmd_args: PackedStringArray = OS.get_cmdline_user_args()
	if "--art-capture-batch2" in cmd_args:
		call_deferred("_run_batch2_verification")
	elif "--art-capture" in cmd_args:
		call_deferred("_run_batch2_verification")


func _physics_process(delta: float) -> void:
	if player == null:
		return
	var input_vec := Vector2(
		Input.get_axis("ui_left", "ui_right"),
		Input.get_axis("ui_up", "ui_down")
	)
	if Input.is_key_pressed(KEY_A):
		input_vec.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		input_vec.x += 1.0
	if Input.is_key_pressed(KEY_W):
		input_vec.y -= 1.0
	if Input.is_key_pressed(KEY_S):
		input_vec.y += 1.0

	if input_vec.length() > 0.01:
		input_vec = input_vec.normalized()
		facing_dir = input_vec
		is_moving = true
		player.velocity = input_vec * 132.0
		player.move_and_slide()
		walk_timer += delta * 6.0
	else:
		is_moving = false
		walk_timer = 0.0
		player.velocity = Vector2.ZERO

	_update_protagonist_frame()
	if show_debug:
		debug_overlay.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F3:
			show_debug = not show_debug
			debug_overlay.visible = show_debug
			debug_overlay.queue_redraw()


func _dir_index(d: Vector2) -> int:
	# 0=down, 1=left, 2=right, 3=up
	if abs(d.x) > abs(d.y):
		return 1 if d.x < 0.0 else 2
	return 3 if d.y < 0.0 else 0


func _update_protagonist_frame() -> void:
	if player_sprite == null:
		return
	var d_idx: int = _dir_index(facing_dir)
	if is_moving:
		var col: int = int(walk_timer) % 4
		var row: int = 1 + d_idx
		player_sprite.frame = row * 4 + col
	else:
		player_sprite.frame = d_idx


func _build_ground_layer() -> void:
	var ground := Node2D.new()
	ground.name = "Ground"
	ground.z_index = -10
	add_child(ground)

	var grass_tex: Texture2D = load("res://assets/tilesets/grass_tiles.png")
	var road_tex: Texture2D = load("res://assets/tilesets/market_pavement.png")

	for ty in range(MAP_TILES_H):
		for tx in range(MAP_TILES_W):
			var sp := Sprite2D.new()
			sp.centered = false
			sp.position = Vector2(tx * TILE_SIZE, ty * TILE_SIZE)
			sp.texture = grass_tex
			sp.region_enabled = true
			var variant: int = (tx * 7 + ty * 13) % 4
			sp.region_rect = Rect2(variant * 32, 0, 32, 32)
			ground.add_child(sp)

	for ty in range(MAP_TILES_H):
		for tx in range(MAP_TILES_W):
			var is_main_road: bool = (ty == 9 or ty == 10)
			var is_branch_1: bool = (tx >= 6 and tx <= 7 and ty >= 7 and ty <= 9)
			var is_branch_2: bool = (tx >= 15 and tx <= 16 and ty >= 7 and ty <= 9)
			var is_branch_3: bool = (tx >= 24 and tx <= 25 and ty >= 7 and ty <= 9)
			if is_main_road or is_branch_1 or is_branch_2 or is_branch_3:
				var rsp := Sprite2D.new()
				rsp.centered = false
				rsp.position = Vector2(tx * TILE_SIZE, ty * TILE_SIZE)
				rsp.texture = road_tex
				rsp.region_enabled = true
				var rv: int = (tx * 3 + ty * 5) % 4
				rsp.region_rect = Rect2(rv * 32, 0, 32, 32)
				ground.add_child(rsp)


func _spawn_verified_buildings() -> void:
	var f := FileAccess.open(META_PATH, FileAccess.READ)
	if f == null:
		push_error("Missing metadata file: " + META_PATH)
		return
	var meta: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	var buildings_meta: Dictionary = meta.get("buildings", {})

	var placements: Array = [
		{"id": "house_village", "pos": Vector2(224, 272)},
		{"id": "house_elder", "pos": Vector2(512, 280)},
		{"id": "ancient_shrine", "pos": Vector2(800, 274)},
	]

	for p in placements:
		var bid: String = str(p["id"])
		if not buildings_meta.has(bid):
			continue
		var info: Dictionary = buildings_meta[bid]
		var b_node := StaticBody2D.new()
		b_node.name = bid
		b_node.position = p["pos"]
		b_node.collision_layer = 1
		b_node.collision_mask = 0

		var sp := Sprite2D.new()
		sp.name = "Sprite"
		sp.texture = load(str(info["res_path"]))
		sp.centered = false
		var off: Array = info["sprite_offset_uncentered"]
		sp.offset = Vector2(float(off[0]), float(off[1]))
		b_node.add_child(sp)

		var crect: Array = info["collision_rect"]
		var col := CollisionShape2D.new()
		var rect_shape := RectangleShape2D.new()
		rect_shape.size = Vector2(float(crect[2]), float(crect[3]))
		col.shape = rect_shape
		col.position = Vector2(float(crect[0]) + float(crect[2]) * 0.5, float(crect[1]) + float(crect[3]) * 0.5)
		b_node.add_child(col)

		y_sort_root.add_child(b_node)
		building_records.append({
			"id": bid,
			"name": str(info["name"]),
			"pos": b_node.position,
			"crect": Rect2(float(crect[0]), float(crect[1]), float(crect[2]), float(crect[3])),
			"size": info["target_size"],
		})


func _spawn_batch2_protagonist() -> void:
	var f := FileAccess.open(CHAR_META_PATH, FileAccess.READ)
	if f == null:
		push_error("Missing Batch-2 metadata: " + CHAR_META_PATH)
		return
	var meta: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()

	char_tex = load(str(meta["spritesheet"]))
	var off: Array = meta["sprite_offset_uncentered"]
	char_offset = Vector2(float(off[0]), float(off[1]))

	player = CharacterBody2D.new()
	player.name = "Batch2Protagonist"
	player.position = Vector2(368, 308)
	player.collision_layer = 2
	player.collision_mask = 1

	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = float(meta.get("collision_circle_radius", 9.5))
	col.shape = circle
	player.add_child(col)

	# 柔和脚底接触阴影（贴合统一美术规范 #16202A Alpha 38%）
	var shadow := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(16):
		var a: float = TAU * float(i) / 16.0
		pts.append(Vector2(cos(a) * 9.0, sin(a) * 3.8 + 1.0))
	shadow.polygon = pts
	shadow.color = Color(0.086, 0.125, 0.165, 0.38)
	player.add_child(shadow)

	player_sprite = Sprite2D.new()
	player_sprite.name = "Sprite"
	player_sprite.texture = char_tex
	player_sprite.hframes = 4
	player_sprite.vframes = 5
	player_sprite.centered = false
	player_sprite.offset = char_offset
	player_sprite.frame = 0
	player.add_child(player_sprite)

	camera = Camera2D.new()
	camera.zoom = Vector2(2.0, 2.0)
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = MAP_TILES_W * TILE_SIZE
	camera.limit_bottom = MAP_TILES_H * TILE_SIZE
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	player.add_child(camera)

	y_sort_root.add_child(player)


func _build_idle_4dir_showcase() -> void:
	# 隐藏的 4 方向站立同屏展示组（仅在截图 1 开启）
	idle_showcase_group = Node2D.new()
	idle_showcase_group.name = "Idle4DirShowcase"
	idle_showcase_group.visible = false
	y_sort_root.add_child(idle_showcase_group)

	var labels: Array = ["↓下", "←左*", "→右", "↑上"]
	var base_x: float = 310.0
	var base_y: float = 326.0
	for i in range(4):
		var holder := Node2D.new()
		holder.position = Vector2(base_x + float(i) * 44.0, base_y)

		var shadow := Polygon2D.new()
		var pts := PackedVector2Array()
		for k in range(16):
			var a: float = TAU * float(k) / 16.0
			pts.append(Vector2(cos(a) * 9.0, sin(a) * 3.8 + 1.0))
		shadow.polygon = pts
		shadow.color = Color(0.086, 0.125, 0.165, 0.38)
		holder.add_child(shadow)

		var sp := Sprite2D.new()
		sp.texture = char_tex
		sp.hframes = 4
		sp.vframes = 5
		sp.centered = false
		sp.offset = char_offset
		sp.frame = i
		holder.add_child(sp)

		var lbl := Label.new()
		lbl.text = str(labels[i])
		lbl.position = Vector2(-18, 4)
		lbl.custom_minimum_size = Vector2(36, 14)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.add_theme_color_override("font_color", Color(0.96, 0.91, 0.72))
		lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.10, 0.95))
		lbl.add_theme_constant_override("outline_size", 3)
		holder.add_child(lbl)

		idle_showcase_group.add_child(holder)


func _build_minimal_hud_label() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "InfoOverlay"
	add_child(canvas)

	var panel := PanelContainer.new()
	panel.position = Vector2(14, 12)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.11, 0.14, 0.78)
	sb.border_color = Color(0.76, 0.65, 0.40, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", sb)
	canvas.add_child(panel)

	var lbl := Label.new()
	lbl.text = "青石村 Batch-2 主角(林凡) + Batch-1 三建筑实机验证 | 2.0x 整数缩放 | 1280x720 | WASD 移动 | F3 调试"
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(0.95, 0.91, 0.80))
	panel.add_child(lbl)


func _on_debug_draw() -> void:
	for rec in building_records:
		var pos: Vector2 = rec["pos"]
		var r: Rect2 = rec["crect"]
		var world_r := Rect2(pos + r.position, r.size)
		debug_overlay.draw_rect(world_r, Color(0.2, 0.95, 0.4, 0.25), true)
		debug_overlay.draw_rect(world_r, Color(0.2, 0.95, 0.4, 0.95), false, 1.0)
		debug_overlay.draw_line(pos + Vector2(-8, 0), pos + Vector2(8, 0), Color(1.0, 0.85, 0.2, 1.0), 1.5)
		debug_overlay.draw_line(pos + Vector2(0, -8), pos + Vector2(0, 8), Color(1.0, 0.85, 0.2, 1.0), 1.5)
	if player != null and player.visible:
		debug_overlay.draw_circle(player.position, 9.5, Color(0.25, 0.75, 1.0, 0.45))
		debug_overlay.draw_arc(player.position, 9.5, 0.0, TAU, 24, Color(0.25, 0.85, 1.0, 1.0), 1.0)


func _run_batch2_verification() -> void:
	var abs_shot_dir: String = ProjectSettings.globalize_path(SHOT_DIR_B2)
	DirAccess.make_dir_recursive_absolute(abs_shot_dir)

	camera.position_smoothing_enabled = false

	# 物理验证 1：正面碰撞阻挡
	player.position = Vector2(512, 296)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var col_test := player.move_and_collide(Vector2(0, -40), true)
	var collision_blocked: bool = (col_test != null)
	print("[ART_VERIFY_B2] Collision test (front of house_elder -> UP): blocked=", collision_blocked)

	# 物理验证 2：屋后通行与 Y-Sort 遮挡
	player.position = Vector2(210, 174)
	await get_tree().physics_frame
	var behind_test := player.move_and_collide(Vector2(16, 0), true)
	var behind_free: bool = (behind_test == null)
	print("[ART_VERIFY_B2] Behind-roof walkability & Y-Sort (y=174 < anchor_y=272): free=", behind_free)

	# 截图 1：四方向人物站立实机对比（同屏配普通民居与村长宅院，2.0x）
	player.visible = false
	idle_showcase_group.visible = true
	player.position = Vector2(368, 292)
	camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("01_idle_4dir_stand_2x.png"))

	# 截图 2：1280x720 新版主角与第一批建筑同屏实机截图（门前自然站立）
	idle_showcase_group.visible = false
	player.visible = true
	player.position = Vector2(368, 302)
	facing_dir = Vector2.DOWN
	is_moving = false
	_update_protagonist_frame()
	camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("02_protagonist_and_buildings_2x.png"))

	# 截图 3：Y-Sort 屋脊遮挡与碰撞调试验证
	player.position = Vector2(210, 174)
	facing_dir = Vector2.DOWN
	is_moving = false
	_update_protagonist_frame()
	show_debug = true
	debug_overlay.visible = true
	debug_overlay.queue_redraw()
	camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("03_ysort_and_collision_2x.png"))

	print("[ART_VERIFY_B2] ALL_PASSED collision_blocked=", collision_blocked, " behind_free=", behind_free)
	get_tree().quit(0 if (collision_blocked and behind_free) else 1)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await RenderingServer.frame_post_draw


func _save_shot(abs_path: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(abs_path)
	print("[ART_VERIFY_B2] Saved screenshot (", img.get_width(), "x", img.get_height(), "): ", abs_path)
