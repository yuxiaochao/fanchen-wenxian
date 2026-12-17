extends Node2D
## Batch-5.6C Rev2.1 最终工程修正独立验收场景
## P0: 消除大块黄褐色 C6 补丁感（减少>85%大块C6）与等宽边框，采用像素级不规则边缘侵蚀 + 细草叶/碎石点缀
## P1: 自然泥土道路（2~5px 像素级不规则侵蚀 + 草叶侵入 + 两端连接真实目的地，零矩形截断）
## P2: 128x128 4x4 兼容石板变体纹理，保持石缝 100% 对齐并大幅减少 32px 苔藓机械重复
## P3: 彻底修复水磨坊入口泥土路斜向覆盖石板路的矩形色块，完整保留 Batch-5.6B Rev2.1 水系与分层石桥

const META_56C: String = "res://assets/art_test/batch5_6/ground_transitions/batch5_6c_meta.json"
const META_56B21: String = "res://assets/art_test/batch5_6/riverbanks_rev2_1/batch5_6b_rev2_1_meta.json"
const BODY_STONE_128: String = "res://assets/art_test/batch5_6/ground_transitions_rev2_1/body_stone_4x4_varied_128.png"
const BODY_DIRT_32: String = "res://assets/art_test/batch5_6/ground_transitions_rev2_1/body_dirt_seamless_32.png"
const TUFT_DIR: String = "res://assets/art_test/batch5_6/ground_transitions_rev2_1/"
const B2_META: String = "res://assets/art_test/protagonist_batch2/protagonist_batch2_meta.json"
const B4_META: String = "res://assets/art_test/environment_batch4/batch4_meta.json"
const B5_META: String = "res://assets/art_test/buildings_batch5/batch5_meta.json"
const GRASS_TEX: String = "res://assets/tilesets/qingshi_stage_c/qingshi_grass_base.png"
const WATER_ANIM_TEX: String = "res://assets/tilesets/qingshi_stage_c/qingshi_water_anim_4f.png"
const SHOT_DIR: String = "res://docs/screenshots/batch5_6c_rev2_1"

var mc: Dictionary = {}
var mb_root: Dictionary = {}
var mb: Dictionary = {}
var b4: Dictionary = {}
var b5: Dictionary = {}
var tex_stone_body: Texture2D
var tex_dirt_body: Texture2D
var tuft_texs: Array[Texture2D] = []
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
	tex_stone_body = load(BODY_STONE_128)
	tex_dirt_body = load(BODY_DIRT_32)
	for i in range(1, 5):
		tuft_texs.append(load(TUFT_DIR + "micro_grass_tuft_%02d.png" % i))
	_init_water_frames()

	_build_grass_bg(Rect2(-64, -64, 2800, 1800))
	ysort = Node2D.new()
	ysort.y_sort_enabled = true
	add_child(ysort)
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()

	_zone_ancient_tree_plaza(Vector2(0, 0))        # 01, 02
	_zone_forest_dirt_path(Vector2(760, 0))        # 03
	_zone_commercial_street(Vector2(1520, 0))      # 04
	_zone_building_courtyard(Vector2(0, 560))      # 05
	_zone_bridge_watermill(Vector2(760, 560))      # 06
	_spawn_player(Vector2(320, 236))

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
	rng.seed = 56321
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


