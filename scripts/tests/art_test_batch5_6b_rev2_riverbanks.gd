extends Node2D
## Batch-5.6B Rev2 四方向自然河岸与石桥分层独立验收场景
## 共享同一套 Catmull-Rom 样条曲线轮廓数据驱动：水体 Polygon2D + 连续河岸贴片 + 物理碰撞边界
## 运行：
##   --capture      生成全部 9 张验收截图 + 真实物理碰撞日志
##   --record-video 生成 13 秒真实物理 move_and_slide() 过桥与沿溪行走录像帧

const META_R2: String = "res://assets/art_test/batch5_6/riverbanks_rev2/batch5_6b_rev2_meta.json"
const B2_META: String = "res://assets/art_test/protagonist_batch2/protagonist_batch2_meta.json"
const B4_META: String = "res://assets/art_test/environment_batch4/batch4_meta.json"
const B5_META: String = "res://assets/art_test/buildings_batch5/batch5_meta.json"
const GRASS_TEX: String = "res://assets/tilesets/qingshi_stage_c/qingshi_grass_base.png"
const WATER_ANIM_TEX: String = "res://assets/tilesets/qingshi_stage_c/qingshi_water_anim_4f.png"
const SHOT_DIR: String = "res://docs/screenshots/batch5_6b_rev2"
const VIDEO_FRAME_DIR: String = "C:/Users/10703/.gemini/antigravity/brain/594e63e9-154b-4e18-b648-8219f6712486/scratch/b56b_r2_video"

var meta_root: Dictionary = {}
var m2: Dictionary = {}
var b4: Dictionary = {}
var b5: Dictionary = {}
var water_frame_texs: Array[ImageTexture] = []
var water_polys: Array[Polygon2D] = []
var water_timer: float = 0.0
var water_frame: int = 0
var waterwheel_node: Sprite2D = null
var ysort: Node2D
var camera: Camera2D
var player: CharacterBody2D
var player_sprite: Sprite2D
var facing_dir: Vector2 = Vector2.RIGHT
var walk_timer: float = 0.0
var is_moving: bool = false
var s_origin: Vector2 = Vector2(1480, 0)
var bridge_pos: Vector2 = Vector2.ZERO
var results: Array[String] = []


func _ready() -> void:
	meta_root = JSON.parse_string(FileAccess.open(META_R2, FileAccess.READ).get_as_text())
	m2 = meta_root["items"]
	b4 = JSON.parse_string(FileAccess.open(B4_META, FileAccess.READ).get_as_text())["assets"]
	b5 = JSON.parse_string(FileAccess.open(B5_META, FileAccess.READ).get_as_text())["buildings"]
	_init_water_frames()

	_build_grass_bg(Rect2(-64, -64, 2800, 1450))
	ysort = Node2D.new()
	ysort.y_sort_enabled = true
	add_child(ysort)
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()

	_build_zone_all_modules(Vector2(0, 0))           # 01, 02
	_build_zone_straight_4dir(Vector2(0, 460))       # 03
	_build_zone_diag_4dir(Vector2(720, 460))         # 04
	_build_zone_continuous_trans(Vector2(0, 900))    # 05
	_build_zone_s_creek_main(s_origin)               # 06, 07, 08 + 13s 实机录像
	_spawn_player(s_origin + Vector2(150, 290))

	var args: PackedStringArray = OS.get_cmdline_user_args()
	if "--capture" in args:
		call_deferred("_run_capture")
	elif "--record-video" in args:
		call_deferred("_run_video")


func _init_water_frames() -> void:
	var src_img: Image = (load(WATER_ANIM_TEX) as Texture2D).get_image()
	for i in range(4):
		var sub := Image.create(32, 32, false, src_img.get_format())
		sub.blit_rect(src_img, Rect2i(i * 32, 0, 32, 32), Vector2i.ZERO)
		water_frame_texs.append(ImageTexture.create_from_image(sub))


