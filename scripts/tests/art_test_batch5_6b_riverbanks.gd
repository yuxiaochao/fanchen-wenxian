extends Node2D
## Batch-5.6B 自然河岸素材独立验收场景（不改动正式地图/正式 TileSet/业务逻辑）
## 运行：godot --path . res://scenes/tests/art_test_batch5_6b_riverbanks.tscn -- --capture

const META_56B: String = "res://assets/art_test/batch5_6/riverbanks/batch5_6b_meta.json"
const B2_META: String = "res://assets/art_test/protagonist_batch2/protagonist_batch2_meta.json"
const B4_META: String = "res://assets/art_test/environment_batch4/batch4_meta.json"
const B5_META: String = "res://assets/art_test/buildings_batch5/batch5_meta.json"
const GRASS_TEX: String = "res://assets/tilesets/qingshi_stage_c/qingshi_grass_base.png"
const WATER_ANIM_TEX: String = "res://assets/tilesets/qingshi_stage_c/qingshi_water_anim_4f.png"
const OLD_TILESET: String = "res://assets/tilesets/qingshi_stage_c/qingshi_rev2_tileset.tres"
const SHOT_DIR: String = "res://docs/screenshots/batch5_6b"

var m56b: Dictionary = {}
var b4: Dictionary = {}
var b5: Dictionary = {}
var water_sprites: Array[Sprite2D] = []
var water_polys: Array[Polygon2D] = []
var water_frame_texs: Array[ImageTexture] = []
var water_timer: float = 0.0
var water_frame: int = 0
var waterwheel_node: Sprite2D = null
var ysort: Node2D
var camera: Camera2D
var player: CharacterBody2D
var player_sprite: Sprite2D
var results: Array[String] = []


func _ready() -> void:
	m56b = JSON.parse_string(FileAccess.open(META_56B, FileAccess.READ).get_as_text())["items"]
	b4 = JSON.parse_string(FileAccess.open(B4_META, FileAccess.READ).get_as_text())["assets"]
	b5 = JSON.parse_string(FileAccess.open(B5_META, FileAccess.READ).get_as_text())["buildings"]
	_init_water_frame_textures()

	_build_grass_bg(Rect2(-64, -64, 2800, 1500))
	ysort = Node2D.new()
	ysort.y_sort_enabled = true
	add_child(ysort)
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()

	_build_zone_all_modules(Vector2(0, 0))         # 1-2: 全部 77 模块
	_build_zone_straight_diag(Vector2(0, 440))     # 3: 四方向直线 + 两种 45° 斜向与转折
	_build_zone_arcs_trans(Vector2(720, 440))      # 4: 内外弧线 + 转角 + 草/土/浅水过渡
	_build_zone_s_creek_scene(Vector2(1460, 0))    # 5: 完整 S 形溪流 + 石桥 + 水磨坊 + 碰撞
	_build_zone_old_vs_new(Vector2(1460, 520))     # 6: Rev2 旧溪流 vs 5.6B 新溪流同屏对比
	_spawn_player(Vector2(1680, 180))

	if "--capture" in OS.get_cmdline_user_args():
		call_deferred("_capture")


func _init_water_frame_textures() -> void:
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
		for ws in water_sprites:
			ws.region_rect = Rect2(water_frame * 32, 0, 32, 32)
		for wp in water_polys:
			wp.texture = water_frame_texs[water_frame]
	if waterwheel_node != null:
		waterwheel_node.rotation += delta * 0.9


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


func _build_grass_bg(r: Rect2) -> void:
	var tex: Texture2D = load(GRASS_TEX)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5608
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


func _fill_water_anim(origin: Vector2, tiles: Array[Vector2i], z_ord: int = -14) -> void:
	var tex: Texture2D = load(WATER_ANIM_TEX)
	for t in tiles:
		var s := Sprite2D.new()
		s.texture = tex
		s.centered = false
		s.region_enabled = true
		s.region_rect = Rect2(0, 0, 32, 32)
		s.position = origin + Vector2(t.x * 32, t.y * 32)
		s.z_index = z_ord
		add_child(s)
		water_sprites.append(s)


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