func _sample_catmull_rom(ctrl: Array, steps_per_seg: int = 16, closed: bool = false) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var n: int = ctrl.size()
	var segs: int = n if closed else (n - 1)
	for i in range(segs):
		var p0: Vector2 = ctrl[(i - 1 + n) % n] if closed else ctrl[maxi(0, i - 1)]
		var p1: Vector2 = ctrl[i % n]
		var p2: Vector2 = ctrl[(i + 1) % n]
		var p3: Vector2 = ctrl[(i + 2) % n] if closed else ctrl[mini(n - 1, i + 2)]
		for s in range(steps_per_seg):
			var t: float = float(s) / float(steps_per_seg)
			var t2: float = t * t
			var t3: float = t2 * t
			var pt: Vector2 = 0.5 * (
				(2.0 * p1) + (-p0 + p2) * t +
				(2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 +
				(-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
			)
			out.append(pt)
	if not closed:
		out.append(ctrl[n - 1])
	return out


func _erode_offset(idx: int, seed_f: float, amp_px: float) -> float:
	# 确定性多频像素级侵蚀（2~5px 不规则咬边，彻底消除矢量光滑边与等宽描边，零模糊！）
	var v: float = sin(float(idx) * 0.85 + seed_f) * 0.45 \
		+ sin(float(idx) * 2.15 + seed_f * 1.7) * 0.35 \
		+ cos(float(idx) * 4.3 + seed_f * 0.6) * 0.20
	return round(v * amp_px)


func _make_ground_poly(origin: Vector2, pts: Array[Vector2], tex: Texture2D, z_ord: int) -> Polygon2D:
	var poly := Polygon2D.new()
	var pv := PackedVector2Array()
	for p in pts:
		pv.append((origin + p).round())
	poly.polygon = pv
	poly.texture = tex
	poly.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	poly.z_index = z_ord
	add_child(poly)
	return poly


func _put_tuft(pos: Vector2, idx: int, z_ord: int = -13, flip_h: bool = false) -> void:
	var s := Sprite2D.new()
	s.texture = tuft_texs[idx % tuft_texs.size()]
	s.flip_h = flip_h
	s.position = pos.round()
	s.z_index = z_ord
	add_child(s)


func _put_c(id: String, pos: Vector2, z_ord: int = -13, flip_h: bool = false) -> void:
	var it: Dictionary = mc[id]
	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	s.flip_h = flip_h
	var anc: Array = it["anchor_px"]
	s.offset = Vector2(-float(anc[0]), -float(anc[1]))
	s.position = pos.round()
	s.z_index = z_ord
	add_child(s)


func _build_curved_road(origin: Vector2, ctrl: Array, widths: Array, is_stone: bool, z_body: int = -15, seed_val: int = 11) -> void:
	# P0/P1: 无等宽黄褐边框！直接对道路左右边界做 2~5px 像素级不规则侵蚀 + 细小草叶侵入
	var pts: Array[Vector2] = _sample_catmull_rom(ctrl, 16, false)
	var n: int = pts.size()
	var left_pts: Array[Vector2] = []
	var right_pts: Array[Vector2] = []
	var amp: float = 3.2 if is_stone else 4.2
	for i in range(n):
		var frac: float = float(i) / float(maxi(1, n - 1)) * float(widths.size() - 1)
		var wi: int = mini(int(frac), widths.size() - 2)
		var w_half: float = lerpf(float(widths[wi]), float(widths[wi + 1]), frac - float(wi)) * 0.5
		var pa: Vector2 = pts[maxi(0, i - 2)]
		var pb: Vector2 = pts[mini(n - 1, i + 2)]
		var tang: Vector2 = (pb - pa).normalized()
		var norm: Vector2 = Vector2(-tang.y, tang.x)
		var el: float = _erode_offset(i, float(seed_val), amp)
		var er: float = _erode_offset(i, float(seed_val) + 3.7, amp)
		left_pts.append(pts[i] + norm * (w_half + el))
		right_pts.append(pts[i] - norm * (w_half + er))

	var body_poly: Array[Vector2] = []
	for p in left_pts: body_poly.append(p)
	for i in range(right_pts.size() - 1, -1, -1): body_poly.append(right_pts[i])
	_make_ground_poly(origin, body_poly, tex_stone_body if is_stone else tex_dirt_body, z_body)

	# 仅放置细小草叶侵入道路边缘 + 极少量 C7 平石/碎石（绝不用大块黄褐色 C6 斑块！）
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val * 97 + 13
	for side_pts in [left_pts, right_pts]:
		var dist: float = 0.0
		var next_d: float = rng.randf_range(26.0, 48.0)
		for i in range(2, side_pts.size() - 2):
			dist += side_pts[i - 1].distance_to(side_pts[i])
			if dist < next_d:
				continue
			if rng.randf() < 0.72:
				_put_tuft(origin + side_pts[i], rng.randi(), z_body + 1, rng.randi() % 2 == 0)
			else:
				var pid: String = "c7_ground_detail_08" if (rng.randi() % 2 == 0) else "c7_ground_detail_01"
				_put_c(pid, origin + side_pts[i], z_body + 1, rng.randi() % 2 == 0)
			next_d = dist + rng.randf_range(34.0, 68.0)


func _build_organic_plaza(origin: Vector2, center: Vector2, rx: float, ry: float, seed_val: int) -> void:
	# P0: 像素级不规则侵蚀闭合广场（零等宽边框、零大块 C6 补丁！）
	var ctrl: Array = []
	var radii_mod: Array = [1.02, 0.95, 1.06, 0.94, 1.04, 0.92, 1.05, 0.95, 1.03, 0.97]
	for i in range(10):
		var ang: float = TAU * float(i) / 10.0
		ctrl.append(center + Vector2(cos(ang) * rx * float(radii_mod[i]), sin(ang) * ry * float(radii_mod[i])))
	var raw_pts: Array[Vector2] = _sample_catmull_rom(ctrl, 14, true)
	var eroded_pts: Array[Vector2] = []
	for i in range(raw_pts.size()):
		var dir: Vector2 = (raw_pts[i] - center).normalized()
		var e: float = _erode_offset(i, float(seed_val), 3.6)
		eroded_pts.append(raw_pts[i] + dir * e)
	_make_ground_poly(origin, eroded_pts, tex_stone_body, -15)

	# 沿侵蚀轮廓点缀细草叶侵入与极少量碎石（彻底消除大块黄褐色补丁感）
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val * 53 + 7
	var acc: float = 0.0
	var next_p: float = 22.0
	for i in range(1, eroded_pts.size()):
		acc += eroded_pts[i - 1].distance_to(eroded_pts[i])
		if acc < next_p:
			continue
		var dir: Vector2 = (eroded_pts[i] - center).normalized()
		if rng.randf() < 0.70:
			_put_tuft(origin + eroded_pts[i] - dir * 1.0, rng.randi(), -14, rng.randi() % 2 == 0)
		else:
			var pid: String = ["c7_ground_detail_01", "c7_ground_detail_08", "c7_ground_detail_06"][rng.randi() % 3]
			_put_c(pid, origin + eroded_pts[i] + dir * 6.0, -14, rng.randi() % 2 == 0)
		next_p = acc + rng.randf_range(34.0, 62.0)


func _put_b4(id: String, pos: Vector2) -> void:
	var it: Dictionary = b4[id]
	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	var off: Array = it["sprite_offset_uncentered"]
	s.offset = Vector2(float(off[0]), float(off[1]))
	s.position = pos
	ysort.add_child(s)


func _put_b5(id: String, pos: Vector2) -> void:
	var it: Dictionary = b5[id]
	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	var off: Array = it["sprite_offset_uncentered"]
	s.offset = Vector2(float(off[0]), float(off[1]))
	s.position = pos
	ysort.add_child(s)


# 01 & 02: 古树广场（320x224 完整 4x4 变体石板主体 + 像素级侵蚀边缘 + 细草叶侵入）
func _zone_ancient_tree_plaza(o: Vector2) -> void:
	# 南侧泥土小路放在石板广场下方 z=-16 并延伸入广场内部，消除斜向色块覆盖
	_build_curved_road(o, [Vector2(320, 310), Vector2(316, 386), Vector2(328, 464)], [44.0, 42.0, 40.0], false, -16, 21)
	_build_organic_plaza(o, Vector2(320, 224), 162.0, 114.0, 5621)
	_build_curved_road(o, [Vector2(20, 238), Vector2(118, 232), Vector2(180, 230)], [68.0, 72.0, 78.0], true, -15, 22)
	_build_curved_road(o, [Vector2(458, 228), Vector2(540, 224), Vector2(640, 234)], [76.0, 70.0, 66.0], true, -15, 23)
	_put_b4("ancient_tree", o + Vector2(304, 178))
	_put_b4("village_stele", o + Vector2(382, 188))
	_put_b4("village_well", o + Vector2(422, 222))
	_put_b4("stone_table", o + Vector2(216, 256))
	_put_c("c7_ground_detail_10", o + Vector2(156, 138), -13)
	_put_c("c7_ground_detail_07", o + Vector2(474, 290), -13)


# 03 (P1): 自然林间泥土小路（2~5px 像素级侵蚀 + 细草叶侵入 + 两端连接真实目的地，零矩形截断！）
func _zone_forest_dirt_path(o: Vector2) -> void:
	# 泥土小路 z=-16，西端自然汇入村口青石路与石灯，东端自然汇入林间古石空地与松竹
	_build_curved_road(o,
		[Vector2(76, 304), Vector2(174, 252), Vector2(292, 192), Vector2(416, 224), Vector2(548, 176)],
		[38.0, 44.0, 46.0, 40.0, 38.0], false, -16, 31)
	# 西端真实目的地：青石村口小坪 + 村口牌坊/石灯
	_build_organic_plaza(o, Vector2(62, 310), 44.0, 32.0, 5631)
	_put_b4("stone_lantern", o + Vector2(46, 280))
	# 东端真实目的地：林间青石休息空地 + 石桌 + 松竹林
	_build_organic_plaza(o, Vector2(562, 170), 46.0, 34.0, 5632)
	_put_b4("stone_table", o + Vector2(564, 172))
	_put_c("c7_ground_detail_17", o + Vector2(342, 282), -13)
	_put_c("c7_ground_detail_10", o + Vector2(246, 146), -13)
	_put_c("c7_ground_detail_11", o + Vector2(476, 258), -13)
	_put_b4("pine_tree", o + Vector2(126, 164))
	_put_b4("bamboo_clump", o + Vector2(448, 132))
	_put_b4("pine_tree", o + Vector2(536, 306))


# 04: 变宽商业街石板道路（66~92px 连续 4x4 变体石板 + 像素级侵蚀边缘 + 零大块黄褐补丁）
func _zone_commercial_street(o: Vector2) -> void:
	_build_curved_road(o,
		[Vector2(10, 236), Vector2(160, 210), Vector2(316, 200), Vector2(468, 224), Vector2(650, 212)],
		[72.0, 90.0, 86.0, 72.0, 66.0], true, -15, 41)
	_build_curved_road(o, [Vector2(316, 200), Vector2(322, 134), Vector2(310, 40)], [52.0, 46.0, 42.0], true, -15, 42)
	_put_c("c7_ground_detail_11", o + Vector2(210, 142), -13)
	_put_c("c7_ground_detail_08", o + Vector2(416, 274), -13)


# 05: 建筑与庭院融合（杂货铺 + 医馆连续石板庭院 + 泥土小径 z=-16 无斜向色块覆盖）
func _zone_building_courtyard(o: Vector2) -> void:
	# 建筑间泥土小径位于石板主街下方 z=-16，避免硬盖石板
	_build_curved_road(o, [Vector2(334, 260), Vector2(332, 196), Vector2(336, 118)], [38.0, 36.0, 34.0], false, -16, 51)
	_build_curved_road(o,
		[Vector2(10, 268), Vector2(180, 260), Vector2(340, 256), Vector2(500, 262), Vector2(650, 258)],
		[76.0, 80.0, 78.0, 76.0, 72.0], true, -15, 52)
	_build_organic_plaza(o, Vector2(198, 212), 78.0, 42.0, 5651)
	_build_organic_plaza(o, Vector2(466, 210), 78.0, 42.0, 5652)
	# 在泥土小径与石板主街交界放 2 枚平石做自然过渡
	_put_c("c7_ground_detail_08", o + Vector2(334, 218), -14)
	_put_b5("general_store", o + Vector2(198, 206))
	_put_b5("medical_hall", o + Vector2(466, 204))
	_put_c("c7_ground_detail_07", o + Vector2(294, 202), -13)
	_put_c("c7_ground_detail_10", o + Vector2(562, 208), -13)


# 06 (P3): 水磨坊入口泥土路与桥头石板路自然交界 + 完整保留 Batch-5.6B Rev2.1 水系与分层石桥
var bridge_zone_origin: Vector2
var bridge_pos: Vector2
func _zone_bridge_watermill(o: Vector2) -> void:
	bridge_zone_origin = o
	var west_ctrl: Array = [
		Vector2(216, 24), Vector2(204, 80), Vector2(240, 134), Vector2(276, 180),
		Vector2(282, 224), Vector2(272, 274), Vector2(228, 330), Vector2(188, 396), Vector2(192, 464)
	]
	var east_ctrl: Array = [
		Vector2(352, 24), Vector2(376, 80), Vector2(396, 134), Vector2(394, 180),
		Vector2(378, 224), Vector2(388, 276), Vector2(362, 332), Vector2(326, 396), Vector2(328, 464)
	]
	var west_pts: Array[Vector2] = _sample_catmull_rom(west_ctrl, 12, false)
	var east_pts: Array[Vector2] = _sample_catmull_rom(east_ctrl, 12, false)

	# 1. Batch-5.6B Rev2.1 完整水系（统一 4 FPS Polygon2D + 连续浅/深水带）
	var wp_arr: Array[Vector2] = []
	for p in west_pts: wp_arr.append(p)
	for i in range(east_pts.size() - 1, -1, -1): wp_arr.append(east_pts[i])
	_make_ground_poly(o, wp_arr, water_frame_texs[0], -14)

	var sw_pts := PackedVector2Array(); var se_pts := PackedVector2Array(); var core_pts := PackedVector2Array()
	for i in range(west_pts.size()):
		var span: Vector2 = east_pts[i] - west_pts[i]
		sw_pts.append(o + west_pts[i]); se_pts.append(o + east_pts[i]); core_pts.append(o + west_pts[i] + span * 0.24)
	for i in range(west_pts.size() - 1, -1, -1):
		var span: Vector2 = east_pts[i] - west_pts[i]
		sw_pts.append(o + west_pts[i] + span * 0.13); se_pts.append(o + east_pts[i] - span * 0.13); core_pts.append(o + east_pts[i] - span * 0.24)
	for bp in [sw_pts, se_pts]:
		var sp := Polygon2D.new(); sp.polygon = bp; sp.color = Color(0.28, 0.72, 0.68, 0.17); sp.z_index = -13; add_child(sp)
	var cp := Polygon2D.new(); cp.polygon = core_pts; cp.color = Color(0.04, 0.18, 0.24, 0.15); cp.z_index = -13; add_child(cp)

	_place_rev21_banks(o, west_pts, true)
	_place_rev21_banks(o, east_pts, false)

	bridge_pos = o + Vector2(332, 260)
	_add_segment_chain(o, west_pts, 204.0, 250.0)
	_add_segment_chain(o, east_pts, 204.0, 250.0)

	# 2. P3 核心修复：水磨坊入口泥土路位于石板主道下方 z=-16，绝不形成斜向矩形硬盖石板！
	_build_curved_road(o, [Vector2(194, 240), Vector2(210, 204), Vector2(232, 174)], [42.0, 44.0, 42.0], false, -16, 61)
	# 桥头东西连续 4x4 变体石板道路（z=-15，像素级侵蚀边缘与泥土路自然咬合！）
	_build_curved_road(o, [Vector2(10, 248), Vector2(146, 246), Vector2(256, 244)], [72.0, 74.0, 68.0], true, -15, 62)
	_build_curved_road(o, [Vector2(408, 244), Vector2(506, 248), Vector2(650, 238)], [68.0, 72.0, 68.0], true, -15, 63)
	# 在水磨坊泥土入口与石板交界处放 2 枚自然平石过渡
	_put_c("c7_ground_detail_01", o + Vector2(204, 208), -14)
	_put_c("c7_ground_detail_08", o + Vector2(224, 198), -14)

	# 3. 分层石桥 + 物理护栏导轨 + 水磨坊 & 旋转水车
	var bl: Dictionary = mb_root["bridge_layers"]
	var ba: Array = bl["anchor_px"]
	var bs := Sprite2D.new(); bs.texture = load(str(bl["back_and_deck_res"])); bs.centered = false
	bs.offset = Vector2(-float(ba[0]), -float(ba[1])); bs.position = bridge_pos; bs.z_index = -5; add_child(bs)
	var fs := Sprite2D.new(); fs.texture = load(str(bl["front_railing_res"])); fs.centered = false
	fs.offset = Vector2(-float(ba[0]), -float(ba[1]) + 8.0); fs.position = bridge_pos + Vector2(0, -8); ysort.add_child(fs)

	var rail_n: Array[Vector2] = []; var rail_s: Array[Vector2] = []
	for dp in bl["walkable_deck_centerline_local"]:
		var v := Vector2(float(dp[0]), float(dp[1]))
		rail_n.append(v + Vector2(0, -9)); rail_s.append(v + Vector2(0, 9))
	_add_segment_chain(bridge_pos, rail_n)
	_add_segment_chain(bridge_pos, rail_s)

	_put_b5("watermill", o + Vector2(246, 168))
	var ww := Sprite2D.new(); ww.texture = load(str(b4["waterwheel_wheel"]["res_path"]))
	ww.position = o + Vector2(304, 158); ysort.add_child(ww)

	_put_mb("prop_13", o + Vector2(262, 376), -6)
	_put_mb("prop_12", o + Vector2(236, 396), -6)
	_put_mb("prop_04", o + Vector2(158, 184), -6, true)
	_put_mb("prop_07", o + Vector2(174, 316), -6, true)
	_put_mb("prop_09", o + Vector2(422, 344), -6, true)


func _put_mb(id: String, pos: Vector2, z_ord: int = -8, to_ysort: bool = false) -> void:
	var it: Dictionary = mb[id]
	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	var anc: Array = it["anchor_px"]
	s.offset = Vector2(-float(anc[0]), -float(anc[1]))
	s.position = pos
	if to_ysort: ysort.add_child(s)
	else: s.z_index = z_ord; add_child(s)


func _place_rev21_banks(origin: Vector2, pts: Array[Vector2], is_west: bool) -> void:
	var acc: float = 0.0; var next_p: float = 6.0; var idx: int = 0
	for i in range(1, pts.size()):
		acc += pts[i - 1].distance_to(pts[i])
		if acc < next_p: continue
		var tang: Vector2 = (pts[mini(pts.size() - 1, i + 4)] - pts[maxi(0, i - 4)]).normalized()
		var id: String = ""; var step: float = 20.0; var off: Vector2 = Vector2(-5, 0) if is_west else Vector2(5, 0)
		if is_west:
			if tang.x > 0.30: id = "diag45_sw_01"; step = 16.0; off = Vector2(-5, 3)
			elif tang.x < -0.30: id = "diag45_nw_%02d" % ((idx % 5) + 1); step = 17.0; off = Vector2(-5, -2)
			else: id = "straight_w_%02d" % ((idx % 3) + 1); step = 34.0
		else:
			if tang.x > 0.30: id = "diag45_ne_%02d" % ((idx % 3) + 1); step = 17.0; off = Vector2(5, -2)
			elif tang.x < -0.30: id = "diag45_se_%02d" % ((idx % 3) + 1); step = 17.0; off = Vector2(5, 3)
			else: id = "straight_e_01"; step = 34.0
		_put_mb(id, origin + pts[i] + off, -8)
		idx += 1; next_p = acc + step


func _add_segment_chain(origin: Vector2, pts: Array[Vector2], skip_y0: float = -99999.0, skip_y1: float = -99999.0) -> void:
	var body := StaticBody2D.new(); body.position = origin; add_child(body)
	for i in range(pts.size() - 1):
		var my: float = (pts[i].y + pts[i + 1].y) * 0.5
		if my >= skip_y0 and my <= skip_y1: continue
		var cs := CollisionShape2D.new(); var seg := SegmentShape2D.new()
		seg.a = pts[i]; seg.b = pts[i + 1]; cs.shape = seg; body.add_child(cs)


func _spawn_player(pos: Vector2) -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.open(B2_META, FileAccess.READ).get_as_text())
	player = CharacterBody2D.new(); player.position = pos
	var cs := CollisionShape2D.new(); var c := CircleShape2D.new(); c.radius = 5.5; cs.shape = c; player.add_child(cs)
	player_sprite = Sprite2D.new(); player_sprite.texture = load(str(meta["spritesheet"]))
	player_sprite.hframes = 4; player_sprite.vframes = 5; player_sprite.centered = false
	var off: Array = meta["sprite_offset_uncentered"]
	player_sprite.offset = Vector2(float(off[0]), float(off[1])); player.add_child(player_sprite)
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
		facing_dir = d.normalized(); is_moving = true; walk_timer += (1.0 / 60.0) * 8.0
		player.velocity = facing_dir * speed; player.move_and_slide(); _update_player_frame()
		await get_tree().physics_frame
	is_moving = false; _update_player_frame()
	return player.position


func _shot(name: String, center: Vector2, zoom: float) -> void:
	camera.position = center; camera.zoom = Vector2(zoom, zoom)
	await _frames(5)
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(SHOT_DIR).path_join(name))
	print("[B56C_R21] saved ", name)


