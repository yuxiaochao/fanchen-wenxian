extends Node2D
## Batch-5.6A Rev2 围栏补充素材独立验收场景（不改动正式地图/Rev1文件/业务逻辑）
## 运行：godot --path . res://scenes/tests/art_test_batch5_6a_rev2_fences.tscn -- --capture

const META_R1: String = "res://assets/art_test/batch5_6/fences/batch5_6a_meta.json"
const META_R2: String = "res://assets/art_test/batch5_6/fences_rev2/batch5_6a_rev2_meta.json"
const B2_META: String = "res://assets/art_test/protagonist_batch2/protagonist_batch2_meta.json"
const GRASS: String = "res://assets/tilesets/qingshi_stage_c/qingshi_grass_base.png"
const OLD_DIR: String = "res://assets/art_test/batch5_5/farmland/"
const SHOT_DIR: String = "res://docs/screenshots/batch5_6a_rev2"

var r1: Dictionary = {}
var r2: Dictionary = {}
var ysort: Node2D
var camera: Camera2D
var player: CharacterBody2D
var player_sprite: Sprite2D
var farm_origin: Vector2
var results: Array[String] = []


func _ready() -> void:
	r1 = JSON.parse_string(FileAccess.open(META_R1, FileAccess.READ).get_as_text())["items"]
	r2 = JSON.parse_string(FileAccess.open(META_R2, FileAccess.READ).get_as_text())["items"]
	_ground(Rect2(-64, -64, 2600, 1400))
	ysort = Node2D.new()
	ysort.y_sort_enabled = true
	add_child(ysort)
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()

	_build_all_modules(Vector2(0, 0))          # A: 19 个 Rev2 模块 + Rev1 色调比例参照
	_build_vertical_ns(Vector2(0, 420))        # B: 南北向连续拼接（>=4段）
	_build_corners_junctions(Vector2(700, 420))# C: 四向转角 / 阶梯件 / 十字件
	_build_gate_test(Vector2(0, 820))          # D: 第二行门框南北 vs 东侧朝向实测
	_build_farmland_rev2(Vector2(1400, 420))   # E+F: 7x6 农田完整围合 + 真实碰撞 + YSort
	_spawn_player(Vector2(1590, 600))

	if "--capture" in OS.get_cmdline_user_args():
		call_deferred("_capture")


func _ground(r: Rect2) -> void:
	var tex: Texture2D = load(GRASS)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5607
	var cols: int = int(tex.get_width() / 32)
	for ty in range(int(r.size.y / 32)):
		for tx in range(int(r.size.x / 32)):
			var s := Sprite2D.new()
			s.texture = tex
			s.centered = false
			s.region_enabled = true
			s.region_rect = Rect2((rng.randi() % mini(cols, 4)) * 32, 0, 32, 32)
			s.position = r.position + Vector2(tx * 32, ty * 32)
			s.z_index = -10
			add_child(s)


func _label(t: String, p: Vector2, sz: int = 8) -> void:
	var l := Label.new()
	l.text = t
	l.position = p
	l.z_index = 50
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", Color(1, 0.96, 0.85))
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.1, 0.12))
	l.add_theme_constant_override("outline_size", 3)
	add_child(l)


func _put_item(dict: Dictionary, id: String, pos: Vector2, collide: bool = true) -> Node2D:
	var it: Dictionary = dict[id]
	var tex: Texture2D = load(str(it["res_path"]))
	var body := StaticBody2D.new()
	body.position = pos
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	var anc: Array = it["anchor_px"]
	s.offset = Vector2(-float(anc[0]), -float(anc[1]))
	body.add_child(s)
	if collide:
		var cr: Array = it["collision_rect"]
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = Vector2(maxf(float(cr[2]) - 2.0, 4.0), maxf(float(cr[3]), 6.0))
		cs.shape = rs
		cs.position = Vector2(float(cr[0]) + float(cr[2]) * 0.5, float(cr[1]) + float(cr[3]) * 0.5)
		body.add_child(cs)
	ysort.add_child(body)
	return body


