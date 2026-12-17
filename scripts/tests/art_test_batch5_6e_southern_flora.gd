extends Node2D
## Batch-5.6E 南部植被与环境独立验收场景
## 覆盖：西南农田边柿树林、南部阔叶林与林间草径、东南溪弯水岸植被 + 山脚灌木点缀、全区 1x 南部全景、树前/树后 Y-Sort 遮挡、5 项真实 move_and_slide() 碰撞测试与 6 秒绕树实机录像
## 严格不修改正式青石村地图、正式 TileSet 或业务逻辑

const META_56E: String = "res://assets/art_test/batch5_6/southern_flora/batch5_6e_meta.json"
const META_56A_R1: String = "res://assets/art_test/batch5_6/fences/batch5_6a_meta.json"
const META_56A_R2: String = "res://assets/art_test/batch5_6/fences_rev2/batch5_6a_rev2_meta.json"
const META_56B_R21: String = "res://assets/art_test/batch5_6/riverbanks_rev2_1/batch5_6b_rev2_1_meta.json"
const META_56D: String = "res://assets/art_test/batch5_6/mountain_ridges/batch5_6d_meta.json"
const B2_META: String = "res://assets/art_test/protagonist_batch2/protagonist_batch2_meta.json"
const BODY_DIRT_32: String = "res://assets/art_test/batch5_6/ground_transitions_rev2_1/body_dirt_seamless_32.png"
const TUFT_DIR: String = "res://assets/art_test/batch5_6/ground_transitions_rev2_1/"
const FARM_DIR: String = "res://assets/art_test/batch5_5/farmland/"
const GRASS_TEX: String = "res://assets/tilesets/qingshi_stage_c/qingshi_grass_base.png"
const WATER_ANIM_TEX: String = "res://assets/tilesets/qingshi_stage_c/qingshi_water_anim_4f.png"
const SHOT_DIR: String = "res://docs/screenshots/batch5_6e"

var me: Dictionary = {}
var fa1: Dictionary = {}
var fa2: Dictionary = {}
var mb: Dictionary = {}
var md: Dictionary = {}
var tuft_texs: Array[Texture2D] = []
var water_frame_texs: Array[ImageTexture] = []
var water_poly: Polygon2D = null
var water_time: float = 0.0

var ysort: Node2D
var camera: Camera2D
var player: CharacterBody2D
var player_sprite: Sprite2D
var facing_dir: Vector2 = Vector2.DOWN
var walk_timer: float = 0.0
var is_moving: bool = false
var results: Array[String] = []


func _ready() -> void:
	me = JSON.parse_string(FileAccess.open(META_56E, FileAccess.READ).get_as_text())["items"]
	fa1 = JSON.parse_string(FileAccess.open(META_56A_R1, FileAccess.READ).get_as_text())["items"]
	fa2 = JSON.parse_string(FileAccess.open(META_56A_R2, FileAccess.READ).get_as_text())["items"]
	mb = JSON.parse_string(FileAccess.open(META_56B_R21, FileAccess.READ).get_as_text())["items"]
	md = JSON.parse_string(FileAccess.open(META_56D, FileAccess.READ).get_as_text())["items"]
	for i in range(1, 5):
		tuft_texs.append(load(TUFT_DIR + "micro_grass_tuft_%02d.png" % i))
	_init_water_frames()

	_build_grass_bg(Rect2(-96, -96, 1472, 912))
	ysort = Node2D.new()
	ysort.y_sort_enabled = true
	add_child(ysort)

	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()

	_build_zone_sw_farmland()
	_build_zone_woodland_path()
	_build_zone_broadleaf_woodland()
	_build_zone_se_creek_and_flora()
	_spawn_player(Vector2(604, 266))

	var args: PackedStringArray = OS.get_cmdline_user_args()
	if "--capture" in args:
		call_deferred("_run_capture")
	elif "--record-video" in args:
		call_deferred("_run_record_video")


func _init_water_frames() -> void:
	var src_img: Image = (load(WATER_ANIM_TEX) as Texture2D).get_image()
	for i in range(4):
		var sub := Image.create(32, 32, false, src_img.get_format())
		sub.blit_rect(src_img, Rect2i(i * 32, 0, 32, 32), Vector2i.ZERO)
		water_frame_texs.append(ImageTexture.create_from_image(sub))


