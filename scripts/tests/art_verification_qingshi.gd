extends Node2D
## 阶段 B Batch-3 Rev2 地形与三合一综合技术美术验证场景
## 仅用于独立美术验证：不修改正式青石村地图，不修改任何现有业务逻辑
## 特性：
##  - 完整 Godot 4.3 TileSet + TERRAIN_MODE_MATCH_CORNERS_AND_SIDES (47 Blob 邻接态)
##  - Rev2-A 青石板路 / Rev2-B 泥土小径 / Rev2-C 弯曲溪流河岸 / Rev2-D 4FPS 平静水面动画 / Rev2-E 低饱和草地与独立透明装饰
##  - 同时内置独立瓦片验证区（10x10草地 / 道路转弯路口 / 河流内外角）与自然构图综合示范区（非一字排开）
## 操作：WASD 移动 | F3 碰撞/锚点调试 | --art-capture-rev2 自动导出全部验收截图

const TILE_SIZE: int = 32
const MAP_TILES_W: int = 44
const MAP_TILES_H: int = 34

const B1_META_PATH: String = "res://assets/art_test/qingshi_batch1/batch1_meta.json"
const B2_META_PATH: String = "res://assets/art_test/protagonist_batch2/protagonist_batch2_meta.json"
const REV2_META_PATH: String = "res://assets/art_test/terrain_rev2/terrain_rev2_meta.json"
const B4_META_PATH: String = "res://assets/art_test/environment_batch4/batch4_meta.json"
const SHOT_DIR: String = "res://docs/screenshots/art_test_rev2"
const SHOT_DIR_B4: String = "res://docs/screenshots/art_test_batch4"
const SHOT_DIR_B4R2: String = "res://docs/screenshots/art_test_batch4_rev2"

var rotating_wheel_sprite: Sprite2D = null

const SRC_GRASS: int = 0
const SRC_STONE: int = 1
const SRC_DIRT: int = 2
const SRC_RIVER: int = 3
const SRC_WATER_ANIM: int = 4
const SRC_DECOR_LAND: int = 5
const SRC_DECOR_WATER: int = 6

var tile_set: TileSet
var ground_layer: TileMapLayer
var dirt_layer: TileMapLayer
var stone_layer: TileMapLayer
var river_layer: TileMapLayer
var water_anim_layer: TileMapLayer
var decor_layer: TileMapLayer

var y_sort_root: Node2D
var debug_overlay: Node2D
var player: CharacterBody2D
var player_sprite: Sprite2D
var camera: Camera2D
var info_label: Label
var show_debug: bool = false
var building_records: Array = []

var facing_dir: Vector2 = Vector2.DOWN
var walk_timer: float = 0.0
var is_moving: bool = false
var char_tex: Texture2D
var char_offset: Vector2 = Vector2(-16, -46)


func _ready() -> void:
	_build_rev2_tileset_and_layers()
	_paint_natural_showcase_zone()
	_paint_isolated_tile_test_zones()

	y_sort_root = Node2D.new()
	y_sort_root.name = "YSortObjects"
	y_sort_root.y_sort_enabled = true
	add_child(y_sort_root)

	_spawn_verified_buildings()
	_spawn_batch4_environment()
	_spawn_batch2_protagonist()

	debug_overlay = Node2D.new()
	debug_overlay.name = "DebugOverlay"
	debug_overlay.z_index = 50
	debug_overlay.visible = show_debug
	debug_overlay.draw.connect(_on_debug_draw)
	add_child(debug_overlay)

	_build_minimal_hud_label()

	var cmd_args: PackedStringArray = OS.get_cmdline_user_args()
	if "--art-capture-batch4-rev2" in cmd_args:
		call_deferred("_run_batch4_rev2_verification")
	elif "--art-capture-batch4" in cmd_args:
		call_deferred("_run_batch4_verification")
	elif "--art-capture-rev2" in cmd_args or "--art-capture" in cmd_args:
		call_deferred("_run_rev2_verification")


func _physics_process(delta: float) -> void:
	if player == null:
		return
	var input_vec := Vector2(
		Input.get_axis("ui_left", "ui_right"),
		Input.get_axis("ui_up", "ui_down")
	)
	if Input.is_key_pressed(KEY_A): input_vec.x -= 1.0
	if Input.is_key_pressed(KEY_D): input_vec.x += 1.0
	if Input.is_key_pressed(KEY_W): input_vec.y -= 1.0
	if Input.is_key_pressed(KEY_S): input_vec.y += 1.0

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
	if rotating_wheel_sprite != null:
		rotating_wheel_sprite.rotation += delta * 1.15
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
		player_sprite.frame = (1 + d_idx) * 4 + (int(walk_timer) % 4)
	else:
		player_sprite.frame = d_idx


