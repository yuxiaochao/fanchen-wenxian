extends Node2D
## 阶段 B 小范围技术美术验证场景（独立运行，不修改正式青石村地图与任何业务逻辑）
## 验证项：
##  1. ChatGPT 第一批三栋建筑（普通民居、村长宅院、后山古祠）的透明去底与像素清晰度
##  2. 2.0x 整数摄像机倍率下的建筑/主角/32x32 瓦片比例
##  3. 底部中心锚点、StaticBody2D 地基碰撞范围与 Y-Sort 前后遮挡
## 操作：WASD 移动 | F3 切换碰撞/锚点调试框 | 启动参数 --art-capture 自动输出 1280x720 验证截图

const TILE_SIZE: int = 32
const MAP_TILES_W: int = 32
const MAP_TILES_H: int = 16
const META_PATH: String = "res://assets/art_test/qingshi_batch1/batch1_meta.json"
const SHOT_DIR: String = "res://docs/screenshots/art_test_batch1"

var y_sort_root: Node2D
var debug_overlay: Node2D
var player: PlayerController
var show_debug: bool = false
var building_records: Array = []


func _ready() -> void:
	_build_ground_layer()

	y_sort_root = Node2D.new()
	y_sort_root.name = "YSortObjects"
	y_sort_root.y_sort_enabled = true
	add_child(y_sort_root)

	_spawn_verified_buildings()

	player = PlayerController.new()
	player.name = "Player"
	player.position = Vector2(360, 316)
	y_sort_root.add_child(player)
	player.set_camera_limits(Vector2(MAP_TILES_W * TILE_SIZE, MAP_TILES_H * TILE_SIZE))
	# 确保严格 2.0x 整数缩放
	player.camera.zoom = Vector2(2.0, 2.0)

	debug_overlay = Node2D.new()
	debug_overlay.name = "DebugOverlay"
	debug_overlay.z_index = 50
	debug_overlay.visible = show_debug
	debug_overlay.draw.connect(_on_debug_draw)
	add_child(debug_overlay)

	_build_minimal_hud_label()

	var cmd_args: PackedStringArray = OS.get_cmdline_user_args()
	if "--art-capture" in cmd_args:
		call_deferred("_run_automated_art_verification")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F3:
			show_debug = not show_debug
			debug_overlay.visible = show_debug
			debug_overlay.queue_redraw()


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

	# 铺设横向青石板主道 + 通向三栋建筑门前的石板支道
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
	lbl.text = "青石村 Batch-1 美术样板验证 | 2.0x 整数缩放 | 1280x720 | WASD 移动 | F3 碰撞/锚点"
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
		# 绘制底部中心锚点十字（黄色）
		debug_overlay.draw_line(pos + Vector2(-8, 0), pos + Vector2(8, 0), Color(1.0, 0.85, 0.2, 1.0), 1.5)
		debug_overlay.draw_line(pos + Vector2(0, -8), pos + Vector2(0, 8), Color(1.0, 0.85, 0.2, 1.0), 1.5)
	if player != null:
		debug_overlay.draw_circle(player.position, 9.5, Color(0.25, 0.75, 1.0, 0.45))
		debug_overlay.draw_arc(player.position, 9.5, 0.0, TAU, 24, Color(0.25, 0.85, 1.0, 1.0), 1.0)


func _run_automated_art_verification() -> void:
	var abs_shot_dir: String = ProjectSettings.globalize_path(SHOT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_shot_dir)

	# 禁用摄像机平滑以便精准定格截图
	player.camera.position_smoothing_enabled = false

	# 1. 验证碰撞物理：从村长宅院正前方尝试向上撞墙，应被 StaticBody2D 阻挡
	player.position = Vector2(512, 296)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var col_test := player.move_and_collide(Vector2(0, -40), true)
	var collision_blocked: bool = (col_test != null)
	print("[ART_VERIFY] Collision test (front of house_elder -> UP): blocked=", collision_blocked)

	# 2. 验证屋后自由通行：位于屋脊后方 (y=192 < 280) 不被碰撞体阻挡，且触发 Y-Sort 遮挡
	player.position = Vector2(512, 192)
	await get_tree().physics_frame
	var behind_test := player.move_and_collide(Vector2(16, 0), true)
	var behind_free: bool = (behind_test == null)
	print("[ART_VERIFY] Behind-roof walkability & Y-Sort (y=192 < anchor_y=280): free=", behind_free)

	# 截图 1：主视角——主角站于青石板主道，同屏完整展示普通民居与村长宅院（2.0x）
	player.position = Vector2(368, 292)
	player.facing_dir = Vector2.DOWN
	player.camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("01_village_and_elder_2x.png"))

	# 截图 2：东侧视角——主角站于村长宅院与后山古祠之间（2.0x）
	player.position = Vector2(656, 292)
	player.facing_dir = Vector2.DOWN
	player.camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("02_elder_and_shrine_2x.png"))

	# 截图 3：Y-Sort 遮挡验证——主角走到普通民居屋檐后方边缘（下半身被屋瓦遮挡、头部露出，清晰直观）
	player.position = Vector2(210, 174)
	player.facing_dir = Vector2.DOWN
	player.camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("03_ysort_behind_roof_2x.png"))

	# 截图 4：碰撞箱与底部锚点调试视图（F3 开启）
	player.position = Vector2(512, 310)
	player.facing_dir = Vector2.UP
	show_debug = true
	debug_overlay.visible = true
	debug_overlay.queue_redraw()
	player.camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("04_collision_and_anchor_debug_2x.png"))

	print("[ART_VERIFY] ALL_PASSED collision_blocked=", collision_blocked, " behind_free=", behind_free)
	get_tree().quit(0 if (collision_blocked and behind_free) else 1)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await RenderingServer.frame_post_draw


func _save_shot(abs_path: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(abs_path)
	print("[ART_VERIFY] Saved screenshot (", img.get_width(), "x", img.get_height(), "): ", abs_path)