func _process(delta: float) -> void:
	water_time += delta
	if water_poly != null and water_frame_texs.size() == 4:
		var idx: int = int(floor(water_time * 4.0)) % 4
		water_poly.texture = water_frame_texs[idx]


func _build_grass_bg(r: Rect2) -> void:
	var tex: Texture2D = load(GRASS_TEX)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5650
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


func _put_flora(id: String, pos: Vector2, flip_h: bool = false) -> Node2D:
	var it: Dictionary = me[id]
	var blocks: bool = bool(it["blocks_movement"])
	var root: Node2D = StaticBody2D.new() if blocks else Node2D.new()
	root.position = pos.round()

	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	var anc: Array = it["anchor_px"]
	var sz: Array = it["size"]
	if flip_h:
		s.flip_h = true
		s.offset = Vector2(-(float(sz[0]) - float(anc[0])), -float(anc[1]))
	else:
		s.offset = Vector2(-float(anc[0]), -float(anc[1]))
	root.add_child(s)

	if blocks:
		var csz: Array = it["collision_size"]
		var cw: float = float(csz[0])
		var ch: float = float(csz[1])
		if cw > 0.0 and ch > 0.0:
			var cs := CollisionShape2D.new()
			var rs := RectangleShape2D.new()
			rs.size = Vector2(cw, ch)
			cs.shape = rs
			# 碰撞体紧贴树干/灌木/岩石脚底锚点上方，树冠绝不阻挡玩家
			cs.position = Vector2(0.0, -ch * 0.5)
			root.add_child(cs)

	var kind: String = str(it["kind"])
	if kind == "grass":
		# 地面小草与野花贴地无碰撞，置于地表装饰层（始终在人物脚底下方）
		root.z_index = -4
		add_child(root)
	else:
		ysort.add_child(root)
	return root


func _put_fence(dict: Dictionary, id: String, pos: Vector2) -> void:
	var it: Dictionary = dict[id]
	var body := StaticBody2D.new()
	body.position = pos.round()
	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	var anc: Array = it["anchor_px"]
	s.offset = Vector2(-float(anc[0]), -float(anc[1]))
	body.add_child(s)
	var cr: Array = it["collision_rect"]
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(maxf(float(cr[2]) - 2.0, 4.0), maxf(float(cr[3]), 6.0))
	cs.shape = rs
	cs.position = Vector2(float(cr[0]) + float(cr[2]) * 0.5, float(cr[1]) + float(cr[3]) * 0.5)
	body.add_child(cs)
	ysort.add_child(body)


func _sample_catmull_rom(ctrl: Array, steps_per_seg: int = 12) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var n: int = ctrl.size()
	for i in range(n - 1):
		var p0: Vector2 = ctrl[maxi(0, i - 1)]
		var p1: Vector2 = ctrl[i]
		var p2: Vector2 = ctrl[i + 1]
		var p3: Vector2 = ctrl[mini(n - 1, i + 2)]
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
	out.append(ctrl[n - 1])
	return out


func _erode_offset(idx: int, seed_f: float, amp_px: float) -> float:
	var v: float = sin(float(idx) * 0.85 + seed_f) * 0.45 \
		+ sin(float(idx) * 2.15 + seed_f * 1.7) * 0.35 \
		+ cos(float(idx) * 4.3 + seed_f * 0.6) * 0.20
	return round(v * amp_px)


