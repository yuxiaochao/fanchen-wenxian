extends Node2D
## 阶段 B Batch-5 核心建筑实机验收场景（独立运行，不修改正式青石村地图与任何业务逻辑）
## 搭建四个独立局部验收区域：
##  1. 杂货铺 + 医馆 村落商业街区
##  2. 林凡住所及周边农耕生活环境
##  3. 铁匠铺及锻造设施（含炉火与灯笼独立暖光预留演示）
##  4. 水磨坊 + Batch-4 Rev2 独立旋转水车 + 独立流水层 + 动态弯曲溪流

const TILE_SIZE: int = 32
const MAP_W: int = 48
const MAP_H: int = 34

const B2_META: String = "res://assets/art_test/protagonist_batch2/protagonist_batch2_meta.json"
const REV2_META: String = "res://assets/art_test/terrain_rev2/terrain_rev2_meta.json"
const B4_META: String = "res://assets/art_test/environment_batch4/batch4_meta.json"
const B5_META: String = "res://assets/art_test/buildings_batch5/batch5_meta.json"
const SHOT_DIR: String = "res://docs/screenshots/art_test_batch5"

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
var player: CharacterBody2D
var player_sprite: Sprite2D
var camera: Camera2D
var info_label: Label
var rotating_wheel: Sprite2D = null
var water_chute_sp: Sprite2D = null
var _chute_phase: float = 0.0

var b4_assets: Dictionary = {}
var b5_buildings: Dictionary = {}


func _ready() -> void:
	b4_assets = _load_json(B4_META).get("assets", {})
	b5_buildings = _load_json(B5_META).get("buildings", {})

	_build_tileset_and_layers()
	_paint_four_vignette_terrains()

	y_sort_root = Node2D.new()
	y_sort_root.name = "YSortObjects"
	y_sort_root.y_sort_enabled = true
	add_child(y_sort_root)

	_populate_vignette_1_commercial()
	_populate_vignette_2_player_house()
	_populate_vignette_3_blacksmith()
	_populate_vignette_4_watermill()
	_spawn_protagonist()
	_build_hud()

	var args: PackedStringArray = OS.get_cmdline_user_args()
	if "--art-capture-batch5" in args:
		call_deferred("_run_capture")


func _physics_process(delta: float) -> void:
	if rotating_wheel != null:
		rotating_wheel.rotation += delta * 1.2
	if water_chute_sp != null:
		_chute_phase += delta * 6.0
		water_chute_sp.modulate.a = 0.88 + 0.12 * sin(_chute_phase)


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var data: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return data if data is Dictionary else {}


func _register_blob(ts: TileSet, src_id: int, atlas_path: String, tset: int, tid: int, cells: Array, water_col: bool) -> void:
	var src := TileSetAtlasSource.new()
	src.texture = load(atlas_path)
	src.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_source(src, src_id)
	for cell in cells:
		var coord := Vector2i(int(cell["coord"][0]), int(cell["coord"][1]))
		var mask: int = int(cell["mask"])
		src.create_tile(coord)
		var td: TileData = src.get_tile_data(coord, 0)
		td.terrain_set = tset
		td.terrain = tid
		if (mask & 1) != 0:   td.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_SIDE, tid)
		if (mask & 2) != 0:   td.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER, tid)
		if (mask & 4) != 0:   td.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_RIGHT_SIDE, tid)
		if (mask & 8) != 0:   td.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER, tid)
		if (mask & 16) != 0:  td.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_SIDE, tid)
		if (mask & 32) != 0:  td.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER, tid)
		if (mask & 64) != 0:  td.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_LEFT_SIDE, tid)
		if (mask & 128) != 0: td.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER, tid)
		if water_col:
			td.add_collision_polygon(0)
			td.set_collision_polygon_points(0, 0, PackedVector2Array([
				Vector2(-12, -12), Vector2(12, -12), Vector2(12, 12), Vector2(-12, 12)
			]))