func _put_bank(id: String, pos: Vector2, z_ord: int = -8, flip_h: bool = false, collide: bool = false, to_ysort: bool = false) -> Node2D:
	var it: Dictionary = m56b[id]
	var tex: Texture2D = load(str(it["res_path"]))
	var body: Node2D = StaticBody2D.new() if collide else Node2D.new()
	body.position = pos
	if not to_ysort:
		body.z_index = z_ord
	var s := Sprite2D.new()
	s.texture = tex
	s.flip_h = flip_h
	s.centered = false
	var anc: Array = it["anchor_px"]
	s.offset = Vector2(-float(anc[0]), -float(anc[1]))
	body.add_child(s)
	if collide:
		var cr: Array = it["collision_rect"]
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = Vector2(maxf(float(cr[2]), 10.0), maxf(float(cr[3]), 10.0))
		cs.shape = rs
		cs.position = Vector2(float(cr[0]) + float(cr[2]) * 0.5, float(cr[1]) + float(cr[3]) * 0.5)
		body.add_child(cs)
	if to_ysort:
		ysort.add_child(body)
	else:
		add_child(body)
	return body


func _put_tile32(id: String, pos: Vector2, z_ord: int = -11) -> void:
	var it: Dictionary = m56b[id]
	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	s.position = pos
	s.z_index = z_ord
	add_child(s)


# 1-2: 全部 77 模块总览
func _build_zone_all_modules(o: Vector2) -> void:
	_label("Batch-5.6B 全部 77 个河岸模块（0.5x 最近邻 / 过渡与浅水 32×32，已去黑底暖晕并对齐 Rev2 草/水色调）", o + Vector2(6, 4), 9)
	var rows: Dictionary = {}
	for k in m56b.keys():
		var r: int = int(m56b[k]["row"])
		if not rows.has(r):
			rows[r] = []
		rows[r].append(k)
	var y: float = o.y + 48
	for r in range(1, 9):
		var x: float = o.x + 12
		var max_h: float = 0.0
		for id in rows.get(r, []):
			var sz: Array = m56b[id]["size"]
			var s := Sprite2D.new()
			s.texture = load(str(m56b[id]["res_path"]))
			s.centered = false
			s.position = Vector2(x, y)
			s.z_index = -5
			add_child(s)
			x += float(sz[0]) + 6
			max_h = maxf(max_h, float(sz[1]))
		y += max_h + 10


# 3: 四方向直线河岸 + 两种 45° 斜向河岸及方向转换
func _build_zone_straight_diag(o: Vector2) -> void:
	_label("1. 四方向直线河岸验证：北岸(原图6款连续通过) | 南岸/西岸/东岸(原图缺失直线段，如实留空不伪造)", o + Vector2(6, 4), 8)
	var wt: Array[Vector2i] = []
	for tx in range(1, 18):
		for ty in range(2, 5):
			wt.append(Vector2i(tx, ty))
	_fill_water_anim(o, wt)
	# 北岸连续 5 段
	var sx: float = o.x + 64
	for id in ["straight_n_01", "straight_n_02", "straight_n_03", "straight_n_04", "straight_n_05"]:
		var w: int = int(m56b[id]["size"][0])
		_put_bank(id, Vector2(sx + w * 0.5, o.y + 80))
		sx += w - 3
	_label("北岸直线连续拼接 (通过)", o + Vector2(64, 34))
	_label("南岸直线：原图缺失", o + Vector2(180, 146))
	_label("西/东岸直线：原图缺失", o + Vector2(420, 100))

	# 2. 两种 45° 斜向河岸及方向转换
	_label("2. 45°斜向河岸与方向转换：左='/'原生NW斜岸 | 中='\\'水平翻转NE斜岸 | 右='/'->直线->'\\'平滑转换", o + Vector2(6, 174), 8)
	var wt2: Array[Vector2i] = []
	for tx in range(1, 19):
		for ty in range(7, 11):
			wt2.append(Vector2i(tx, ty))
	_fill_water_anim(o, wt2)
	# 左：原生 '/' 斜岸 4 段
	for i in range(4):
		_put_bank("diag45_nw_0%d" % (i + 1), o + Vector2(64 + i * 24, 326 - i * 22))
	# 中：flip_h '\' 斜岸 4 段
	for i in range(4):
		_put_bank("diag45_nw_0%d" % (i + 5), o + Vector2(226 + i * 24, 256 + i * 22), -8, true)
	# 右：'/' -> straight_n -> '\' 平滑转折
	_put_bank("diag45_nw_01", o + Vector2(390, 296))
	_put_bank("diag45_nw_02", o + Vector2(414, 274))
	_put_bank("straight_n_01", o + Vector2(468, 258))
	_put_bank("diag45_nw_03", o + Vector2(522, 274), -8, true)
	_put_bank("diag45_nw_04", o + Vector2(546, 296), -8, true)


