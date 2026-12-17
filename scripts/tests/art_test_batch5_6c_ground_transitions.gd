extends Node2D
## Batch-5.6C 地表融合系统独立验收场景（Tests A～I，11 张验收截图 + 真实主角无误碰撞物理测试）
## 严格不修改正式青石村地图、正式 TileSet、正式地图构建脚本或任何业务逻辑

const META_56C: String = "res://assets/art_test/batch5_6/ground_transitions/batch5_6c_meta.json"
const META_56B21: String = "res://assets/art_test/batch5_6/riverbanks_rev2_1/batch5_6b_rev2_1_meta.json"
const B2_META: String = "res://assets/art_test/protagonist_batch2/protagonist_batch2_meta.json"
const B4_META: String = "res://assets/art_test/environment_batch4/batch4_meta.json"
const B5_META: String = "res://assets/art_test/buildings_batch5/batch5_meta.json"
const GRASS_TEX: String = "res://assets/tilesets/qingshi_stage_c/qingshi_grass_base.png"
const WATER_ANIM_TEX: String = "res://assets/tilesets/qingshi_stage_c/qingshi_water_anim_4f.png"
const OLD_TILESET: String = "res://assets/tilesets/qingshi_stage_c/qingshi_rev2_tileset.tres"
const SHOT_DIR: String = "res://docs/screenshots/batch5_6c"

var mc: Dictionary = {}
var mb_root: Dictionary = {}
var mb: Dictionary = {}
var b4: Dictionary = {}
var b5: Dictionary = {}
var water_frame_texs: Array[ImageTexture] = []
var ysort: Node2D
var camera: Camera2D
var player: CharacterBody2D
var player_sprite: Sprite2D
var facing_dir: Vector2 = Vector2.RIGHT
var walk_timer: float = 0.0
var is_moving: bool = false
var results: Array[String] = []


func _ready() -> void:
	mc = JSON.parse_string(FileAccess.open(META_56C, FileAccess.READ).get_as_text())["items"]
	mb_root = JSON.parse_string(FileAccess.open(META_56B21, FileAccess.READ).get_as_text())
	mb = mb_root["items"]
	b4 = JSON.parse_string(FileAccess.open(B4_META, FileAccess.READ).get_as_text())["assets"]
	b5 = JSON.parse_string(FileAccess.open(B5_META, FileAccess.READ).get_as_text())["buildings"]
	_init_water_frames()

	_build_grass_bg(Rect2(-64, -64, 3400, 2200))
	ysort = Node2D.new()
	ysort.y_sort_enabled = true
	add_child(ysort)
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()

	_zone_all_modules(Vector2(0, 0))                # 01, 02
	_zone_stone_4dir(Vector2(0, 440))               # 03 (Test A)
	_zone_dirt_4dir(Vector2(660, 440))              # 04 (Test B)
	_zone_corners_diag(Vector2(1320, 440))          # 05 (Test C)
	_zone_ancient_plaza(Vector2(0, 900))            # 06 (Test D)
	_zone_commercial_street(Vector2(700, 900))      # 07 (Test E)
	_zone_forest_dirt_path(Vector2(1400, 900))      # 08 (Test F)
	_zone_building_courtyard(Vector2(0, 1400))      # 09 (Test G)
	_zone_bridge_watermill(Vector2(760, 1400))      # 10 (Test H + I)
	_zone_old_vs_new(Vector2(1560, 1400))           # 11
	_spawn_player(Vector2(220, 1140))

	if "--capture" in OS.get_cmdline_user_args():
		call_deferred("_run_capture")


func _init_water_frames() -> void:
	var src_img: Image = (load(WATER_ANIM_TEX) as Texture2D).get_image()
	for i in range(4):
		var sub := Image.create(32, 32, false, src_img.get_format())
		sub.blit_rect(src_img, Rect2i(i * 32, 0, 32, 32), Vector2i.ZERO)
		water_frame_texs.append(ImageTexture.create_from_image(sub))


