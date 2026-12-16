extends Node2D
## Batch-5.5A~E 专项拼接与融合验证场景（独立测试，不修改正式青石村地图与任何业务逻辑）
## 输出 4 张 1280x720 (2.0x) 专项拼接验证截图：
##  1. Batch-5.5A 连续山体、高台、石阶与山脚草地过渡
##  2. Batch-5.5C 连续翻耕农田、农作物与四向闭合木围栏+茅草农门
##  3. Batch-5.5D 自然弯曲河岸、双层跌水瀑布、荷花与芦苇
##  4. Batch-5.5E 庭院石板、转弯角、花坛木凳 + Batch-5.5B 自然植被群落

const TILE_SIZE: int = 32
const MAP_W: int = 44
const MAP_H: int = 30
const TILESET_PATH: String = "res://assets/tilesets/qingshi_stage_c/qingshi_rev2_tileset.tres"
const B2_META: String = "res://assets/art_test/protagonist_batch2/protagonist_batch2_meta.json"
const B5_META: String = "res://assets/art_test/buildings_batch5/batch5_meta.json"
const B55_CLIFF_META: String = "res://assets/art_test/batch5_5/batch5_5_meta.json"
const B55_BE_META: String = "res://assets/art_test/batch5_5/batch5_5be_meta.json"
const SHOT_DIR: String = "res://docs/screenshots/art_test_batch5_5"

var ysort: Node2D
var ground_props: Node2D
var player: CharacterBody2D
var player_sprite: Sprite2D
var camera: Camera2D
var info_label: Label

var cliffs_meta: Dictionary = {}
var be_meta: Dictionary = {}
var b5_meta: Dictionary = {}


func _ready() -> void:
	cliffs_meta = _load_json(B55_CLIFF_META).get("categories", {}).get("cliffs", {})
	be_meta = _load_json(B55_BE_META).get("items", {})
	b5_meta = _load_json(B5_META).get("buildings", {})

	var ts: TileSet = load(TILESET_PATH)
	var ground := TileMapLayer.new()
	ground.tile_set = ts
	ground.z_index = -10
	add_child(ground)

	var water_layer := TileMapLayer.new()
	water_layer.tile_set = ts
	water_layer.z_index = -7
	add_child(water_layer)

	var water_anim := TileMapLayer.new()
	water_anim.tile_set = ts
	water_anim.z_index = -6
	add_child(water_anim)

	var rng := RandomNumberGenerator.new()
	rng.seed = 55001
	var gpool: Array = [Vector2i(0, 0), Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]
	for ty in range(MAP_H):
		for tx in range(MAP_W):
			ground.set_cell(Vector2i(tx, ty), 0, gpool[rng.randi() % gpool.size()])

	# 区域 3（左下 tx: 2..19, ty: 18..27）：自然水池基底供 Batch-5.5D 河岸与瀑布拼接
	var r_cells: Array[Vector2i] = []
	for tx in range(4, 17):
		for ty in range(20, 26):
			r_cells.append(Vector2i(tx, ty))
	water_layer.set_cells_terrain_connect(r_cells, 2, 0)
	for tx in range(5, 16):
		for ty in range(21, 25):
			water_anim.set_cell(Vector2i(tx, ty), 4, Vector2i(0, 0))

	ground_props = Node2D.new()
	ground_props.z_index = -4
	add_child(ground_props)

	ysort = Node2D.new()
	ysort.y_sort_enabled = true
	add_child(ysort)

	_build_zone_1_cliffs()
	_build_zone_2_farmland()
	_build_zone_3_water()
	_build_zone_4_courtyard_flora()
	_spawn_player()
	_build_hud()

	if "--capture-55" in OS.get_cmdline_user_args():
		call_deferred("_run_capture")


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return {}
	var d: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return d if d is Dictionary else {}


func _put(parent: Node, info: Dictionary, pos: Vector2) -> void:
	if info.is_empty(): return
	var sp := Sprite2D.new()
	sp.texture = load(str(info["res_path"]))
	sp.centered = false
	var off: Array = info["sprite_offset_uncentered"]
	sp.offset = Vector2(float(off[0]), float(off[1]))
	sp.position = pos
	parent.add_child(sp)