func _process(delta: float) -> void:
	water_timer += delta * 4.0
	var nf: int = int(water_timer) % 4
	if nf != water_frame:
		water_frame = nf
		for wp in water_polys:
			wp.texture = water_frame_texs[water_frame]
	if waterwheel_node != null:
		waterwheel_node.rotation += delta * 0.95


func _update_player_frame() -> void:
	if player_sprite == null:
		return
	var d_idx: int = 0
	if abs(facing_dir.x) > abs(facing_dir.y):
		d_idx = 1 if facing_dir.x < 0.0 else 2
	else:
		d_idx = 3 if facing_dir.y < 0.0 else 0
	player_sprite.frame = ((1 + d_idx) * 4 + (int(walk_timer) % 4)) if is_moving else d_idx


func _build_grass_bg(r: Rect2) -> void:
	var tex: Texture2D = load(GRASS_TEX)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5609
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


func _fill_water_poly(origin: Vector2, pts: Array, z_ord: int = -14) -> void:
	var poly := Polygon2D.new()
	var pv := PackedVector2Array()
	for p in pts:
		pv.append(origin + p)
	poly.polygon = pv
	poly.texture = water_frame_texs[0]
	poly.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	poly.z_index = z_ord
	add_child(poly)
	water_polys.append(poly)


func _sample_catmull_rom(ctrl: Array, steps_per_seg: int = 10) -> Array[Vector2]:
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


func _put(id: String, pos: Vector2, z_ord: int = -8, to_ysort: bool = false) -> Sprite2D:
	var it: Dictionary = m2[id]
	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	var anc: Array = it["anchor_px"]
	s.offset = Vector2(-float(anc[0]), -float(anc[1]))
	s.position = pos
	if to_ysort:
		ysort.add_child(s)
	else:
		s.z_index = z_ord
		add_child(s)
	return s


func _add_segment_chain(origin: Vector2, pts: Array[Vector2], skip_y_min: float = -99999.0, skip_y_max: float = -99999.0) -> void:
	var body := StaticBody2D.new()
	body.position = origin
	add_child(body)
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var my: float = (a.y + b.y) * 0.5
		if my >= skip_y_min and my <= skip_y_max:
			continue
		var cs := CollisionShape2D.new()
		var seg := SegmentShape2D.new()
		seg.a = a
		seg.b = b
		cs.shape = seg
		body.add_child(cs)


# 01 & 02: 全部 92 模块总览
func _build_zone_all_modules(o: Vector2) -> void:
	_label("Batch-5.6B Rev2 全部 92 个模块（硬二值 Alpha，0.5x 最近邻 / 方形瓦片 32×32，含完整四向直岸与四向45°斜岸）", o + Vector2(6, 4), 9)
	var rows: Dictionary = {}
	for k in m2.keys():
		var r: int = int(m2[k]["row"])
		if not rows.has(r):
			rows[r] = []
		rows[r].append(k)
	var y: float = o.y + 42
	for r in range(1, 9):
		var x: float = o.x + 12
		var mh: float = 0.0
		for id in rows.get(r, []):
			var sz: Array = m2[id]["size"]
			var s := Sprite2D.new()
			s.texture = load(str(m2[id]["res_path"]))
			s.centered = false
			s.position = Vector2(x, y)
			s.z_index = -5
			add_child(s)
			x += float(sz[0]) + 5
			mh = maxf(mh, float(sz[1]))
		y += mh + 8