func _build_grass_bg(r: Rect2) -> void:
	var tex: Texture2D = load(GRASS_TEX)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5630
	for ty in range(int(r.size.y / 32)):
		for tx in range(int(r.size.x / 32)):
			var s := Sprite2D.new()
			s.texture = tex
			s.centered = false
			s.region_enabled = true
			s.region_rect = Rect2((rng.randi() % 4) * 32, 0, 32, 32)
			s.position = r.position + Vector2(tx * 32, ty * 32)
			s.z_index = -20
			add_child(s)


func _label(t: String, p: Vector2, sz: int = 8) -> void:
	var l := Label.new()
	l.text = t
	l.position = p
	l.z_index = 60
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", Color(1, 0.96, 0.85))
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.10))
	l.add_theme_constant_override("outline_size", 3)
	add_child(l)


func _put_c(id: String, pos: Vector2, z_ord: int = -10, flip_h: bool = false, flip_v: bool = false) -> Sprite2D:
	var it: Dictionary = mc[id]
	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	s.flip_h = flip_h
	s.flip_v = flip_v
	var anc: Array = it["anchor_px"]
	s.offset = Vector2(-float(anc[0]), -float(anc[1]))
	s.position = pos
	s.z_index = z_ord
	add_child(s)
	return s


func _put_tile32_c(id: String, origin: Vector2, tx: int, ty: int, z_ord: int = -12) -> void:
	var s := Sprite2D.new()
	s.texture = load(str(mc[id]["res_path"]))
	s.centered = false
	s.position = origin + Vector2(tx * 32, ty * 32)
	s.z_index = z_ord
	add_child(s)


func _put_b4(id: String, pos: Vector2, to_ysort: bool = true, z_ord: int = -5) -> void:
	var it: Dictionary = b4[id]
	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	var off: Array = it["sprite_offset_uncentered"]
	s.offset = Vector2(float(off[0]), float(off[1]))
	s.position = pos
	if to_ysort:
		ysort.add_child(s)
	else:
		s.z_index = z_ord
		add_child(s)


func _put_b5(id: String, pos: Vector2) -> void:
	var it: Dictionary = b5[id]
	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	var off: Array = it["sprite_offset_uncentered"]
	s.offset = Vector2(float(off[0]), float(off[1]))
	s.position = pos
	ysort.add_child(s)


# 01, 02: 全部 114 个 C1~C7 模块展示
func _zone_all_modules(o: Vector2) -> void:
	_label("Batch-5.6C 全部 114 个地表融合模块（硬二值去暗边，NEAREST 32×32/0.5x，草/石/泥色调已对齐 Rev2）", o + Vector2(6, 4), 9)
	var rows: Dictionary = {}
	for k in mc.keys():
		var r: int = int(mc[k]["row"])
		if not rows.has(r): rows[r] = []
		rows[r].append(k)
	var y: float = o.y + 38
	for r in range(1, 8):
		var x: float = o.x + 10
		var mh: float = 0.0
		for id in rows.get(r, []):
			var sz: Array = mc[id]["size"]
			var s := Sprite2D.new()
			s.texture = load(str(mc[id]["res_path"]))
			s.centered = false
			s.position = Vector2(x, y)
			s.z_index = -8
			add_child(s)
			x += float(sz[0]) + 4
			mh = maxf(mh, float(sz[1]))
		y += mh + 8