func _run_capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))

	# 物理碰撞回归测试
	player.position = Vector2(180, 236); await _frames(2)
	var p1 := await _walk_phys_to(Vector2(460, 236), 120.0, 180)
	results.append("古树广场穿行: end=%s zero_false_collision=%s" % [str(p1.round()), str(p1.x > 450)])

	player.position = Vector2(760 + 80, 290); await _frames(2)
	var p2 := await _walk_phys_to(Vector2(760 + 480, 200), 120.0, 260)
	results.append("林间泥土路穿行: end=%s zero_false_collision=%s" % [str(p2.round()), str(p2.x > 760 + 470)])

	player.position = bridge_zone_origin + Vector2(170, 334); await _frames(2)
	var p3 := await _walk_phys_to(bridge_zone_origin + Vector2(290, 334), 110.0, 90)
	results.append("桥南西岸Rev2.1样条阻挡: end=%s blocked=%s" % [str(p3.round()), str(p3.x < bridge_zone_origin.x + 235)])

	player.position = bridge_zone_origin + Vector2(140, 246); await _frames(2)
	await _walk_phys_to(bridge_pos + Vector2(-50, -28), 110.0, 120)
	await _walk_phys_to(bridge_pos + Vector2(0, -47), 110.0, 80)
	await _walk_phys_to(bridge_pos + Vector2(50, -31), 110.0, 80)
	var p4 := await _walk_phys_to(bridge_zone_origin + Vector2(500, 246), 110.0, 140)
	results.append("桥头石板路+石桥西->东过桥: end=%s pass=%s" % [str(p4.round()), str(p4.x > bridge_zone_origin.x + 490)])

	for r in results:
		print("[B56C_R21] ", r)

	# 6 张实机截图（第 7 张 Rev2 vs Rev2.1 对比图由 Python 拼合）
	player.position = Vector2(318, 236); facing_dir = Vector2.DOWN; _update_player_frame()
	await _shot("01_plaza_edge_detail_2x.png", Vector2(436, 286), 2.0)
	await _shot("02_ancient_tree_plaza_2x.png", Vector2(320, 224), 2.0)

	player.position = Vector2(760 + 292, 196); facing_dir = Vector2.RIGHT; _update_player_frame()
	await _shot("03_forest_path_2x.png", Vector2(760 + 320, 224), 2.0)

	player.position = Vector2(1520 + 316, 206); facing_dir = Vector2.RIGHT; _update_player_frame()
	await _shot("04_commercial_street_2x.png", Vector2(1520 + 320, 210), 2.0)

	player.position = Vector2(334, 560 + 258); facing_dir = Vector2.UP; _update_player_frame()
	await _shot("05_building_courtyard_2x.png", Vector2(332, 560 + 206), 2.0)

	player.position = bridge_pos + Vector2(0, -47); facing_dir = Vector2.RIGHT; _update_player_frame()
	await _shot("06_bridge_watermill_integration_2x.png", bridge_zone_origin + Vector2(320, 236), 2.0)

	var out := FileAccess.open(ProjectSettings.globalize_path(SHOT_DIR).path_join("collision_results.txt"), FileAccess.WRITE)
	out.store_string("\n".join(results))
	out.close()
	print("[B56C_R21] CAPTURE_COMPLETE")
	get_tree().quit(0)


func _frames(n: int) -> void:
	for _i in range(n):
		await RenderingServer.frame_post_draw
