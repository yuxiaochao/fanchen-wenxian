extends Node2D
## Batch-5.6A 围栏素材独立验收场景（不涉及正式地图/正式 TileSet/业务逻辑）
## 运行：godot --path . res://scenes/tests/art_test_batch5_6a_fences.tscn -- --capture

const META: String = "res://assets/art_test/batch5_6/fences/batch5_6a_meta.json"
const B2_META: String = "res://assets/art_test/protagonist_batch2/protagonist_batch2_meta.json"
const GRASS: String = "res://assets/tilesets/qingshi_stage_c/qingshi_grass_base.png"
const SHOT_DIR: String = "res://docs/screenshots/batch5_6a"
const OLD_DIR: String = "res://assets/art_test/batch5_5/farmland/"

var items: Dictionary = {}
var ysort: Node2D
var camera: Camera2D
var player: CharacterBody2D
var player_sprite: Sprite2D
var results: Array[String] = []


func _ready() -> void:
	var f := FileAccess.open(META, FileAccess.READ)
	items = JSON.parse_string(f.get_as_text())["items"]
	f.close()
	_ground(Rect2(-64, -64, 2600, 1400))
	ysort = Node2D.new()
	ysort.y_sort_enabled = true
	add_child(ysort)
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()

	_build_module_grid(Vector2(0, 0))         # A: 全部模块
	_build_horizontal(Vector2(0, 420))        # B
	_build_vertical(Vector2(700, 420))        # C
	_build_corners(Vector2(0, 820))           # D
	_build_farmland(Vector2(1400, 420))       # E + F
	_build_old_vs_new(Vector2(700, 820))      # G
	_spawn_player(Vector2(1720, 760))

	if "--capture" in OS.get_cmdline_user_args():
		call_deferred("_capture")


# ---------- 构建工具 ----------
func _ground(r: Rect2) -> void:
	var tex: Texture2D = load(GRASS)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5606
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


func _put(id: String, pos: Vector2, collide: bool = true) -> Node2D:
	var it: Dictionary = items[id]
	return _put_tex(load(str(it["res_path"])), it["anchor_px"], pos, collide, it["size"][0])


func _put_tex(tex: Texture2D, anchor: Array, pos: Vector2, collide: bool, w: float) -> Node2D:
	var body := StaticBody2D.new()
	body.position = pos
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.offset = Vector2(-float(anchor[0]), -float(anchor[1]))
	body.add_child(s)
	if collide:
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = Vector2(w - 2, 6)
		cs.shape = rs
		cs.position = Vector2(0, -2)
		body.add_child(cs)
	ysort.add_child(body)
	return body


func _old(file: String, pos: Vector2) -> void:
	var tex: Texture2D = load(OLD_DIR + file)
	_put_tex(tex, [tex.get_width() / 2, tex.get_height() - 2], pos, false, tex.get_width())


# ---------- A ----------
func _build_module_grid(o: Vector2) -> void:
	_label("A 全部 34 个 Batch-5.6A 模块（最近邻 0.41x，原生 Alpha）", o + Vector2(4, 2), 9)
	var x: float = o.x + 12
	var y: float = o.y + 70
	var row_h: float = 0
	for id in items.keys():
		var sz: Array = items[id]["size"]
		if x + float(sz[0]) > o.x + 630:
			x = o.x + 12
			y += row_h + 26
			row_h = 0
		_put(id, Vector2(x + float(sz[0]) / 2.0, y), false)
		row_h = maxf(row_h, float(sz[1]))
		x += float(sz[0]) + 10


# ---------- B ----------
func _build_horizontal(o: Vector2) -> void:
	_label("B 东西向连续拼接：fence_h_long_a ×6（步长 64）/ fence_h_short ×6（步长 37）/ fence_h_long_b ×6（步长 45）", o + Vector2(4, 0))
	for i in range(6):
		_put("fence_h_long_a", o + Vector2(60 + i * 64, 80))
		_put("fence_h_short", o + Vector2(60 + i * 37, 160))
		_put("fence_h_long_b", o + Vector2(60 + i * 45, 240))
	results.append("B: fence_h_long_a / fence_h_short / fence_h_long_b 各 6 段连续拼接已渲染")