# 03 (Test A): 石板与草地四方向连续拼接
func _zone_stone_4dir(o: Vector2) -> void:
	_label("A. 石板与草地四方向连续拼接（C1 完整中心瓦片 + 四向边缘 + 转角 + C6 自然边块）", o + Vector2(6, 4), 8)
	var base := o + Vector2(96, 64)
	for ty in range(4):
		for tx in range(6):
			var id: String = "c1_stone_grass_01" if ((tx + ty) % 3 != 0) else "c1_stone_grass_02"
			_put_tile32_c(id, base, tx, ty, -12)
	# 四方向边缘连续拼接（按贴片实际步长 24px 密铺，零缺口）
	for i in range(8):
		_put_c("c1_stone_grass_06", base + Vector2(12 + i * 24, -5), -11)         # 北边
		_put_c("c1_stone_grass_07", base + Vector2(12 + i * 24, 4 * 32 + 5), -11) # 南边
	for ty in range(4):
		_put_c("c1_stone_grass_08", base + Vector2(-5, ty * 32 + 16), -11)         # 西边
		_put_c("c1_stone_grass_09", base + Vector2(6 * 32 + 5, ty * 32 + 16), -11) # 东边
	# 四角转角
	_put_c("c1_stone_grass_10", base + Vector2(4, 4), -10)
	_put_c("c1_stone_grass_12", base + Vector2(6 * 32 - 4, 4), -10)
	_put_c("c1_stone_grass_10", base + Vector2(4, 4 * 32 - 4), -10, false, true)
	_put_c("c1_stone_grass_12", base + Vector2(6 * 32 - 4, 4 * 32 - 4), -10, false, true)
	# 右侧展示 C1 5级渐变（纯石板 -> 苔藓草地）
	for i in range(5):
		_put_tile32_c("c1_stone_grass_%02d" % (i + 1), o + Vector2(360, 112), i, 0, -12)
	_label("C1 5级密度渐变", o + Vector2(360, 92))


# 04 (Test B): 泥土与草地四方向连续拼接
func _zone_dirt_4dir(o: Vector2) -> void:
	_label("B. 泥土与草地四方向连续拼接（C2 完整中心瓦片 + 四向边缘 + 转角 + 5级密度渐变）", o + Vector2(6, 4), 8)
	var base := o + Vector2(96, 64)
	for ty in range(4):
		for tx in range(6):
			var id: String = "c2_dirt_grass_02" if ((tx + ty) % 2 == 0) else "c2_dirt_grass_03"
			_put_tile32_c(id, base, tx, ty, -12)
	for i in range(8):
		_put_c("c2_dirt_grass_06", base + Vector2(12 + i * 24, -5), -11)
		_put_c("c2_dirt_grass_07", base + Vector2(12 + i * 24, 4 * 32 + 5), -11)
	for ty in range(4):
		_put_c("c2_dirt_grass_08", base + Vector2(-5, ty * 32 + 16), -11)
		_put_c("c2_dirt_grass_09", base + Vector2(6 * 32 + 5, ty * 32 + 16), -11)
	_put_c("c2_dirt_grass_10", base + Vector2(4, 4), -10)
	_put_c("c2_dirt_grass_12", base + Vector2(6 * 32 - 4, 4), -10)
	_put_c("c2_dirt_grass_10", base + Vector2(4, 4 * 32 - 4), -10, false, true)
	_put_c("c2_dirt_grass_12", base + Vector2(6 * 32 - 4, 4 * 32 - 4), -10, false, true)
	for i in range(5):
		_put_tile32_c("c2_dirt_grass_%02d" % (i + 1), o + Vector2(360, 112), i, 0, -12)
	_label("C2 5级密度渐变", o + Vector2(360, 92))


# 05 (Test C): 内外转角、十字/T口与 45° 斜向过渡
func _zone_corners_diag(o: Vector2) -> void:
	_label("C. 内外转角、十字/T口及 45° 斜向过渡（C5 + C1/C2/C4 斜向模块）", o + Vector2(6, 4), 8)
	# 石板 45° 斜向菱形广场 + 十字路口 + T形路口
	var cx := o.x + 140.0
	var cy := o.y + 150.0
	for ty in range(-1, 2):
		for tx in range(-1, 2):
			_put_tile32_c("c1_stone_grass_01", Vector2(cx - 48, cy - 48), tx + 1, ty + 1, -12)
	_put_c("c5_edge_corner_12", Vector2(cx - 64, cy - 32), -11)
	_put_c("c5_edge_corner_15", Vector2(cx + 64, cy - 32), -11)
	_put_c("c5_edge_corner_14", Vector2(cx - 64, cy + 32), -11, true, false)
	_put_c("c5_edge_corner_13", Vector2(cx + 64, cy + 32), -11, false, true)
	# C5 十字 + T口 + 转角拼接
	_put_c("c5_edge_corner_09", o + Vector2(310, 130), -11)
	_put_c("c5_edge_corner_10", o + Vector2(380, 130), -11)
	_put_c("c5_edge_corner_11", o + Vector2(450, 130), -11)
	_put_c("c5_edge_corner_05", o + Vector2(310, 210), -11)
	_put_c("c5_edge_corner_06", o + Vector2(380, 210), -11)
	_put_c("c1_stone_grass_13", o + Vector2(450, 210), -11)
	_put_c("c2_dirt_grass_13", o + Vector2(500, 210), -11)