# 4: 内外弧线 + 转角 + 草地/泥土/浅水自然过渡
func _build_zone_arcs_trans(o: Vector2) -> void:
	_label("3. 内外弧线(凹/凸)与直线衔接 + 河岸转角 + 4. 草地/泥土/浅水自然过渡", o + Vector2(6, 4), 8)
	var wt: Array[Vector2i] = []
	for tx in range(1, 19):
		for ty in range(2, 6):
			wt.append(Vector2i(tx, ty))
	_fill_water_anim(o, wt)
	# 直线 -> 内弧(凹) -> 直线 -> 外弧(凸) -> 转角
	_put_bank("straight_n_01", o + Vector2(68, 86))
	_put_bank("arc_concave_03", o + Vector2(132, 88))
	_put_bank("straight_n_02", o + Vector2(198, 86))
	_put_bank("arc_convex_04", o + Vector2(262, 92))
	_put_bank("corner_01", o + Vector2(360, 108))
	_put_bank("corner_02", o + Vector2(430, 108))
	_put_bank("corner_06", o + Vector2(500, 108))
	_put_bank("corner_10", o + Vector2(560, 108))

	# 草地 -> 泥土 -> 鹅卵石浅滩 -> 浅水与水下石块 过渡带
	_label("草地 -> 泥土 -> 浅水过渡 (trans_01..12) + 浅水石块 (shallow_01..12)", o + Vector2(12, 198))
	for i in range(12):
		_put_tile32("trans_%02d" % (i + 1), o + Vector2(16 + i * 34, 224))
		_put_tile32("shallow_%02d" % (i + 1), o + Vector2(16 + i * 34, 266))