# ---------- C ----------
func _build_vertical(o: Vector2) -> void:
	_label("C 南北向拼接尝试（素材中无真正南北向围栏段，以下均为替代尝试）", o + Vector2(4, 0))
	for i in range(5):
		_put("post_tall_a", o + Vector2(70, 80 + i * 32))
		_put("fence_turn_stub_r_c", o + Vector2(170, 80 + i * 32))
		_put("gate_post_pair_l", o + Vector2(270, 80 + i * 32))
		_old("farm_fence_v_seg.png", o + Vector2(380, 80 + i * 32))
	_label("立柱堆叠", o + Vector2(50, 50))
	_label("stub_r_c 堆叠", o + Vector2(140, 50))
	_label("post_pair 堆叠", o + Vector2(240, 50))
	_label("旧 5.5C v_seg", o + Vector2(350, 50))


# ---------- D ----------
func _build_corners(o: Vector2) -> void:
	_label("D 转角连接：corner_l_a / b / c / d 与东西向围栏衔接", o + Vector2(4, 0))
	var ids: Array = ["corner_l_a", "corner_l_b", "corner_l_c", "corner_l_d"]
	for i in range(4):
		var base: Vector2 = o + Vector2(60 + i * 160, 100)
		var it: Dictionary = items[ids[i]]
		var px: int = int(it["post_centers_x"][0]) - int(it["anchor_px"][0])
		_put(ids[i], base)
		# 在转角立柱两侧尝试接续长围栏
		_put("fence_h_end_open_l", base + Vector2(px - 30, 0))
		_put("fence_h_end_open_r", base + Vector2(px + 30, 0))
		_label(ids[i], base + Vector2(-20, 20))
	_put("tee_down", o + Vector2(140, 220))
	_put("cross_a", o + Vector2(300, 220))
	_put("cross_b", o + Vector2(460, 220))
	_label("tee_down / cross_a / cross_b", o + Vector2(120, 240))


# ---------- E / F ----------
var farm_origin: Vector2
func _build_farmland(o: Vector2) -> void:
	farm_origin = o + Vector2(80, 80)
	_label("E 7×6 瓦片农田围合（东侧入口 gate_open_frame）", o + Vector2(4, 0))
	var soil: Texture2D = load(OLD_DIR + "farm_soil_h.png")
	var crop: Texture2D = load(OLD_DIR + "farm_cabbage_tile.png")
	for ty in range(6):
		for tx in range(7):
			var s := Sprite2D.new()
			s.texture = crop if (ty % 2 == 1) else soil
			s.centered = false
			s.position = farm_origin + Vector2(tx * 32, ty * 32)
			s.z_index = -8
			add_child(s)
	var w: float = 7 * 32
	var h: float = 6 * 32
	# 北、南：长围栏（步长 64），总宽 224 -> 3 段 long_a + 1 段 long_b 的余量
	for side_y in [0.0, h + 8]:
		_put("fence_h_long_a", farm_origin + Vector2(32, side_y))
		_put("fence_h_long_a", farm_origin + Vector2(96, side_y))
		_put("fence_h_long_a", farm_origin + Vector2(160, side_y))
		_put("fence_u_short", farm_origin + Vector2(209, side_y))
	# 西侧：没有南北向围栏段 -> 用立柱按 16px 堆叠作为“替代”（如实标注）
	for i in range(1, 12):
		_put("post_tall_a", farm_origin + Vector2(-3, i * 16 + 4))
	# 东侧：上下两段立柱 + 中间开放式入口
	for i in range(1, 4):
		_put("post_tall_a", farm_origin + Vector2(w + 2, i * 16 + 4))
	for i in range(9, 12):
		_put("post_tall_a", farm_origin + Vector2(w + 2, i * 16 + 4))
	_put("gate_open_frame", farm_origin + Vector2(w + 2, 120), false)
	# 入口门框两侧立柱碰撞（门洞本身可通行）
	_label("西/东侧为立柱堆叠替代（非真正南北向围栏）", o + Vector2(4, h + 120))


func _spawn_player(pos: Vector2) -> void:
	var f := FileAccess.open(B2_META, FileAccess.READ)
	var meta: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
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