# ============================================================
# 区域 1：西南农田边缘 + 小型柿树林（复用冻结的 Batch-5.6A 围栏）
# ============================================================
func _build_zone_sw_farmland() -> void:
	var fo := Vector2(96, 176)  # 7x6 农田：x=96..320, y=176..368
	var soil: Texture2D = load(FARM_DIR + "farm_soil_h.png")
	var wheat: Texture2D = load(FARM_DIR + "farm_wheat_tile.png")
	var cab: Texture2D = load(FARM_DIR + "farm_cabbage_tile.png")
	for ty in range(6):
		for tx in range(7):
			var s := Sprite2D.new()
			if ty <= 1 and tx <= 2:
				s.texture = wheat
			elif ty >= 4 and tx <= 2:
				s.texture = cab
			elif ty % 2 == 1 and tx >= 4:
				s.texture = cab
			else:
				s.texture = soil
			s.centered = false
			s.position = fo + Vector2(tx * 32, ty * 32)
			s.z_index = -10
			add_child(s)

	var w: float = 7.0 * 32.0  # 224
	var h: float = 6.0 * 32.0  # 192
	# 北边：Rev1 东西向
	_put_fence(fa1, "fence_h_long_a", fo + Vector2(32, 0))
	_put_fence(fa1, "fence_h_long_a", fo + Vector2(96, 0))
	_put_fence(fa1, "fence_h_long_a", fo + Vector2(160, 0))
	_put_fence(fa1, "fence_u_short", fo + Vector2(209, 0))
	# 西边：Rev2 南北向
	for i in range(5):
		_put_fence(fa2, "fence_v_3post", fo + Vector2(-2, 38 + i * 38))
	# 东边：上 2 段 + 中间开放入口 (y=250..288，中心 y=268) + 下 2 段
	_put_fence(fa2, "fence_v_3post", fo + Vector2(w + 2, 36))
	_put_fence(fa2, "fence_v_3post", fo + Vector2(w + 2, 74))
	_put_fence(fa2, "fence_v_3post", fo + Vector2(w + 2, 156))
	_put_fence(fa2, "fence_v_3post", fo + Vector2(w + 2, 190))
	# 南边：SW/SE 转角 + Rev1 东西向
	_put_fence(fa2, "corner_sw_a", fo + Vector2(8, h + 2))
	_put_fence(fa2, "corner_se_a", fo + Vector2(w - 8, h + 2))
	_put_fence(fa1, "fence_h_long_a", fo + Vector2(60, h + 2))
	_put_fence(fa1, "fence_h_long_a", fo + Vector2(124, h + 2))
	_put_fence(fa1, "fence_u_short", fo + Vector2(174, h + 2))

	# 农田边缘小型柿树林（严格避开东侧入口，保留农田视野）
	_put_flora("persimmon", Vector2(76, 158))
	_put_flora("sapling", Vector2(168, 146))
	_put_flora("persimmon", Vector2(266, 154), true)
	_put_flora("persimmon", Vector2(44, 286))
	_put_flora("tea_shrub", Vector2(56, 356))
	_put_flora("persimmon", Vector2(92, 434))
	_put_flora("sapling", Vector2(172, 444))
	_put_flora("persimmon", Vector2(266, 456), true)
	_put_flora("tea_shrub", Vector2(318, 430))
	_put_flora("elm", Vector2(34, 492))
	_put_flora("camphor", Vector2(142, 542))
	_put_flora("oak", Vector2(278, 566))

	# 农田边可通行野花与结籽草
	_put_flora("daisies", Vector2(128, 398))
	_put_flora("daisies", Vector2(226, 394))
	_put_flora("daisies", Vector2(352, 240))
	_put_flora("daisies", Vector2(358, 338))
	_put_flora("seed_grass", Vector2(64, 466))
	_put_flora("seed_grass", Vector2(342, 396))


# ============================================================
# 区域 2A：连通西南农田入口 -> 南部阔叶林 -> 东南溪岸的清晰可通行草径
# （复用冻结的 Batch-5.6C Rev2.1 像素侵蚀泥土路）
# ============================================================
func _build_zone_woodland_path() -> void:
	var ctrl: Array = [
		Vector2(304, 268),
		Vector2(374, 276),
		Vector2(452, 310),
		Vector2(538, 344),
		Vector2(636, 348),
		Vector2(736, 326),
		Vector2(828, 304),
		Vector2(906, 298)
	]
	var center: Array[Vector2] = _sample_catmull_rom(ctrl, 12)
	var left_pts: Array[Vector2] = []
	var right_pts: Array[Vector2] = []
	var n: int = center.size()
	for i in range(n):
		var pa: Vector2 = center[maxi(0, i - 1)]
		var pb: Vector2 = center[mini(n - 1, i + 1)]
		var tang: Vector2 = (pb - pa).normalized()
		var norm: Vector2 = Vector2(-tang.y, tang.x)
		var t: float = float(i) / float(maxi(1, n - 1))
		var half_w: float = 18.0 + sin(t * PI * 2.0) * 2.0
		# 东端自然收窄融入溪岸草地，消除平直矩形截断
		if t > 0.84:
			var k: float = (t - 0.84) / 0.16
			half_w = lerpf(half_w, 3.0, k * k)
		var e_l: float = _erode_offset(i, 1.3, 3.0)
		var e_r: float = _erode_offset(i, 4.7, 3.0)
		left_pts.append((center[i] + norm * maxf(2.0, half_w + e_l)).round())
		right_pts.append((center[i] - norm * maxf(2.0, half_w + e_r)).round())

	var poly_pts := PackedVector2Array()
	for p in left_pts:
		poly_pts.append(p)
	for i in range(right_pts.size() - 1, -1, -1):
		poly_pts.append(right_pts[i])

	var dirt_poly := Polygon2D.new()
	dirt_poly.polygon = poly_pts
	dirt_poly.texture = load(BODY_DIRT_32)
	dirt_poly.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	dirt_poly.z_index = -11
	add_child(dirt_poly)

	# 沿小径边缘稀疏点缀 Batch-5.6C Rev2.1 微型草簇，自然破边
	var rng := RandomNumberGenerator.new()
	rng.seed = 5652
	for i in range(4, n - 4, 7):
		for side in [left_pts[i], right_pts[i]]:
			if rng.randf() < 0.65:
				var ts := Sprite2D.new()
				ts.texture = tuft_texs[rng.randi() % tuft_texs.size()]
				ts.position = side + Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-2.0, 2.0))
				ts.z_index = -9
				add_child(ts)