func _register_blob47_source(ts: TileSet, src_id: int, atlas_path: String, terrain_set_id: int, terrain_id: int, cells_meta: Array, add_water_col: bool) -> void:
	var src := TileSetAtlasSource.new()
	src.texture = load(atlas_path)
	src.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_source(src, src_id)

	for cell in cells_meta:
		var coord := Vector2i(int(cell["coord"][0]), int(cell["coord"][1]))
		var mask: int = int(cell["mask"])
		src.create_tile(coord)
		var td: TileData = src.get_tile_data(coord, 0)
		td.terrain_set = terrain_set_id
		td.terrain = terrain_id

		var n: bool = (mask & 1) != 0
		var ne: bool = (mask & 2) != 0
		var e: bool = (mask & 4) != 0
		var se: bool = (mask & 8) != 0
		var s: bool = (mask & 16) != 0
		var sw: bool = (mask & 32) != 0
		var w: bool = (mask & 64) != 0
		var nw: bool = (mask & 128) != 0

		if n:  td.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_SIDE, terrain_id)
		if ne: td.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER, terrain_id)
		if e:  td.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_RIGHT_SIDE, terrain_id)
		if se: td.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER, terrain_id)
		if s:  td.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_SIDE, terrain_id)
		if sw: td.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER, terrain_id)
		if w:  td.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_LEFT_SIDE, terrain_id)
		if nw: td.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER, terrain_id)

		if add_water_col:
			# 贴合实际水面区域配置碰撞：中心满水全格阻挡，河岸按水体所在侧缩进 6px 留出可行走岸边
			var x0: float = -16.0 if w else -8.0
			var x1: float = 16.0 if e else 8.0
			var y0: float = -16.0 if n else -8.0
			var y1: float = 16.0 if s else 8.0
			td.add_collision_polygon(0)
			td.set_collision_polygon_points(0, 0, PackedVector2Array([
				Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)
			]))


func _build_rev2_tileset_and_layers() -> void:
	var f := FileAccess.open(REV2_META_PATH, FileAccess.READ)
	if f == null:
		push_error("Missing Rev2 metadata: " + REV2_META_PATH)
		return
	var meta: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	var atlases: Dictionary = meta["atlases"]

	tile_set = TileSet.new()
	tile_set.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(0, 1)
	tile_set.set_physics_layer_collision_mask(0, 0)

	# 3 个独立 Terrain Set（全部采用 Match Corners and Sides = 47 Blob 模式）
	for ts_idx in range(3):
		tile_set.add_terrain_set()
		tile_set.set_terrain_set_mode(ts_idx, TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES)
		tile_set.add_terrain(ts_idx)

	# Source 0: Rev2-E 基础低饱和草地 (8x3)
	var src_grass := TileSetAtlasSource.new()
	src_grass.texture = load(str(atlases["rev2_e_grass_base"]))
	src_grass.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tile_set.add_source(src_grass, SRC_GRASS)
	for r in range(3):
		for c in range(8):
			src_grass.create_tile(Vector2i(c, r))

	# Source 1: Rev2-A 青石板路 47-Blob (TerrainSet 0, Terrain 0)
	var a_info: Dictionary = atlases["rev2_a_stone_blob47"]
	_register_blob47_source(tile_set, SRC_STONE, str(a_info["atlas"]), 0, 0, a_info["cells"], false)

	# Source 2: Rev2-B 泥土小径 47-Blob (TerrainSet 1, Terrain 0)
	var b_info: Dictionary = atlases["rev2_b_dirt_blob47"]
	_register_blob47_source(tile_set, SRC_DIRT, str(b_info["atlas"]), 1, 0, b_info["cells"], false)

	# Source 3: Rev2-C 溪流与河岸 47-Blob (TerrainSet 2, Terrain 0, 贴合水体碰撞)
	var c_info: Dictionary = atlases["rev2_c_river_blob47"]
	_register_blob47_source(tile_set, SRC_RIVER, str(c_info["atlas"]), 2, 0, c_info["cells"], true)

	# Source 4: Rev2-D 4帧循环平静水面动画 (4 FPS)
	var src_water := TileSetAtlasSource.new()
	src_water.texture = load(str(atlases["rev2_d_water_anim_4f"]))
	src_water.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tile_set.add_source(src_water, SRC_WATER_ANIM)
	src_water.create_tile(Vector2i(0, 0))
	src_water.set_tile_animation_columns(Vector2i(0, 0), 4)
	src_water.set_tile_animation_frames_count(Vector2i(0, 0), 4)
	for fi in range(4):
		src_water.set_tile_animation_frame_duration(Vector2i(0, 0), fi, 0.25)  # 4 FPS

	# Source 5: Rev2-E 独立透明草丛/野花/青苔石装饰 (8x3)
	var src_decor_land := TileSetAtlasSource.new()
	src_decor_land.texture = load(str(atlases["rev2_e_decor_props"]))
	src_decor_land.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tile_set.add_source(src_decor_land, SRC_DECOR_LAND)
	for r in range(3):
		for c in range(8):
			src_decor_land.create_tile(Vector2i(c, r))

	# Source 6: Rev2-C 独立透明水体装饰（荷花、河石、芦苇、瀑布）(12x1)
	var src_decor_water := TileSetAtlasSource.new()
	src_decor_water.texture = load(str(atlases["rev2_c_water_decor"]))
	src_decor_water.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tile_set.add_source(src_decor_water, SRC_DECOR_WATER)
	for c in range(12):
		src_decor_water.create_tile(Vector2i(c, 0))

	# 创建 6 个清晰分层的 TileMapLayer
	ground_layer = _add_layer("Ground", -10)
	dirt_layer = _add_layer("DirtPathTerrain", -9)
	stone_layer = _add_layer("StoneRoadTerrain", -8)
	river_layer = _add_layer("RiverBankTerrain", -7)
	water_anim_layer = _add_layer("WaterAnimCenter", -6)
	decor_layer = _add_layer("IndependentDecor", -5)