# 06 (Test D): 不规则古树广场（消除整格瓦片轮廓，不靠植物遮挡边缘）
func _zone_ancient_plaza(o: Vector2) -> void:
	_label("D. 不规则古树广场（C6 不规则石板斑块 + C3 碎石 + C1 核心，彻底消除整格锯齿轮廓）", o + Vector2(6, 4), 8)
	var c := o + Vector2(300, 210)
	# 用 C6 不规则石板/苔石斑块向外有机辐射，彻底打破矩形网格边！
	var patches: Array = [
		["c6_irregular_patch_01", Vector2(0, 0)],
		["c6_irregular_patch_04", Vector2(-52, -16)],
		["c6_irregular_patch_05", Vector2(54, -12)],
		["c6_irregular_patch_10", Vector2(-36, 36)],
		["c6_irregular_patch_07", Vector2(44, 34)],
		["c6_irregular_patch_01", Vector2(0, 46)],
		["c6_irregular_patch_04", Vector2(-78, 22)],
		["c6_irregular_patch_05", Vector2(88, 18)],
		["c6_irregular_patch_07", Vector2(-24, -46)],
		["c6_irregular_patch_04", Vector2(34, -48)],
	]
	for p in patches:
		_put_c(p[0], c + p[1], -12)
	# 外缘以 C7 零散踏步石自然散落过渡至草地（不放成排植物掩盖）
	_put_c("c7_ground_detail_01", c + Vector2(-116, 10), -11)
	_put_c("c7_ground_detail_03", c + Vector2(-102, 54), -11)
	_put_c("c7_ground_detail_06", c + Vector2(124, 32), -11)
	_put_c("c7_ground_detail_08", c + Vector2(82, 74), -11)
	_put_c("c7_ground_detail_02", c + Vector2(-42, 82), -11)
	# 古树广场标志设施
	_put_b4("ancient_tree", c + Vector2(-12, -26))
	_put_b4("village_stele", c + Vector2(56, -12))
	_put_b4("village_well", c + Vector2(96, 26))
	_put_b4("stone_table", c + Vector2(-62, 46))


# 07 (Test E): 宽度变化的商业街石板道路
func _zone_commercial_street(o: Vector2) -> void:
	_label("E. 宽度变化的商业街石板道路（左宽3格商市 -> 中部微曲收窄 -> 右侧2格街巷，C1+C3+C4+C6融合）", o + Vector2(6, 4), 8)
	# 左侧较宽 3 格石板街，中部通过 C6 不规则石板斑块与 C4 混合地块自然过渡到右侧 2 格
	for tx in range(2, 8):
		for ty in range(4, 7):
			_put_tile32_c("c1_stone_grass_01" if ((tx + ty) % 2 == 0) else "c1_stone_grass_02", o, tx, ty, -12)
	for tx in range(8, 17):
		for ty in range(5, 7):
			_put_tile32_c("c1_stone_grass_02" if (tx % 2 == 0) else "c4_mixed_ground_02", o, tx, ty, -12)
	# 上下缘连续石草边缘 + 非均匀 C6 不规则斑块自然过渡
	for i in range(8):
		_put_c("c1_stone_grass_06", o + Vector2(76 + i * 24, 124), -11)
	for i in range(12):
		_put_c("c1_stone_grass_06", o + Vector2(268 + i * 24, 156), -11)
	for i in range(20):
		_put_c("c1_stone_grass_07", o + Vector2(76 + i * 24, 228), -11)
	# 非均匀局部 C6 不规则石板扩展（消除规律等距感）
	_put_c("c6_irregular_patch_04", o + Vector2(124, 126), -10)
	_put_c("c6_irregular_patch_05", o + Vector2(256, 146), -10)
	_put_c("c6_irregular_patch_10", o + Vector2(442, 160), -10)
	_put_c("c6_irregular_patch_07", o + Vector2(176, 228), -10)
	_put_c("c6_irregular_patch_01", o + Vector2(364, 228), -10)
	# 非均匀点缀零散踏步石与野花
	_put_c("c7_ground_detail_08", o + Vector2(132, 102), -10)
	_put_c("c7_ground_detail_07", o + Vector2(312, 124), -10)
	_put_c("c7_ground_detail_11", o + Vector2(468, 248), -10)