func _put_tile32(id: String, tx: int, ty: int) -> void:
	if not be_meta.has(id): return
	var sp := Sprite2D.new()
	sp.texture = load(str(be_meta[id]["res_path"]))
	sp.centered = false
	sp.position = Vector2(tx * TILE_SIZE, ty * TILE_SIZE)
	ground_props.add_child(sp)


func _build_zone_1_cliffs() -> void:
	# 区域 1（左上 tx: 1..20, ty: 1..12）：Batch-5.5A 连续山体 + 高台 + 山脚过渡 + 石阶
	var wall_ids: Array = ["cliff_01", "cliff_02", "cliff_03", "cliff_04", "cliff_05", "cliff_06"]
	var wx: float = 96.0
	for wid in wall_ids:
		if cliffs_meta.has(wid):
			_put(ysort, cliffs_meta[wid], Vector2(wx, 180))
			wx += float(cliffs_meta[wid]["target_size"][0]) - 22.0
	# 第二排山脚草地过渡与高台衔接
	for pair in [["cliff_19", Vector2(180, 256)], ["cliff_20", Vector2(288, 256)], ["cliff_21", Vector2(400, 256)], ["cliff_36", Vector2(308, 296)]]:
		if cliffs_meta.has(pair[0]):
			_put(ysort, cliffs_meta[pair[0]], pair[1])


func _build_zone_2_farmland() -> void:
	# 区域 2（右上 tx: 23..42, ty: 2..12）：连续翻耕田垄 + 农作物 + 四向闭合围栏 + 茅草农门
	for tx in range(26, 36):
		for ty in range(5, 10):
			var tid: String = "farm_soil_h"
			if tx <= 28 and ty <= 6: tid = "farm_wheat_tile"
			elif tx <= 28 and ty >= 8: tid = "farm_cabbage_tile"
			elif tx >= 30 and tx <= 32 and ty <= 6: tid = "farm_herb_tile"
			elif tx >= 30 and tx <= 32 and ty >= 8: tid = "farm_flower_bed"
			elif tx >= 34: tid = "farm_soil_v"
			_put_tile32(tid, tx, ty)

	# 顶部与底部水平闭合木围栏
	for fx in [864, 956, 1048, 1126]:
		_put(ysort, be_meta.get("farm_fence_h_long", {}), Vector2(fx, 152))
	for fx in [864, 956, 1110]:
		_put(ysort, be_meta.get("farm_fence_h_long", {}), Vector2(fx, 336))
	# 左右两侧垂直木围栏闭合
	for fy in [196, 240, 284, 326]:
		_put(ysort, be_meta.get("farm_fence_v_seg", {}), Vector2(818, fy))
		_put(ysort, be_meta.get("farm_fence_v_seg", {}), Vector2(1172, fy))
	# 茅草农门入口（位于底部围栏缺口）
	_put(ysort, be_meta.get("farm_thatched_gate", {}), Vector2(1038, 338))


func _build_zone_3_water() -> void:
	# 区域 3（左下）：双层跌水瀑布 + 高瀑 + 弯曲河岸 + 荷花 + 芦苇 + 河石
	_put(ysort, be_meta.get("water_waterfall_2tier", {}), Vector2(336, 686))
	_put(ysort, be_meta.get("water_waterfall_tall", {}),  Vector2(216, 668))
	_put(ysort, be_meta.get("water_bank_convex", {}),     Vector2(452, 668))
	_put(ysort, be_meta.get("water_lotus_bloom", {}),     Vector2(308, 764))
	_put(ysort, be_meta.get("water_rocks_cluster", {}),   Vector2(416, 756))
	_put(ysort, be_meta.get("water_reeds_tall", {}),      Vector2(174, 774))
	_put(ysort, be_meta.get("water_reeds_tall", {}),      Vector2(496, 742))