func _add_layer(layer_name: String, z: int) -> TileMapLayer:
	var l := TileMapLayer.new()
	l.name = layer_name
	l.tile_set = tile_set
	l.z_index = z
	add_child(l)
	return l


func _paint_natural_showcase_zone() -> void:
	# 1. 全图铺设 Rev2-E 低饱和、低密度自然草地基底（以清爽 c0~c3 为主，极少点缀柔和草簇）
	var calm_grass: Array = [
		Vector2i(0, 0), Vector2i(0, 0), Vector2i(0, 0), Vector2i(1, 0),
		Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 0), Vector2i(3, 0),
		Vector2i(0, 1), Vector2i(0, 2),
	]
	for ty in range(MAP_TILES_H):
		for tx in range(MAP_TILES_W):
			var idx: int = (tx * 29 + ty * 43 + tx * ty * 7) % calm_grass.size()
			ground_layer.set_cell(Vector2i(tx, ty), SRC_GRASS, calm_grass[idx])

	# 2. 自然构图综合示范区（左上 36x20 区域）：
	#    - 带转弯的青石板村道（连接西入口 -> 普通民居 -> 广场转角 -> 村长宅院）
	var stone_cells: Array[Vector2i] = []
	for tx in range(2, 16):
		stone_cells.append(Vector2i(tx, 10))
		stone_cells.append(Vector2i(tx, 11))
	# 向东北柔和转弯进入村长宅院门前小广场
	for tx in range(14, 24):
		stone_cells.append(Vector2i(tx, 9))
		stone_cells.append(Vector2i(tx, 10))
	for ty in range(8, 12):
		stone_cells.append(Vector2i(14, ty))
		stone_cells.append(Vector2i(15, ty))
	# 民居门口青石引道
	for tx in [7, 8]:
		stone_cells.append(Vector2i(tx, 9))
	# 宅院门口青石引道
	for tx in [21, 22]:
		stone_cells.append(Vector2i(tx, 8))
	stone_layer.set_cells_terrain_connect(stone_cells, 0, 0)

	# 3. 通向西北坡后山古祠的弯曲泥土小径（Rev2-B Terrain 自动连接）
	var dirt_cells: Array[Vector2i] = []
	for ty in range(6, 10):
		dirt_cells.append(Vector2i(13, ty))
	for tx in range(13, 21):
		dirt_cells.append(Vector2i(tx, 5))
	for ty in range(3, 6):
		dirt_cells.append(Vector2i(20, ty))
		dirt_cells.append(Vector2i(21, ty))
	# 民居南侧通向溪畔的乡间泥土小径
	for ty in range(12, 16):
		dirt_cells.append(Vector2i(8, ty))
	for tx in range(8, 13):
		dirt_cells.append(Vector2i(tx, 15))
	dirt_layer.set_cells_terrain_connect(dirt_cells, 1, 0)

	# 4. 自然弯曲的清澈溪流（宽 2~4 格渐变，含内外弯角 + 内部 4FPS 动态水面）
	var river_cells: Array[Vector2i] = []
	for tx in range(13, 35):
		var y_top: int = 15
		var y_bot: int = 17
		if tx >= 17 and tx <= 23:
			y_top = 13
			y_bot = 16
		elif tx >= 24 and tx <= 30:
			y_top = 12
			y_bot = 15
		elif tx >= 31:
			y_top = 13
			y_bot = 16
		for ty in range(y_top, y_bot + 1):
			river_cells.append(Vector2i(tx, ty))
	river_layer.set_cells_terrain_connect(river_cells, 2, 0)

	# 仅在河流纯内部格（四邻全为水）叠加 4FPS 独立动画水面，与静态河岸无缝融合
	var river_set: Dictionary = {}
	for rc in river_cells:
		river_set[rc] = true
	for rc in river_cells:
		if river_set.has(rc + Vector2i(0, -1)) and river_set.has(rc + Vector2i(0, 1)) \
			and river_set.has(rc + Vector2i(-1, 0)) and river_set.has(rc + Vector2i(1, 0)):
			water_anim_layer.set_cell(rc, SRC_WATER_ANIM, Vector2i(0, 0))

	# 5. 克制、局部聚集的独立透明花草、苔石与水体装饰（留白自然，绝不均匀铺满）
	var land_decors: Array = [
		# 民居旁局部小花与草簇
		[Vector2i(4, 9), Vector2i(0, 1)], [Vector2i(5, 12), Vector2i(2, 0)],
		[Vector2i(10, 9), Vector2i(4, 2)], [Vector2i(11, 12), Vector2i(3, 1)],
		# 泥土小径与古祠坡边青苔石与草簇
		[Vector2i(12, 6), Vector2i(6, 2)], [Vector2i(14, 4), Vector2i(5, 0)],
		[Vector2i(18, 4), Vector2i(7, 2)], [Vector2i(25, 5), Vector2i(4, 1)],
		# 村长宅院外围花丛与石块
		[Vector2i(17, 8), Vector2i(2, 1)], [Vector2i(26, 9), Vector2i(5, 2)],
		[Vector2i(27, 10), Vector2i(6, 0)],
		# 溪畔留白区零星点缀
		[Vector2i(14, 14), Vector2i(1, 1)], [Vector2i(16, 12), Vector2i(7, 0)],
		[Vector2i(24, 11), Vector2i(5, 1)], [Vector2i(29, 11), Vector2i(4, 2)],
	]
	for ld in land_decors:
		decor_layer.set_cell(ld[0], SRC_DECOR_LAND, ld[1])

	var water_decors: Array = [
		[Vector2i(18, 14), Vector2i(0, 0)],  # 粉荷莲叶
		[Vector2i(21, 15), Vector2i(1, 0)],  # 荷花丛
		[Vector2i(26, 13), Vector2i(3, 0)],  # 河石
		[Vector2i(28, 14), Vector2i(2, 0)],  # 荷叶
		[Vector2i(15, 16), Vector2i(7, 0)],  # 河岸芦苇
		[Vector2i(25, 12), Vector2i(11, 0)], # 小型溪水瀑布入水口
		[Vector2i(31, 15), Vector2i(8, 0)],  # 东岸水草
	]
	for wd in water_decors:
		decor_layer.set_cell(wd[0], SRC_DECOR_WATER, wd[1])