# 03: 四方向直线河岸完整围合池塘实测
func _build_zone_straight_4dir(o: Vector2) -> void:
	_label("03. 四方向直线河岸连续拼接：北(straight_n) / 南(straight_s) / 西(straight_w) / 东(straight_e) 完整闭环", o + Vector2(6, 4), 8)
	# 矩形活水池塘，四边完全由 Rev2 四方向直岸 + 90°转角无缝围合
	_fill_water_poly(o, [Vector2(82, 74), Vector2(368, 74), Vector2(368, 254), Vector2(82, 254)])
	# 北岸（6段连续）
	for i in range(6):
		_put("straight_n_%02d" % (i + 1), o + Vector2(108 + i * 44, 72))
	# 南岸（6段连续）
	for i in range(6):
		_put("straight_s_%02d" % (i + 1), o + Vector2(108 + i * 44, 256))
	# 西岸（4段连续）
	for i in range(4):
		_put("straight_w_%02d" % ((i % 3) + 1), o + Vector2(80, 102 + i * 44))
	# 东岸（4段连续，仅使用实测右草左水的 straight_e_01）
	for i in range(4):
		_put("straight_e_01", o + Vector2(370, 102 + i * 44))
	# 四角用 90° 转角压缝
	_put("corner_01", o + Vector2(88, 82), -7)
	_put("corner_02", o + Vector2(362, 82), -7)
	_put("corner_06", o + Vector2(88, 248), -7)
	_put("corner_10", o + Vector2(362, 248), -7)
	_label("北岸 straight_n×6", o + Vector2(180, 42))
	_label("南岸 straight_s×6", o + Vector2(180, 274))
	_label("西岸 straight_w×4", o + Vector2(12, 160))
	_label("东岸 straight_e×4", o + Vector2(394, 160))


# 04: 四方向 45° 斜向河岸与菱形闭合实测
func _build_zone_diag_4dir(o: Vector2) -> void:
	_label("04. 四方向 45° 斜向河岸：NW '/' + NE '\\' + SW '\\' + SE '/' 完整四向自然闭合", o + Vector2(6, 4), 8)
	# 菱形活水潭：四条 45° 边全部使用原生对应方向的 45° 斜岸（零垂直翻转！）
	_fill_water_poly(o, [Vector2(240, 62), Vector2(364, 186), Vector2(240, 310), Vector2(116, 186)])
	for i in range(5):
		var t: float = float(i) / 4.0
		# NW 边（顶 -> 左）
		_put("diag45_nw_%02d" % (i + 1), o + Vector2(226 - i * 24, 76 + i * 24))
		# NE 边（顶 -> 右）
		_put("diag45_ne_%02d" % ((i % 3) + 1), o + Vector2(254 + i * 24, 76 + i * 24))
		# SW 边（左 -> 底）
		_put("diag45_sw_01", o + Vector2(130 + i * 24, 200 + i * 24))
		# SE 边（右 -> 底）
		_put("diag45_se_%02d" % ((i % 3) + 1), o + Vector2(350 - i * 24, 200 + i * 24))
	_label("NW '/' (5款)", o + Vector2(96, 86))
	_label("NE '\\' (3款)", o + Vector2(336, 86))
	_label("SW '\\' (1款)", o + Vector2(96, 286))
	_label("SE '/' (3款)", o + Vector2(336, 286))


# 05: 连续弧线/转角/草地-泥土-浅水过渡
func _build_zone_continuous_trans(o: Vector2) -> void:
	_label("05. 连续河岸过渡：直岸 <-> 凹弧 <-> 凸弧 <-> 45°斜岸 + 草/泥/浅水 32×32 过渡地块", o + Vector2(6, 4), 8)
	_fill_water_poly(o, [Vector2(30, 74), Vector2(610, 74), Vector2(610, 172), Vector2(30, 172)])
	_put("straight_n_01", o + Vector2(64, 72))
	_put("arc_concave_03", o + Vector2(126, 76))
	_put("straight_n_02", o + Vector2(190, 72))
	_put("arc_convex_04", o + Vector2(252, 82))
	_put("straight_n_04", o + Vector2(314, 72))
	_put("corner_02", o + Vector2(362, 84))
	_put("straight_e_01", o + Vector2(368, 126))
	_put("corner_10", o + Vector2(362, 166))
	# 南岸连续过渡
	_put("straight_s_01", o + Vector2(64, 174))
	_put("straight_s_02", o + Vector2(112, 174))
	_put("straight_s_03", o + Vector2(160, 174))
	_put("straight_s_04", o + Vector2(208, 174))
	_put("straight_s_05", o + Vector2(256, 174))
	_put("straight_s_06", o + Vector2(304, 174))
	# 下排展示草/土/浅水过渡瓦片 & 水下石块
	for i in range(12):
		var s1 := Sprite2D.new()
		s1.texture = load(str(m2["trans_%02d" % (i + 1)]["res_path"]))
		s1.centered = false; s1.position = o + Vector2(20 + i * 36, 214); s1.z_index = -6; add_child(s1)
		var s2 := Sprite2D.new()
		s2.texture = load(str(m2["shallow_%02d" % (i + 1)]["res_path"]))
		s2.centered = false; s2.position = o + Vector2(20 + i * 36, 254); s2.z_index = -6; add_child(s2)