func _build_tileset_and_layers() -> void:
	var meta: Dictionary = _load_json(REV2_META)
	var atlases: Dictionary = meta["atlases"]
	tile_set = TileSet.new()
	tile_set.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(0, 1)
	tile_set.set_physics_layer_collision_mask(0, 0)
	for i in range(3):
		tile_set.add_terrain_set()
		tile_set.set_terrain_set_mode(i, TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES)
		tile_set.add_terrain(i)

	var sg := TileSetAtlasSource.new()
	sg.texture = load(str(atlases["rev2_e_grass_base"]))
	sg.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tile_set.add_source(sg, SRC_GRASS)
	for r in range(3):
		for c in range(8):
			sg.create_tile(Vector2i(c, r))

	_register_blob(tile_set, SRC_STONE, str(atlases["rev2_a_stone_blob47"]["atlas"]), 0, 0, atlases["rev2_a_stone_blob47"]["cells"], false)
	_register_blob(tile_set, SRC_DIRT, str(atlases["rev2_b_dirt_blob47"]["atlas"]), 1, 0, atlases["rev2_b_dirt_blob47"]["cells"], false)
	_register_blob(tile_set, SRC_RIVER, str(atlases["rev2_c_river_blob47"]["atlas"]), 2, 0, atlases["rev2_c_river_blob47"]["cells"], true)

	var sw := TileSetAtlasSource.new()
	sw.texture = load(str(atlases["rev2_d_water_anim_4f"]))
	sw.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tile_set.add_source(sw, SRC_WATER_ANIM)
	sw.create_tile(Vector2i(0, 0))
	sw.set_tile_animation_columns(Vector2i(0, 0), 4)
	sw.set_tile_animation_frames_count(Vector2i(0, 0), 4)
	for fi in range(4):
		sw.set_tile_animation_frame_duration(Vector2i(0, 0), fi, 0.25)

	var sdl := TileSetAtlasSource.new()
	sdl.texture = load(str(atlases["rev2_e_decor_props"]))
	sdl.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tile_set.add_source(sdl, SRC_DECOR_LAND)
	for r in range(3):
		for c in range(8):
			sdl.create_tile(Vector2i(c, r))

	var sdw := TileSetAtlasSource.new()
	sdw.texture = load(str(atlases["rev2_c_water_decor"]))
	sdw.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tile_set.add_source(sdw, SRC_DECOR_WATER)
	for c in range(12):
		sdw.create_tile(Vector2i(c, 0))

	ground_layer = _mk_layer("Ground", -10)
	dirt_layer = _mk_layer("Dirt", -9)
	stone_layer = _mk_layer("Stone", -8)
	river_layer = _mk_layer("River", -7)
	water_anim_layer = _mk_layer("WaterAnim", -6)
	decor_layer = _mk_layer("Decor", -5)


func _mk_layer(n: String, z: int) -> TileMapLayer:
	var l := TileMapLayer.new()
	l.name = n
	l.tile_set = tile_set
	l.z_index = z
	add_child(l)
	return l