# A: 全部 19 个 Rev2 模块 + Rev1 对照
func _build_all_modules(o: Vector2) -> void:
	_label("A Rev2 全部 19 个模块（0.25x 最近邻，去棕绿光晕 + 暖木色校准）", o + Vector2(4, 2), 9)
	var x: float = o.x + 14
	var y: float = o.y + 92
	var row_h: float = 0.0
	for id in r2.keys():
		var sz: Array = r2[id]["size"]
		if x + float(sz[0]) > o.x + 620:
			x = o.x + 14
			y += row_h + 26
			row_h = 0.0
		_put_item(r2, id, Vector2(x + float(sz[0]) * 0.5, y), false)
		row_h = maxf(row_h, float(sz[1]))
		x += float(sz[0]) + 14
	# 底部并排对比 Rev1 vs Rev2 木色与立柱粗细
	_label("Rev1 vs Rev2 色调/立柱粗细对照：", o + Vector2(14, 278), 8)
	_put_item(r1, "fence_h_long_a", o + Vector2(64, 330), false)
	_put_item(r1, "post_a", o + Vector2(120, 330), false)
	_put_item(r2, "post_stone_v", o + Vector2(146, 330), false)
	_put_item(r2, "fence_v_2post", o + Vector2(180, 330), false)
	_put_item(r2, "corner_sw_a", o + Vector2(226, 330), false)


# B: 南北向连续拼接测试（>= 4 段）
func _build_vertical_ns(o: Vector2) -> void:
	_label("B 南北向连续拼接：左=fence_v_2post×6(步长19)  中=fence_v_3post×4(步长38)  右=接cross_4dir与端柱", o + Vector2(4, 0), 8)
	for i in range(6):
		_put_item(r2, "fence_v_2post", o + Vector2(96, 86 + i * 19), false)
	for i in range(4):
		_put_item(r2, "fence_v_3post", o + Vector2(240, 104 + i * 38), false)
	# 右列：2post×2 + cross_4dir + 2post×2 + 两侧接 Rev1 横向围栏
	_put_item(r2, "fence_v_2post", o + Vector2(410, 100), false)
	_put_item(r2, "fence_v_2post", o + Vector2(410, 119), false)
	_put_item(r2, "cross_4dir", o + Vector2(410, 152), false)
	_put_item(r1, "fence_h_long_a", o + Vector2(455, 139), false)
	_put_item(r1, "fence_h_long_a", o + Vector2(365, 139), false)
	_put_item(r2, "fence_v_2post", o + Vector2(410, 190), false)
	_put_item(r2, "fence_v_2post", o + Vector2(410, 209), false)
	_label("2post×6 (步长19)", o + Vector2(64, 240))
	_label("3post×4 (步长38)", o + Vector2(204, 240))
	_label("纵向+十字+横向实测", o + Vector2(368, 240))


# C: 四向转角与连接件测试
func _build_corners_junctions(o: Vector2) -> void:
	_label("C 转角闭环实测：左下(corner_sw_a) / 右下(corner_se_a) 有专用件；左上/右上无专用件(仅重柱拼合测试)", o + Vector2(4, 0), 8)
	# 小矩形闭环：展示 SW/SE 专用转角 vs NW/NE 重柱拼合
	var bx: float = o.x + 110
	var by: float = o.y + 88
	# 北边 Rev1 横向
	_put_item(r1, "fence_h_long_a", Vector2(bx + 32, by), false)
	_put_item(r1, "fence_h_long_a", Vector2(bx + 96, by), false)
	# 西边 Rev2 纵向 (从 NW 柱向下)
	_put_item(r2, "fence_v_3post", Vector2(bx, by + 38), false)
	_put_item(r2, "fence_v_3post", Vector2(bx, by + 76), false)
	# 东边 Rev2 纵向 (从 NE 柱向下)
	_put_item(r2, "fence_v_3post", Vector2(bx + 128, by + 38), false)
	_put_item(r2, "fence_v_3post", Vector2(bx + 128, by + 76), false)
	# 底部 SW / SE 专用转角 + 南边横向
	_put_item(r2, "corner_sw_a", Vector2(bx + 8, by + 106), false)
	_put_item(r2, "corner_se_a", Vector2(bx + 122, by + 106), false)
	_put_item(r1, "fence_h_long_a", Vector2(bx + 65, by + 106), false)
	_label("NW(无专用件)", Vector2(bx - 36, by - 36))
	_label("NE(无专用件)", Vector2(bx + 112, by - 36))
	_label("SW(corner_sw_a)", Vector2(bx - 36, by + 114))
	_label("SE(corner_se_a)", Vector2(bx + 100, by + 114))

	# 右侧单独展示 4 个转角原件 + 3 个阶梯 T/Z 连接件
	var cx: float = o.x + 340
	_put_item(r2, "corner_sw_a", Vector2(cx, by + 20), false)
	_put_item(r2, "corner_se_a", Vector2(cx + 56, by + 20), false)
	_put_item(r2, "corner_sw_b", Vector2(cx + 112, by + 20), false)
	_put_item(r2, "corner_se_b", Vector2(cx + 168, by + 20), false)
	_label("2:SW  3:SE  4:SW  5:SE (缺NW/NE)", Vector2(cx - 12, by + 30))

	_put_item(r2, "junction_step_ne", Vector2(cx + 10, by + 110), false)
	_put_item(r2, "junction_step_se_a", Vector2(cx + 76, by + 110), false)
	_put_item(r2, "junction_step_se_b", Vector2(cx + 142, by + 110), false)
	_label("阶梯错位件 8/9/10", Vector2(cx, by + 120))


