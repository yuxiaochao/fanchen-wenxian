extends Node2D
## Batch-5.6C Rev2 三层地表施工重构独立验收场景
## Layer 1: Batch-3 Rev2 无条纹基础草地
## Layer 2: 连续石板/泥土主体（Polygon2D + 无缝平铺中心纹理 body_stone_seamless_32 / body_dirt_seamless_32）
## Layer 3: Batch-5.6C 边缘/碎石/苔藓/C6 仅用于外围自然侵蚀/C7 低密度点缀（严禁以 C6 代替 Layer 2）
## 完整保留 Batch-5.6C Rev1、Batch-5.6B Rev2.1 与正式青石村地图冻结状态

const META_56C: String = "res://assets/art_test/batch5_6/ground_transitions/batch5_6c_meta.json"
const META_56B21: String = "res://assets/art_test/batch5_6/riverbanks_rev2_1/batch5_6b_rev2_1_meta.json"
const BODY_STONE_TEX: String = "res://assets/art_test/batch5_6/ground_transitions_rev2/body_stone_seamless_32.png"
const BODY_DIRT_TEX: String = "res://assets/art_test/batch5_6/ground_transitions_rev2/body_dirt_seamless_32.png"
const B2_META: String = "res://assets/art_test/protagonist_batch2/protagonist_batch2_meta.json"
const B4_META: String = "res://assets/art_test/environment_batch4/batch4_meta.json"
const B5_META: String = "res://assets/art_test/buildings_batch5/batch5_meta.json"
const GRASS_TEX: String = "res://assets/tilesets/qingshi_stage_c/qingshi_grass_base.png"
const WATER_ANIM_TEX: String = "res://assets/tilesets/qingshi_stage_c/qingshi_water_anim_4f.png"
const SHOT_DIR: String = "res://docs/screenshots/batch5_6c_rev2"

var mc: Dictionary = {}
var mb_root: Dictionary = {}
var mb: Dictionary = {}
var b4: Dictionary = {}
var b5: Dictionary = {}
var tex_stone_body: Texture2D
var tex_dirt_body: Texture2D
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
	tex_stone_body = load(BODY_STONE_TEX)
	tex_dirt_body = load(BODY_DIRT_TEX)
	_init_water_frames()

	# Layer 1: Batch-3 Rev2 基础草地
	_build_grass_bg(Rect2(-64, -64, 2800, 1800))
	ysort = Node2D.new()
	ysort.y_sort_enabled = true
	add_child(ysort)
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()

	_zone_pure_stone_plaza(Vector2(0, 0))          # 01, 07, 08
	_zone_ancient_tree_plaza(Vector2(760, 0))      # 02
	_zone_commercial_street(Vector2(1520, 0))      # 03
	_zone_forest_dirt_path(Vector2(0, 560))        # 04
	_zone_building_courtyard(Vector2(760, 560))    # 05
	_zone_bridge_watermill(Vector2(1520, 560))     # 06
	_spawn_player(Vector2(1080, 240))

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
	rng.seed = 5632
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


func _sample_catmull_rom(ctrl: Array, steps_per_seg: int = 12, closed: bool = false) -> Array[Vector2]:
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


func _make_ground_poly(origin: Vector2, pts: Array[Vector2], tex: Texture2D, z_ord: int, tint: Color = Color.WHITE) -> Polygon2D:
	var poly := Polygon2D.new()
	var pv := PackedVector2Array()
	for p in pts:
		pv.append(origin + p)
	poly.polygon = pv
	poly.texture = tex
	poly.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	poly.color = tint
	poly.z_index = z_ord
	add_child(poly)
	return poly