# 06, 07, 08: 共享 Catmull-Rom 样条曲线的完整 S 形自然溪流 + 分层石桥 + 水磨坊
func _build_zone_s_creek_main(o: Vector2) -> void:
	_label("06-08. 共享样条曲线自然 S 形溪流（4FPS动态水体 + 全四向河岸 + 分层石桥护栏遮挡 + 水磨坊）", o + Vector2(6, 4), 8)
	# 定义单一真源控制点（西岸 & 东岸，宽度自然由宽潭->水磨坊->石桥窄口->南侧宽湾变化）
	var west_ctrl: Array = [
		Vector2(178, 36), Vector2(162, 86), Vector2(198, 134), Vector2(236, 176),
		Vector2(242, 224), Vector2(236, 274), Vector2(194, 326), Vector2(154, 382), Vector2(158, 444)
	]
	var east_ctrl: Array = [
		Vector2(292, 36), Vector2(326, 86), Vector2(354, 134), Vector2(358, 178),
		Vector2(346, 224), Vector2(354, 274), Vector2(320, 326), Vector2(282, 382), Vector2(284, 444)
	]
	var west_pts: Array[Vector2] = _sample_catmull_rom(west_ctrl, 10)
	var east_pts: Array[Vector2] = _sample_catmull_rom(east_ctrl, 10)

	# 1. 水体 Polygon2D（直接取自同一套样条采样点！）
	var water_poly_pts: Array = []
	for p in west_pts:
		water_poly_pts.append(p)
	for i in range(east_pts.size() - 1, -1, -1):
		water_poly_pts.append(east_pts[i])
	_fill_water_poly(o, water_poly_pts, -14)

	# 2. 沿同一套样条采样点按切线方向自动密铺对应四向直岸/四向斜岸（彻底消除裸露水边与漂浮感！）
	_place_continuous_bank_along_curve(o, west_pts, true)
	_place_continuous_bank_along_curve(o, east_pts, false)
	# 北端瀑布源头
	_put("arc_concave_04", o + Vector2(236, 42), -7)
	_put("prop_05", o + Vector2(236, 46), -6)

	# 3. 共享同一套样条采样点生成物理碰撞边界（仅在石桥桥面通道处留出通行缺口）
	bridge_pos = o + Vector2(294, 260)
	var bridge_gap_y0: float = 204.0
	var bridge_gap_y1: float = 250.0
	_add_segment_chain(o, west_pts, bridge_gap_y0, bridge_gap_y1)
	_add_segment_chain(o, east_pts, bridge_gap_y0, bridge_gap_y1)

	# 4. 分层石桥（后桥面/底层 z=-5 + 前护栏在 YSort 中遮挡桥上主角脚部 + 真实南北护栏物理导轨！）
	var bl: Dictionary = meta_root["bridge_layers"]
	var b_anc: Array = bl["anchor_px"]
	var back_s := Sprite2D.new()
	back_s.texture = load(str(bl["back_and_deck_res"]))
	back_s.centered = false
	back_s.offset = Vector2(-float(b_anc[0]), -float(b_anc[1]))
	back_s.position = bridge_pos
	back_s.z_index = -5
	add_child(back_s)

	# 前护栏放入 YSortObjects，锚点 Y 放在 bridge_pos.y - 8（位于桥面拱顶 y-47 和桥端 y-16 的南侧！）
	var front_s := Sprite2D.new()
	front_s.texture = load(str(bl["front_railing_res"]))
	front_s.centered = false
	front_s.offset = Vector2(-float(b_anc[0]), -float(b_anc[1]) + 8.0)
	front_s.position = bridge_pos + Vector2(0, -8)
	ysort.add_child(front_s)

	# 石桥真实物理护栏导轨（沿着实测石桥桥面拱形中心线上下各偏 10px，保证角色真实物理走上拱桥、绝不踩进桥洞水面！）
	var deck_pts: Array = bl["walkable_deck_centerline_local"]
	var rail_n: Array[Vector2] = []
	var rail_s: Array[Vector2] = []
	for dp in deck_pts:
		var v := Vector2(float(dp[0]), float(dp[1]))
		rail_n.append(v + Vector2(0, -9))
		rail_s.append(v + Vector2(0, 9))
	_add_segment_chain(bridge_pos, rail_n)
	_add_segment_chain(bridge_pos, rail_s)

	# 5. 水磨坊 + 旋转水车融合
	var wm := Sprite2D.new()
	wm.texture = load(str(b5["watermill"]["res_path"]))
	wm.centered = false
	var wmo: Array = b5["watermill"]["sprite_offset_uncentered"]
	wm.offset = Vector2(float(wmo[0]), float(wmo[1]))
	wm.position = o + Vector2(210, 168)
	ysort.add_child(wm)

	waterwheel_node = Sprite2D.new()
	waterwheel_node.texture = load(str(b4["waterwheel_wheel"]["res_path"]))
	waterwheel_node.position = o + Vector2(268, 158)
	ysort.add_child(waterwheel_node)

	# 6. 自然水岸点缀（荷花、芦苇、香蒲、苔石、倒木）
	_put("prop_13", o + Vector2(236, 368), -6)        # 荷叶莲花
	_put("prop_12", o + Vector2(212, 386), -6)        # 浮萍荷叶
	_put("prop_07", o + Vector2(148, 304), -6, true)  # 芦苇
	_put("prop_09", o + Vector2(364, 314), -6, true)  # 香蒲
	_put("prop_04", o + Vector2(142, 186), -6, true)  # 苔藓溪石
	_put("prop_15", o + Vector2(316, 388), -6)        # 河岸倒木


