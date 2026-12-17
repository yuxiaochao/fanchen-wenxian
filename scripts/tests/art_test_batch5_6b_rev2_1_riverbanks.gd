extends Node2D
## Batch-5.6B Rev2.1 工程修正独立验收场景
## P0: 彻底移除河岸贴片自带的静态矩形水体像素 + 共享 Catmull-Rom 曲线连续浅水带 + 4帧动态水面全检
## P1: 增大溪流宽窄变化、打破均匀石块砌筑感、克制群落式自然点缀（严禁用装饰遮挡桥下东岸水线）
## P2: 完整保留 Rev2 共享样条碰撞、4FPS动态水面、石桥分层遮挡与真实物理过桥测试

const META_R21: String = "res://assets/art_test/batch5_6/riverbanks_rev2_1/batch5_6b_rev2_1_meta.json"
const B2_META: String = "res://assets/art_test/protagonist_batch2/protagonist_batch2_meta.json"
const B4_META: String = "res://assets/art_test/environment_batch4/batch4_meta.json"
const B5_META: String = "res://assets/art_test/buildings_batch5/batch5_meta.json"
const GRASS_TEX: String = "res://assets/tilesets/qingshi_stage_c/qingshi_grass_base.png"
const WATER_ANIM_TEX: String = "res://assets/tilesets/qingshi_stage_c/qingshi_water_anim_4f.png"
const SHOT_DIR: String = "res://docs/screenshots/batch5_6b_rev2_1"

var meta_root: Dictionary = {}
var m21: Dictionary = {}
var b4: Dictionary = {}
var b5: Dictionary = {}
var water_frame_texs: Array[ImageTexture] = []
var water_poly: Polygon2D = null
var waterwheel_node: Sprite2D = null
var ysort: Node2D
var camera: Camera2D
var player: CharacterBody2D
var player_sprite: Sprite2D
var facing_dir: Vector2 = Vector2.RIGHT
var walk_timer: float = 0.0
var is_moving: bool = false
var s_origin: Vector2 = Vector2(200, 40)
var bridge_pos: Vector2 = Vector2.ZERO
var results: Array[String] = []


func _ready() -> void:
	meta_root = JSON.parse_string(FileAccess.open(META_R21, FileAccess.READ).get_as_text())
	m21 = meta_root["items"]
	b4 = JSON.parse_string(FileAccess.open(B4_META, FileAccess.READ).get_as_text())["assets"]
	b5 = JSON.parse_string(FileAccess.open(B5_META, FileAccess.READ).get_as_text())["buildings"]
	_init_water_frames()

	_build_grass_bg(Rect2(-128, -128, 1280, 960))
	ysort = Node2D.new()
	ysort.y_sort_enabled = true
	add_child(ysort)
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()

	_build_s_creek_rev21(s_origin)
	_spawn_player(bridge_pos + Vector2(-92, -14))

	if "--capture" in OS.get_cmdline_user_args():
		call_deferred("_run_capture")


func _init_water_frames() -> void:
	var src_img: Image = (load(WATER_ANIM_TEX) as Texture2D).get_image()
	for i in range(4):
		var sub := Image.create(32, 32, false, src_img.get_format())
		sub.blit_rect(src_img, Rect2i(i * 32, 0, 32, 32), Vector2i.ZERO)
		water_frame_texs.append(ImageTexture.create_from_image(sub))


func _set_water_frame(idx: int) -> void:
	if water_poly != null:
		water_poly.texture = water_frame_texs[idx % 4]


func _build_grass_bg(r: Rect2) -> void:
	var tex: Texture2D = load(GRASS_TEX)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5621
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


func _put(id: String, pos: Vector2, z_ord: int = -8, to_ysort: bool = false) -> Sprite2D:
	var it: Dictionary = m21[id]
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