func _build_curved_road(origin: Vector2, ctrl: Array, widths: Array, is_stone: bool, z_body: int = -15) -> void:
	var pts: Array[Vector2] = _sample_catmull_rom(ctrl, 12, false)
	var n: int = pts.size()
	var left_pts: Array[Vector2] = []
	var right_pts: Array[Vector2] = []
	var sh_l: Array[Vector2] = []
	var sh_r: Array[Vector2] = []
	for i in range(n):
		var frac: float = float(i) / float(maxi(1, n - 1)) * float(widths.size() - 1)
		var wi: int = mini(int(frac), widths.size() - 2)
		var w_half: float = lerpf(float(widths[wi]), float(widths[wi + 1]), frac - float(wi)) * 0.5
		var pa: Vector2 = pts[maxi(0, i - 2)]
		var pb: Vector2 = pts[mini(n - 1, i + 2)]
		var tang: Vector2 = (pb - pa).normalized()
		var norm: Vector2 = Vector2(-tang.y, tang.x)
		left_pts.append(pts[i] + norm * w_half)
		right_pts.append(pts[i] - norm * w_half)
		sh_l.append(pts[i] + norm * (w_half + 4.5))
		sh_r.append(pts[i] - norm * (w_half + 4.5))

	# 外缘柔和土草肩（消除生硬切边，保持完全平面感）
	var sh_poly: Array[Vector2] = []
	for p in sh_l: sh_poly.append(p)
	for i in range(sh_r.size() - 1, -1, -1): sh_poly.append(sh_r[i])
	_make_ground_poly(origin, sh_poly, tex_dirt_body, z_body - 1, Color(0.86, 0.90, 0.78, 0.62))

	# Layer 2: 连续无缝石板/泥土主体
	var body_poly: Array[Vector2] = []
	for p in left_pts: body_poly.append(p)
	for i in range(right_pts.size() - 1, -1, -1): body_poly.append(right_pts[i])
	_make_ground_poly(origin, body_poly, tex_stone_body if is_stone else tex_dirt_body, z_body)

	# Layer 3: 沿曲线外缘非均匀点缀少量自然侵蚀贴片（绝不均匀重复，绝不代替主体）
	var rng := RandomNumberGenerator.new()
	rng.seed = int(origin.x * 3 + origin.y * 7) + (11 if is_stone else 29)
	for side_pts in [left_pts, right_pts]:
		var dist: float = 0.0
		var next_d: float = rng.randf_range(38.0, 68.0)
		for i in range(1, side_pts.size() - 1):
			dist += side_pts[i - 1].distance_to(side_pts[i])
			if dist < next_d:
				continue
			if is_stone:
				var sid: String = ["c6_irregular_patch_05", "c6_irregular_patch_04", "c7_ground_detail_01"][rng.randi() % 3]
				_put_c(sid, origin + side_pts[i], z_body + 1, rng.randi() % 2 == 0)
			else:
				var did: String = ["c7_ground_detail_08", "c7_ground_detail_07", "c6_irregular_patch_08"][rng.randi() % 3]
				_put_c(did, origin + side_pts[i], z_body + 1, rng.randi() % 2 == 0)
			next_d = dist + rng.randf_range(64.0, 118.0)


func _build_organic_plaza(origin: Vector2, center: Vector2, rx: float, ry: float, seed_val: int) -> void:
	# ~320x224px 不规则有机轮廓石板广场（Catmull-Rom 闭合曲线，绝非矩形或零散孤岛！）
	var ctrl: Array = []
	var radii_mod: Array = [1.02, 0.96, 1.06, 0.94, 1.04, 0.92, 1.05, 0.95, 1.03, 0.97]
	for i in range(10):
		var ang: float = TAU * float(i) / 10.0
		var rm: float = float(radii_mod[i])
		ctrl.append(center + Vector2(cos(ang) * rx * rm, sin(ang) * ry * rm))
	var loop_pts: Array[Vector2] = _sample_catmull_rom(ctrl, 10, true)

	# 外缘 5px 土草过渡肩
	var outer_pts: Array[Vector2] = []
	for p in loop_pts:
		var dir: Vector2 = (p - center).normalized()
		outer_pts.append(p + dir * 5.0)
	_make_ground_poly(origin, outer_pts, tex_dirt_body, -16, Color(0.84, 0.90, 0.76, 0.65))
	# Layer 2: 连续无缝石板主体
	_make_ground_poly(origin, loop_pts, tex_stone_body, -15)

	# Layer 3: 外围局部自然侵蚀（C6 仅作外缘局部点缀 + C7 少量平石）
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var acc: float = 0.0
	var next_p: float = 28.0
	for i in range(1, loop_pts.size()):
		acc += loop_pts[i - 1].distance_to(loop_pts[i])
		if acc < next_p:
			continue
		var dir: Vector2 = (loop_pts[i] - center).normalized()
		var id: String = ["c6_irregular_patch_04", "c6_irregular_patch_05", "c6_irregular_patch_10"][rng.randi() % 3]
		_put_c(id, origin + loop_pts[i] + dir * 2.0, -14, rng.randi() % 2 == 0)
		if rng.randf() < 0.45:
			_put_c("c7_ground_detail_01" if (rng.randi() % 2 == 0) else "c7_ground_detail_08", origin + loop_pts[i] + dir * 22.0, -13)
		next_p = acc + rng.randf_range(68.0, 108.0)