# ---------- G ----------
func _build_old_vs_new(o: Vector2) -> void:
	_label("G 新旧混排：上排旧 5.5C/Batch-4，下排新 5.6A", o + Vector2(4, 0))
	_old("farm_fence_h_long.png", o + Vector2(70, 90))
	_old("farm_fence_h_mid.png", o + Vector2(190, 90))
	_old("farm_fence_gate.png", o + Vector2(280, 90))
	var bt: Texture2D = load("res://assets/art_test/environment_batch4/fence_wood_v3.png")
	_put_tex(bt, [bt.get_width() / 2, bt.get_height() - 2], o + Vector2(370, 90), false, bt.get_width())
	_put("fence_h_long_a", o + Vector2(70, 170), false)
	_put("fence_h_short", o + Vector2(190, 170), false)
	_put("gate_crossbrace", o + Vector2(280, 170), false)
	_put("fence_h_long_b", o + Vector2(370, 170), false)
	# 直接首尾相接
	_old("farm_fence_h_long.png", o + Vector2(100, 250))
	_put("fence_h_long_a", o + Vector2(186, 250), false)
	_old("farm_fence_h_long.png", o + Vector2(272, 250))
	_label("旧-新-旧 首尾直接相接", o + Vector2(60, 270))


# ---------- 截图与碰撞测试 ----------
func _shot(name: String, center: Vector2, zoom: float) -> void:
	camera.position = center
	camera.zoom = Vector2(zoom, zoom)
	await _frames(4)
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(SHOT_DIR).path_join(name))
	print("[B56A] saved ", name)


func _move_test(label: String, start: Vector2, dir: Vector2, steps: int) -> Vector2:
	player.position = start
	await _frames(2)
	for i in range(steps):
		player.velocity = dir * 120.0
		player.move_and_slide()
		await get_tree().physics_frame
	var r: String = "%s: start=%s end=%s" % [label, str(start), str(player.position.round())]
	results.append(r)
	print("[B56A] ", r)
	return player.position


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	await _shot("01_all_modules_1x.png", Vector2(640, 360), 1.0)
	await _shot("02_all_modules_2x.png", Vector2(320, 180), 2.0)
	await _shot("03_horizontal_connection_2x.png", Vector2(320, 420 + 170), 2.0)
	await _shot("04_vertical_connection_2x.png", Vector2(700 + 230, 420 + 150), 2.0)
	await _shot("05_four_corners_2x.png", Vector2(330, 820 + 150), 2.0)

	# F: 碰撞测试
	var fo: Vector2 = farm_origin
	var inside := fo + Vector2(112, 96)
	var p1 := await _move_test("北侧围栏阻挡(从内向北走)", inside, Vector2.UP, 90)
	var p2 := await _move_test("南侧围栏阻挡(从内向南走)", inside, Vector2.DOWN, 90)
	var p3 := await _move_test("东侧入口通行(y=入口, 向东走)", fo + Vector2(150, 112), Vector2.RIGHT, 60)
	var p4 := await _move_test("东侧上段立柱阻挡(y=40, 向东走)", fo + Vector2(150, 40), Vector2.RIGHT, 60)
	var p5 := await _move_test("西侧立柱堆叠阻挡(向西走)", inside, Vector2.LEFT, 120)
	results.append("判定: 北阻挡=%s 南阻挡=%s 东入口通过=%s 东上段阻挡=%s 西阻挡=%s" % [
		str(p1.y > fo.y), str(p2.y < fo.y + 200), str(p3.x > fo.x + 240),
		str(p4.x < fo.x + 230), str(p5.x > fo.x - 4)])
	print("[B56A] ", results[-1])

	player.position = fo + Vector2(112, 96)
	await _shot("06_closed_farmland_2x.png", fo + Vector2(112, 100), 2.0)
	# YSort: 主角站在北侧围栏后方（被遮挡）与南侧围栏前方
	player.position = fo + Vector2(60, -4)
	player_sprite.frame = 3
	var p_front := player.duplicate() as CharacterBody2D
	ysort.add_child(p_front)
	p_front.position = fo + Vector2(150, 206)
	await _shot("07_player_scale_and_occlusion_2x.png", fo + Vector2(112, 110), 2.0)
	p_front.queue_free()
	await _shot("08_old_vs_new_fences_2x.png", Vector2(700 + 230, 820 + 160), 2.0)

	var out := FileAccess.open(ProjectSettings.globalize_path(SHOT_DIR).path_join("collision_results.txt"), FileAccess.WRITE)
	out.store_string("\n".join(results))
	out.close()
	print("[B56A] CAPTURE_COMPLETE")
	get_tree().quit(0)


func _frames(n: int) -> void:
	for i in range(n):
		await RenderingServer.frame_post_draw