func _place_continuous_bank_along_curve(origin: Vector2, pts: Array[Vector2], is_west: bool) -> void:
	var acc_dist: float = 0.0
	var next_place: float = 6.0
	var idx_var: int = 0
	for i in range(1, pts.size()):
		var p_prev: Vector2 = pts[i - 1]
		var p_cur: Vector2 = pts[i]
		acc_dist += p_prev.distance_to(p_cur)
		if acc_dist < next_place:
			continue
		var p_a: Vector2 = pts[maxi(0, i - 3)]
		var p_b: Vector2 = pts[mini(pts.size() - 1, i + 3)]
		var tang: Vector2 = (p_b - p_a).normalized()
		var id: String = ""
		var step: float = 22.0
		var offset_land: Vector2 = Vector2(-4, 0) if is_west else Vector2(4, 0)
		if is_west:
			if tang.x > 0.34:
				id = "diag45_sw_01"
				step = 18.0
				offset_land = Vector2(-5, 3)
			elif tang.x < -0.34:
				id = "diag45_nw_%02d" % ((idx_var % 5) + 1)
				step = 18.0
				offset_land = Vector2(-5, -2)
			else:
				id = "straight_w_%02d" % ((idx_var % 3) + 1)
				step = 36.0
				offset_land = Vector2(-4, 0)
		else:
			if tang.x > 0.34:
				id = "diag45_ne_%02d" % ((idx_var % 3) + 1)
				step = 18.0
				offset_land = Vector2(5, -2)
			elif tang.x < -0.34:
				id = "diag45_se_%02d" % ((idx_var % 3) + 1)
				step = 18.0
				offset_land = Vector2(5, 3)
			else:
				id = "straight_e_01"
				step = 36.0
				offset_land = Vector2(4, 0)
		_put(id, origin + p_cur + offset_land, -8)
		idx_var += 1
		next_place = acc_dist + step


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