func _put_c(id: String, pos: Vector2, z_ord: int = -12, flip_h: bool = false) -> Sprite2D:
	var it: Dictionary = mc[id]
	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	s.flip_h = flip_h
	var anc: Array = it["anchor_px"]
	s.offset = Vector2(-float(anc[0]), -float(anc[1]))
	s.position = pos
	s.z_index = z_ord
	add_child(s)
	return s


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


# 01, 07, 08: 纯净 320x224 完整石板广场（检验三层地表与边缘融合）
func _zone_pure_stone_plaza(o: Vector2) -> void:
	_build_organic_plaza(o, Vector2(320, 220), 160.0, 112.0, 5601)
	# 向西/向东自然接出一条 68px 连续石板路，验证广场与道路融合
	_build_curved_road(o, [Vector2(40, 224), Vector2(120, 220), Vector2(184, 220)], [68.0, 72.0, 76.0], true, -15)
	_build_curved_road(o, [Vector2(456, 220), Vector2(536, 214), Vector2(612, 226)], [76.0, 70.0, 64.0], true, -15)


# 02: 完整古树广场（320x224 完整主体 + 宽敞中心活动区 + 古树/石碑/水井/石桌统一构图）
func _zone_ancient_tree_plaza(o: Vector2) -> void:
	_build_organic_plaza(o, Vector2(320, 224), 162.0, 114.0, 5602)
	_build_curved_road(o, [Vector2(40, 238), Vector2(124, 232), Vector2(180, 230)], [70.0, 74.0, 80.0], true, -15)
	_build_curved_road(o, [Vector2(458, 228), Vector2(540, 224), Vector2(620, 236)], [76.0, 70.0, 66.0], true, -15)
	_build_curved_road(o, [Vector2(320, 324), Vector2(316, 390), Vector2(328, 456)], [48.0, 44.0, 42.0], false, -15)
	# 广场核心地标围绕宽敞中央活动区合理布局
	_put_b4("ancient_tree", o + Vector2(304, 178))
	_put_b4("village_stele", o + Vector2(382, 188))
	_put_b4("village_well", o + Vector2(422, 222))
	_put_b4("stone_table", o + Vector2(216, 256))
	_put_c("c7_ground_detail_10", o + Vector2(162, 144), -13)
	_put_c("c7_ground_detail_07", o + Vector2(464, 286), -13)


# 03: 连续商业街石板道路（宽 64~96px，Catmull-Rom 柔和弯曲）
func _zone_commercial_street(o: Vector2) -> void:
	_build_curved_road(o,
		[Vector2(36, 236), Vector2(160, 210), Vector2(316, 200), Vector2(468, 224), Vector2(610, 212)],
		[72.0, 92.0, 88.0, 72.0, 66.0], true, -15)
	# 向北分出一条 44px 支路
	_build_curved_road(o, [Vector2(316, 200), Vector2(322, 134), Vector2(310, 66)], [52.0, 46.0, 42.0], true, -15)
	_put_c("c7_ground_detail_11", o + Vector2(210, 142), -13)
	_put_c("c7_ground_detail_08", o + Vector2(416, 272), -13)