func _build_s_creek_rev21(o: Vector2) -> void:
	# P1: 增大溪流宽窄自然变化：上部宽潭(~148px) -> 水磨坊收束 -> 石桥窄峡(~96px) -> 南侧舒展宽湾(~146px)
	var west_ctrl: Array = [
		Vector2(168, 28), Vector2(152, 82), Vector2(194, 132), Vector2(236, 178),
		Vector2(246, 224), Vector2(238, 274), Vector2(188, 330), Vector2(144, 392), Vector2(148, 464)
	]
	var east_ctrl: Array = [
		Vector2(316, 28), Vector2(342, 82), Vector2(364, 134), Vector2(362, 180),
		Vector2(344, 224), Vector2(354, 276), Vector2(328, 332), Vector2(290, 392), Vector2(292, 464)
	]
	var west_pts: Array[Vector2] = _sample_catmull_rom(west_ctrl, 12)
	var east_pts: Array[Vector2] = _sample_catmull_rom(east_ctrl, 12)

	# 1. 统一 4 FPS 动态水体 Polygon2D（唯一水体渲染源，彻底消除独立矩形水块！）
	var outer_pts := PackedVector2Array()
	for p in west_pts:
		outer_pts.append(o + p)
	for i in range(east_pts.size() - 1, -1, -1):
		outer_pts.append(o + east_pts[i])
	water_poly = Polygon2D.new()
	water_poly.polygon = outer_pts
	water_poly.texture = water_frame_texs[0]
	water_poly.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	water_poly.z_index = -14
	add_child(water_poly)

	# 2. P0: 基于共享河岸曲线生成的连续浅水带 & 深水中心带（零矩形叠加，像素边缘清晰！）
	var shallow_w := PackedVector2Array()
	var shallow_e := PackedVector2Array()
	var core_pts := PackedVector2Array()
	for i in range(west_pts.size()):
		var pw: Vector2 = west_pts[i]
		var pe: Vector2 = east_pts[i]
		var span: Vector2 = pe - pw
		shallow_w.append(o + pw)
		shallow_e.append(o + pe)
		core_pts.append(o + pw + span * 0.24)
	for i in range(west_pts.size() - 1, -1, -1):
		var pw: Vector2 = west_pts[i]
		var pe: Vector2 = east_pts[i]
		var span: Vector2 = pe - pw
		shallow_w.append(o + pw + span * 0.13)
		shallow_e.append(o + pe - span * 0.13)
		core_pts.append(o + pe - span * 0.24)

	for band_pts in [shallow_w, shallow_e]:
		var sp := Polygon2D.new()
		sp.polygon = band_pts
		sp.color = Color(0.28, 0.72, 0.68, 0.17)
		sp.z_index = -13
		add_child(sp)
	var cp := Polygon2D.new()
	cp.polygon = core_pts
	cp.color = Color(0.04, 0.18, 0.24, 0.15)
	cp.z_index = -13
	add_child(cp)

	# 3. 沿同一套样条曲线密铺已剥离静态水体的 Rev2.1 四向直岸/斜岸（桥下右侧完全不放遮挡装饰，真实检验水线！）
	_place_continuous_bank(o, west_pts, true)
	_place_continuous_bank(o, east_pts, false)
	_put("arc_concave_04", o + Vector2(242, 34), -7)
	_put("prop_05", o + Vector2(242, 38), -6)

	# 4. 共享样条物理碰撞边界
	bridge_pos = o + Vector2(296, 260)
	_add_segment_chain(o, west_pts, 204.0, 250.0)
	_add_segment_chain(o, east_pts, 204.0, 250.0)

	# 5. P2: 保留 Rev2 已验证的分层石桥（底层桥面 + YSort 前护栏遮挡 + 真实护栏碰撞导轨）
	var bl: Dictionary = meta_root["bridge_layers"]
	var b_anc: Array = bl["anchor_px"]
	var back_s := Sprite2D.new()
	back_s.texture = load(str(bl["back_and_deck_res"]))
	back_s.centered = false
	back_s.offset = Vector2(-float(b_anc[0]), -float(b_anc[1]))
	back_s.position = bridge_pos
	back_s.z_index = -5
	add_child(back_s)

	var front_s := Sprite2D.new()
	front_s.texture = load(str(bl["front_railing_res"]))
	front_s.centered = false
	front_s.offset = Vector2(-float(b_anc[0]), -float(b_anc[1]) + 8.0)
	front_s.position = bridge_pos + Vector2(0, -8)
	ysort.add_child(front_s)

	var deck_pts: Array = bl["walkable_deck_centerline_local"]
	var rail_n: Array[Vector2] = []
	var rail_s: Array[Vector2] = []
	for dp in deck_pts:
		var v := Vector2(float(dp[0]), float(dp[1]))
		rail_n.append(v + Vector2(0, -9))
		rail_s.append(v + Vector2(0, 9))
	_add_segment_chain(bridge_pos, rail_n)
	_add_segment_chain(bridge_pos, rail_s)

	# 6. 水磨坊 + 旋转水车（保留 Rev2 成果）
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

	# 7. P1: 克制、群落式的自然水岸点缀（远离桥下东岸水线，绝不遮挡接缝检验区！）
	_put("prop_13", o + Vector2(218, 382), -6)        # 南湾荷花群
	_put("prop_12", o + Vector2(194, 400), -6)        # 浮萍荷叶
	_put("prop_04", o + Vector2(138, 192), -6, true)  # 水磨坊西侧苔石组
	_put("prop_01", o + Vector2(118, 212), -6, true)  # 碎苔石
	_put("prop_07", o + Vector2(140, 312), -6, true)  # 西岸芦苇丛
	_put("prop_10", o + Vector2(124, 326), -6, true)  # 岸边粉野花
	_put("prop_09", o + Vector2(394, 356), -6, true)  # 远东岸香蒲（远离水线）
	_put("prop_11", o + Vector2(408, 372), -6, true)  # 黄野花
	_put("prop_15", o + Vector2(336, 428), -6)        # 南端苔藓倒木