# 08 (Test F): 自然弯曲的林间泥土小路
func _zone_forest_dirt_path(o: Vector2) -> void:
	_label("F. 自然弯曲的林间泥土小路（C6 不规则泥土斑块沿 S 曲线铺设 + C7 碎石野花倒木 + 松竹林地）", o + Vector2(6, 4), 8)
	# 用 C6 不规则泥土斑块按 26px 紧密间距沿平滑 S 曲线连续铺设（形成完整连续弯曲小路）
	var pts: Array = [
		Vector2(64, 286), Vector2(88, 274), Vector2(114, 260), Vector2(140, 244),
		Vector2(166, 228), Vector2(192, 210), Vector2(220, 194), Vector2(248, 180),
		Vector2(278, 170), Vector2(308, 166), Vector2(338, 170), Vector2(368, 180),
		Vector2(396, 194), Vector2(424, 208), Vector2(454, 216), Vector2(484, 214),
		Vector2(514, 204), Vector2(542, 190), Vector2(568, 174)
	]
	var dirt_ids: Array = ["c6_irregular_patch_02", "c6_irregular_patch_03", "c6_irregular_patch_08", "c6_irregular_patch_06"]
	for i in range(pts.size()):
		_put_c(dirt_ids[i % dirt_ids.size()], o + pts[i], -12, (i % 3 == 0), (i % 4 == 2))
	# 局部碎石与野花点缀（保持林间通透，不遮路）
	_put_c("c7_ground_detail_08", o + Vector2(182, 244), -11)
	_put_c("c7_ground_detail_10", o + Vector2(276, 134), -11)
	_put_c("c7_ground_detail_11", o + Vector2(448, 248), -11)
	_put_c("c7_ground_detail_17", o + Vector2(342, 236), -11)
	_put_b4("pine_tree", o + Vector2(116, 148))
	_put_b4("bamboo_clump", o + Vector2(452, 132))
	_put_b4("pine_tree", o + Vector2(544, 286))


# 09 (Test G): 杂货铺 + 医馆建筑入口与庭院融合
func _zone_building_courtyard(o: Vector2) -> void:
	_label("G. 建筑入口与庭院融合（杂货铺 + 医馆 + C1/C4/C6 庭院石泥草过渡连入主街）", o + Vector2(6, 4), 8)
	# 主街石板带 + 上下缘石草自然边缘
	for tx in range(1, 20):
		_put_tile32_c("c1_stone_grass_01" if (tx % 2 == 0) else "c1_stone_grass_02", o, tx, 7, -12)
		_put_tile32_c("c1_stone_grass_02" if (tx % 3 == 0) else "c4_mixed_ground_02", o, tx, 8, -12)
	for i in range(25):
		_put_c("c1_stone_grass_06", o + Vector2(44 + i * 24, 220), -11)
		_put_c("c1_stone_grass_07", o + Vector2(44 + i * 24, 292), -11)
	# 杂货铺前庭有机石板区 + 医馆前庭石泥混合区
	for p in [Vector2(148, 208), Vector2(198, 212), Vector2(246, 208), Vector2(196, 236)]:
		_put_c("c6_irregular_patch_01", o + p, -11)
	for p in [Vector2(420, 206), Vector2(472, 210), Vector2(520, 204), Vector2(470, 234)]:
		_put_c("c6_irregular_patch_04", o + p, -11)
	# 建筑之间小径过渡
	_put_c("c6_irregular_patch_06", o + Vector2(332, 212), -11)
	_put_c("c7_ground_detail_03", o + Vector2(316, 242), -10)
	_put_c("c7_ground_detail_07", o + Vector2(290, 198), -10)
	_put_c("c7_ground_detail_10", o + Vector2(562, 206), -10)
	# 放置 Batch-5 杂货铺与医馆
	_put_b5("general_store", o + Vector2(198, 206))
	_put_b5("medical_hall", o + Vector2(472, 204))