# 04: 连续弯曲林间泥土小路（宽 32~48px，无缝泥土主体 + 松竹林地）
func _zone_forest_dirt_path(o: Vector2) -> void:
	_build_curved_road(o,
		[Vector2(42, 310), Vector2(158, 256), Vector2(286, 190), Vector2(412, 222), Vector2(544, 178), Vector2(616, 152)],
		[38.0, 44.0, 46.0, 40.0, 36.0, 34.0], false, -15)
	_put_c("c7_ground_detail_17", o + Vector2(342, 278), -13)
	_put_c("c7_ground_detail_10", o + Vector2(246, 148), -13)
	_put_c("c7_ground_detail_11", o + Vector2(474, 256), -13)
	_put_b4("pine_tree", o + Vector2(126, 166))
	_put_b4("bamboo_clump", o + Vector2(448, 134))
	_put_b4("pine_tree", o + Vector2(536, 304))


# 05: 建筑与庭院融合（杂货铺 + 医馆连续石板前庭自然连入 76px 主街）
func _zone_building_courtyard(o: Vector2) -> void:
	# 76px 连续商业主街
	_build_curved_road(o,
		[Vector2(28, 268), Vector2(180, 260), Vector2(340, 256), Vector2(500, 262), Vector2(630, 258)],
		[76.0, 80.0, 78.0, 76.0, 72.0], true, -15)
	# 杂货铺连续前庭 + 医馆连续前庭（Layer 2 连续石板主体，无缝汇入主街）
	_build_organic_plaza(o, Vector2(198, 212), 78.0, 42.0, 5605)
	_build_organic_plaza(o, Vector2(466, 210), 78.0, 42.0, 5606)
	# 两栋建筑之间连一条 36px 泥土小径
	_build_curved_road(o, [Vector2(334, 258), Vector2(332, 196), Vector2(336, 146)], [38.0, 36.0, 34.0], false, -16)
	_put_b5("general_store", o + Vector2(198, 206))
	_put_b5("medical_hall", o + Vector2(466, 204))
	_put_c("c7_ground_detail_07", o + Vector2(294, 202), -13)
	_put_c("c7_ground_detail_10", o + Vector2(562, 208), -13)


# 06: 完整复用 Batch-5.6B Rev2.1 共享样条水系 + 分层石桥 + 水磨坊 + 桥头连续石板/泥土路
var bridge_zone_origin: Vector2
var bridge_pos: Vector2
func _zone_bridge_watermill(o: Vector2) -> void:
	bridge_zone_origin = o
	# 完整复用 Batch-5.6B Rev2.1 Catmull-Rom 共享样条水系（严禁简化！）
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

	# 1. 统一 4 FPS 动态水体 Polygon2D + 连续曲线浅水/深水带（Rev2.1 标准）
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

	# 2. 沿同一套样条密铺 Rev2.1 剥离水体后的连续四向河岸
	_place_rev21_banks(o, west_pts, true)
	_place_rev21_banks(o, east_pts, false)

	# 3. 共享样条物理河岸碰撞（石桥口留通道）
	bridge_pos = o + Vector2(332, 260)
	_add_segment_chain(o, west_pts, 204.0, 250.0)
	_add_segment_chain(o, east_pts, 204.0, 250.0)

	# 4. 桥头连续石板道路（西岸 72px -> 石桥西台阶；东岸石桥东台阶 -> 70px 东道）+ 水磨坊 42px 连续土路入口！
	_build_curved_road(o, [Vector2(40, 248), Vector2(146, 246), Vector2(256, 244)], [72.0, 74.0, 68.0], true, -15)
	_build_curved_road(o, [Vector2(408, 244), Vector2(506, 248), Vector2(616, 238)], [68.0, 72.0, 68.0], true, -15)
	_build_curved_road(o, [Vector2(188, 244), Vector2(212, 206), Vector2(236, 174)], [42.0, 44.0, 42.0], false, -15)

	# 5. 分层石桥（Rev2.1） + 真实桥面物理护栏导轨 + 水磨坊 & 旋转水车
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

	# 远岸自然点缀（绝不遮挡水线）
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
	var rng := RandomNumberGenerator.new()
	rng.seed = 20265631 if is_west else 20265632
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
	print("[B56C_R2] saved ", name)


