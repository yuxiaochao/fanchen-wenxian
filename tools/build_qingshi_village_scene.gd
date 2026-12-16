extends SceneTree
## 阶段 C Checkpoint 1 Rev2 正式青石村样板地图构建工具（确定性随机种子 20261217）
## 完整整合 Batch-1 / Batch-3 Rev2(去条纹精修) / Batch-4 Rev2 / Batch-5 / Batch-5.5A~E
## 生成：
##  1. res://assets/tilesets/qingshi_stage_c/qingshi_rev2_tileset.tres
##  2. res://scenes/world/maps/qingshi_village.tscn（可直接用 Godot 编辑器编辑，零运行时逐像素合成）

const TILE_SIZE: int = 32
const MAP_W: int = 50
const MAP_H: int = 32
const MAP_SEED: int = 20261217

const TERRAIN_META_PATH: String = "res://assets/tilesets/qingshi_stage_c/qingshi_terrain_meta.json"
const B1_META_PATH: String = "res://assets/art_test/qingshi_batch1/batch1_meta.json"
const B4_META_PATH: String = "res://assets/art_test/environment_batch4/batch4_meta.json"
const B5_META_PATH: String = "res://assets/art_test/buildings_batch5/batch5_meta.json"
const B55_CLIFF_META: String = "res://assets/art_test/batch5_5/batch5_5_meta.json"
const B55_BE_META: String = "res://assets/art_test/batch5_5/batch5_5be_meta.json"

const TILESET_OUT: String = "res://assets/tilesets/qingshi_stage_c/qingshi_rev2_tileset.tres"
const SCENE_OUT: String = "res://scenes/world/maps/qingshi_village.tscn"

const SRC_GRASS: int = 0
const SRC_STONE: int = 1
const SRC_DIRT: int = 2
const SRC_RIVER: int = 3
const SRC_WATER_ANIM: int = 4
const SRC_DECOR_LAND: int = 5
const SRC_DECOR_WATER: int = 6


func _init() -> void:
	call_deferred("_build_all")


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Cannot open JSON: " + path)
		return {}
	var d: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return d if d is Dictionary else {}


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
			var x0: float = -16.0 if (mask & 64) != 0 else -8.0
			var x1: float = 16.0 if (mask & 4) != 0 else 8.0
			var y0: float = -16.0 if (mask & 1) != 0 else -8.0
			var y1: float = 16.0 if (mask & 16) != 0 else 8.0
			td.add_collision_polygon(0)
			td.set_collision_polygon_points(0, 0, PackedVector2Array([
				Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)
			]))


func _build_tileset() -> TileSet:
	var meta: Dictionary = _load_json(TERRAIN_META_PATH)
	var atlases: Dictionary = meta["atlases"]

	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)

	for i in range(3):
		ts.add_terrain_set()
		ts.set_terrain_set_mode(i, TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES)
		ts.add_terrain(i)

	var sg := TileSetAtlasSource.new()
	sg.texture = load(str(atlases["rev2_e_grass_base"]))
	sg.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_source(sg, SRC_GRASS)
	for r in range(3):
		for c in range(8):
			sg.create_tile(Vector2i(c, r))

	_register_blob(ts, SRC_STONE, str(atlases["rev2_a_stone_blob47"]["atlas"]), 0, 0, atlases["rev2_a_stone_blob47"]["cells"], false)
	_register_blob(ts, SRC_DIRT, str(atlases["rev2_b_dirt_blob47"]["atlas"]), 1, 0, atlases["rev2_b_dirt_blob47"]["cells"], false)
	_register_blob(ts, SRC_RIVER, str(atlases["rev2_c_river_blob47"]["atlas"]), 2, 0, atlases["rev2_c_river_blob47"]["cells"], true)

	var sw := TileSetAtlasSource.new()
	sw.texture = load(str(atlases["rev2_d_water_anim_4f"]))
	sw.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_source(sw, SRC_WATER_ANIM)
	sw.create_tile(Vector2i(0, 0))
	sw.set_tile_animation_columns(Vector2i(0, 0), 4)
	sw.set_tile_animation_frames_count(Vector2i(0, 0), 4)
	for fi in range(4):
		sw.set_tile_animation_frame_duration(Vector2i(0, 0), fi, 0.25)

	var sdl := TileSetAtlasSource.new()
	sdl.texture = load(str(atlases["rev2_e_decor_props"]))
	sdl.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_source(sdl, SRC_DECOR_LAND)
	for r in range(3):
		for c in range(8):
			sdl.create_tile(Vector2i(c, r))

	var sdw := TileSetAtlasSource.new()
	sdw.texture = load(str(atlases["rev2_c_water_decor"]))
	sdw.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_source(sdw, SRC_DECOR_WATER)
	for c in range(12):
		sdw.create_tile(Vector2i(c, 0))

	var err: int = ResourceSaver.save(ts, TILESET_OUT)
	print("[BUILD_REV2] Saved TileSet -> ", TILESET_OUT, " err=", err)
	return load(TILESET_OUT) as TileSet