# D: 门框朝向验证（南侧正面 vs 东侧纵向）
func _build_gate_test(o: Vector2) -> void:
	_label("D 第二行门框(gate_open_front_a/b) 朝向验证：左=南侧横向(合格)  右=强放东侧纵向(透视冲突/不合格)", o + Vector2(4, 0), 8)
	# 左：横向围栏中间接 gate_open_front_a（正确！）
	_put_item(r1, "fence_h_long_a", o + Vector2(68, 130), false)
	_put_item(r2, "gate_open_front_a", o + Vector2(126, 130), false)
	_put_item(r1, "fence_h_long_a", o + Vector2(184, 130), false)
	_label("南侧正面入口：衔接自然", o + Vector2(68, 150))
	# 右：纵向围栏中间强放 gate_open_front_b（展示朝向冲突）
	_put_item(r2, "fence_v_3post", o + Vector2(360, 106), false)
	_put_item(r2, "gate_open_front_b", o + Vector2(360, 146), false)
	_put_item(r2, "fence_v_3post", o + Vector2(360, 212), false)
	_label("东侧纵向入口：门框仍朝正面(不合格)", o + Vector2(300, 232))


# E + F: 7x6 瓦片农田完整围合（使用 Rev2 真正南北向围栏段，东侧留无伪造门洞的开放入口）
func _build_farmland_rev2(o: Vector2) -> void:
	farm_origin = o + Vector2(90, 84)
	_label("E 7×6 瓦片农田围合（Rev1 东西向 + Rev2 真正南北向 fence_v_3post/2post + SW/SE转角，东侧留入口）", o + Vector2(4, 0), 8)
	var soil: Texture2D = load(OLD_DIR + "farm_soil_h.png")
	var wheat: Texture2D = load(OLD_DIR + "farm_wheat_tile.png")
	var cab: Texture2D = load(OLD_DIR + "farm_cabbage_tile.png")
	for ty in range(6):
		for tx in range(7):
			var s := Sprite2D.new()
			if ty <= 1 and tx <= 2: s.texture = wheat
			elif ty >= 4 and tx <= 2: s.texture = cab
			elif ty % 2 == 1 and tx >= 4: s.texture = cab
			else: s.texture = soil
			s.centered = false
			s.position = farm_origin + Vector2(tx * 32, ty * 32)
			s.z_index = -8
			add_child(s)

	var w: float = 7 * 32  # 224
	var h: float = 6 * 32  # 192
	# 北边：Rev1 东西向（3 段 long_a 步长64 + 1 段 u_short）
	_put_item(r1, "fence_h_long_a", farm_origin + Vector2(32, 0))
	_put_item(r1, "fence_h_long_a", farm_origin + Vector2(96, 0))
	_put_item(r1, "fence_h_long_a", farm_origin + Vector2(160, 0))
	_put_item(r1, "fence_u_short", farm_origin + Vector2(209, 0))

	# 西边：Rev2 真正南北向连续围栏（5 段 fence_v_3post，步长 38，从 y=38 到 y=190）
	for i in range(5):
		_put_item(r2, "fence_v_3post", farm_origin + Vector2(-2, 38 + i * 38))

	# 东边：上段 2×fence_v_3post（y=38, 76），中间留 48px 开放入口，下段 2×fence_v_3post（y=152, 190）
	_put_item(r2, "fence_v_3post", farm_origin + Vector2(w + 2, 38))
	_put_item(r2, "fence_v_3post", farm_origin + Vector2(w + 2, 76))
	_put_item(r2, "fence_v_3post", farm_origin + Vector2(w + 2, 152))
	_put_item(r2, "fence_v_3post", farm_origin + Vector2(w + 2, 190))

	# 南边：SW/SE 专用转角 + Rev1 东西向
	_put_item(r2, "corner_sw_a", farm_origin + Vector2(6, h + 6))
	_put_item(r1, "fence_h_long_a", farm_origin + Vector2(56, h + 6))
	_put_item(r1, "fence_h_long_a", farm_origin + Vector2(120, h + 6))
	_put_item(r1, "fence_h_long_a", farm_origin + Vector2(174, h + 6))
	_put_item(r2, "corner_se_a", farm_origin + Vector2(w - 4, h + 6))