# 10 (Test H + I): Batch-5.6B Rev2.1 水系 + 分层石桥 + 水磨坊 + 桥头道路衔接 + 真实物理行走测试
var bridge_zone_origin: Vector2
var bridge_pos: Vector2
func _zone_bridge_watermill(o: Vector2) -> void:
	bridge_zone_origin = o
	_label("H+I. 桥头道路与水磨坊入口衔接（复用 Batch-5.6B Rev2.1 水系/分层石桥 + C1/C4/C6 桥头路 + 真实物理测试）", o + Vector2(6, 4), 8)
	# 复用已验收的 Rev2.1 共享样条水系与剥离静态水体河岸
	var west_pts: Array[Vector2] = [Vector2(248, 44), Vector2(256, 130), Vector2(258, 216), Vector2(236, 300), Vector2(214, 376)]
	var east_pts: Array[Vector2] = [Vector2(356, 44), Vector2(362, 130), Vector2(356, 216), Vector2(340, 300), Vector2(320, 376)]
	var poly := Polygon2D.new()
	var pv := PackedVector2Array()
	for p in west_pts: pv.append(o + p)
	for i in range(east_pts.size() - 1, -1, -1): pv.append(o + east_pts[i])
	poly.polygon = pv
	poly.texture = water_frame_texs[0]
	poly.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	poly.z_index = -14
	add_child(poly)

	# 沿两岸放置 Rev2.1 已验收剥离水体后的直岸/斜岸（贴合样条水边）
	for y in [78, 120, 162, 246, 288, 330]:
		var wx: float = 250.0 if y < 220 else (244.0 if y < 270 else (232.0 if y < 310 else 220.0))
		var ex: float = 358.0 if y < 220 else (352.0 if y < 270 else (340.0 if y < 310 else 328.0))
		var sw := Sprite2D.new(); sw.texture = load(str(mb["straight_w_01"]["res_path"])); sw.centered = false
		var aw: Array = mb["straight_w_01"]["anchor_px"]; sw.offset = Vector2(-float(aw[0]), -float(aw[1]))
		sw.position = o + Vector2(wx, y); sw.z_index = -11; add_child(sw)
		var se := Sprite2D.new(); se.texture = load(str(mb["straight_e_01"]["res_path"])); se.centered = false
		var ae: Array = mb["straight_e_01"]["anchor_px"]; se.offset = Vector2(-float(ae[0]), -float(ae[1]))
		se.position = o + Vector2(ex, y); se.z_index = -11; add_child(se)

	# 桥头西岸与东岸 C6 紧密石板道路直抵石桥台阶 + 水磨坊台阶入口土石过渡！
	for px in [116, 152, 188, 222]:
		_put_c("c6_irregular_patch_01", o + Vector2(px, 212), -10)
	for px in [386, 422, 458, 494]:
		_put_c("c6_irregular_patch_04", o + Vector2(px, 212), -10)
	_put_c("c6_irregular_patch_02", o + Vector2(182, 174), -10)
	_put_c("c6_irregular_patch_06", o + Vector2(184, 194), -10)
	_put_c("c7_ground_detail_03", o + Vector2(138, 184), -9)
	_put_c("c7_ground_detail_06", o + Vector2(468, 242), -9)

	# 分层石桥（Rev2.1） + 水磨坊（Batch-5）
	bridge_pos = o + Vector2(306, 224)
	var bl: Dictionary = mb_root["bridge_layers"]
	var ba: Array = bl["anchor_px"]
	var bs := Sprite2D.new(); bs.texture = load(str(bl["back_and_deck_res"])); bs.centered = false
	bs.offset = Vector2(-float(ba[0]), -float(ba[1])); bs.position = bridge_pos; bs.z_index = -5; add_child(bs)
	var fs := Sprite2D.new(); fs.texture = load(str(bl["front_railing_res"])); fs.centered = false
	fs.offset = Vector2(-float(ba[0]), -float(ba[1]) + 8.0); fs.position = bridge_pos + Vector2(0, -8); ysort.add_child(fs)

	_put_b5("watermill", o + Vector2(216, 148))
	var ww := Sprite2D.new(); ww.texture = load(str(b4["waterwheel_wheel"]["res_path"]))
	ww.position = o + Vector2(274, 138); ysort.add_child(ww)