func _set_owner_recursive(node: Node, owner_root: Node) -> void:
	for c in node.get_children():
		c.owner = owner_root
		_set_owner_recursive(c, owner_root)


func _build_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://scenes/world/maps"))
	var ts: TileSet = _build_tileset()
	var b1: Dictionary = _load_json(B1_META_PATH).get("buildings", {})
	var b4: Dictionary = _load_json(B4_META_PATH).get("assets", {})
	var b5: Dictionary = _load_json(B5_META_PATH).get("buildings", {})
	var cliffs: Dictionary = _load_json(B55_CLIFF_META).get("categories", {}).get("cliffs", {})
	var b55: Dictionary = _load_json(B55_BE_META).get("items", {})

	var rng := RandomNumberGenerator.new()
	rng.seed = MAP_SEED

	var root_node := Node2D.new()
	root_node.name = "QingshiVillage"
	root_node.set_script(load("res://scripts/world/qingshi_village_map.gd"))

	var ground := _mk_layer(root_node, "Ground", ts, -10)
	var dirt := _mk_layer(root_node, "DirtPathTerrain", ts, -9)
	var stone := _mk_layer(root_node, "StoneRoadTerrain", ts, -8)
	var river := _mk_layer(root_node, "RiverBankTerrain", ts, -7)
	var water_anim := _mk_layer(root_node, "WaterAnimCenter", ts, -6)
	var decor := _mk_layer(root_node, "GroundDecoration", ts, -5)

	# === 1. P0 无条纹自然草地基底（已做行列均值去趋势，零横向暗线） ===
	var grass_pool: Array = [
		Vector2i(0, 0), Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 0),
		Vector2i(2, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(0, 1), Vector2i(0, 2),
	]
	for ty in range(MAP_H):
		for tx in range(MAP_W):
			ground.set_cell(Vector2i(tx, ty), SRC_GRASS, grass_pool[rng.randi() % grass_pool.size()])

	# === 2. P0 自然蜿蜒灵溪（逐格柔和曲折，减少直角水渠感；桥址 tx=32..34 保持 3 格宽） ===
	var river_spans: Array = [
		[34, 37], [34, 37], [34, 37], [33, 37], [33, 36], [33, 36], [33, 36], [32, 36],
		[32, 35], [32, 35], [32, 35], [32, 35], [32, 35], [32, 35], [32, 35], [32, 34],
		[32, 34], [32, 34], [32, 34], [32, 34], [31, 34], [31, 35], [30, 35], [30, 35],
		[30, 34], [30, 34], [31, 35], [31, 35], [31, 36], [32, 36], [32, 36], [32, 36],
	]
	var river_cells: Array[Vector2i] = []
	for ty in range(3, MAP_H):
		var sp: Array = river_spans[ty]
		for tx in range(int(sp[0]), int(sp[1]) + 1):
			river_cells.append(Vector2i(tx, ty))
	river.set_cells_terrain_connect(river_cells, 2, 0)

	var rset: Dictionary = {}
	for rc in river_cells:
		rset[rc] = true
	for rc in river_cells:
		if rset.has(rc + Vector2i(0, -1)) and rset.has(rc + Vector2i(0, 1)) \
			and rset.has(rc + Vector2i(-1, 0)) and rset.has(rc + Vector2i(1, 0)):
			water_anim.set_cell(rc, SRC_WATER_ANIM, Vector2i(0, 0))

	# === 3. P0 有机非矩形中央古树广场 + 自然主次道路 ===
	var stone_cells: Array[Vector2i] = []
	# 西村口 -> 商业街巷（柔和微弯，非笔直贯通）
	for tx in range(0, 10):
		stone_cells.append(Vector2i(tx, 16))
		stone_cells.append(Vector2i(tx, 17))
	for tx in range(10, 18):
		stone_cells.append(Vector2i(tx, 16))
		stone_cells.append(Vector2i(tx, 17))
	# 有机不规则中央古树广场（围绕古树 (688,434) 形成错落多边形，绝非规则矩形！）
	var plaza_rows: Dictionary = {
		13: [20, 24],
		14: [19, 27],
		15: [18, 29],
		16: [17, 29],
		17: [18, 31],
		18: [20, 31],
		19: [22, 26],
	}
	for py in plaza_rows.keys():
		var pr: Array = plaza_rows[py]
		for px in range(int(pr[0]), int(pr[1]) + 1):
			stone_cells.append(Vector2i(px, int(py)))

	# 东岸过桥主道（跨过 tx=32..34 拱桥）
	for tx in range(35, MAP_W):
		stone_cells.append(Vector2i(tx, 17))
		stone_cells.append(Vector2i(tx, 18))

	# 杂货铺 + 医馆商业街巷连接
	for tx in [7, 8, 9]:
		stone_cells.append(Vector2i(tx, 15))
	for ty in range(11, 16):
		stone_cells.append(Vector2i(15, ty))
		stone_cells.append(Vector2i(16, ty))
	# 村长宅院青石前庭引道
	for ty in range(10, 14):
		stone_cells.append(Vector2i(26, ty))
		stone_cells.append(Vector2i(27, ty))
	# 铁匠铺工坊前坪连入主道与西南泥土路（确保铁匠铺门前完全通达）
	for ty in range(22, 25):
		stone_cells.append(Vector2i(18, ty))
		stone_cells.append(Vector2i(19, ty))
		stone_cells.append(Vector2i(20, ty))
	# 东岸阿虎民居入口引道
	for tx in [41, 42]:
		stone_cells.append(Vector2i(tx, 16))
	stone.set_cells_terrain_connect(stone_cells, 0, 0)

	# === 4. 自然泥土支路（林凡住所小院、西南农田、铁匠铺支路、水磨坊、后山古祠山道） ===
	var dirt_cells: Array[Vector2i] = []
	# 林凡住所庭院土路向东连入医馆青石支路（不再被杂货铺屋顶截断）
	for tx in range(6, 15):
		dirt_cells.append(Vector2i(tx, 10))
		dirt_cells.append(Vector2i(tx, 11))
	# 西南农田药圃主道（由商业街南下，经茅草农门直入农田）
	for ty in range(18, 25):
		dirt_cells.append(Vector2i(13, ty))
		dirt_cells.append(Vector2i(14, ty))
	for tx in range(11, 14):
		dirt_cells.append(Vector2i(tx, 23))
		dirt_cells.append(Vector2i(tx, 24))
	# 铁匠铺门前连入西南支路（打通铁匠铺进出通道）
	for tx in range(14, 19):
		dirt_cells.append(Vector2i(tx, 23))
		dirt_cells.append(Vector2i(tx, 24))
	# 水磨坊溪畔土坪
	for tx in range(28, 32):
		dirt_cells.append(Vector2i(tx, 15))
		dirt_cells.append(Vector2i(tx, 16))
	# 东岸北上后山古祠山道（绕开东岸民居西侧，沿柳岸蜿蜒连至后山石阶）
	for ty in range(12, 17):
		dirt_cells.append(Vector2i(38, ty))
		dirt_cells.append(Vector2i(39, ty))
	for tx in range(39, 43):
		dirt_cells.append(Vector2i(tx, 11))
		dirt_cells.append(Vector2i(tx, 12))
	for ty in range(9, 12):
		dirt_cells.append(Vector2i(42, ty))
		dirt_cells.append(Vector2i(43, ty))
	# 古祠高台前坪
	for tx in range(41, 45):
		dirt_cells.append(Vector2i(tx, 7))
		dirt_cells.append(Vector2i(tx, 8))
	dirt.set_cells_terrain_connect(dirt_cells, 1, 0)

	# === 5. 克制的局部地表野花/苔石与水体装饰 ===
	var land_decors: Array = [
		[Vector2i(3, 15), Vector2i(0, 1)], [Vector2i(4, 18), Vector2i(4, 2)],
		[Vector2i(11, 15), Vector2i(2, 1)], [Vector2i(12, 18), Vector2i(1, 0)],
		[Vector2i(17, 13), Vector2i(3, 1)], [Vector2i(24, 12), Vector2i(5, 2)],
		[Vector2i(27, 20), Vector2i(2, 1)], [Vector2i(22, 24), Vector2i(6, 2)],
		[Vector2i(37, 15), Vector2i(0, 1)], [Vector2i(39, 19), Vector2i(5, 0)],
		[Vector2i(45, 19), Vector2i(3, 1)], [Vector2i(46, 15), Vector2i(7, 2)],
		[Vector2i(38, 12), Vector2i(6, 2)], [Vector2i(46, 11), Vector2i(4, 1)],
	]
	for ld in land_decors:
		decor.set_cell(ld[0], SRC_DECOR_LAND, ld[1])

	var water_decors: Array = [
		[Vector2i(34, 9), Vector2i(3, 0)],   [Vector2i(33, 13), Vector2i(4, 0)],
		[Vector2i(32, 21), Vector2i(0, 0)],  [Vector2i(33, 23), Vector2i(1, 0)],
		[Vector2i(31, 24), Vector2i(7, 0)],  [Vector2i(34, 26), Vector2i(2, 0)],
		[Vector2i(32, 28), Vector2i(3, 0)],  [Vector2i(35, 29), Vector2i(8, 0)],
	]
	for wd in water_decors:
		decor.set_cell(wd[0], SRC_DECOR_WATER, wd[1])

	# === 场景层级 ===
	var ground_props := Node2D.new()
	ground_props.name = "GroundProps"
	ground_props.z_index = -4
	root_node.add_child(ground_props)

	var ysort := Node2D.new()
	ysort.name = "YSortObjects"
	ysort.y_sort_enabled = true
	root_node.add_child(ysort)

	var buildings_root := _mk_ysort(ysort, "Buildings")
	var trees_root := _mk_ysort(ysort, "Trees")
	var props_root := _mk_ysort(ysort, "Props")
	var _npcs_root := _mk_ysort(ysort, "NPCs")
	var _player_root := _mk_ysort(ysort, "Player")

	var building_scene: PackedScene = load("res://scenes/world/components/building_prop.tscn")
	var env_scene: PackedScene = load("res://scenes/world/components/env_prop.tscn")

	# === P0: 庭院碎石地表（融合杂货铺、医馆、林凡住所、中央古树根基与村长前庭） ===
	var cobbles: Array = ["court_cobble_1", "court_cobble_2", "court_cobble_3"]
	# 杂货铺前庭碎石
	for tx in range(6, 10):
		_put_tile32(ground_props, b55, cobbles[(tx * 3) % 3], tx, 15)
	# 医馆门前小院碎石
	for tx in range(14, 18):
		_put_tile32(ground_props, b55, cobbles[(tx * 5 + 1) % 3], tx, 11)
	# 中央古树根基周围有机苔藓碎石圈
	for tc in [Vector2i(20, 14), Vector2i(21, 14), Vector2i(22, 14), Vector2i(23, 14), Vector2i(20, 15), Vector2i(23, 15)]:
		_put_tile32(ground_props, b55, cobbles[(tc.x + tc.y) % 3], tc.x, tc.y)
	# 村长宅院前庭碎石
	for tx in range(25, 29):
		_put_tile32(ground_props, b55, cobbles[(tx * 7) % 3], tx, 10)

	# === P1: 西南连续翻耕农田（消除方格接缝，形成连续田垄与清晰入口） ===
	for tx in range(4, 11):
		for ty in range(21, 27):
			var fid: String = "farm_soil_h"
			if tx <= 6 and ty <= 22: fid = "farm_wheat_tile"
			elif tx <= 6 and ty >= 25: fid = "farm_cabbage_tile"
			elif tx >= 8 and ty <= 22: fid = "farm_herb_tile"
			elif tx >= 8 and ty >= 25: fid = "farm_flower_bed"
			elif tx == 7: fid = "farm_soil_v"
			_put_tile32(ground_props, b55, fid, tx, ty)

	# 底层跨溪青石拱桥 & 后山石阶（位于水面之上、YSort 之下）
	_place_env(ground_props, env_scene, b4["stone_bridge"], "StoneBridge", Vector2(1072, 594), false, Vector2.ZERO, 0)
	_place_env(ground_props, env_scene, b4["mountain_stairs"], "MountainStairs", Vector2(1372, 282), false, Vector2.ZERO, 0)

	# === P0: 连续北部山体山脉（采用 Batch-5.5A 多变体宽幅崖壁紧密衔接 + 山顶植被延至顶边 + 古祠高台） ===
	var north_walls: Array = [
		["cliff_01", Vector2(72, 116)],   ["cliff_02", Vector2(196, 112)],
		["cliff_03", Vector2(316, 118)],  ["cliff_04", Vector2(436, 114)],
		["cliff_05", Vector2(560, 118)],  ["cliff_06", Vector2(680, 112)],
		["cliff_07", Vector2(804, 118)],  ["cliff_01", Vector2(928, 114)],
		["cliff_03", Vector2(1042, 118)],
		# 瀑布东侧至后山古祠连绵高台山壁
		["cliff_05", Vector2(1240, 134)], ["cliff_02", Vector2(1372, 128)],
		["cliff_06", Vector2(1504, 132)],
		# 古祠高台前缘左右护崖（紧贴青石石阶两侧，形成真实台地高差）
		["cliff_04", Vector2(1254, 244)], ["cliff_07", Vector2(1494, 246)],
	]
	for i in range(north_walls.size()):
		var nw: Array = north_walls[i]
		if cliffs.has(nw[0]):
			_place_env(trees_root, env_scene, cliffs[nw[0]], "NorthMountain_%d" % i, nw[1], false, Vector2.ZERO)

	# 山顶向北延伸的背景松竹（消除山顶与地图顶边之间的空白草带）
	for tx_top in [48, 168, 288, 412, 536, 660, 784, 912, 1020, 1210, 1330, 1468, 1564]:
		var tid_top: String = "pine_tree" if (tx_top % 3 != 0) else "bamboo_clump"
		_place_env(trees_root, env_scene, b4[tid_top], "NorthPeakFlora_%d" % tx_top, Vector2(tx_top, 46), false, Vector2.ZERO)

	# === P0: 北崖源头双层跌水瀑布（Batch-5.5D，色相已统一至 Rev2-D 碧青） + 河岸自然岸石/荷花/芦苇 ===
	if b55.has("water_waterfall_2tier"):
		_place_env(props_root, env_scene, b55["water_waterfall_2tier"], "NorthWaterfall2Tier", Vector2(1136, 148), false, Vector2.ZERO)
	if b55.has("water_lotus_bloom"):
		_place_env(props_root, env_scene, b55["water_lotus_bloom"], "CreekLotusBloom1", Vector2(1044, 718), false, Vector2.ZERO)
		_place_env(props_root, env_scene, b55["water_lotus_bloom"], "CreekLotusBloom2", Vector2(1078, 846), false, Vector2.ZERO)
	if b55.has("water_rocks_cluster"):
		_place_env(props_root, env_scene, b55["water_rocks_cluster"], "CreekRocks1", Vector2(1118, 260), false, Vector2.ZERO)
		_place_env(props_root, env_scene, b55["water_rocks_cluster"], "CreekRocks2", Vector2(1018, 796), false, Vector2.ZERO)
	if b55.has("water_reeds_tall"):
		_place_env(props_root, env_scene, b55["water_reeds_tall"], "CreekReeds1", Vector2(984, 744), false, Vector2.ZERO)
		_place_env(props_root, env_scene, b55["water_reeds_tall"], "CreekReeds2", Vector2(1126, 780), false, Vector2.ZERO)

	# === P0: 全部 8 栋核心建筑（错落有致，入口精准接路） ===
	_place_building(buildings_root, building_scene, b5["player_house"], "PlayerHouse", Vector2(240, 312))
	_place_building(buildings_root, building_scene, b5["general_store"], "GeneralStore", Vector2(248, 496))
	_place_building(buildings_root, building_scene, b5["medical_hall"], "MedicalHall", Vector2(500, 360))
	_place_building(buildings_root, building_scene, b1["house_elder"], "ElderHouse", Vector2(848, 326))
	_place_building(buildings_root, building_scene, b5["blacksmith"], "Blacksmith", Vector2(624, 720))
	_place_building(buildings_root, building_scene, b5["watermill"], "Watermill", Vector2(958, 488), str(b4["waterwheel_wheel"]["res_path"]))
	_place_building(buildings_root, building_scene, b1["house_village"], "VillagerHouseAhu", Vector2(1344, 524))
	_place_building(buildings_root, building_scene, b1["ancient_shrine"], "AncientShrine", Vector2(1372, 204))

	# === P0: 中央古树广场核心地标 & 庭院生活设施（功能成组布置） ===
	_place_env(trees_root, env_scene, b4["ancient_tree"], "CentralAncientTree", Vector2(688, 434), true, Vector2(58, 20))
	_place_env(props_root, env_scene, b4["village_stele"], "VillageStele", Vector2(742, 466), true, Vector2(14, 6))
	_place_env(props_root, env_scene, b4["village_well"], "VillageWell", Vector2(812, 496), true, Vector2(26, 10))
	_place_env(props_root, env_scene, b4["herb_stall"], "PlazaHerbStall", Vector2(880, 480), true, Vector2(22, 8))
	_place_env(props_root, env_scene, b4["stone_table"], "PlazaStoneTable", Vector2(796, 560), true, Vector2(28, 10))
	if b55.has("court_wood_bench"):
		_place_env(props_root, env_scene, b55["court_wood_bench"], "PlazaBench", Vector2(628, 564), true, Vector2(20, 7))
	if b55.has("court_planter_pink"):
		_place_env(props_root, env_scene, b55["court_planter_pink"], "ShopPlanter", Vector2(360, 496), true, Vector2(24, 8))
		_place_env(props_root, env_scene, b55["court_planter_pink"], "ClinicPlanter", Vector2(404, 368), true, Vector2(24, 8))
	if b55.has("court_planter_yellow"):
		_place_env(props_root, env_scene, b55["court_planter_yellow"], "ElderPlanter", Vector2(736, 336), true, Vector2(24, 8))
	if b55.has("court_stone_wall"):
		_place_env(props_root, env_scene, b55["court_stone_wall"], "PlayerYardWall", Vector2(356, 334), true, Vector2(26, 7))
		_place_env(props_root, env_scene, b55["court_stone_wall"], "ShopYardWall", Vector2(126, 492), true, Vector2(26, 7))
	if b55.has("court_water_basin"):
		_place_env(props_root, env_scene, b55["court_water_basin"], "ClinicBasin", Vector2(598, 370), true, Vector2(16, 6))

	# 村口西牌坊、灯笼与建筑旁生活物件
	_place_env(props_root, env_scene, b4["village_gate"], "WestVillageGate", Vector2(96, 540), true, Vector2(30, 8))
	_place_env(props_root, env_scene, b4["stone_wall"], "WestWallN", Vector2(52, 492), true, Vector2(24, 6))
	_place_env(props_root, env_scene, b4["stone_wall"], "WestWallS", Vector2(52, 608), true, Vector2(24, 6))
	_place_env(props_root, env_scene, b4["stone_lantern"], "LanternWest", Vector2(148, 504), true, Vector2(10, 5))
	_place_env(props_root, env_scene, b4["stone_lantern"], "LanternShop", Vector2(414, 498), true, Vector2(10, 5))
	_place_env(props_root, env_scene, b4["firewood"], "FirewoodPlayer", Vector2(350, 308), true, Vector2(18, 6))
	_place_env(props_root, env_scene, b4["ceramic_jars"], "JarsPlayer", Vector2(138, 318), true, Vector2(18, 6))
	_place_env(props_root, env_scene, b4["firewood"], "FirewoodSmith", Vector2(768, 722), true, Vector2(18, 6))
	_place_env(props_root, env_scene, b4["ceramic_jars"], "JarsSmith", Vector2(490, 728), true, Vector2(18, 6))
	_place_env(props_root, env_scene, b4["stone_lantern"], "LanternBridgeW", Vector2(972, 548), true, Vector2(10, 5))
	_place_env(props_root, env_scene, b4["stone_lantern"], "LanternBridgeE", Vector2(1176, 548), true, Vector2(10, 5))
	_place_env(props_root, env_scene, b4["firewood"], "FirewoodAhu", Vector2(1460, 532), true, Vector2(18, 6))
	_place_env(props_root, env_scene, b4["ceramic_jars"], "JarsAhu", Vector2(1236, 534), true, Vector2(18, 6))
	_place_env(props_root, env_scene, b4["stone_lantern"], "LanternShrineW", Vector2(1316, 272), true, Vector2(10, 5))
	_place_env(props_root, env_scene, b4["stone_lantern"], "LanternShrineE", Vector2(1428, 272), true, Vector2(10, 5))

	# === P1: 西南农田水平木围栏 + 茅草农门（诚实不使用短斜向围栏冒充垂直围栏） ===
	for fx in [168, 256, 336]:
		if b55.has("farm_fence_h_long"):
			_place_env(props_root, env_scene, b55["farm_fence_h_long"], "FarmFenceN_%d" % fx, Vector2(fx, 664), true, Vector2(38, 6))
			_place_env(props_root, env_scene, b55["farm_fence_h_long"], "FarmFenceS_%d" % fx, Vector2(fx, 882), true, Vector2(38, 6))
	if b55.has("farm_thatched_gate"):
		_place_env(props_root, env_scene, b55["farm_thatched_gate"], "FarmThatchedGate", Vector2(376, 774), true, Vector2(24, 8))
	_place_env(props_root, env_scene, b4["scarecrow"], "FarmScarecrow", Vector2(236, 766), true, Vector2(14, 6))

	# === P1: 多尺度自然植被群落（减少大松树重复，结合 5.5B 幼树/灌木/树桩/枯木/大蕨草/苔石） ===
	var flora_b4: Array = [
		["pine_tree", Vector2(88, 198)],     ["bamboo_clump", Vector2(382, 192)],
		["pine_tree", Vector2(616, 194)],    ["bamboo_clump", Vector2(728, 194)],
		["bamboo_clump", Vector2(1020, 196)],["pine_tree", Vector2(1208, 192)],
		["bamboo_clump", Vector2(1264, 214)],["bamboo_clump", Vector2(1480, 214)],
		["peach_tree", Vector2(108, 304)],   ["peach_tree", Vector2(374, 354)],
		["peach_tree", Vector2(612, 326)],   ["peach_tree", Vector2(1038, 320)],
		["peach_tree", Vector2(1494, 494)],  ["peach_tree", Vector2(104, 632)],
		["willow_tree", Vector2(1148, 386)], ["willow_tree", Vector2(934, 656)],
		["willow_tree", Vector2(1176, 718)], ["willow_tree", Vector2(906, 872)],
		["willow_tree", Vector2(1196, 896)],
		["pine_tree", Vector2(74, 836)],     ["bamboo_clump", Vector2(1496, 668)],
		["pine_tree", Vector2(1446, 848)],   ["bamboo_clump", Vector2(1348, 932)],
	]
	for i in range(flora_b4.size()):
		var fl: Array = flora_b4[i]
		_place_env(trees_root, env_scene, b4[fl[0]], "FloraB4_%d" % i, fl[1], true, Vector2(32, 12))

	var flora_55: Array = [
		["flora_young_tree", Vector2(468, 926)],   ["flora_young_tree", Vector2(752, 930)],
		["flora_young_tree", Vector2(1284, 824)],  ["flora_young_tree", Vector2(496, 198)],
		["flora_shrub_pink", Vector2(422, 560)],   ["flora_shrub_white", Vector2(1258, 624)],
		["flora_shrub_pink", Vector2(130, 742)],   ["flora_shrub_white", Vector2(710, 624)],
		["flora_stump", Vector2(452, 858)],        ["flora_fallen_log", Vector2(1280, 916)],
		["flora_fern_large", Vector2(198, 178)],   ["flora_fern_large", Vector2(544, 184)],
		["flora_fern_large", Vector2(1214, 294)],  ["flora_moss_rocks", Vector2(304, 176)],
		["flora_moss_rocks", Vector2(944, 182)],   ["flora_moss_rocks", Vector2(822, 878)],
	]
	for i in range(flora_55.size()):
		var fl: Array = flora_55[i]
		if b55.has(fl[0]):
			_place_env(trees_root, env_scene, b55[fl[0]], "Flora55_%d" % i, fl[1], true, Vector2(18, 7))

	for extra_name in ["Foreground", "Interactables", "Portals", "Lighting", "AmbientEffects"]:
		var n := Node2D.new()
		n.name = extra_name
		root_node.add_child(n)

	_set_owner_recursive(root_node, root_node)

	var packed := PackedScene.new()
	var pack_err: int = packed.pack(root_node)
	var save_err: int = ResourceSaver.save(packed, SCENE_OUT)
	print("[BUILD_REV2] Packed qingshi_village.tscn pack_err=", pack_err, " save_err=", save_err, " total_nodes=", _count_nodes(root_node))
	root_node.free()
	quit(0 if (pack_err == OK and save_err == OK) else 1)