# ============================================================
# 区域 2B：南部阔叶林（疏密变化 + 树前/树后 Y-Sort 留白）
# ============================================================
func _build_zone_broadleaf_woodland() -> void:
	# 北侧树林（中等疏密，oak 位于 (604, 248) 作为主测 Y-Sort / 绕树录像样板树，前后留足开阔草地）
	_put_flora("camphor", Vector2(456, 232))
	_put_flora("sapling", Vector2(516, 178))
	_put_flora("hedge", Vector2(408, 162))
	_put_flora("oak", Vector2(604, 248))
	_put_flora("elm", Vector2(738, 224))
	_put_flora("sapling", Vector2(812, 236))
	_put_flora("tea_shrub", Vector2(398, 250))
	_put_flora("tea_shrub", Vector2(688, 244))
	_put_flora("camphor", Vector2(666, 134), true)
	_put_flora("elm", Vector2(798, 136))

	# 南侧树林（前密后疏、带苔藓倒木与树篱层次，不堵死中央草径）
	_put_flora("moss_log", Vector2(436, 376))
	_put_flora("hedge", Vector2(548, 424))
	_put_flora("sapling", Vector2(656, 408))
	_put_flora("tea_shrub", Vector2(704, 386))
	_put_flora("camphor", Vector2(468, 488))
	_put_flora("elm", Vector2(598, 520))
	_put_flora("oak", Vector2(736, 490), true)
	_put_flora("sapling", Vector2(382, 466))
	_put_flora("tea_shrub", Vector2(806, 446))
	_put_flora("persimmon", Vector2(518, 602))
	_put_flora("camphor", Vector2(674, 616), true)
	_put_flora("elm", Vector2(822, 588))

	# 可通行地面植被（daisies & seed_grass，零碰撞；部分直接分布在路径旁供物理穿越测试）
	_put_flora("daisies", Vector2(498, 354))
	_put_flora("seed_grass", Vector2(566, 366))
	_put_flora("seed_grass", Vector2(458, 344))
	_put_flora("daisies", Vector2(616, 316))
	_put_flora("seed_grass", Vector2(646, 374))
	_put_flora("seed_grass", Vector2(726, 350))
	_put_flora("daisies", Vector2(764, 360))
	_put_flora("seed_grass", Vector2(526, 266))
	_put_flora("daisies", Vector2(660, 276))


# ============================================================
# 区域 3：东南溪弯 + 水岸植被（复用冻结的 Batch-5.6B Rev2.1 共享样条水系）+ 少量山脚灌木点缀
# ============================================================
func _put_bank(id: String, pos: Vector2) -> void:
	var it: Dictionary = mb[id]
	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	var anc: Array = it["anchor_px"]
	s.offset = Vector2(-float(anc[0]), -float(anc[1]))
	s.position = pos.round()
	s.z_index = -8
	add_child(s)


func _add_segment_chain(pts: Array[Vector2]) -> void:
	var body := StaticBody2D.new()
	add_child(body)
	for i in range(pts.size() - 1):
		var cs := CollisionShape2D.new()
		var seg := SegmentShape2D.new()
		seg.a = pts[i]
		seg.b = pts[i + 1]
		cs.shape = seg
		body.add_child(cs)