func _build_zone_4_courtyard_flora() -> void:
	# 区域 4（右下 tx: 23..42, ty: 17..28）：庭院碎石地 + 转弯角 + 庭院石墙 + 花坛木凳 + 杂货铺 + 5.5B 植被
	var c_tiles: Array = ["court_cobble_1", "court_cobble_2", "court_cobble_3"]
	for tx in range(27, 37):
		for ty in range(21, 25):
			_put_tile32(c_tiles[(tx + ty * 3) % 3], tx, ty)
	for tx in range(26, 38):
		_put_tile32("court_grass_dirt_1", tx, 25)
	_put(ground_props, be_meta.get("court_curve_corner", {}), Vector2(842, 738))
	_put(ground_props, be_meta.get("court_stone_steps", {}),  Vector2(984, 796))

	# 摆放杂货铺验证庭院地基融合
	if b5_meta.has("general_store"):
		_put(ysort, b5_meta["general_store"], Vector2(996, 696))

	# 庭院石墙、花坛、水盆、木凳
	_put(ysort, be_meta.get("court_stone_wall", {}),     Vector2(876, 688))
	_put(ysort, be_meta.get("court_stone_wall", {}),     Vector2(1130, 688))
	_put(ysort, be_meta.get("court_planter_pink", {}),   Vector2(910, 752))
	_put(ysort, be_meta.get("court_planter_yellow", {}), Vector2(1090, 752))
	_put(ysort, be_meta.get("court_water_basin", {}),    Vector2(1148, 720))
	_put(ysort, be_meta.get("court_wood_bench", {}),     Vector2(1060, 798))

	# Batch-5.5B 自然植被群落（幼树、花灌木、树桩、苔藓枯木、大蕨草、苔石）
	_put(ysort, be_meta.get("flora_young_tree", {}),  Vector2(822, 680))
	_put(ysort, be_meta.get("flora_shrub_pink", {}),  Vector2(832, 770))
	_put(ysort, be_meta.get("flora_shrub_white", {}), Vector2(1176, 766))
	_put(ysort, be_meta.get("flora_stump", {}),       Vector2(860, 822))
	_put(ysort, be_meta.get("flora_fallen_log", {}),  Vector2(1152, 828))
	_put(ysort, be_meta.get("flora_fern_large", {}),  Vector2(928, 824))
	_put(ysort, be_meta.get("flora_moss_rocks", {}),  Vector2(1208, 714))


func _spawn_player() -> void:
	var meta: Dictionary = _load_json(B2_META)
	player = CharacterBody2D.new()
	player.position = Vector2(310, 290)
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
	camera.limit_left = 0; camera.limit_top = 0
	camera.limit_right = MAP_W * TILE_SIZE; camera.limit_bottom = MAP_H * TILE_SIZE
	player.add_child(camera)
	ysort.add_child(player)


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var panel := PanelContainer.new()
	panel.position = Vector2(14, 12)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.11, 0.14, 0.80)
	sb.border_color = Color(0.76, 0.65, 0.40, 0.85)
	sb.set_border_width_all(1); sb.set_corner_radius_all(4)
	sb.content_margin_left = 10; sb.content_margin_right = 10
	sb.content_margin_top = 6; sb.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", sb)
	canvas.add_child(panel)
	info_label = Label.new()
	info_label.add_theme_font_size_override("font_size", 13)
	info_label.add_theme_color_override("font_color", Color(0.95, 0.91, 0.80))
	panel.add_child(info_label)


func _run_capture() -> void:
	var abs_dir: String = ProjectSettings.globalize_path(SHOT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var shots: Array = [
		["01_test_55a_continuous_cliffs_2x.png",    Vector2(316, 240), 0, "Batch-5.5A 专项拼接：连续北部山体、高台、石阶与山脚过渡 | 2.0x"],
		["02_test_55c_farmland_closed_fence_2x.png",Vector2(1018, 286), 0, "Batch-5.5C 专项拼接：连续翻耕农田、作物、四向闭合围栏与茅草农门 | 2.0x"],
		["03_test_55d_creek_waterfalls_2x.png",     Vector2(336, 718), 0, "Batch-5.5D 专项拼接：双层跌水瀑布、弯曲河岸、荷花、芦苇与河石 | 2.0x"],
		["04_test_55e_courtyard_and_flora_2x.png",  Vector2(1002, 744), 0, "Batch-5.5E+B 专项拼接：庭院石板、花坛木凳、石墙与自然植被群落 | 2.0x"],
	]
	for s in shots:
		player.position = s[1]
		player_sprite.frame = int(s[2])
		info_label.text = str(s[3])
		for _i in range(4):
			await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		img.save_png(abs_dir.path_join(str(s[0])))
		print("[VERIFY_55] Saved: ", s[0])

	get_tree().quit(0)