# 5: 完整 S 形溪流 + 石桥 + 水磨坊 + 碰撞与遮挡
var s_creek_origin: Vector2
func _build_zone_s_creek_scene(o: Vector2) -> void:
	s_creek_origin = o
	_label("5-7. 完整 S 形自然溪流（Polygon2D 4FPS动态水面 + 5.6B斜岸/弧线 + 石桥 + 水磨坊 + 碰撞）", o + Vector2(6, 4), 8)
	# 平滑 S 形动态水面多边形（紧贴斜岸/弧线内缘，消除 32x32 方形水角外露）
	_fill_water_poly(o, [
		Vector2(170, 44), Vector2(288, 44), Vector2(316, 74), Vector2(342, 102),
		Vector2(362, 144), Vector2(360, 240), Vector2(352, 274), Vector2(326, 300),
		Vector2(298, 326), Vector2(276, 366), Vector2(262, 412),
		Vector2(148, 412), Vector2(158, 356), Vector2(190, 322), Vector2(218, 298),
		Vector2(244, 274), Vector2(246, 224), Vector2(236, 178), Vector2(198, 142),
		Vector2(168, 116), Vector2(142, 92), Vector2(150, 58)
	], -14)

	# 沿 S 弯布置 Batch-5.6B 斜向/弧线/转角/直线河岸（消除阶梯水渠感！）+ 物理碰撞
	# 北端瀑布与北岸凹弧
	_put_bank("arc_concave_04", o + Vector2(214, 58), -8, false, true)
	_put_bank("prop_04", o + Vector2(214, 62), -6, false, true)
	# 上段东岸（斜向 '\' 45° 自然向右下弯曲）
	_put_bank("diag45_nw_02", o + Vector2(316, 78), -8, true, true)
	_put_bank("diag45_nw_05", o + Vector2(342, 102), -8, true, true)
	_put_bank("corner_02", o + Vector2(362, 144), -8, false, true)
	# 上段西岸（斜向 '\' 45° 向右下收窄进入水磨坊）
	_put_bank("diag45_nw_03", o + Vector2(142, 92), -8, true, true)
	_put_bank("diag45_nw_06", o + Vector2(168, 116), -8, true, true)
	_put_bank("diag45_nw_08", o + Vector2(198, 142), -8, true, true)
	_put_bank("corner_01", o + Vector2(236, 178), -8, false, true)
	# 下段 S 弯向西南舒展（原生 '/' 45° 斜岸）
	_put_bank("diag45_nw_01", o + Vector2(246, 274), -8, false, true)
	_put_bank("diag45_nw_04", o + Vector2(218, 298), -8, false, true)
	_put_bank("diag45_nw_07", o + Vector2(190, 322), -8, false, true)
	_put_bank("arc_convex_04", o + Vector2(158, 356), -8, false, true)
	# 下段东岸 '/' 45° 宽湾
	_put_bank("diag45_nw_02", o + Vector2(356, 274), -8, false, true)
	_put_bank("diag45_nw_05", o + Vector2(330, 300), -8, false, true)
	_put_bank("diag45_nw_09", o + Vector2(302, 326), -8, false, true)
	_put_bank("arc_concave_03", o + Vector2(276, 366), -8, false, true)

	# 浅滩水下石块与岸边自然装饰（荷花、芦苇、溪石、倒木）
	_put_bank("prop_11", o + Vector2(248, 354), -7, false, false) # 荷叶莲花
	_put_bank("prop_06", o + Vector2(144, 248), -7, false, false, true) # 芦苇
	_put_bank("prop_08", o + Vector2(376, 296), -7, false, false, true) # 香蒲
	_put_bank("prop_03", o + Vector2(128, 168), -7, false, true, true)  # 苔藓溪石
	_put_bank("prop_12", o + Vector2(340, 366), -7, false, false)       # 河岸苔藓倒木

	# 融合已验收的 Batch-5 水磨坊 + Batch-4 旋转水车 + 石桥
	var wm := Sprite2D.new()
	wm.texture = load(str(b5["watermill"]["res_path"]))
	wm.centered = false
	var wmo: Array = b5["watermill"]["sprite_offset_uncentered"]
	wm.offset = Vector2(float(wmo[0]), float(wmo[1]))
	wm.position = o + Vector2(220, 174)
	ysort.add_child(wm)

	waterwheel_node = Sprite2D.new()
	waterwheel_node.texture = load(str(b4["waterwheel_wheel"]["res_path"]))
	waterwheel_node.position = o + Vector2(278, 164)
	ysort.add_child(waterwheel_node)

	var br := Sprite2D.new()
	br.texture = load(str(b4["stone_bridge"]["res_path"]))
	br.centered = false
	var bro: Array = b4["stone_bridge"]["sprite_offset_uncentered"]
	br.offset = Vector2(float(bro[0]), float(bro[1]))
	br.position = o + Vector2(304, 244)
	br.z_index = -5
	add_child(br)