func _place_continuous_bank(pts: Array[Vector2], is_west: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5655 if is_west else 5656
	var acc_dist: float = 0.0
	var next_place: float = 6.0
	var idx_var: int = 0
	for i in range(1, pts.size()):
		acc_dist += pts[i - 1].distance_to(pts[i])
		if acc_dist < next_place:
			continue
		var pa: Vector2 = pts[maxi(0, i - 4)]
		var pb: Vector2 = pts[mini(pts.size() - 1, i + 4)]
		var tang: Vector2 = (pb - pa).normalized()
		var id: String = ""
		var step: float = 20.0
		var offset_land: Vector2 = Vector2(-5, 0) if is_west else Vector2(5, 0)
		if is_west:
			if tang.x > 0.30:
				id = "diag45_sw_01"
				step = 16.0 + rng.randf_range(-1.5, 1.5)
				offset_land = Vector2(-5, 3)
			elif tang.x < -0.30:
				id = "diag45_nw_%02d" % ((idx_var % 5) + 1)
				step = 17.0 + rng.randf_range(-1.5, 1.5)
				offset_land = Vector2(-5, -2)
			else:
				id = "straight_w_%02d" % ((idx_var % 3) + 1)
				step = 34.0 + rng.randf_range(-2.0, 2.0)
				offset_land = Vector2(-5, 0)
		else:
			if tang.x > 0.30:
				id = "diag45_ne_%02d" % ((idx_var % 3) + 1)
				step = 17.0 + rng.randf_range(-1.5, 1.5)
				offset_land = Vector2(5, -2)
			elif tang.x < -0.30:
				id = "diag45_se_%02d" % ((idx_var % 3) + 1)
				step = 17.0 + rng.randf_range(-1.5, 1.5)
				offset_land = Vector2(5, 3)
			else:
				id = "straight_e_01"
				step = 34.0 + rng.randf_range(-2.0, 2.0)
				offset_land = Vector2(5, 0)
		_put_bank(id, pts[i] + offset_land)
		idx_var += 1
		next_place = acc_dist + step


func _build_zone_se_creek_and_flora() -> void:
	# 自然 S 弯溪流（西岸 x≈942..1006，东岸 x≈1066..1136）
	var west_ctrl: Array = [
		Vector2(968, -20), Vector2(948, 86), Vector2(936, 194), Vector2(954, 298),
		Vector2(986, 404), Vector2(1010, 514), Vector2(988, 624), Vector2(968, 740)
	]
	var east_ctrl: Array = [
		Vector2(1088, -20), Vector2(1066, 86), Vector2(1058, 194), Vector2(1086, 298),
		Vector2(1118, 404), Vector2(1148, 514), Vector2(1134, 624), Vector2(1114, 740)
	]
	var west_pts: Array[Vector2] = _sample_catmull_rom(west_ctrl, 12)
	var east_pts: Array[Vector2] = _sample_catmull_rom(east_ctrl, 12)

	# 1. 4 FPS 动态水体 Polygon2D
	var outer_pts := PackedVector2Array()
	for p in west_pts:
		outer_pts.append(p)
	for i in range(east_pts.size() - 1, -1, -1):
		outer_pts.append(east_pts[i])
	water_poly = Polygon2D.new()
	water_poly.polygon = outer_pts
	water_poly.texture = water_frame_texs[0]
	water_poly.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	water_poly.z_index = -14
	add_child(water_poly)

	# 2. 共享样条连续浅水带 & 深水中心带
	var shallow_w := PackedVector2Array()
	var shallow_e := PackedVector2Array()
	var core_pts := PackedVector2Array()
	for i in range(west_pts.size()):
		var pw: Vector2 = west_pts[i]
		var pe: Vector2 = east_pts[i]
		var span: Vector2 = pe - pw
		shallow_w.append(pw)
		shallow_e.append(pe)
		core_pts.append(pw + span * 0.24)
	for i in range(west_pts.size() - 1, -1, -1):
		var pw: Vector2 = west_pts[i]
		var pe: Vector2 = east_pts[i]
		var span: Vector2 = pe - pw
		shallow_w.append(pw + span * 0.13)
		shallow_e.append(pe - span * 0.13)
		core_pts.append(pe - span * 0.24)
	for band in [shallow_w, shallow_e]:
		var sp := Polygon2D.new()
		sp.polygon = band
		sp.color = Color(0.28, 0.72, 0.68, 0.17)
		sp.z_index = -13
		add_child(sp)
	var cp := Polygon2D.new()
	cp.polygon = core_pts
	cp.color = Color(0.04, 0.18, 0.24, 0.15)
	cp.z_index = -13
	add_child(cp)

	# 3. 已剥离静态水体的连续河岸贴片 + 共享碰撞边界
	_place_continuous_bank(west_pts, true)
	_place_continuous_bank(east_pts, false)
	_add_segment_chain(west_pts)
	_add_segment_chain(east_pts)

	# 4. 少量冻结的 Batch-5.6D 山脚段 + tea_shrub 点缀（位于东岸东北草地，绝不伸入溪水或遮盖山体接缝）
	var ridge_it: Dictionary = md["ridge_cap_left"]
	var r_body := StaticBody2D.new()
	r_body.position = Vector2(1248, 148)
	var rs := Sprite2D.new()
	rs.texture = load(str(ridge_it["res_path"]))
	rs.centered = false
	var roff: Array = ridge_it["sprite_offset_uncentered"]
	rs.offset = Vector2(float(roff[0]), float(roff[1]))
	r_body.add_child(rs)
	ysort.add_child(r_body)
	_put_flora("tea_shrub", Vector2(1176, 162))
	_put_flora("daisies", Vector2(1218, 172))

	# 5. 溪弯水岸植被（清晰保留水线，绝不遮盖河岸接缝！）
	# 西岸陆地侧
	_put_flora("bamboo", Vector2(886, 224))
	_put_flora("fern_rocks", Vector2(898, 354))
	_put_flora("moss_log", Vector2(870, 412))
	_put_flora("bamboo", Vector2(906, 488), true)
	_put_flora("fern_rocks", Vector2(936, 556), true)
	_put_flora("seed_grass", Vector2(904, 286))
	_put_flora("daisies", Vector2(882, 320))
	_put_flora("seed_grass", Vector2(944, 444))
	_put_flora("daisies", Vector2(918, 522))

	# 东岸对岸
	_put_flora("bamboo", Vector2(1156, 258))
	_put_flora("fern_rocks", Vector2(1134, 344))
	_put_flora("elm", Vector2(1218, 378))
	_put_flora("bamboo", Vector2(1184, 466), true)
	_put_flora("fern_rocks", Vector2(1162, 542))
	_put_flora("sapling", Vector2(1216, 566))
	_put_flora("seed_grass", Vector2(1126, 294))
	_put_flora("daisies", Vector2(1168, 404))


# ============================================================
# 主角林凡（Batch-2B，真实 CharacterBody2D 物理碰撞与行走动画）
# ============================================================
func _spawn_player(pos: Vector2) -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.open(B2_META, FileAccess.READ).get_as_text())
	player = CharacterBody2D.new()
	player.position = pos
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 5.5
	cs.shape = c
	cs.position = Vector2(0, -3)
	player.add_child(cs)

	player_sprite = Sprite2D.new()
	player_sprite.texture = load(str(meta["spritesheet"]))
	player_sprite.centered = false
	player_sprite.hframes = 4
	player_sprite.vframes = 5
	player_sprite.frame_coords = Vector2i(0, 0)
	var off: Array = meta["sprite_offset_uncentered"]
	player_sprite.offset = Vector2(float(off[0]), float(off[1]))
	player.add_child(player_sprite)
	ysort.add_child(player)