func _shot(name: String, center: Vector2, zoom: float) -> void:
	camera.position = center
	camera.zoom = Vector2(zoom, zoom)
	await _frames(5)
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(SHOT_DIR).path_join(name))
	print("[B56B_R2] saved ", name)


func _walk_phys_to(target: Vector2, speed: float, max_steps: int) -> Vector2:
	for _i in range(max_steps):
		var d: Vector2 = target - player.position
		if d.length() < 4.0:
			break
		var dir: Vector2 = d.normalized()
		facing_dir = dir
		is_moving = true
		walk_timer += (1.0 / 60.0) * 8.0
		player.velocity = dir * speed
		player.move_and_slide()
		_update_player_frame()
		await get_tree().physics_frame
	is_moving = false
	_update_player_frame()
	return player.position


func _run_capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	await _shot("01_all_modules_1x.png", Vector2(640, 360), 1.0)
	await _shot("02_all_modules_2x.png", Vector2(320, 180), 2.0)
	await _shot("03_straight_4dir_2x.png", Vector2(236, 460 + 166), 2.0)
	await _shot("04_diagonal_4dir_2x.png", Vector2(720 + 240, 460 + 186), 2.0)
	await _shot("05_continuous_bank_transitions_2x.png", Vector2(260, 900 + 150), 2.0)

	# 真实物理移动测试：1) 沿西岸撞河阻挡 2) 从西向东完整过桥 3) 从东向西完整过桥
	player.position = s_origin + Vector2(140, 330)
	await _frames(2)
	var p_block := await _walk_phys_to(s_origin + Vector2(260, 330), 110.0, 90)
	results.append("西岸向东撞击样条河岸: start=(1620,330) end=%s blocked=%s" % [str(p_block.round()), str(p_block.x < s_origin.x + 205)])

	# 从西向东真实物理过桥（沿拱桥坡度逐段行走）
	player.position = bridge_pos + Vector2(-92, -14)
	await _frames(2)
	await _walk_phys_to(bridge_pos + Vector2(-50, -28), 96.0, 60)
	var p_apex := await _walk_phys_to(bridge_pos + Vector2(0, -47), 96.0, 60)
	# 在拱顶停顿拍摄 07_bridge_player_occlusion_2x.png（验证前护栏遮挡脚部、绝不踩水面！）
	facing_dir = Vector2.RIGHT
	is_moving = false
	_update_player_frame()
	await _shot("07_bridge_player_occlusion_2x.png", bridge_pos + Vector2(0, -28), 2.0)

	await _walk_phys_to(bridge_pos + Vector2(50, -31), 96.0, 60)
	var p_east := await _walk_phys_to(bridge_pos + Vector2(92, -16), 96.0, 60)
	results.append("西->东真实物理过桥: apex=%s end=%s pass=%s" % [str(p_apex.round()), str(p_east.round()), str(p_east.x > bridge_pos.x + 76)])

	# 从东向西真实物理过桥
	await _walk_phys_to(bridge_pos + Vector2(50, -31), 96.0, 60)
	await _walk_phys_to(bridge_pos + Vector2(0, -47), 96.0, 60)
	await _walk_phys_to(bridge_pos + Vector2(-50, -28), 96.0, 60)
	var p_west := await _walk_phys_to(bridge_pos + Vector2(-92, -14), 96.0, 60)
	results.append("东->西真实物理过桥: end=%s pass=%s" % [str(p_west.round()), str(p_west.x < bridge_pos.x - 76)])

	for r in results:
		print("[B56B_R2] ", r)

	# 06: 完整 S 形溪流总览 (2x)
	player.position = bridge_pos + Vector2(0, -47)
	facing_dir = Vector2.RIGHT
	_update_player_frame()
	await _shot("06_s_curve_creek_2x.png", s_origin + Vector2(264, 240), 2.0)
	# 08: 水磨坊与新河岸融合特写 (2x)
	player.position = s_origin + Vector2(150, 210)
	facing_dir = Vector2.RIGHT
	_update_player_frame()
	await _shot("08_watermill_integration_2x.png", s_origin + Vector2(252, 160), 2.0)

	var out := FileAccess.open(ProjectSettings.globalize_path(SHOT_DIR).path_join("collision_results.txt"), FileAccess.WRITE)
	out.store_string("\n".join(results))
	out.close()
	print("[B56B_R2] CAPTURE_COMPLETE")
	get_tree().quit(0)


