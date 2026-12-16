extends Node2D
## 阶段 B 技术美术三合一融合验证场景（独立运行，不修改正式青石村地图与任何业务逻辑）
## Batch-1：三栋建筑（普通民居、村长宅院、后山古祠）
## Batch-2B：新版主角林凡（凡人阶段，原生透明 RGBA 4向站立+4向行走）
## Batch-3：Godot 4.3 TileSet + TileMapLayer 多层地形（自然草地、青石板路、泥土小径、溪流河岸、山崖石阶与植被）
## 操作：WASD 移动 | F3 切换碰撞/锚点调试框 | --art-capture-batch3 自动输出 1280x720 验证截图

const TILE_SIZE: int = 32
const MAP_TILES_W: int = 32
const MAP_TILES_H: int = 18
const META_PATH: String = "res://assets/art_test/qingshi_batch1/batch1_meta.json"
const CHAR_META_PATH: String = "res://assets/art_test/protagonist_batch2/protagonist_batch2_meta.json"
const TERRAIN_ATLAS_PATH: String = "res://assets/art_test/terrain_batch3/qingshi_terrain_batch3_atlas.png"
const SHOT_DIR_B3: String = "res://docs/screenshots/art_test_batch3"

var tile_set: TileSet
var ground_layer: TileMapLayer
var road_water_layer: TileMapLayer
var decor_layer: TileMapLayer
var y_sort_root: Node2D
var debug_overlay: Node2D
var player: CharacterBody2D
var player_sprite: Sprite2D
var camera: Camera2D
var show_debug: bool = false
var building_records: Array = []

var facing_dir: Vector2 = Vector2.DOWN
var walk_timer: float = 0.0
var is_moving: bool = false
var char_tex: Texture2D
var char_offset: Vector2 = Vector2(-16, -46)


func _ready() -> void:
	_build_batch3_tilemap_layers()

	y_sort_root = Node2D.new()
	y_sort_root.name = "YSortObjects"
	y_sort_root.y_sort_enabled = true
	add_child(y_sort_root)

	_spawn_verified_buildings()
	_spawn_batch2_protagonist()

	debug_overlay = Node2D.new()
	debug_overlay.name = "DebugOverlay"
	debug_overlay.z_index = 50
	debug_overlay.visible = show_debug
	debug_overlay.draw.connect(_on_debug_draw)
	add_child(debug_overlay)

	_build_minimal_hud_label()

	var cmd_args: PackedStringArray = OS.get_cmdline_user_args()
	if "--art-capture-batch3" in cmd_args or "--art-capture" in cmd_args:
		call_deferred("_run_batch3_verification")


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


func _create_batch3_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)

	var source := TileSetAtlasSource.new()
	source.texture = load(TERRAIN_ATLAS_PATH)
	source.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_source(source, 0)

	for row in range(8):
		for col in range(12):
			var coord := Vector2i(col, row)
			source.create_tile(coord)
			# 为深水与瀑布瓦片配置物理碰撞（防止玩家涉入深水）
			if row == 4 and (col <= 3 or col == 11):
				var td: TileData = source.get_tile_data(coord, 0)
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, PackedVector2Array([
					Vector2(-16, -16), Vector2(16, -16), Vector2(16, 16), Vector2(-16, 16)
				]))

	return ts