func _mk_layer(parent: Node, n: String, ts: TileSet, z: int) -> TileMapLayer:
	var l := TileMapLayer.new()
	l.name = n
	l.tile_set = ts
	l.z_index = z
	parent.add_child(l)
	return l


func _mk_ysort(parent: Node, n: String) -> Node2D:
	var d := Node2D.new()
	d.name = n
	d.y_sort_enabled = true
	parent.add_child(d)
	return d


func _put_tile32(parent: Node, meta: Dictionary, id: String, tx: int, ty: int) -> void:
	if not meta.has(id): return
	var sp := Sprite2D.new()
	sp.name = "T32_%s_%d_%d" % [id, tx, ty]
	sp.texture = load(str(meta[id]["res_path"]))
	sp.centered = false
	sp.position = Vector2(tx * TILE_SIZE, ty * TILE_SIZE)
	parent.add_child(sp)


func _place_building(parent: Node, scene: PackedScene, info: Dictionary, node_name: String, pos: Vector2, wheel_tex: String = "") -> void:
	var inst := scene.instantiate() as BuildingProp
	inst.name = node_name
	inst.position = pos
	inst.building_id = node_name
	inst.display_name = str(info.get("name", node_name))
	inst.texture_path = str(info["res_path"])
	var off: Array = info["sprite_offset_uncentered"]
	inst.sprite_offset = Vector2(float(off[0]), float(off[1]))
	var cr: Array = info["collision_rect"]
	inst.collision_rect = Rect2(float(cr[0]), float(cr[1]), float(cr[2]), float(cr[3]))
	inst.light_points = info.get("light_points", [])
	if info.has("water_chute_layer"):
		inst.water_chute_path = str(info["water_chute_layer"])
	if wheel_tex != "":
		inst.wheel_texture_path = wheel_tex
		var woff: Array = info.get("wheel_mount_offset", [108, -28])
		inst.wheel_mount_offset = Vector2(float(woff[0]), float(woff[1]))
	parent.add_child(inst)


func _place_env(parent: Node, scene: PackedScene, info: Dictionary, node_name: String, pos: Vector2, shadow: bool, sh_rad: Vector2, ground_z: int = 0) -> void:
	var inst := scene.instantiate() as EnvProp
	inst.name = node_name
	inst.position = pos
	inst.prop_id = node_name
	inst.texture_path = str(info["res_path"])
	var off: Array = info["sprite_offset_uncentered"]
	inst.sprite_offset = Vector2(float(off[0]), float(off[1]))
	var cr: Array = info.get("collision_rect", [])
	if cr.size() == 4:
		inst.collision_rect = Rect2(float(cr[0]), float(cr[1]), float(cr[2]), float(cr[3]))
	inst.cast_shadow = shadow
	inst.shadow_radius = sh_rad
	inst.ground_z_override = ground_z
	parent.add_child(inst)


func _count_nodes(n: Node) -> int:
	var c: int = 1
	for ch in n.get_children():
		c += _count_nodes(ch)
	return c