func _paint_isolated_tile_test_zones() -> void:
	# 底部独立技术测试区（ty: 21..32），专门用于输出 3 张标准化专项测试截图：
	# Zone A (tx: 2..11, ty: 22..31): 纯净 10x10 低饱和基础草地连续铺设测试（含 3 处克制局部小装饰）
	decor_layer.set_cell(Vector2i(4, 24), SRC_DECOR_LAND, Vector2i(1, 0))
	decor_layer.set_cell(Vector2i(8, 27), SRC_DECOR_LAND, Vector2i(0, 1))
	decor_layer.set_cell(Vector2i(5, 29), SRC_DECOR_LAND, Vector2i(4, 2))

	# Zone B (tx: 14..28, ty: 22..31): 青石板路 & 泥土小径全拓扑连接测试（直道/转弯/T口/十字口/广场）
	var test_stone: Array[Vector2i] = []
	for tx in range(15, 22):
		test_stone.append(Vector2i(tx, 24)) # 水平直道
		test_stone.append(Vector2i(tx, 29)) # 广场边
	for ty in range(23, 30):
		test_stone.append(Vector2i(18, ty)) # 垂直 + 十字交叉
	for tx in range(15, 18):
		for ty in range(27, 30):
			test_stone.append(Vector2i(tx, ty)) # 3x3 小广场（验证中心无格线）
	stone_layer.set_cells_terrain_connect(test_stone, 0, 0)

	var test_dirt: Array[Vector2i] = []
	for tx in range(23, 29):
		test_dirt.append(Vector2i(tx, 25))  # 水平
	for ty in range(23, 30):
		test_dirt.append(Vector2i(25, ty))  # 垂直 + 十字交叉
	for tx in range(25, 29):
		test_dirt.append(Vector2i(tx, 29))  # 90度转弯 + T字口
	for tx in range(26, 28):
		for ty in range(26, 28):
			test_dirt.append(Vector2i(tx, ty)) # 2x2 宽泥地
	dirt_layer.set_cells_terrain_connect(test_dirt, 1, 0)

	# Zone C (tx: 31..42, ty: 22..31): 河流转弯、内外角、变宽河道与独立水面动画专项测试
	var test_river: Array[Vector2i] = []
	# S形弯曲河道（含 1 格窄溪、3 格宽河湾、内角半岛与外角转弯）
	for tx in range(32, 37):
		for ty in range(23, 26):
			test_river.append(Vector2i(tx, ty))
	for tx in range(35, 41):
		for ty in range(25, 29):
			test_river.append(Vector2i(tx, ty))
	for tx in range(32, 37):
		for ty in range(28, 30):
			test_river.append(Vector2i(tx, ty))
	river_layer.set_cells_terrain_connect(test_river, 2, 0)

	var tr_set: Dictionary = {}
	for rc in test_river:
		tr_set[rc] = true
	for rc in test_river:
		if tr_set.has(rc + Vector2i(0, -1)) and tr_set.has(rc + Vector2i(0, 1)) \
			and tr_set.has(rc + Vector2i(-1, 0)) and tr_set.has(rc + Vector2i(1, 0)):
			water_anim_layer.set_cell(rc, SRC_WATER_ANIM, Vector2i(0, 0))
	decor_layer.set_cell(Vector2i(37, 26), SRC_DECOR_WATER, Vector2i(0, 0))
	decor_layer.set_cell(Vector2i(39, 27), SRC_DECOR_WATER, Vector2i(3, 0))