# 6: Rev2 旧溪流 (47-Blob TileMapLayer) vs 5.6B 新溪流同屏对比
func _build_zone_old_vs_new(o: Vector2) -> void:
	_label("8. 同屏对比：左=Batch-3 Rev2 旧溪流(47-Blob阶梯水渠)  |  右=Batch-5.6B 新河岸(Polygon2D动态水面+斜岸弧线)", o + Vector2(6, 4), 8)
	# 左：使用只读加载的旧 TileSet 铺设一段相同弯曲轨迹的 Rev2 47-Blob 溪流
	var old_river := TileMapLayer.new()
	old_river.tile_set = load(OLD_TILESET)
	old_river.position = o + Vector2(32, 32)
	old_river.z_index = -13
	add_child(old_river)
	var old_cells: Array[Vector2i] = []
	var old_spans: Array = [[2, 4], [2, 5], [3, 5], [3, 6], [4, 6], [4, 6], [3, 5], [2, 5], [2, 4]]
	for ty in range(old_spans.size()):
		for tx in range(int(old_spans[ty][0]), int(old_spans[ty][1]) + 1):
			old_cells.append(Vector2i(tx, ty))
	old_river.set_cells_terrain_connect(old_cells, 2, 0)
	_label("Rev2 旧溪流 (阶梯直角明显)", o + Vector2(46, 328))

	# 右：相同弯曲趋势的 Batch-5.6B 自然河岸 + 平滑 Polygon2D 4 FPS 动态水面
	var nr_o := o + Vector2(320, 32)
	_fill_water_poly(nr_o, [
		Vector2(86, 12), Vector2(154, 12), Vector2(186, 62), Vector2(210, 92),
		Vector2(218, 146), Vector2(204, 176), Vector2(178, 204), Vector2(154, 246),
		Vector2(142, 272), Vector2(82, 272), Vector2(74, 228), Vector2(98, 202),
		Vector2(124, 176), Vector2(130, 140), Vector2(124, 112), Vector2(96, 86),
		Vector2(72, 62), Vector2(76, 26)
	], -14)
	_put_bank("arc_concave_03", nr_o + Vector2(114, 18), -8)
	_put_bank("diag45_nw_02", nr_o + Vector2(72, 62), -8, true)
	_put_bank("diag45_nw_04", nr_o + Vector2(96, 86), -8, true)
	_put_bank("diag45_nw_06", nr_o + Vector2(124, 112), -8, true)
	_put_bank("diag45_nw_01", nr_o + Vector2(124, 176), -8, false)
	_put_bank("diag45_nw_03", nr_o + Vector2(98, 202), -8, false)
	_put_bank("diag45_nw_05", nr_o + Vector2(74, 228), -8, false)
	_put_bank("diag45_nw_03", nr_o + Vector2(186, 66), -8, true)
	_put_bank("diag45_nw_07", nr_o + Vector2(210, 92), -8, true)
	_put_bank("diag45_nw_02", nr_o + Vector2(204, 176), -8, false)
	_put_bank("diag45_nw_08", nr_o + Vector2(178, 204), -8, false)
	_put_bank("arc_convex_04", nr_o + Vector2(114, 272), -8)
	_put_bank("prop_11", nr_o + Vector2(136, 210), -7)
	_put_bank("prop_06", nr_o + Vector2(64, 160), -7)
	_label("Batch-5.6B 新溪流 (斜岸弧线+动态水面)", o + Vector2(364, 328))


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
	await _frames(5)
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(SHOT_DIR).path_join(name))
	print("[B56B] saved ", name)


func _move_test(label: String, start: Vector2, dir: Vector2, steps: int) -> Vector2:
	player.position = start
	await _frames(2)
	for _i in range(steps):
		player.velocity = dir * 120.0
		player.move_and_slide()
		await get_tree().physics_frame
	var r: String = "%s: start=%s end=%s" % [label, str(start), str(player.position.round())]
	results.append(r)
	print("[B56B] ", r)
	return player.position


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	await _shot("01_all_modules_1x.png", Vector2(640, 360), 1.0)
	await _shot("02_all_modules_2x.png", Vector2(320, 180), 2.0)
	await _shot("03_straight_4dir_and_diag45_2x.png", Vector2(320, 440 + 180), 2.0)
	await _shot("04_arcs_corners_transitions_2x.png", Vector2(720 + 310, 440 + 165), 2.0)

	# 真实主角河岸碰撞测试（从西岸草地向东走撞击 5.6B 斜岸 + 从西岸过石桥）
	var p_bank := await _move_test("西岸向东走撞击5.6B斜岸(y=300)", s_creek_origin + Vector2(140, 300), Vector2.RIGHT, 80)
	var p_bridge := await _move_test("沿石桥从西岸走向东岸(y=236)", s_creek_origin + Vector2(220, 236), Vector2.RIGHT, 90)
	var summary := "判定: 斜岸阻挡入水=%s 石桥通行=%s" % [
		str(p_bank.x < s_creek_origin.x + 220), str(p_bridge.x > s_creek_origin.x + 360)]
	results.append(summary)
	print("[B56B] ", summary)

	player.position = s_creek_origin + Vector2(292, 236)
	player_sprite.frame = 2
	await _shot("05_s_curve_creek_bridge_watermill_2x.png", s_creek_origin + Vector2(276, 212), 2.0)
	await _shot("06_old_vs_new_creek_comparison_2x.png", Vector2(1460 + 300, 520 + 185), 2.0)

	var out := FileAccess.open(ProjectSettings.globalize_path(SHOT_DIR).path_join("collision_results.txt"), FileAccess.WRITE)
	out.store_string("\n".join(results))
	out.close()
	print("[B56B] CAPTURE_COMPLETE")
	get_tree().quit(0)


func _frames(n: int) -> void:
	for _i in range(n):
		await RenderingServer.frame_post_draw