func _build_batch3_tilemap_layers() -> void:
	tile_set = _create_batch3_tileset()

	ground_layer = TileMapLayer.new()
	ground_layer.name = "Ground"
	ground_layer.tile_set = tile_set
	ground_layer.z_index = -10
	add_child(ground_layer)

	road_water_layer = TileMapLayer.new()
	road_water_layer.name = "RoadAndWater"
	road_water_layer.tile_set = tile_set
	road_water_layer.z_index = -8
	add_child(road_water_layer)

	decor_layer = TileMapLayer.new()
	decor_layer.name = "GroundDecoration"
	decor_layer.tile_set = tile_set
	decor_layer.z_index = -6
	add_child(decor_layer)

	# 1. 多变体自然草地基底（Row 0~1，避免机械重复）
	var grass_variants: Array = [
		Vector2i(0, 0), Vector2i(0, 0), Vector2i(0, 0),
		Vector2i(1, 0), Vector2i(1, 0), Vector2i(2, 0),
		Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0),
		Vector2i(7, 0), Vector2i(0, 1), Vector2i(3, 1),
	]
	for ty in range(MAP_TILES_H):
		for tx in range(MAP_TILES_W):
			var hval: int = (tx * 37 + ty * 17 + tx * ty * 3) % grass_variants.size()
			ground_layer.set_cell(Vector2i(tx, ty), 0, grass_variants[hval])

	# 2. 北侧后山山崖与石阶（古祠背景层次）
	for tx in range(21, 31):
		road_water_layer.set_cell(Vector2i(tx, 1), 0, Vector2i(tx % 6, 5))
		road_water_layer.set_cell(Vector2i(tx, 2), 0, Vector2i((tx + 2) % 6, 5))
	road_water_layer.set_cell(Vector2i(24, 2), 0, Vector2i(8, 5))
	road_water_layer.set_cell(Vector2i(25, 2), 0, Vector2i(10, 5))

	# 3. 青石板主道与建筑门前支路（Row 2 有苔藓石板变体）
	var stone_variants: Array = [
		Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(7, 2), Vector2i(5, 2), Vector2i(6, 2)
	]
	for tx in range(1, MAP_TILES_W - 1):
		for ty in [9, 10]:
			var sv: Vector2i = stone_variants[(tx * 5 + ty * 3) % stone_variants.size()]
			road_water_layer.set_cell(Vector2i(tx, ty), 0, sv)
	# 通向三栋建筑门口的青石支道
	for bx in [6, 7, 15, 16, 24, 25]:
		road_water_layer.set_cell(Vector2i(bx, 8), 0, Vector2i(1, 2))
		road_water_layer.set_cell(Vector2i(bx, 7), 0, Vector2i(0, 2))

	# 4. 西南自然泥土小径（Row 3，配草地↔泥土自然过渡）
	for ty in range(11, 16):
		road_water_layer.set_cell(Vector2i(7, ty), 0, Vector2i(5 + (ty % 3), 3))
		road_water_layer.set_cell(Vector2i(8, ty), 0, Vector2i(2 + (ty % 3), 3))
		# 泥土小径外侧点缀草土过渡瓦片
		ground_layer.set_cell(Vector2i(6, ty), 0, Vector2i(8 + (ty % 3), 0))
		ground_layer.set_cell(Vector2i(9, ty), 0, Vector2i(7 + (ty % 3), 1))
	for tx in range(3, 8):
		road_water_layer.set_cell(Vector2i(tx, 13), 0, Vector2i(5 + (tx % 3), 3))
		ground_layer.set_cell(Vector2i(tx, 12), 0, Vector2i(9, 1))

	# 5. 东南弯曲溪流、浅滩鹅卵石河岸、荷花与小型跌水瀑布（Row 4）
	for tx in range(13, 30):
		var river_top: int = 12 if tx >= 20 else 13
		# 上岸鹅卵石自然过渡
		road_water_layer.set_cell(Vector2i(tx, river_top), 0, Vector2i(6 + (tx % 4), 4))
		# 溪流主体（微光水 + 荷花 + 鹅卵石浅滩）
		for wy in range(river_top + 1, 16):
			var wtile := Vector2i((tx + wy) % 2, 4)
			if (tx == 16 and wy == 14) or (tx == 23 and wy == 13):
				wtile = Vector2i(3, 4)  # 粉荷莲叶
			elif (tx == 18 and wy == 14) or (tx == 26 and wy == 14):
				wtile = Vector2i(2, 4)  # 荷花点缀
			elif tx == 14 or tx == 21 or tx == 28:
				wtile = Vector2i(4 + (wy % 2), 4)  # 清澈浅滩鹅卵石
			road_water_layer.set_cell(Vector2i(tx, wy), 0, wtile)
		# 下岸过渡
		road_water_layer.set_cell(Vector2i(tx, 16), 0, Vector2i(8 + (tx % 3), 4))
	# 溪流小型跌水瀑布点缀
	road_water_layer.set_cell(Vector2i(22, 12), 0, Vector2i(11, 4))

	# 6. 路边与溪畔苔石、蕨草、野花装饰层（Row 6~7 透明叠加）
	var decor_spots: Array = [
		[Vector2i(4, 8), Vector2i(3, 6)],   # 苔石
		[Vector2i(10, 8), Vector2i(7, 6)],  # 蕨草
		[Vector2i(11, 11), Vector2i(0, 7)], # 野花
		[Vector2i(12, 12), Vector2i(9, 6)], # 河岸芦苇
		[Vector2i(13, 8), Vector2i(4, 7)],  # 粉花丛
		[Vector2i(19, 8), Vector2i(4, 6)],  # 苔石
		[Vector2i(20, 11), Vector2i(8, 6)], # 蕨草
		[Vector2i(21, 11), Vector2i(5, 6)], # 河畔青苔石
		[Vector2i(27, 11), Vector2i(10, 6)],# 水草
		[Vector2i(28, 8), Vector2i(6, 6)],  # 古祠旁苔石
		[Vector2i(5, 11), Vector2i(2, 7)],  # 路边小白花
		[Vector2i(10, 14), Vector2i(5, 7)], # 草丛
	]
	for item in decor_spots:
		decor_layer.set_cell(item[0], 0, item[1])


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
	player.position = Vector2(384, 320)
	player.collision_layer = 2
	player.collision_mask = 1

	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = float(meta.get("collision_circle_radius", 9.5))
	col.shape = circle
	player.add_child(col)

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
	lbl.text = "青石村三合一融合验证 (Batch-1建筑 + Batch-2B主角 + Batch-3地形TileMapLayer) | 2.0x | 1280x720"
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