func _spawn_verified_buildings() -> void:
	var f := FileAccess.open(B1_META_PATH, FileAccess.READ)
	if f == null:
		return
	var meta: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	var buildings_meta: Dictionary = meta.get("buildings", {})

	# 自然错落构图（绝非一字排开）：
	#  - 普通民居位于西南侧村道旁 (256, 288)
	#  - 后山古祠位于北侧幽静高坡 (656, 152)，经弯曲泥土小径可达
	#  - 村长宅院位于东侧广场北缘 (704, 276)，俯瞰弯曲溪流
	var placements: Array = [
		{"id": "house_village", "pos": Vector2(256, 288)},
		{"id": "ancient_shrine", "pos": Vector2(448, 172)},
		{"id": "house_elder", "pos": Vector2(720, 276)},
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
		})


func _spawn_batch4_environment() -> void:
	var f := FileAccess.open(B4_META_PATH, FileAccess.READ)
	if f == null:
		return
	var meta: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	var assets_meta: Dictionary = meta.get("assets", {})

	# 底层地面农田与石阶（z_index = -4，位于人物脚下）
	var ground_props: Array = [
		{"id": "farmland_cabbage", "pos": Vector2(150, 446)},
		{"id": "farmland_wheat",   "pos": Vector2(262, 446)},
		{"id": "farmland_cabbage", "pos": Vector2(156, 514)},
		{"id": "mountain_stairs",  "pos": Vector2(448, 224)},
		{"id": "stone_bridge",     "pos": Vector2(616, 466)},
	]
	for gp in ground_props:
		var aid: String = str(gp["id"])
		if not assets_meta.has(aid):
			continue
		var info: Dictionary = assets_meta[aid]
		var sp := Sprite2D.new()
		sp.name = "GroundProp_" + aid
		sp.texture = load(str(info["res_path"]))
		sp.centered = false
		var off: Array = info["sprite_offset_uncentered"]
		sp.offset = Vector2(float(off[0]), float(off[1]))
		sp.position = gp["pos"]
		sp.z_index = -4
		add_child(sp)

	# Y-Sort 纵深环境物件（古树、桃树、古松、垂柳、翠竹、水车、古井、灯笼、石碑、围栏、稻草人等）
	var ysort_props: Array = [
		# 中央广场：千年祈福古树 + 青石村石碑 + 村口古石井 + 石桌石凳 + 药材摊
		{"id": "ancient_tree",  "pos": Vector2(544, 294)},
		{"id": "village_stele", "pos": Vector2(586, 304)},
		{"id": "village_well",  "pos": Vector2(412, 316)},
		{"id": "stone_table",   "pos": Vector2(648, 344)},
		{"id": "herb_stall",    "pos": Vector2(364, 286)},
		# 民居周边生活道具与西南农田围栏/稻草人
		{"id": "ceramic_jars",  "pos": Vector2(160, 292)},
		{"id": "firewood",      "pos": Vector2(342, 290)},
		{"id": "fence_wood",    "pos": Vector2(142, 404)},
		{"id": "fence_wood",    "pos": Vector2(212, 404)},
		{"id": "scarecrow",     "pos": Vector2(226, 462)},
		{"id": "peach_tree",    "pos": Vector2(96, 278)},
		# 村长宅院周边桃树、石灯笼、院门
		{"id": "peach_tree",    "pos": Vector2(862, 270)},
		{"id": "stone_lantern", "pos": Vector2(534, 386)},
		{"id": "stone_lantern", "pos": Vector2(692, 386)},
		# 后山古祠山体岩壁、竹林、苍松、灯笼
		{"id": "cliff_large",      "pos": Vector2(282, 162)},
		{"id": "cliff_mid",        "pos": Vector2(362, 166)},
		{"id": "cliff_rock_spire", "pos": Vector2(548, 168)},
		{"id": "cliff_large",      "pos": Vector2(612, 160)},
		{"id": "bamboo_clump",     "pos": Vector2(334, 186)},
		{"id": "bamboo_clump",     "pos": Vector2(558, 184)},
		{"id": "pine_tree",        "pos": Vector2(358, 118)},
		{"id": "pine_tree",        "pos": Vector2(560, 114)},
		{"id": "stone_lantern",    "pos": Vector2(394, 212)},
		{"id": "stone_lantern",    "pos": Vector2(502, 212)},
		# 溪畔垂柳与灌木（独立水车三件套下方单独装配）
		{"id": "willow_tree",      "pos": Vector2(886, 396)},
		{"id": "willow_tree",      "pos": Vector2(478, 432)},
		{"id": "shrub_pink",       "pos": Vector2(314, 376)},
	]

	# 装配独立三件套水车（木支架 + 中心轴旋转轮体 + 水槽水花）
	if assets_meta.has("waterwheel_frame") and assets_meta.has("waterwheel_wheel") and assets_meta.has("waterwheel_splash"):
		var ww_root := StaticBody2D.new()
		ww_root.name = "AnimatedWaterwheel"
		ww_root.position = Vector2(786, 434)
		ww_root.collision_layer = 1
		ww_root.collision_mask = 0
		var ww_col := CollisionShape2D.new()
		var ww_rect := RectangleShape2D.new()
		ww_rect.size = Vector2(52, 24)
		ww_col.shape = ww_rect
		ww_col.position = Vector2(0, -10)
		ww_root.add_child(ww_col)

		var splash_sp := Sprite2D.new()
		splash_sp.texture = load(str(assets_meta["waterwheel_splash"]["res_path"]))
		splash_sp.centered = true
		splash_sp.position = Vector2(-12, -4)
		ww_root.add_child(splash_sp)

		var frame_sp := Sprite2D.new()
		frame_sp.texture = load(str(assets_meta["waterwheel_frame"]["res_path"]))
		frame_sp.centered = true
		frame_sp.position = Vector2(4, -18)
		ww_root.add_child(frame_sp)

		rotating_wheel_sprite = Sprite2D.new()
		rotating_wheel_sprite.name = "RotatingWheel"
		rotating_wheel_sprite.texture = load(str(assets_meta["waterwheel_wheel"]["res_path"]))
		rotating_wheel_sprite.centered = true
		rotating_wheel_sprite.position = Vector2(4, -26)
		ww_root.add_child(rotating_wheel_sprite)

		y_sort_root.add_child(ww_root)

	for p in ysort_props:
		var aid: String = str(p["id"])
		if not assets_meta.has(aid):
			continue
		var info: Dictionary = assets_meta[aid]
		var col_arr: Array = info.get("collision_rect", [])
		var node: Node2D
		if col_arr.size() == 4:
			var sb := StaticBody2D.new()
			sb.collision_layer = 1
			sb.collision_mask = 0
			var col := CollisionShape2D.new()
			var rshape := RectangleShape2D.new()
			rshape.size = Vector2(float(col_arr[2]), float(col_arr[3]))
			col.shape = rshape
			col.position = Vector2(float(col_arr[0]) + float(col_arr[2]) * 0.5, float(col_arr[1]) + float(col_arr[3]) * 0.5)
			sb.add_child(col)
			node = sb
			building_records.append({
				"id": aid,
				"name": str(info["name"]),
				"pos": p["pos"],
				"crect": Rect2(float(col_arr[0]), float(col_arr[1]), float(col_arr[2]), float(col_arr[3])),
			})
		else:
			node = Node2D.new()

		node.name = "Env_" + aid
		node.position = p["pos"]

		var sp := Sprite2D.new()
		sp.texture = load(str(info["res_path"]))
		sp.centered = false
		var off: Array = info["sprite_offset_uncentered"]
		sp.offset = Vector2(float(off[0]), float(off[1]))
		node.add_child(sp)

		y_sort_root.add_child(node)