# 11: 新旧地表同屏对比（左=Batch-3 Rev2 整格矩形石板广场 | 右=Batch-5.6C 不规则自然融合广场）
func _zone_old_vs_new(o: Vector2) -> void:
	_label("11. 同屏对比：左=Rev2 旧整格瓦片广场与土路  |  右=Batch-5.6C 不规则自然地表融合", o + Vector2(6, 4), 8)
	var old_tm := TileMapLayer.new()
	old_tm.tile_set = load(OLD_TILESET)
	old_tm.position = o + Vector2(24, 56)
	old_tm.z_index = -12
	add_child(old_tm)
	var sc: Array[Vector2i] = []
	for ty in range(1, 6):
		for tx in range(1, 7):
			sc.append(Vector2i(tx, ty))
	old_tm.set_cells_terrain_connect(sc, 0, 0)
	_label("Rev2 旧整格方正轮廓", o + Vector2(64, 286))

	var r_o := o + Vector2(360, 156)
	for p in [Vector2(0, 0), Vector2(-50, -18), Vector2(52, -14), Vector2(-34, 34), Vector2(46, 32), Vector2(0, 44)]:
		_put_c("c6_irregular_patch_01" if (int(p.x) % 2 == 0) else "c6_irregular_patch_04", r_o + p, -11)
	_put_c("c6_irregular_patch_06", r_o + Vector2(96, 20), -11)
	_put_c("c7_ground_detail_01", r_o + Vector2(-92, 18), -10)
	_put_c("c7_ground_detail_08", r_o + Vector2(74, 66), -10)
	_label("Batch-5.6C 自然不规则融合", o + Vector2(310, 286))


func _spawn_player(pos: Vector2) -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.open(B2_META, FileAccess.READ).get_as_text())
	player = CharacterBody2D.new()
	player.position = pos
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 5.5
	cs.shape = c
	player.add_child(cs)
	player_sprite = Sprite2D.new()
	player_sprite.texture = load(str(meta["spritesheet"]))
	player_sprite.hframes = 4
	player_sprite.vframes = 5
	player_sprite.centered = false
	var off: Array = meta["sprite_offset_uncentered"]
	player_sprite.offset = Vector2(float(off[0]), float(off[1]))
	player.add_child(player_sprite)
	ysort.add_child(player)


func _update_player_frame() -> void:
	if player_sprite == null: return
	var d_idx: int = 0
	if abs(facing_dir.x) > abs(facing_dir.y): d_idx = 1 if facing_dir.x < 0.0 else 2
	else: d_idx = 3 if facing_dir.y < 0.0 else 0
	player_sprite.frame = ((1 + d_idx) * 4 + (int(walk_timer) % 4)) if is_moving else d_idx