func _paint_four_vignette_terrains() -> void:
	var calm_grass: Array = [Vector2i(0, 0), Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
	for ty in range(MAP_H):
		for tx in range(MAP_W):
			ground_layer.set_cell(Vector2i(tx, ty), SRC_GRASS, calm_grass[(tx * 17 + ty * 31) % calm_grass.size()])

	# 区域 1（左上 tx: 1..22, ty: 1..14）：商业街区青石板路（精确对齐杂货铺 & 医馆门口）
	var s_cells: Array[Vector2i] = []
	for tx in range(2, 22):
		s_cells.append(Vector2i(tx, 9))
		s_cells.append(Vector2i(tx, 10))
	for tx in [7, 8, 15, 16]:
		s_cells.append(Vector2i(tx, 8))
	# 区域 3（左下 tx: 1..22, ty: 18..32）：铁匠铺门口石板连接
	for tx in range(3, 18):
		s_cells.append(Vector2i(tx, 27))
		s_cells.append(Vector2i(tx, 28))
	for tx in [9, 10, 11]:
		s_cells.append(Vector2i(tx, 26))
	stone_layer.set_cells_terrain_connect(s_cells, 0, 0)

	# 区域 2（右上 tx: 25..46, ty: 1..14）：林凡住所泥土小径
	var d_cells: Array[Vector2i] = []
	for tx in range(27, 43):
		d_cells.append(Vector2i(tx, 10))
	for ty in range(8, 11):
		d_cells.append(Vector2i(35, ty))
		d_cells.append(Vector2i(36, ty))
	for ty in range(10, 14):
		d_cells.append(Vector2i(31, ty))
	# 区域 4（右下 tx: 25..46, ty: 18..32）：水磨坊门前泥土引道
	for tx in range(27, 36):
		d_cells.append(Vector2i(tx, 27))
	for ty in range(25, 28):
		d_cells.append(Vector2i(34, ty))
	dirt_layer.set_cells_terrain_connect(d_cells, 1, 0)

	# 区域 4（右下）：水磨坊旁的弯曲溪流与 4FPS 动态水面
	var r_cells: Array[Vector2i] = []
	for tx in range(37, 47):
		for ty in range(24, 31):
			r_cells.append(Vector2i(tx, ty))
	for tx in range(32, 38):
		for ty in range(28, 32):
			r_cells.append(Vector2i(tx, ty))
	river_layer.set_cells_terrain_connect(r_cells, 2, 0)

	var rset: Dictionary = {}
	for rc in r_cells:
		rset[rc] = true
	for rc in r_cells:
		if rset.has(rc + Vector2i(0, -1)) and rset.has(rc + Vector2i(0, 1)) \
			and rset.has(rc + Vector2i(-1, 0)) and rset.has(rc + Vector2i(1, 0)):
			water_anim_layer.set_cell(rc, SRC_WATER_ANIM, Vector2i(0, 0))

	# 克制的地表与水体小装饰
	for ld in [
		[Vector2i(4, 11), Vector2i(0, 1)], [Vector2i(12, 8), Vector2i(4, 2)],
		[Vector2i(19, 11), Vector2i(2, 1)], [Vector2i(29, 9), Vector2i(5, 2)],
		[Vector2i(40, 11), Vector2i(3, 1)], [Vector2i(6, 26), Vector2i(6, 2)],
		[Vector2i(15, 29), Vector2i(1, 1)], [Vector2i(30, 26), Vector2i(5, 0)],
	]:
		decor_layer.set_cell(ld[0], SRC_DECOR_LAND, ld[1])
	for wd in [
		[Vector2i(42, 27), Vector2i(0, 0)], [Vector2i(36, 29), Vector2i(1, 0)],
		[Vector2i(44, 29), Vector2i(3, 0)], [Vector2i(33, 30), Vector2i(7, 0)],
	]:
		decor_layer.set_cell(wd[0], SRC_DECOR_WATER, wd[1])


func _spawn_building(bid: String, pos: Vector2) -> StaticBody2D:
	var info: Dictionary = b5_buildings[bid]
	var sb := StaticBody2D.new()
	sb.name = "B5_" + bid
	sb.position = pos
	sb.collision_layer = 1
	sb.collision_mask = 0

	var sp := Sprite2D.new()
	sp.texture = load(str(info["res_path"]))
	sp.centered = false
	var off: Array = info["sprite_offset_uncentered"]
	sp.offset = Vector2(float(off[0]), float(off[1]))
	sb.add_child(sp)

	var cr: Array = info["collision_rect"]
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(float(cr[2]), float(cr[3]))
	col.shape = rect
	col.position = Vector2(float(cr[0]) + float(cr[2]) * 0.5, float(cr[1]) + float(cr[3]) * 0.5)
	sb.add_child(col)

	# 预留灯笼与炉火独立暖光叠加层（柔和径向加色光晕）
	for lp in info.get("light_points", []):
		var glow := _make_warm_glow(Color(str(lp["color"])), float(lp["radius"]))
		glow.position = Vector2(float(lp["offset"][0]), float(lp["offset"][1]))
		sb.add_child(glow)

	y_sort_root.add_child(sb)
	return sb


func _make_warm_glow(c: Color, radius: float) -> Sprite2D:
	var gtex := GradientTexture2D.new()
	gtex.width = int(radius * 2.0)
	gtex.height = int(radius * 2.0)
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(0.5, 0.0)
	var grad := Gradient.new()
	grad.set_color(0, Color(c.r, c.g, c.b, 0.34))
	grad.set_color(1, Color(c.r, c.g, c.b, 0.0))
	gtex.gradient = grad
	var sp := Sprite2D.new()
	sp.texture = gtex
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sp.material = mat
	sp.z_index = 2
	return sp


func _spawn_b4_prop(aid: String, pos: Vector2, ground_z: bool = false) -> void:
	if not b4_assets.has(aid):
		return
	var info: Dictionary = b4_assets[aid]
	var sp := Sprite2D.new()
	sp.texture = load(str(info["res_path"]))
	sp.centered = false
	var off: Array = info["sprite_offset_uncentered"]
	sp.offset = Vector2(float(off[0]), float(off[1]))
	if ground_z:
		sp.position = pos
		sp.z_index = -4
		add_child(sp)
	else:
		var n := Node2D.new()
		n.position = pos
		n.add_child(sp)
		y_sort_root.add_child(n)


func _populate_vignette_1_commercial() -> void:
	# 杂货铺 + 医馆 商业街区
	_spawn_building("general_store", Vector2(244, 272))
	_spawn_building("medical_hall",  Vector2(500, 272))
	_spawn_b4_prop("peach_tree",    Vector2(106, 268))
	_spawn_b4_prop("peach_tree",    Vector2(636, 266))
	_spawn_b4_prop("stone_lantern", Vector2(372, 276))
	_spawn_b4_prop("herb_stall",    Vector2(374, 370))
	_spawn_b4_prop("ceramic_jars",  Vector2(604, 366))


func _populate_vignette_2_player_house() -> void:
	# 林凡住所 + 农耕生活环境
	_spawn_building("player_house", Vector2(1136, 272))
	_spawn_b4_prop("ancient_tree",     Vector2(952, 276))
	_spawn_b4_prop("village_well",     Vector2(1276, 294))
	_spawn_b4_prop("fence_wood",       Vector2(980, 386))
	_spawn_b4_prop("fence_wood",       Vector2(1050, 386))
	_spawn_b4_prop("farmland_cabbage", Vector2(1010, 424), true)
	_spawn_b4_prop("farmland_wheat",   Vector2(1118, 424), true)
	_spawn_b4_prop("scarecrow",        Vector2(1080, 434))
	_spawn_b4_prop("firewood",         Vector2(1254, 368))


func _populate_vignette_3_blacksmith() -> void:
	# 铁匠铺 + 锻造设施
	_spawn_building("blacksmith", Vector2(356, 850))
	_spawn_b4_prop("pine_tree",     Vector2(174, 838))
	_spawn_b4_prop("firewood",      Vector2(522, 846))
	_spawn_b4_prop("ceramic_jars",  Vector2(204, 864))
	_spawn_b4_prop("stone_lantern", Vector2(236, 924))
	_spawn_b4_prop("fence_wood",    Vector2(512, 924))


func _populate_vignette_4_watermill() -> void:
	# 水磨坊 + 独立流水层 + Batch-4 Rev2 独立旋转水车 + 溪流垂柳
	var mill_node := _spawn_building("watermill", Vector2(1144, 844))
	var mill_info: Dictionary = b5_buildings["watermill"]

	# 独立流水叠加层（可做微闪烁/流速波动动画）
	if mill_info.has("water_chute_layer"):
		water_chute_sp = Sprite2D.new()
		water_chute_sp.texture = load(str(mill_info["water_chute_layer"]))
		water_chute_sp.centered = false
		var off: Array = mill_info["sprite_offset_uncentered"]
		water_chute_sp.offset = Vector2(float(off[0]), float(off[1]))
		water_chute_sp.z_index = 1
		mill_node.add_child(water_chute_sp)

	# 组合 Batch-4 Rev2 独立旋转水车轮体，精准挂载在水磨坊右侧水渠出流口
	if b4_assets.has("waterwheel_wheel"):
		rotating_wheel = Sprite2D.new()
		rotating_wheel.texture = load(str(b4_assets["waterwheel_wheel"]["res_path"]))
		rotating_wheel.centered = true
		var woff: Array = mill_info.get("wheel_mount_offset", [108, -28])
		rotating_wheel.position = Vector2(float(woff[0]), float(woff[1]))
		rotating_wheel.z_index = 2
		mill_node.add_child(rotating_wheel)

	_spawn_b4_prop("willow_tree",   Vector2(1344, 788))
	_spawn_b4_prop("willow_tree",   Vector2(982, 838))
	_spawn_b4_prop("stone_lantern", Vector2(1042, 880))
	_spawn_b4_prop("fence_wood",    Vector2(964, 926))


func _spawn_protagonist() -> void:
	var meta: Dictionary = _load_json(B2_META)
	player = CharacterBody2D.new()
	player.name = "LinFan"
	player.position = Vector2(372, 316)
	player.collision_layer = 2
	player.collision_mask = 1
	var col := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 9.5
	col.shape = c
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
	player_sprite.texture = load(str(meta["spritesheet"]))
	player_sprite.hframes = 4
	player_sprite.vframes = 5
	player_sprite.centered = false
	var off: Array = meta["sprite_offset_uncentered"]
	player_sprite.offset = Vector2(float(off[0]), float(off[1]))
	player.add_child(player_sprite)

	camera = Camera2D.new()
	camera.zoom = Vector2(2.0, 2.0)
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = MAP_W * TILE_SIZE
	camera.limit_bottom = MAP_H * TILE_SIZE
	player.add_child(camera)
	y_sort_root.add_child(player)


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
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
	info_label.add_theme_font_size_override("font_size", 13)
	info_label.add_theme_color_override("font_color", Color(0.95, 0.91, 0.80))
	panel.add_child(info_label)


func _run_capture() -> void:
	var abs_dir: String = ProjectSettings.globalize_path(SHOT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	# 碰撞与 Y-Sort 物理验证（以杂货铺为例）
	player.position = Vector2(254, 286)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var front_blocked: bool = player.move_and_collide(Vector2(0, -36), true) != null
	player.position = Vector2(254, 180)
	await get_tree().physics_frame
	var behind_free: bool = player.move_and_collide(Vector2(16, 0), true) == null
	print("[ART_VERIFY_B5] front_blocked=", front_blocked, " behind_free=", behind_free)

	# 截图 1：杂货铺 + 医馆 商业区
	info_label.text = "Batch-5 验收 1：杂货铺与医馆村落商业街区（入口青石道衔接 + 暖光）| 2.0x | 1280x720"
	player.position = Vector2(372, 314)
	player_sprite.frame = 0
	await _wait_frames(4)
	_save(abs_dir.path_join("01_batch5_commercial_lane_2x.png"))

	# 截图 2：林凡住所及生活环境
	info_label.text = "Batch-5 验收 2：林凡住所、古树、古石井与农耕小院 | 2.0x | 1280x720"
	player.position = Vector2(1148, 304)
	player_sprite.frame = 0
	await _wait_frames(4)
	_save(abs_dir.path_join("02_batch5_player_house_life_2x.png"))

	# 截图 3：铁匠铺及锻造设施
	info_label.text = "Batch-5 验收 3：铁匠铺、炉火暖光与锻造设施（环境预留）| 2.0x | 1280x720"
	player.position = Vector2(334, 882)
	player_sprite.frame = 3
	await _wait_frames(4)
	_save(abs_dir.path_join("03_batch5_blacksmith_forge_2x.png"))

	# 截图 4：水磨坊 + Batch-4 Rev2 旋转水车 + 独立流水层 + 动态溪流
	info_label.text = "Batch-5 验收 4：水磨坊、独立旋转水车、独立流水层与弯曲溪流 | 2.0x | 1280x720"
	player.position = Vector2(1116, 876)
	player_sprite.frame = 2
	await _wait_frames(6)
	_save(abs_dir.path_join("04_batch5_watermill_wheel_creek_2x.png"))

	print("[ART_VERIFY_B5] ALL_PASSED=", (front_blocked and behind_free))
	get_tree().quit(0 if (front_blocked and behind_free) else 1)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await RenderingServer.frame_post_draw


func _save(path: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(path)
	print("[ART_VERIFY_B5] Saved (", img.get_width(), "x", img.get_height(), "): ", path)