func _run_batch3_verification() -> void:
	var abs_shot_dir: String = ProjectSettings.globalize_path(SHOT_DIR_B3)
	DirAccess.make_dir_recursive_absolute(abs_shot_dir)
	camera.position_smoothing_enabled = false

	# 物理验证 1：建筑正面碰撞
	player.position = Vector2(512, 296)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var col_building := player.move_and_collide(Vector2(0, -40), true)
	var b_blocked: bool = (col_building != null)

	# 物理验证 2：深水瓦片碰撞（TileMapLayer 物理层）
	player.position = Vector2(544, 424)
	await get_tree().physics_frame
	var col_water := player.move_and_collide(Vector2(0, 40), true)
	var w_blocked: bool = (col_water != null)

	# 物理验证 3：屋后通行与 Y-Sort
	player.position = Vector2(210, 174)
	await get_tree().physics_frame
	var behind_test := player.move_and_collide(Vector2(16, 0), true)
	var behind_free: bool = (behind_test == null)

	print("[ART_VERIFY_B3] building_blocked=", b_blocked, " water_blocked=", w_blocked, " behind_free=", behind_free)

	# 截图 1：三合一主视角——民居 + 村长宅院 + 林凡 + 草地 + 青石板路 + 泥土小径 + 溪流荷花
	player.position = Vector2(392, 326)
	facing_dir = Vector2.DOWN
	is_moving = false
	_update_protagonist_frame()
	camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("01_batch3_full_fusion_2x.png"))

	# 截图 2：东侧溪流/瀑布/河岸/古祠/石阶融合视角
	player.position = Vector2(672, 336)
	facing_dir = Vector2.RIGHT
	is_moving = false
	_update_protagonist_frame()
	camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("02_batch3_shrine_river_fusion_2x.png"))

	# 截图 3：Y-Sort 遮挡与碰撞调试视角
	player.position = Vector2(210, 174)
	facing_dir = Vector2.DOWN
	is_moving = false
	_update_protagonist_frame()
	show_debug = true
	debug_overlay.visible = true
	debug_overlay.queue_redraw()
	camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("03_batch3_ysort_and_collision_2x.png"))

	print("[ART_VERIFY_B3] ALL_PASSED=", (b_blocked and w_blocked and behind_free))
	get_tree().quit(0 if (b_blocked and w_blocked and behind_free) else 1)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await RenderingServer.frame_post_draw


func _save_shot(abs_path: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(abs_path)
	print("[ART_VERIFY_B3] Saved screenshot (", img.get_width(), "x", img.get_height(), "): ", abs_path)