func _spawn_static_player_clone(pos: Vector2, dir_idx: int = 0) -> Sprite2D:
	var meta: Dictionary = JSON.parse_string(FileAccess.open(B2_META, FileAccess.READ).get_as_text())
	var s := Sprite2D.new()
	s.texture = load(str(meta["spritesheet"]))
	s.centered = false
	s.hframes = 4
	s.vframes = 5
	s.frame_coords = Vector2i(dir_idx, 0)
	var off: Array = meta["sprite_offset_uncentered"]
	s.offset = Vector2(float(off[0]), float(off[1]))
	s.position = pos.round()
	ysort.add_child(s)
	return s


func _update_player_anim(dir: Vector2, moving: bool, dt: float) -> void:
	if dir.length() > 0.05:
		facing_dir = dir.normalized()
	is_moving = moving
	var d_idx: int = 0
	if absf(facing_dir.x) > absf(facing_dir.y):
		d_idx = 3 if facing_dir.x > 0.0 else 2
	else:
		d_idx = 0 if facing_dir.y >= 0.0 else 1
	if moving:
		walk_timer += dt
		var col: int = int(floor(walk_timer * 6.5)) % 4
		player_sprite.frame_coords = Vector2i(col, d_idx + 1)
	else:
		walk_timer = 0.0
		player_sprite.frame_coords = Vector2i(d_idx, 0)