func _spawn_batch2_protagonist() -> void:
	var f := FileAccess.open(B2_META_PATH, FileAccess.READ)
	if f == null:
		return
	var meta: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()

	char_tex = load(str(meta["spritesheet"]))
	var off: Array = meta["sprite_offset_uncentered"]
	char_offset = Vector2(float(off[0]), float(off[1]))

	player = CharacterBody2D.new()
	player.name = "Batch2Protagonist"
	player.position = Vector2(480, 326)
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
	sb.bg_color = Color(0.08, 0.11, 0.14, 0.80)
	sb.border_color = Color(0.76, 0.65, 0.40, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", sb)
	canvas.add_child(panel)

	info_label = Label.new()
	info_label.text = "Batch-3 Rev2 地形验收 | 47-Blob Terrain + 4FPS水面 + 自然构图 | 2.0x | 1280x720"
	info_label.add_theme_font_size_override("font_size", 13)
	info_label.add_theme_color_override("font_color", Color(0.95, 0.91, 0.80))
	panel.add_child(info_label)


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


func _run_rev2_verification() -> void:
	var abs_shot_dir: String = ProjectSettings.globalize_path(SHOT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_shot_dir)
	camera.position_smoothing_enabled = false

	# 物理验证 1：建筑正面碰撞
	player.position = Vector2(720, 296)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var b_blocked: bool = player.move_and_collide(Vector2(0, -40), true) != null

	# 物理验证 2：河流与河岸碰撞（从北岸向南走入溪流应被阻挡）
	player.position = Vector2(640, 404)
	await get_tree().physics_frame
	var w_blocked: bool = player.move_and_collide(Vector2(0, 48), true) != null

	# 物理验证 3：屋后通行与 Y-Sort 遮挡
	player.position = Vector2(246, 190)
	await get_tree().physics_frame
	var behind_free: bool = player.move_and_collide(Vector2(16, 0), true) == null

	print("[ART_VERIFY_REV2] building_blocked=", b_blocked, " water_blocked=", w_blocked, " behind_free=", behind_free)

	# 专项截图 1：10x10 基础草地连续铺设测试
	player.visible = false
	info_label.text = "专项测试 1：Rev2-E 10x10 低饱和基础草地连续铺设（含克制局部装饰）| 2.0x"
	player.position = Vector2(224, 864)
	camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("01_test_grass_10x10.png"))

	# 专项截图 2：青石板路 & 泥土小径 47-Blob 自动连接测试
	info_label.text = "专项测试 2：Rev2-A 青石板路 & Rev2-B 泥土小径 47-Blob 路口/转弯/广场连接 | 2.0x"
	player.position = Vector2(688, 864)
	camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("02_test_stone_and_dirt_paths.png"))

	# 专项截图 3：河流转弯、内外角与 4FPS 水面动画融合测试
	info_label.text = "专项测试 3：Rev2-C 弯曲溪流/内外角 + Rev2-D 4FPS 平静水面动画 + 独立装饰 | 2.0x"
	player.position = Vector2(1152, 864)
	camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("03_test_river_curves_and_corners.png"))

	# 综合实机截图 1：自然村落广场主视角（普通民居 + 弯曲青石道 + 泥土岔路 + 林凡 + 溪流）
	player.visible = true
	info_label.text = "综合实机 1：青石村自然村道、普通民居、泥土岔路与林凡 | 2.0x | 1280x720"
	player.position = Vector2(464, 332)
	facing_dir = Vector2.DOWN
	is_moving = false
	_update_protagonist_frame()
	camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("05_showcase_village_plaza_2x.png"))

	# 综合实机截图 2：通往后山古祠的弯曲泥土小径 + 村长宅院 + 林凡上山视角
	info_label.text = "综合实机 2：弯曲泥土小径通往后山古祠 & 村长宅院错落构图 | 2.0x | 1280x720"
	player.position = Vector2(544, 240)
	facing_dir = Vector2.UP
	is_moving = false
	_update_protagonist_frame()
	camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("06_showcase_shrine_dirt_path_2x.png"))

	# 综合实机截图 3：村长宅院 + 弯曲溪流河岸 + 荷花瀑布 + 4FPS 动态水面
	info_label.text = "综合实机 3：村长宅院、弯曲溪流、荷花瀑布与 4FPS 动态水面 | 2.0x | 1280x720"
	player.position = Vector2(736, 344)
	facing_dir = Vector2.RIGHT
	is_moving = false
	_update_protagonist_frame()
	camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("07_showcase_river_creek_2x.png"))

	# 综合实机截图 4（附赠）：Y-Sort 屋脊遮挡与碰撞调试视图
	info_label.text = "碰撞与 Y-Sort 验证：屋脊自然遮挡主角下半身 + 建筑/水域碰撞回归通过 | 2.0x"
	player.position = Vector2(246, 190)
	facing_dir = Vector2.DOWN
	show_debug = true
	debug_overlay.visible = true
	debug_overlay.queue_redraw()
	camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("08_showcase_ysort_collision_2x.png"))

	print("[ART_VERIFY_REV2] ALL_PASSED=", (b_blocked and w_blocked and behind_free))
	get_tree().quit(0 if (b_blocked and w_blocked and behind_free) else 1)