# 13 秒真实物理 move_and_slide() 过桥与沿溪行走实机录像（每 4 个 physics_frame 抓 1 帧 -> 15 FPS）
func _run_video() -> void:
	DirAccess.make_dir_recursive_absolute(VIDEO_FRAME_DIR)
	camera.zoom = Vector2(2.0, 2.0)
	player.position = s_origin + Vector2(146, 336)
	await _frames(3)

	var route: Array = [
		s_origin + Vector2(198, 326),          # 沿西岸走向溪边（真实碰撞贴岸滑行）
		s_origin + Vector2(196, 260),          # 沿西岸北上前往石桥口
		bridge_pos + Vector2(-84, -14),        # 抵达西桥头
		bridge_pos + Vector2(-50, -28),        # 上西坡
		bridge_pos + Vector2(0, -47),          # 踏上拱桥顶（前护栏遮挡脚部）
		bridge_pos + Vector2(50, -31),         # 下东坡
		bridge_pos + Vector2(92, -16),         # 抵达东岸
		bridge_pos + Vector2(92, -16),         # 稍作停顿
		bridge_pos + Vector2(50, -31),         # 折返东->西过桥
		bridge_pos + Vector2(0, -47),          # 再次经拱顶
		bridge_pos + Vector2(-50, -28),        # 下西坡
		bridge_pos + Vector2(-92, -14),        # 回到西岸
		s_origin + Vector2(160, 200),          # 走向水磨坊前
	]

	var f_idx: int = 0
	var wp_i: int = 0
	var phys_tick: int = 0
	var max_frames: int = 195  # 195 / 15fps = 13.0 seconds
	while f_idx < max_frames:
		var tgt: Vector2 = route[mini(wp_i, route.size() - 1)]
		var d: Vector2 = tgt - player.position
		if d.length() < 6.0 and wp_i < route.size() - 1:
			wp_i += 1
			tgt = route[wp_i]
			d = tgt - player.position
		if d.length() >= 4.0:
			facing_dir = d.normalized()
			is_moving = true
			walk_timer += (1.0 / 60.0) * 7.5
			player.velocity = facing_dir * 72.0
			player.move_and_slide()
		else:
			is_moving = false
			player.velocity = Vector2.ZERO
		_update_player_frame()
		camera.position = player.position.lerp(s_origin + Vector2(276, 232), 0.35)
		await get_tree().physics_frame
		phys_tick += 1
		if phys_tick % 4 == 0:
			await RenderingServer.frame_post_draw
			var img: Image = get_viewport().get_texture().get_image()
			img.save_jpg(VIDEO_FRAME_DIR.path_join("frame_%04d.jpg" % f_idx), 0.94)
			f_idx += 1

	print("[B56B_R2] VIDEO_FRAMES_COMPLETE count=", f_idx)
	get_tree().quit(0)


func _frames(n: int) -> void:
	for _i in range(n):
		await RenderingServer.frame_post_draw