func _drive_player(dir: Vector2, speed: float, frames: int) -> void:
	var v: Vector2 = dir.normalized() * speed
	for _i in range(frames):
		player.velocity = v
		player.move_and_slide()
		_update_player_anim(dir, true, 1.0 / 60.0)
		await get_tree().physics_frame
	player.velocity = Vector2.ZERO
	_update_player_anim(dir, false, 0.0)


func _snap(name: String, center: Vector2, zoom_val: float) -> void:
	camera.position = center.round()
	camera.zoom = Vector2(zoom_val, zoom_val)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	img.save_png(ProjectSettings.globalize_path(SHOT_DIR + "/" + name))
	print("SAVED: ", name)


# ============================================================
# --capture：5 项真实物理碰撞测试 + 5 张实机截图（03..07）
# ============================================================
func _run_capture() -> void:
	await get_tree().process_frame
	await get_tree().physics_frame

	# --- 物理测试 1：树干阻挡（oak 树干位于 (604, 248)，碰撞 22x10）---
	player.position = Vector2(604, 268)
	var p1_start: Vector2 = player.position
	await _drive_player(Vector2.UP, 90.0, 55)
	var p1_end: Vector2 = player.position
	var pass1: bool = p1_end.y >= 249.0
	results.append("TEST1_TREE_TRUNK_BLOCK: start=%s end=%s result=%s" % [str(p1_start.round()), str(p1_end.round()), "PASS" if pass1 else "FAIL"])

	# --- 物理测试 2：绕行树冠后方畅通（y=218 位于 oak 树冠下方阴影/树干北侧，树冠不产生虚假碰撞）---
	player.position = Vector2(552, 218)
	var p2_start: Vector2 = player.position
	await _drive_player(Vector2.RIGHT, 90.0, 68)
	var p2_end: Vector2 = player.position
	var pass2: bool = p2_end.x >= 646.0
	results.append("TEST2_BEHIND_CANOPY_PASS: start=%s end=%s result=%s" % [str(p2_start.round()), str(p2_end.round()), "PASS" if pass2 else "FAIL"])

	# --- 物理测试 3：直接穿越 daisies (498,354) 与 seed_grass (566,366) 零碰撞 ---
	player.position = Vector2(482, 354)
	var p3_start: Vector2 = player.position
	await _drive_player(Vector2(1.0, 0.12), 90.0, 72)
	var p3_end: Vector2 = player.position
	var pass3: bool = p3_end.x >= 578.0
	results.append("TEST3_GROUND_COVER_ZERO_COLLISION: start=%s end=%s result=%s" % [str(p3_start.round()), str(p3_end.round()), "PASS" if pass3 else "FAIL"])

	# --- 物理测试 4：东南溪岸行走通畅 + 水线真实阻挡 ---
	player.position = Vector2(920, 260)
	var p4a_start: Vector2 = player.position
	await _drive_player(Vector2.DOWN, 90.0, 48)
	var p4a_end: Vector2 = player.position
	var pass4a: bool = p4a_end.y >= 324.0
	player.position = Vector2(922, 300)
	var p4b_start: Vector2 = player.position
	await _drive_player(Vector2.RIGHT, 90.0, 55)
	var p4b_end: Vector2 = player.position
	var pass4b: bool = p4b_end.x <= 958.0
	results.append("TEST4A_CREEK_BANK_WALK: start=%s end=%s result=%s" % [str(p4a_start.round()), str(p4a_end.round()), "PASS" if pass4a else "FAIL"])
	results.append("TEST4B_CREEK_WATERLINE_BLOCK: start=%s end=%s result=%s" % [str(p4b_start.round()), str(p4b_end.round()), "PASS" if pass4b else "FAIL"])

	# --- 物理测试 5：西南农田东侧开放入口无阻碍通行（入口中心 y=268）---
	player.position = Vector2(362, 268)
	var p5_start: Vector2 = player.position
	await _drive_player(Vector2.LEFT, 90.0, 62)
	var p5_end: Vector2 = player.position
	var pass5: bool = p5_end.x <= 278.0
	results.append("TEST5_FARMLAND_ENTRANCE_PASS: start=%s end=%s result=%s" % [str(p5_start.round()), str(p5_end.round()), "PASS" if pass5 else "FAIL"])

	# 写入物理测试结果日志
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	var f := FileAccess.open(ProjectSettings.globalize_path(SHOT_DIR + "/collision_results.txt"), FileAccess.WRITE)
	for line in results:
		print(line)
		f.store_line(line)
	f.close()

	# --- 截图 03：西南农田边缘 + 柿树林 (2x) ---
	player.position = Vector2(318, 268)
	_update_player_anim(Vector2.LEFT, false, 0.0)
	await _snap("03_sw_farmland_persimmon_2x.png", Vector2(246, 306), 2.0)

	# --- 截图 04：南部阔叶林 + 林间草径 (2x) ---
	player.position = Vector2(548, 336)
	_update_player_anim(Vector2.RIGHT, false, 0.0)
	await _snap("04_south_broadleaf_woodland_2x.png", Vector2(598, 334), 2.0)

	# --- 截图 05：东南溪弯水岸植被 + 山脚灌木点缀 (2x) ---
	player.position = Vector2(918, 302)
	_update_player_anim(Vector2.RIGHT, false, 0.0)
	await _snap("05_se_creek_bend_flora_2x.png", Vector2(1018, 336), 2.0)

	# --- 截图 06：南部植被连续全景 (1x) ---
	player.position = Vector2(582, 344)
	_update_player_anim(Vector2.DOWN, false, 0.0)
	await _snap("06_southern_panorama_1x.png", Vector2(640, 360), 1.0)

	# --- 截图 07：树前 vs 树后 Y-Sort 遮挡同屏对比 (2x) ---
	# 左侧 camphor (456, 232) 前方站立（树根在人物后方，人物完全可见）
	# 右侧 oak (604, 248) 后方站立（下摆露在树冠下方，上半身被树冠自然遮挡）
	var clone_front: Sprite2D = _spawn_static_player_clone(Vector2(456, 246), 0)
	player.position = Vector2(588, 234)
	_update_player_anim(Vector2.DOWN, false, 0.0)
	await _snap("07_ysort_front_back_occlusion_2x.png", Vector2(534, 212), 2.0)
	clone_front.queue_free()

	get_tree().quit()