func _spawn_player(pos: Vector2) -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.open(B2_META, FileAccess.READ).get_as_text())
	player = CharacterBody2D.new()
	player.position = pos
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 6.0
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
	await _frames(4)
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(SHOT_DIR).path_join(name))
	print("[B56A_R2] saved ", name)


func _move_test(label: String, start: Vector2, dir: Vector2, steps: int) -> Vector2:
	player.position = start
	await _frames(2)
	for _i in range(steps):
		player.velocity = dir * 120.0
		player.move_and_slide()
		await get_tree().physics_frame
	var r: String = "%s: start=%s end=%s" % [label, str(start), str(player.position.round())]
	results.append(r)
	print("[B56A_R2] ", r)
	return player.position


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	await _shot("01_rev2_all_modules_1x.png", Vector2(640, 360), 1.0)
	await _shot("02_rev2_all_modules_2x.png", Vector2(320, 180), 2.0)
	await _shot("03_ns_vertical_connection_2x.png", Vector2(260, 420 + 140), 2.0)
	await _shot("04_four_corners_and_junctions_2x.png", Vector2(700 + 290, 420 + 135), 2.0)
	await _shot("05_gate_orientation_test_2x.png", Vector2(240, 820 + 140), 2.0)

	# 真实角色物理碰撞测试
	var fo: Vector2 = farm_origin
	var inside := fo + Vector2(112, 96)
	var p1 := await _move_test("北侧围栏阻挡(向北)", inside, Vector2.UP, 90)
	var p2 := await _move_test("南侧围栏阻挡(向南)", inside, Vector2.DOWN, 90)
	var p3 := await _move_test("西侧Rev2南北向围栏阻挡(向西)", inside, Vector2.LEFT, 120)
	var p4 := await _move_test("东侧上段Rev2南北向阻挡(y=48,向东)", fo + Vector2(150, 48), Vector2.RIGHT, 70)
	var p5 := await _move_test("东侧开放入口通行(y=104,向东)", fo + Vector2(150, 104), Vector2.RIGHT, 70)
	var p6 := await _move_test("东侧下段Rev2南北向阻挡(y=164,向东)", fo + Vector2(150, 164), Vector2.RIGHT, 70)
	var summary := "判定: 北=%s 南=%s 西=%s 东上=%s 东口通行=%s 东下=%s" % [
		str(p1.y > fo.y), str(p2.y < fo.y + 200), str(p3.x > fo.x - 4),
		str(p4.x < fo.x + 230), str(p5.x > fo.x + 250), str(p6.x < fo.x + 230)]
	results.append(summary)
	print("[B56A_R2] ", summary)

	player.position = fo + Vector2(112, 96)
	player_sprite.frame = 0
	await _shot("06_closed_farmland_rev2_2x.png", fo + Vector2(112, 100), 2.0)

	# Y-Sort 遮挡实测：北栏后方 + 南栏前方 + 西侧纵栏旁
	player.position = fo + Vector2(64, -4)
	player_sprite.frame = 3
	var p_front := player.duplicate() as CharacterBody2D
	ysort.add_child(p_front)
	p_front.position = fo + Vector2(152, 206)
	var p_side := player.duplicate() as CharacterBody2D
	ysort.add_child(p_side)
	p_side.position = fo + Vector2(10, 112)
	await _shot("07_player_collision_ysort_rev2_2x.png", fo + Vector2(112, 104), 2.0)
	p_front.queue_free()
	p_side.queue_free()

	var out := FileAccess.open(ProjectSettings.globalize_path(SHOT_DIR).path_join("collision_results.txt"), FileAccess.WRITE)
	out.store_string("\n".join(results))
	out.close()
	print("[B56A_R2] CAPTURE_COMPLETE")
	get_tree().quit(0)


func _frames(n: int) -> void:
	for _i in range(n):
		await RenderingServer.frame_post_draw