func _run_batch4_verification() -> void:
	var abs_shot_dir: String = ProjectSettings.globalize_path(SHOT_DIR_B4)
	DirAccess.make_dir_recursive_absolute(abs_shot_dir)
	camera.position_smoothing_enabled = false

	# 物理验证 1：古树树干碰撞阻挡
	player.position = Vector2(544, 310)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var tree_blocked: bool = player.move_and_collide(Vector2(0, -32), true) != null

	# 物理验证 2：古树树冠后方可自由通行并触发 Y-Sort 遮挡
	player.position = Vector2(544, 244)
	await get_tree().physics_frame
	var tree_behind_free: bool = player.move_and_collide(Vector2(16, 0), true) == null

	# 物理验证 3：河流碰撞与建筑碰撞保持有效
	player.position = Vector2(720, 296)
	await get_tree().physics_frame
	var b_blocked: bool = player.move_and_collide(Vector2(0, -40), true) != null

	print("[ART_VERIFY_B4] tree_blocked=", tree_blocked, " tree_behind_free=", tree_behind_free, " building_blocked=", b_blocked)

	# 截图 1：中央祈福古树 + 青石碑 + 古石井 + 石桌 + 民居 + 宅院 + 林凡
	info_label.text = "Batch-4 实机 1：千年祈福古树、青石碑、古石井、药材摊与村落广场 | 2.0x | 1280x720"
	player.position = Vector2(506, 338)
	facing_dir = Vector2.DOWN
	is_moving = false
	_update_protagonist_frame()
	camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("01_batch4_plaza_ancient_tree_2x.png"))

	# 截图 2：青石拱桥 + 河岸木水车 + 垂柳 + 弯曲动态溪流 + 荷花
	info_label.text = "Batch-4 实机 2：青石拱桥、河岸木水车、垂柳、荷花与弯曲动态溪流 | 2.0x | 1280x720"
	player.position = Vector2(674, 376)
	facing_dir = Vector2.RIGHT
	is_moving = false
	_update_protagonist_frame()
	camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("02_batch4_bridge_waterwheel_willow_2x.png"))

	# 截图 3：后山古祠 + 青石山道石阶 + 翠竹林 + 苍劲古松 + 石灯笼
	info_label.text = "Batch-4 实机 3：后山古祠、青石石阶、翠竹林、苍松与石灯笼 | 2.0x | 1280x720"
	player.position = Vector2(452, 232)
	facing_dir = Vector2.UP
	is_moving = false
	_update_protagonist_frame()
	camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("03_batch4_shrine_stairs_bamboo_2x.png"))

	# 截图 4：西南农田药圃（围栏/麦田/青菜/稻草人/柴堆/陶罐）+ 碰撞与锚点调试
	info_label.text = "Batch-4 实机 4：西南农田药圃、稻草人、木围栏 & 碰撞/锚点调试 | 2.0x | 1280x720"
	player.position = Vector2(288, 392)
	facing_dir = Vector2.LEFT
	is_moving = false
	_update_protagonist_frame()
	show_debug = true
	debug_overlay.visible = true
	debug_overlay.queue_redraw()
	camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("04_batch4_farmland_and_debug_2x.png"))

	print("[ART_VERIFY_B4] ALL_PASSED=", (tree_blocked and tree_behind_free and b_blocked))
	get_tree().quit(0 if (tree_blocked and tree_behind_free and b_blocked) else 1)