# ============================================================
# --record-video：真实 move_and_slide() 绕树前->树后->树前 6 秒录像（15 FPS）
# ============================================================
func _run_record_video() -> void:
	await get_tree().process_frame
	await get_tree().physics_frame

	var out_dir: String = ""
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == "--video-dir":
			out_dir = args[i + 1]
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path(SHOT_DIR + "/tmp_video")
	DirAccess.make_dir_recursive_absolute(out_dir)

	# 相机固定在 camphor (456, 232) 与 oak (604, 248) 之间，2.0x 整数倍率
	camera.position = Vector2(534, 212)
	camera.zoom = Vector2(2.0, 2.0)
	player.position = Vector2(436, 266)
	_update_player_anim(Vector2.RIGHT, false, 0.0)

	# 路径：樟树前向右 -> 橡树前向右 -> 绕橡树右侧向北 -> 橡树冠后方向左 -> 樟树冠后方向左 -> 绕樟树左侧回到树前（全程真实 move_and_slide()）
	var waypoints: Array[Vector2] = [
		Vector2(658, 266),
		Vector2(658, 224),
		Vector2(576, 228),
		Vector2(496, 214),
		Vector2(414, 214),
		Vector2(414, 266),
		Vector2(486, 266)
	]
	var speed: float = 58.0
	var phys_tick: int = 0
	var frame_idx: int = 0
	var wp_idx: int = 0

	while wp_idx < waypoints.size() and frame_idx < 105:
		var target: Vector2 = waypoints[wp_idx]
		var diff: Vector2 = target - player.position
		if diff.length() <= 3.5:
			wp_idx += 1
			continue
		var dir: Vector2 = diff.normalized()
		player.velocity = dir * speed
		player.move_and_slide()
		_update_player_anim(dir, true, 1.0 / 60.0)
		await get_tree().physics_frame
		phys_tick += 1
		if phys_tick % 4 == 0:
			await RenderingServer.frame_post_draw
			var img: Image = get_viewport().get_texture().get_image()
			img.save_png("%s/frame_%04d.png" % [out_dir, frame_idx])
			frame_idx += 1

	print("VIDEO_FRAMES_CAPTURED: ", frame_idx)
	get_tree().quit()