func _run_capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))

	# 真实主角行走与碰撞测试
	# 1. 古树广场中心自由穿行（零误碰撞）
	player.position = Vector2(760 + 180, 236)
	await _frames(2)
	var p_plaza := await _walk_phys_to(Vector2(760 + 460, 236), 120.0, 180)
	results.append("古树广场三层地表穿行: end=%s zero_false_collision=%s" % [str(p_plaza.round()), str(p_plaza.x > 760 + 450)])

	# 2. 林间泥土路穿行（零误碰撞）
	player.position = Vector2(80, 560 + 286)
	await _frames(2)
	var p_forest := await _walk_phys_to(Vector2(420, 560 + 216), 120.0, 220)
	results.append("林间连续泥土路穿行: end=%s zero_false_collision=%s" % [str(p_forest.round()), str(p_forest.x > 410)])

	# 3. 桥头石板路 + 分层石桥西->东真实物理过桥 + 西岸河岸阻挡
	player.position = bridge_zone_origin + Vector2(170, 334)
	await _frames(2)
	var p_blk := await _walk_phys_to(bridge_zone_origin + Vector2(290, 334), 110.0, 90)
	results.append("桥南西岸Rev2.1样条阻挡: end=%s blocked=%s" % [str(p_blk.round()), str(p_blk.x < bridge_zone_origin.x + 235)])

	player.position = bridge_zone_origin + Vector2(140, 246)
	await _frames(2)
	await _walk_phys_to(bridge_pos + Vector2(-50, -28), 110.0, 120)
	await _walk_phys_to(bridge_pos + Vector2(0, -47), 110.0, 80)
	await _walk_phys_to(bridge_pos + Vector2(50, -31), 110.0, 80)
	var p_east := await _walk_phys_to(bridge_zone_origin + Vector2(500, 246), 110.0, 140)
	results.append("桥头石板路+石桥西->东过桥: end=%s pass=%s" % [str(p_east.round()), str(p_east.x > bridge_zone_origin.x + 490)])

	for r in results:
		print("[B56C_R2] ", r)

	# 拍摄全部 8 张实机截图（第 9 张 Rev1 vs Rev2 对比图由 Python 拼合）
	player.position = Vector2(320, 224); facing_dir = Vector2.DOWN; _update_player_frame()
	await _shot("01_continuous_stone_plaza_2x.png", Vector2(320, 220), 2.0)
	await _shot("07_ground_edge_detail_1x.png", Vector2(320, 220), 1.0)
	await _shot("08_ground_edge_detail_2x.png", Vector2(440, 280), 2.0)

	player.position = Vector2(760 + 318, 236); facing_dir = Vector2.DOWN; _update_player_frame()
	await _shot("02_ancient_tree_plaza_2x.png", Vector2(760 + 320, 224), 2.0)

	player.position = Vector2(1520 + 316, 206); facing_dir = Vector2.RIGHT; _update_player_frame()
	await _shot("03_continuous_commercial_street_2x.png", Vector2(1520 + 320, 210), 2.0)

	player.position = Vector2(286, 560 + 194); facing_dir = Vector2.RIGHT; _update_player_frame()
	await _shot("04_continuous_forest_path_2x.png", Vector2(320, 560 + 220), 2.0)

	player.position = Vector2(760 + 334, 560 + 258); facing_dir = Vector2.UP; _update_player_frame()
	await _shot("05_building_courtyard_2x.png", Vector2(760 + 332, 560 + 206), 2.0)

	player.position = bridge_pos + Vector2(0, -47); facing_dir = Vector2.RIGHT; _update_player_frame()
	await _shot("06_bridge_watermill_integration_2x.png", bridge_zone_origin + Vector2(320, 236), 2.0)

	var out := FileAccess.open(ProjectSettings.globalize_path(SHOT_DIR).path_join("collision_results.txt"), FileAccess.WRITE)
	out.store_string("\n".join(results))
	out.close()
	print("[B56C_R2] CAPTURE_COMPLETE")
	get_tree().quit(0)


func _frames(n: int) -> void:
	for _i in range(n):
		await RenderingServer.frame_post_draw