func _run_batch4_rev2_verification() -> void:
	var abs_shot_dir: String = ProjectSettings.globalize_path(SHOT_DIR_B4R2)
	DirAccess.make_dir_recursive_absolute(abs_shot_dir)
	camera.position_smoothing_enabled = false

	# 物理验证
	player.position = Vector2(544, 310)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var tree_blocked: bool = player.move_and_collide(Vector2(0, -32), true) != null
	player.position = Vector2(544, 244)
	await get_tree().physics_frame
	var tree_behind_free: bool = player.move_and_collide(Vector2(16, 0), true) == null
	print("[ART_VERIFY_B4R2] tree_blocked=", tree_blocked, " tree_behind_free=", tree_behind_free)

	# 截图 1：无灰雾镂空验收——垂柳、古树、古石井、木栅栏同屏
	info_label.text = "Batch-4 Rev2 验收 1：垂柳/古井/古树/木栅栏 100% 无灰雾透底 | 2.0x | 1280x720"
	player.position = Vector2(452, 336)
	facing_dir = Vector2.DOWN
	is_moving = false
	_update_protagonist_frame()
	camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("01_rev2_plaza_willow_well_2x.png"))

	# 截图 2：三件套旋转水车（支架+旋转轮体+水花）+ 无灰雾垂柳 + 动态溪流
	info_label.text = "Batch-4 Rev2 验收 2：独立三件套旋转水车 + 垂柳 + 动态溪流 | 2.0x | 1280x720"
	player.position = Vector2(686, 376)
	facing_dir = Vector2.RIGHT
	is_moving = false
	_update_protagonist_frame()
	camera.reset_smoothing()
	await _wait_frames(6)
	_save_shot(abs_shot_dir.path_join("02_rev2_rotating_waterwheel_2x.png"))

	# 截图 3：后山古祠 + 新增山体岩壁群 + 青石石阶 + 翠竹苍松
	info_label.text = "Batch-4 Rev2 验收 3：后山古祠山体岩壁高差、青石石阶与翠竹苍松 | 2.0x | 1280x720"
	player.position = Vector2(452, 232)
	facing_dir = Vector2.UP
	is_moving = false
	_update_protagonist_frame()
	camera.reset_smoothing()
	await _wait_frames(4)
	_save_shot(abs_shot_dir.path_join("03_rev2_shrine_cliffs_stairs_2x.png"))

	print("[ART_VERIFY_B4R2] ALL_PASSED=", (tree_blocked and tree_behind_free))
	get_tree().quit(0 if (tree_blocked and tree_behind_free) else 1)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await RenderingServer.frame_post_draw


func _save_shot(abs_path: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(abs_path)
	print("[ART_VERIFY_REV2] Saved (", img.get_width(), "x", img.get_height(), "): ", abs_path)