func _place_continuous_bank(origin: Vector2, pts: Array[Vector2], is_west: bool) -> void:
	# P1: 打破均匀砌筑感，使用确定性轻度步长与变体扰动
	var rng := RandomNumberGenerator.new()
	rng.seed = 20265621 if is_west else 20265622
	var acc_dist: float = 0.0
	var next_place: float = 6.0
	var idx_var: int = 0
	for i in range(1, pts.size()):
		var p_prev: Vector2 = pts[i - 1]
		var p_cur: Vector2 = pts[i]
		acc_dist += p_prev.distance_to(p_cur)
		if acc_dist < next_place:
			continue
		var p_a: Vector2 = pts[maxi(0, i - 4)]
		var p_b: Vector2 = pts[mini(pts.size() - 1, i + 4)]
		var tang: Vector2 = (p_b - p_a).normalized()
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


func _update_player_frame() -> void:
	if player_sprite == null:
		return
	var d_idx: int = 0
	if abs(facing_dir.x) > abs(facing_dir.y):
		d_idx = 1 if facing_dir.x < 0.0 else 2
	else:
		d_idx = 3 if facing_dir.y < 0.0 else 0
	player_sprite.frame = ((1 + d_idx) * 4 + (int(walk_timer) % 4)) if is_moving else d_idx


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


func _shot(name: String, center: Vector2, zoom: float) -> void:
	camera.position = center
	camera.zoom = Vector2(zoom, zoom)
	await _frames(5)
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(SHOT_DIR).path_join(name))
	print("[B56B_R21] saved ", name)


func _run_capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))

	# 1. 保留真实物理碰撞 & 西<->东完整过桥回归测试
	player.position = s_origin + Vector2(130, 332)
	await _frames(2)
	var p_blk := await _walk_phys_to(s_origin + Vector2(260, 332), 110.0, 90)
	results.append("西岸样条碰撞阻挡: end=%s blocked=%s" % [str(p_blk.round()), str(p_blk.x < s_origin.x + 195)])

	player.position = bridge_pos + Vector2(-92, -14)
	await _frames(2)
	await _walk_phys_to(bridge_pos + Vector2(-50, -28), 96.0, 60)
	var p_apex := await _walk_phys_to(bridge_pos + Vector2(0, -47), 96.0, 60)
	await _walk_phys_to(bridge_pos + Vector2(50, -31), 96.0, 60)
	var p_east := await _walk_phys_to(bridge_pos + Vector2(92, -16), 96.0, 60)
	results.append("西->东真实物理过桥: apex=%s end=%s pass=%s" % [str(p_apex.round()), str(p_east.round()), str(p_east.x > bridge_pos.x + 76)])

	await _walk_phys_to(bridge_pos + Vector2(50, -31), 96.0, 60)
	await _walk_phys_to(bridge_pos + Vector2(0, -47), 96.0, 60)
	await _walk_phys_to(bridge_pos + Vector2(-50, -28), 96.0, 60)
	var p_west := await _walk_phys_to(bridge_pos + Vector2(-92, -14), 96.0, 60)
	results.append("东->西真实物理过桥: end=%s pass=%s" % [str(p_west.round()), str(p_west.x < bridge_pos.x - 76)])

	for r in results:
		print("[B56B_R21] ", r)

	# 2. 将主角定位到拱桥顶拍摄标准验收截图
	player.position = bridge_pos + Vector2(0, -47)
	facing_dir = Vector2.RIGHT
	is_moving = false
	_update_player_frame()

	_set_water_frame(0)
	await _shot("01_water_edge_detail_1x.png", s_origin + Vector2(264, 248), 1.0)
	await _shot("02_water_edge_detail_2x.png", s_origin + Vector2(290, 318), 2.0)
	await _shot("03_full_s_curve_creek_2x.png", s_origin + Vector2(264, 240), 2.0)
	await _shot("04_bridge_watermill_integration_2x.png", s_origin + Vector2(256, 186), 2.0)

	# 3. 逐帧截取 4 帧动态水面动画用于合成 06_water_animation_4frames.png
	for fi in range(4):
		_set_water_frame(fi)
		await _shot("_tmp_water_f%d.png" % fi, s_origin + Vector2(284, 306), 2.0)

	var out := FileAccess.open(ProjectSettings.globalize_path(SHOT_DIR).path_join("collision_results.txt"), FileAccess.WRITE)
	out.store_string("\n".join(results))
	out.close()
	print("[B56B_R21] CAPTURE_COMPLETE")
	get_tree().quit(0)


func _frames(n: int) -> void:
	for _i in range(n):
		await RenderingServer.frame_post_draw