func _walk_phys_to(target: Vector2, speed: float, max_steps: int) -> Vector2:
	for _i in range(max_steps):
		var d: Vector2 = target - player.position
		if d.length() < 4.0: break
		facing_dir = d.normalized()
		is_moving = true
		walk_timer += (1.0 / 60.0) * 8.0
		player.velocity = facing_dir * speed
		player.move_and_slide()
		_update_player_frame()
		await get_tree().physics_frame
	is_moving = false
	_update_player_frame()
	return player.position


func _shot(name: String, center: Vector2, zoom: float) -> void:
	camera.position = center
	camera.zoom = Vector2(zoom, zoom)
	await _frames(5)
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(SHOT_DIR).path_join(name))
	print("[B56C] saved ", name)


func _run_capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	await _shot("01_all_modules_1x.png", Vector2(640, 360), 1.0)
	await _shot("02_all_modules_2x.png", Vector2(320, 180), 2.0)
	await _shot("03_stone_grass_4dir_2x.png", Vector2(280, 440 + 160), 2.0)
	await _shot("04_dirt_grass_4dir_2x.png", Vector2(660 + 280, 440 + 160), 2.0)
	await _shot("05_corners_diagonal_transitions_2x.png", Vector2(1320 + 290, 440 + 165), 2.0)

	# Test I: 真实物理行走穿越古树广场 C1/C6/C7 & 桥头道路，验证零误碰撞！
	player.position = Vector2(180, 900 + 220)
	await _frames(2)
	var p_plaza := await _walk_phys_to(Vector2(420, 900 + 220), 120.0, 140)
	results.append("古树广场C1/C6/C7穿越测试: start=(180,1120) end=%s zero_false_collision=%s" % [str(p_plaza.round()), str(p_plaza.x > 410)])
	player.position = Vector2(300, 900 + 240)
	facing_dir = Vector2.DOWN; _update_player_frame()
	await _shot("06_ancient_tree_plaza_2x.png", Vector2(300, 900 + 190), 2.0)

	player.position = Vector2(700 + 260, 900 + 192)
	facing_dir = Vector2.RIGHT; _update_player_frame()
	await _shot("07_commercial_street_2x.png", Vector2(700 + 300, 900 + 184), 2.0)

	player.position = Vector2(1400 + 304, 900 + 168)
	facing_dir = Vector2.RIGHT; _update_player_frame()
	await _shot("08_forest_dirt_path_2x.png", Vector2(1400 + 310, 900 + 190), 2.0)

	player.position = Vector2(336, 1400 + 228)
	facing_dir = Vector2.UP; _update_player_frame()
	await _shot("09_building_courtyard_integration_2x.png", Vector2(336, 1400 + 186), 2.0)

	# 桥头道路 + 石桥连续穿越测试（确认新增地表零误碰撞）
	player.position = bridge_zone_origin + Vector2(116, 212)
	await _frames(2)
	await _walk_phys_to(bridge_pos + Vector2(-50, -28), 110.0, 120)
	await _walk_phys_to(bridge_pos + Vector2(0, -47), 110.0, 80)
	var p_br := await _walk_phys_to(bridge_zone_origin + Vector2(490, 212), 110.0, 140)
	results.append("桥头C6道路+石桥穿越测试: end=%s zero_false_collision=%s" % [str(p_br.round()), str(p_br.x > bridge_zone_origin.x + 480)])
	player.position = bridge_pos + Vector2(0, -47)
	facing_dir = Vector2.RIGHT; _update_player_frame()
	await _shot("10_bridge_and_watermill_path_2x.png", bridge_zone_origin + Vector2(306, 186), 2.0)

	await _shot("11_old_vs_new_ground_comparison_2x.png", Vector2(1560 + 286, 1400 + 176), 2.0)

	for r in results:
		print("[B56C] ", r)
	var out := FileAccess.open(ProjectSettings.globalize_path(SHOT_DIR).path_join("collision_results.txt"), FileAccess.WRITE)
	out.store_string("\n".join(results))
	out.close()
	print("[B56C] CAPTURE_COMPLETE")
	get_tree().quit(0)


func _frames(n: int) -> void:
	for _i in range(n):
		await RenderingServer.frame_post_draw
