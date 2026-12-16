extends SceneTree
## 阶段 C1~C3 正式青石村样板地图构建工具（确定性随机种子 20261217）
## 在 Godot 4.3 headless 下一次性生成并序列化保存：
##  1. res://assets/tilesets/qingshi_stage_c/qingshi_rev2_tileset.tres（完整 47-Blob Terrain + 4FPS 水面动画 + 物理碰撞）
##  2. res://scenes/world/maps/qingshi_village.tscn（可直接用 Godot 编辑器打开/编辑的 50x32 正式地图场景）

const TILE_SIZE: int = 32
const MAP_W: int = 50
const MAP_H: int = 32
const MAP_SEED: int = 20261217

const TERRAIN_META_PATH: String = "res://assets/tilesets/qingshi_stage_c/qingshi_terrain_meta.json"
const B1_META_PATH: String = "res://assets/art_test/qingshi_batch1/batch1_meta.json"
const B4_META_PATH: String = "res://assets/art_test/environment_batch4/batch4_meta.json"
const B5_META_PATH: String = "res://assets/art_test/buildings_batch5/batch5_meta.json"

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
	print("[BUILD_C] Saved TileSet -> ", TILESET_OUT, " err=", err)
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

	var rng := RandomNumberGenerator.new()
	rng.seed = MAP_SEED

	var root_node := Node2D.new()
	root_node.name = "QingshiVillage"
	root_node.set_script(load("res://scripts/world/qingshi_village_map.gd"))

	# === C1/C2: 6 个标准 TileMapLayer ===
	var ground := _mk_layer(root_node, "Ground", ts, -10)
	var dirt := _mk_layer(root_node, "DirtPathTerrain", ts, -9)
	var stone := _mk_layer(root_node, "StoneRoadTerrain", ts, -8)
	var river := _mk_layer(root_node, "RiverBankTerrain", ts, -7)
	var water_anim := _mk_layer(root_node, "WaterAnimCenter", ts, -6)
	var decor := _mk_layer(root_node, "GroundDecoration", ts, -5)

	# 1. 全图低饱和自然草地基底（确定性种子 + 均衡明度变体，零明显格纹）
	var grass_pool: Array = [
		Vector2i(0, 0), Vector2i(0, 0), Vector2i(0, 0), Vector2i(1, 0),
		Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 0), Vector2i(3, 0),
		Vector2i(0, 1), Vector2i(0, 2),
	]
	for ty in range(MAP_H):
		for tx in range(MAP_W):
			ground.set_cell(Vector2i(tx, ty), SRC_GRASS, grass_pool[rng.randi() % grass_pool.size()])

	# 2. 蜿蜒穿村灵溪（自北向南，桥址 tx=32..34 精准收窄为 3 格 = 96px 匹配 164px 石拱桥）
	var river_cells: Array[Vector2i] = []
	for ty in range(3, MAP_H):
		var x0: int = 33
		var x1: int = 36
		if ty <= 6:
			x0 = 33; x1 = 36
		elif ty <= 11:
			x0 = 33; x1 = 35
		elif ty <= 15:
			x0 = 32; x1 = 35
		elif ty <= 19:
			# 桥址段：3 格宽（x=32,33,34），确保 164px 青石拱桥稳跨东西两岸
			x0 = 32; x1 = 34
		elif ty <= 24:
			# 桥南自然展开为 5 格荷花溪湾
			x0 = 30; x1 = 34
		else:
			x0 = 31; x1 = 35
		for tx in range(x0, x1 + 1):
			river_cells.append(Vector2i(tx, ty))
	river.set_cells_terrain_connect(river_cells, 2, 0)

	# 河流内部纯水格铺设 4FPS 独立动态水面
	var rset: Dictionary = {}
	for rc in river_cells:
		rset[rc] = true
	for rc in river_cells:
		if rset.has(rc + Vector2i(0, -1)) and rset.has(rc + Vector2i(0, 1)) \
			and rset.has(rc + Vector2i(-1, 0)) and rset.has(rc + Vector2i(1, 0)):
			water_anim.set_cell(rc, SRC_WATER_ANIM, Vector2i(0, 0))

	# 3. 青石板主道路、中央古树广场与各核心建筑青石引道
	var stone_cells: Array[Vector2i] = []
	# 西村口 -> 商业街巷 -> 中央广场 -> 石桥西头
	for tx in range(0, 32):
		stone_cells.append(Vector2i(tx, 16))
		stone_cells.append(Vector2i(tx, 17))
	# 中央古树广场有机扩宽（tx=18..29, ty=14..18）
	for tx in range(18, 30):
		for ty in range(14, 19):
			stone_cells.append(Vector2i(tx, ty))
	# 桥头西段与东段主道（跨越 tx=32..34 桥身）
	for tx in range(29, 32):
		stone_cells.append(Vector2i(tx, 18))
	for tx in range(35, MAP_W):
		stone_cells.append(Vector2i(tx, 17))
		stone_cells.append(Vector2i(tx, 18))
	# 杂货铺入口引道 (244, 496) -> tx=7..8, ty=15
	for tx in [7, 8]:
		stone_cells.append(Vector2i(tx, 15))
	# 医馆入口青石支路 (500, 368) -> tx=15..16, ty=11..15
	for ty in range(11, 16):
		stone_cells.append(Vector2i(15, ty))
		stone_cells.append(Vector2i(16, ty))
	# 村长宅院入口青石引道 (848, 326) -> tx=26..27, ty=10..14
	for ty in range(10, 15):
		stone_cells.append(Vector2i(26, ty))
		stone_cells.append(Vector2i(27, ty))
	# 铁匠铺北侧青石工坊连接道 (624, 720) -> tx=18..20, ty=18..23
	for ty in range(18, 24):
		stone_cells.append(Vector2i(18, ty))
		stone_cells.append(Vector2i(19, ty))
		stone_cells.append(Vector2i(20, ty))
	# 东岸阿虎民居入口引道 (1344, 524) -> tx=41..42, ty=16
	for tx in [41, 42]:
		stone_cells.append(Vector2i(tx, 16))
	stone.set_cells_terrain_connect(stone_cells, 0, 0)

	# 4. 自然弯曲泥土小径（林凡住所、西南农田、水磨坊、后山古祠山道）
	var dirt_cells: Array[Vector2i] = []
	# 林凡住所泥土小径 (240, 312) -> 连至主街
	for ty in range(10, 16):
		dirt_cells.append(Vector2i(7, ty))
		dirt_cells.append(Vector2i(8, ty))
	for tx in range(8, 12):
		dirt_cells.append(Vector2i(tx, 12))
	# 西南农田药圃小径（由主街南下入田）
	for ty in range(18, 26):
		dirt_cells.append(Vector2i(14, ty))
		dirt_cells.append(Vector2i(15, ty))
	for tx in range(8, 15):
		dirt_cells.append(Vector2i(tx, 24))
	# 水磨坊引道
	for tx in range(29, 32):
		dirt_cells.append(Vector2i(tx, 15))
	# 东岸北上后山古祠山道（从东路 tx=41..42 北上连至石阶脚）
	for ty in range(9, 17):
		dirt_cells.append(Vector2i(41, ty))
		dirt_cells.append(Vector2i(42, ty))
	# 古祠前小土坪
	for tx in range(40, 44):
		dirt_cells.append(Vector2i(tx, 7))
		dirt_cells.append(Vector2i(tx, 8))
	dirt.set_cells_terrain_connect(dirt_cells, 1, 0)

	# 5. 克制、局部聚集的地表花草苔石与溪流荷花/河石/瀑布装饰
	var land_decors: Array = [
		[Vector2i(4, 15), Vector2i(0, 1)], [Vector2i(5, 18), Vector2i(4, 2)],
		[Vector2i(11, 15), Vector2i(2, 1)], [Vector2i(12, 18), Vector2i(1, 0)],
		[Vector2i(17, 13), Vector2i(3, 1)], [Vector2i(22, 12), Vector2i(5, 2)],
		[Vector2i(25, 19), Vector2i(6, 0)], [Vector2i(28, 20), Vector2i(2, 1)],
		[Vector2i(21, 24), Vector2i(6, 2)], [Vector2i(26, 24), Vector2i(4, 1)],
		[Vector2i(37, 15), Vector2i(0, 1)], [Vector2i(39, 19), Vector2i(5, 0)],
		[Vector2i(44, 19), Vector2i(3, 1)], [Vector2i(46, 15), Vector2i(7, 2)],
		[Vector2i(38, 11), Vector2i(6, 2)], [Vector2i(45, 11), Vector2i(4, 1)],
		[Vector2i(10, 9), Vector2i(2, 0)],  [Vector2i(19, 9), Vector2i(5, 2)],
	]
	for ld in land_decors:
		decor.set_cell(ld[0], SRC_DECOR_LAND, ld[1])

	var water_decors: Array = [
		[Vector2i(35, 3), Vector2i(11, 0)],  # 北崖源头瀑布
		[Vector2i(34, 7), Vector2i(3, 0)],   # 上游河石
		[Vector2i(33, 12), Vector2i(4, 0)],  # 溪石
		[Vector2i(32, 21), Vector2i(0, 0)],  # 荷花莲叶
		[Vector2i(33, 23), Vector2i(1, 0)],  # 粉荷丛
		[Vector2i(31, 24), Vector2i(7, 0)],  # 溪岸芦苇
		[Vector2i(34, 26), Vector2i(2, 0)],  # 莲叶
		[Vector2i(32, 28), Vector2i(3, 0)],  # 下游河石
		[Vector2i(35, 29), Vector2i(8, 0)],  # 东岸水草
	]
	for wd in water_decors:
		decor.set_cell(wd[0], SRC_DECOR_WATER, wd[1])

	# === C1/C3: 场景层级与 YSortObjects ===
	var ground_props := Node2D.new()
	ground_props.name = "GroundProps"
	ground_props.z_index = -4
	root_node.add_child(ground_props)

	var ysort := Node2D.new()
	ysort.name = "YSortObjects"
	ysort.y_sort_enabled = true
	root_node.add_child(ysort)

	var buildings_root := Node2D.new()
	buildings_root.name = "Buildings"
	buildings_root.y_sort_enabled = true
	ysort.add_child(buildings_root)

	var trees_root := Node2D.new()
	trees_root.name = "Trees"
	trees_root.y_sort_enabled = true
	ysort.add_child(trees_root)

	var props_root := Node2D.new()
	props_root.name = "Props"
	props_root.y_sort_enabled = true
	ysort.add_child(props_root)

	var npcs_root := Node2D.new()
	npcs_root.name = "NPCs"
	npcs_root.y_sort_enabled = true
	ysort.add_child(npcs_root)

	var player_root := Node2D.new()
	player_root.name = "Player"
	player_root.y_sort_enabled = true
	ysort.add_child(player_root)

	var building_scene: PackedScene = load("res://scenes/world/components/building_prop.tscn")
	var env_scene: PackedScene = load("res://scenes/world/components/env_prop.tscn")

	# === C3: 摆放全部 8 栋已验收核心建筑（错落庭院布局，入口精准接路） ===
	# 1. 林凡住所 (Batch-5)
	_place_building(buildings_root, building_scene, b5["player_house"], "PlayerHouse", Vector2(240, 312))
	# 2. 杂货铺 (Batch-5)
	_place_building(buildings_root, building_scene, b5["general_store"], "GeneralStore", Vector2(244, 496))
	# 3. 医馆 (Batch-5)
	_place_building(buildings_root, building_scene, b5["medical_hall"], "MedicalHall", Vector2(500, 368))
	# 4. 村长宅院 (Batch-1)
	_place_building(buildings_root, building_scene, b1["house_elder"], "ElderHouse", Vector2(848, 326))
	# 5. 铁匠铺 (Batch-5, 环境建筑预留)
	_place_building(buildings_root, building_scene, b5["blacksmith"], "Blacksmith", Vector2(624, 720))
	# 6. 水磨坊 + Batch-4 Rev2 独立旋转水车 + 独立流水层 (Batch-5)
	_place_building(buildings_root, building_scene, b5["watermill"], "Watermill", Vector2(960, 488), str(b4["waterwheel_wheel"]["res_path"]))
	# 7. 东岸普通民居·猎户阿虎家 (Batch-1)
	_place_building(buildings_root, building_scene, b1["house_village"], "VillagerHouseAhu", Vector2(1344, 524))
	# 8. 后山古祠 (Batch-1)
	_place_building(buildings_root, building_scene, b1["ancient_shrine"], "AncientShrine", Vector2(1344, 212))

	# === C2/C3: 底层农田、山道石阶与跨溪青石拱桥（ground_z=0 继承 GroundProps 的 z=-4，稳居水面 -6 之上、YSort 0 之下） ===
	_place_env(ground_props, env_scene, b4["stone_bridge"], "StoneBridge", Vector2(1072, 594), false, Vector2.ZERO, 0)
	_place_env(ground_props, env_scene, b4["mountain_stairs"], "MountainStairs", Vector2(1344, 282), false, Vector2.ZERO, 0)
	# 西南农田菜畦与麦田
	_place_env(ground_props, env_scene, b4["farmland_wheat"],   "FarmWheat1",   Vector2(180, 720), false, Vector2.ZERO, 0)
	_place_env(ground_props, env_scene, b4["farmland_wheat"],   "FarmWheat2",   Vector2(256, 720), false, Vector2.ZERO, 0)
	_place_env(ground_props, env_scene, b4["farmland_cabbage"], "FarmCabbage1", Vector2(194, 792), false, Vector2.ZERO, 0)
	_place_env(ground_props, env_scene, b4["farmland_cabbage"], "FarmCabbage2", Vector2(310, 792), false, Vector2.ZERO, 0)
	_place_env(ground_props, env_scene, b4["farmland_wheat"],   "FarmWheat3",   Vector2(204, 862), false, Vector2.ZERO, 0)
	_place_env(ground_props, env_scene, b4["farmland_cabbage"], "FarmCabbage3", Vector2(320, 862), false, Vector2.ZERO, 0)

	# === C2: 连续北部山崖自然边界（tx=0..49，古祠两侧形成明显高差台地） ===
	var cliff_placements: Array = [
		["cliff_large", Vector2(64, 128)],   ["cliff_large", Vector2(174, 124)],
		["cliff_mid",   Vector2(262, 126)],  ["cliff_large", Vector2(352, 124)],
		["cliff_large", Vector2(464, 126)],  ["cliff_rock_spire", Vector2(560, 128)],
		["cliff_large", Vector2(656, 122)],  ["cliff_large", Vector2(768, 124)],
		["cliff_mid",   Vector2(864, 122)],  ["cliff_large", Vector2(960, 126)],
		["cliff_rock_spire", Vector2(1050, 124)],
		# 瀑布东侧至后山古祠连续岩壁高台
		["cliff_large", Vector2(1210, 148)], ["cliff_mid", Vector2(1254, 212)],
		["cliff_rock_spire", Vector2(1438, 212)], ["cliff_large", Vector2(1506, 152)],
		["cliff_large", Vector2(1564, 216)],
	]
	for idx in range(cliff_placements.size()):
		var cp: Array = cliff_placements[idx]
		_place_env(trees_root, env_scene, b4[cp[0]], "NorthCliff_%d" % idx, cp[1], false, Vector2.ZERO)

	# === C3: 中央古树广场核心地标与建筑周边生活道具（按功能集中布置） ===
	_place_env(trees_root, env_scene, b4["ancient_tree"], "CentralAncientTree", Vector2(688, 434), true, Vector2(58, 20))
	_place_env(props_root, env_scene, b4["village_stele"], "VillageStele", Vector2(742, 466), true, Vector2(14, 6))
	_place_env(props_root, env_scene, b4["village_well"], "VillageWell", Vector2(812, 496), true, Vector2(26, 10))
	_place_env(props_root, env_scene, b4["herb_stall"], "PlazaHerbStall", Vector2(880, 480), true, Vector2(22, 8))
	_place_env(props_root, env_scene, b4["stone_table"], "PlazaStoneTable", Vector2(810, 566), true, Vector2(28, 10))

	# 村口西牌坊/院门与石墙、灯笼
	_place_env(props_root, env_scene, b4["village_gate"], "WestVillageGate", Vector2(96, 540), true, Vector2(30, 8))
	_place_env(props_root, env_scene, b4["stone_wall"], "WestWallN", Vector2(52, 492), true, Vector2(24, 6))
	_place_env(props_root, env_scene, b4["stone_wall"], "WestWallS", Vector2(52, 608), true, Vector2(24, 6))
	_place_env(props_root, env_scene, b4["stone_lantern"], "LanternWest", Vector2(148, 504), true, Vector2(10, 5))

	# 商业街与建筑旁生活杂物
	_place_env(props_root, env_scene, b4["stone_lantern"], "LanternShop", Vector2(376, 498), true, Vector2(10, 5))
	_place_env(props_root, env_scene, b4["ceramic_jars"], "JarsShop", Vector2(146, 504), true, Vector2(20, 7))
	_place_env(props_root, env_scene, b4["firewood"], "FirewoodPlayer", Vector2(354, 314), true, Vector2(18, 6))
	_place_env(props_root, env_scene, b4["ceramic_jars"], "JarsPlayer", Vector2(138, 318), true, Vector2(18, 6))
	_place_env(props_root, env_scene, b4["firewood"], "FirewoodSmith", Vector2(768, 722), true, Vector2(18, 6))
	_place_env(props_root, env_scene, b4["ceramic_jars"], "JarsSmith", Vector2(490, 728), true, Vector2(18, 6))
	_place_env(props_root, env_scene, b4["stone_lantern"], "LanternBridgeW", Vector2(972, 548), true, Vector2(10, 5))
	_place_env(props_root, env_scene, b4["stone_lantern"], "LanternBridgeE", Vector2(1176, 548), true, Vector2(10, 5))
	_place_env(props_root, env_scene, b4["firewood"], "FirewoodAhu", Vector2(1460, 532), true, Vector2(18, 6))
	_place_env(props_root, env_scene, b4["ceramic_jars"], "JarsAhu", Vector2(1236, 534), true, Vector2(18, 6))
	_place_env(props_root, env_scene, b4["stone_lantern"], "LanternShrineW", Vector2(1288, 272), true, Vector2(10, 5))
	_place_env(props_root, env_scene, b4["stone_lantern"], "LanternShrineE", Vector2(1400, 272), true, Vector2(10, 5))

	# 西南农田完整木围栏与稻草人（留出东侧 tx=14 农田入口）
	for fx in [156, 224, 292, 360]:
		_place_env(props_root, env_scene, b4["fence_wood"], "FarmFenceN_%d" % fx, Vector2(fx, 668), true, Vector2(24, 6))
		_place_env(props_root, env_scene, b4["fence_wood"], "FarmFenceS_%d" % fx, Vector2(fx, 924), true, Vector2(24, 6))
	_place_env(props_root, env_scene, b4["scarecrow"], "FarmScarecrow", Vector2(268, 774), true, Vector2(14, 6))

	# === C3: 自然群落式植被（前景/中景/背景层次） ===
	var flora: Array = [
		# 北部山脚松林与翠竹群落
		["pine_tree", Vector2(96, 206)],     ["pine_tree", Vector2(364, 196)],
		["pine_tree", Vector2(616, 198)],    ["bamboo_clump", Vector2(732, 198)],
		["bamboo_clump", Vector2(1024, 204)],["pine_tree", Vector2(1152, 220)],
		# 后山古祠两侧翠竹与苍松
		["bamboo_clump", Vector2(1234, 232)],["bamboo_clump", Vector2(1456, 232)],
		["pine_tree", Vector2(1214, 162)],   ["pine_tree", Vector2(1476, 166)],
		# 民居与商业街盛开桃树点缀
		["peach_tree", Vector2(112, 308)],   ["peach_tree", Vector2(376, 356)],
		["peach_tree", Vector2(616, 326)],   ["peach_tree", Vector2(1038, 320)],
		["peach_tree", Vector2(1494, 494)],  ["peach_tree", Vector2(108, 636)],
		# 溪畔垂柳群落
		["willow_tree", Vector2(1148, 386)], ["willow_tree", Vector2(934, 656)],
		["willow_tree", Vector2(1180, 720)], ["willow_tree", Vector2(920, 868)],
		["willow_tree", Vector2(1196, 896)],
		# 南部与东西外围自然树篱边界
		["pine_tree", Vector2(80, 812)],     ["pine_tree", Vector2(88, 956)],
		["pine_tree", Vector2(468, 944)],    ["pine_tree", Vector2(746, 948)],
		["pine_tree", Vector2(1320, 840)],   ["pine_tree", Vector2(1480, 780)],
		["bamboo_clump", Vector2(1510, 668)],["bamboo_clump", Vector2(1420, 932)],
		# 少量粉花灌木点缀院落转角
		["shrub_pink", Vector2(420, 560)],   ["shrub_pink", Vector2(692, 610)],
		["shrub_pink", Vector2(1260, 624)],  ["shrub_pink", Vector2(384, 710)],
	]
	for i in range(flora.size()):
		var fl: Array = flora[i]
		var fid: String = str(fl[0])
		var sh := Vector2(34, 12) if fid != "shrub_pink" else Vector2(18, 7)
		_place_env(trees_root, env_scene, b4[fid], "Flora_%s_%d" % [fid, i], fl[1], true, sh)

	# 预留空白标准层级（供阶段 C4~C6 接入）
	for extra_name in ["Foreground", "Interactables", "Portals", "Lighting", "AmbientEffects"]:
		var n := Node2D.new()
		n.name = extra_name
		root_node.add_child(n)

	# 设置所有节点的 owner 以便 PackedScene 完整序列化为可编辑 .tscn
	_set_owner_recursive(root_node, root_node)

	var packed := PackedScene.new()
	var pack_err: int = packed.pack(root_node)
	var save_err: int = ResourceSaver.save(packed, SCENE_OUT)
	print("[BUILD_C] Packed qingshi_village.tscn pack_err=", pack_err, " save_err=", save_err, " total_nodes=", _count_nodes(root_node))
	root_node.free()
	quit(0 if (pack_err == OK and save_err == OK) else 1)


func _mk_layer(parent: Node, n: String, ts: TileSet, z: int) -> TileMapLayer:
	var l := TileMapLayer.new()
	l.name = n
	l.tile_set = ts
	l.z_index = z
	parent.add_child(l)
	return l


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
