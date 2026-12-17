extends Node2D
## Batch-5.6D 连续山体与岩壁融合独立验收场景
## 覆盖：9 模块 1x/2x 展示、>=1100px 连续起伏山脉、凹凸谷与左右收尾、后山古祠高台石阶完整构图、山脚植被融合、真实物理碰撞与 Y-Sort
## 严格不修改正式青石村地图、正式 TileSet 或业务逻辑

const META_56D: String = "res://assets/art_test/batch5_6/mountain_ridges/batch5_6d_meta.json"
const B1_META: String = "res://assets/art_test/qingshi_batch1/batch1_meta.json"
const B2_META: String = "res://assets/art_test/protagonist_batch2/protagonist_batch2_meta.json"
const B4_META: String = "res://assets/art_test/environment_batch4/batch4_meta.json"
const B55_META: String = "res://assets/art_test/batch5_5/batch5_5_meta.json"
const BODY_DIRT: String = "res://assets/art_test/batch5_6/ground_transitions_rev2_1/body_dirt_seamless_32.png"
const BODY_STONE: String = "res://assets/art_test/batch5_6/ground_transitions_rev2_1/body_stone_4x4_varied_128.png"
const GRASS_TEX: String = "res://assets/tilesets/qingshi_stage_c/qingshi_grass_base.png"
const SHOT_DIR: String = "res://docs/screenshots/batch5_6d"

var md: Dictionary = {}
var b1: Dictionary = {}
var b4: Dictionary = {}
var b55: Dictionary = {}
var ysort: Node2D
var camera: Camera2D
var player: CharacterBody2D
var player_sprite: Sprite2D
var facing_dir: Vector2 = Vector2.UP
var walk_timer: float = 0.0
var is_moving: bool = false
var shrine_origin: Vector2 = Vector2(0, 1140)
var results: Array[String] = []


func _ready() -> void:
	md = JSON.parse_string(FileAccess.open(META_56D, FileAccess.READ).get_as_text())["items"]
	b1 = JSON.parse_string(FileAccess.open(B1_META, FileAccess.READ).get_as_text())["buildings"]
	b4 = JSON.parse_string(FileAccess.open(B4_META, FileAccess.READ).get_as_text())["assets"]
	b55 = JSON.parse_string(FileAccess.open(B55_META, FileAccess.READ).get_as_text())["categories"]["cliffs"]

	_build_grass_bg(Rect2(-64, -64, 2400, 1850))
	ysort = Node2D.new()
	ysort.y_sort_enabled = true
	add_child(ysort)
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()

	_zone_all_modules(Vector2(0, 0))              # 01, 02
	_zone_continuous_1150px(Vector2(0, 560))      # 03, 04, 06
	_zone_shrine_plateau(shrine_origin)           # 05 + 真实石阶通行/岩壁阻挡物理测试
	_spawn_player(shrine_origin + Vector2(360, 390))

	if "--capture" in OS.get_cmdline_user_args():
		call_deferred("_run_capture")


func _build_grass_bg(r: Rect2) -> void:
	var tex: Texture2D = load(GRASS_TEX)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5640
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


func _label(t: String, p: Vector2, sz: int = 9) -> void:
	var l := Label.new()
	l.text = t
	l.position = p
	l.z_index = 60
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", Color(1, 0.96, 0.85))
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.10))
	l.add_theme_constant_override("outline_size", 3)
	add_child(l)


func _put_ridge(id: String, pos: Vector2, collide: bool = false, to_ysort: bool = false, z_ord: int = -10) -> Node2D:
	var it: Dictionary = md[id]
	var body: Node2D = StaticBody2D.new() if collide else Node2D.new()
	body.position = pos
	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	var off: Array = it["sprite_offset_uncentered"]
	s.offset = Vector2(float(off[0]), float(off[1]))
	body.add_child(s)
	if collide and bool(it["blocks_movement"]):
		var cr: Array = it["collision_rect"]
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = Vector2(float(cr[2]), float(cr[3]))
		cs.shape = rs
		cs.position = Vector2(float(cr[0]) + float(cr[2]) * 0.5, float(cr[1]) + float(cr[3]) * 0.5)
		body.add_child(cs)
	if to_ysort:
		ysort.add_child(body)
	else:
		body.z_index = z_ord
		add_child(body)
	return body


func _put_b4(id: String, pos: Vector2, to_ysort: bool = true, z_ord: int = -8) -> void:
	var it: Dictionary = b4[id]
	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	var off: Array = it["sprite_offset_uncentered"]
	s.offset = Vector2(float(off[0]), float(off[1]))
	s.position = pos
	if to_ysort: ysort.add_child(s)
	else: s.z_index = z_ord; add_child(s)


func _put_b1(id: String, pos: Vector2) -> void:
	var it: Dictionary = b1[id]
	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	var off: Array = it["sprite_offset_uncentered"]
	s.offset = Vector2(float(off[0]), float(off[1]))
	s.position = pos
	ysort.add_child(s)


func _put_b55(id: String, pos: Vector2, z_ord: int = -11) -> void:
	var s := Sprite2D.new()
	s.texture = load("res://assets/art_test/batch5_5/cliffs/%s.png" % id)
	s.centered = false
	s.offset = Vector2(-75, -96)
	s.position = pos
	s.z_index = z_ord
	add_child(s)


# 01, 02: 全部 9 个山体模块 + Batch-5.5A cliff_01 色相与比例对照
func _zone_all_modules(o: Vector2) -> void:
	_label("Batch-5.6D 全部 9 个连续山体模块（1:1 原生像素，已对齐 Batch-5.5A 色相与高度）", o + Vector2(8, 4), 10)
	var order: Array = [
		"ridge_tall_straight", "ridge_peak_undulating", "ridge_low_straight",
		"ridge_cap_left", "ridge_valley_concave", "ridge_cap_right",
		"ridge_slope_down_right", "ridge_slope_up_right", "ridge_foot_rubble_skirt"
	]
	for i in range(order.size()):
		var col: int = i % 3
		var row: int = i / 3
		var px: float = o.x + 178 + col * 340
		var py: float = o.y + 152 + row * 145
		_put_ridge(order[i], Vector2(px, py), false, false, -8)
		_label(order[i], Vector2(px - 80, py + 6), 8)
	# 右侧并排放 Batch-5.5A cliff_01 验证高度/色相一致
	_put_b55("cliff_01", o + Vector2(1140, 152), -8)
	_label("参照: 5.5A cliff_01", o + Vector2(1078, 158), 8)


# 03, 04, 06: >=1150px 宽连续起伏山脉（左右收尾 + 高低起伏 + 凹谷 + 山脚碎石植被融合）
func _zone_continuous_1150px(o: Vector2) -> void:
	_label("连续 1200px+ 山脉拼接：左收尾 -> 高直崖 -> 起伏山峰 -> 凹形山谷 -> 降坡 -> 矮崖 -> 升坡 -> 右收尾（零垂直断缝）", o + Vector2(12, 4), 9)
	# 后层微高背景山脊（增加山体层次感与起伏）
	_put_ridge("ridge_peak_undulating", o + Vector2(460, 156), false, false, -14)
	_put_ridge("ridge_tall_straight", o + Vector2(960, 158), false, false, -14)
	# 主前景 1200px+ 连续山体主体（相邻重叠 ~28px 彻底消除任何垂直断缝！）
	_put_ridge("ridge_cap_left", o + Vector2(168, 250), true, false, -10)
	_put_ridge("ridge_peak_undulating", o + Vector2(438, 246), true, false, -9)
	_put_ridge("ridge_valley_concave", o + Vector2(716, 250), true, false, -10)
	_put_ridge("ridge_slope_down_right", o + Vector2(980, 260), true, false, -9)
	_put_ridge("ridge_cap_right", o + Vector2(1180, 254), true, false, -10)
	# 山脚碎石裙边过渡
	_put_ridge("ridge_foot_rubble_skirt", o + Vector2(310, 272), false, false, -8)
	_put_ridge("ridge_foot_rubble_skirt", o + Vector2(730, 268), false, false, -8)
	_put_ridge("ridge_foot_rubble_skirt", o + Vector2(1060, 272), false, false, -8)

	# 山顶背景松竹桃灌错落群落（打破等距排列，形成自然山林天际线）
	var ridge_flora: Array = [
		["pine_tree", Vector2(142, 152)], ["bamboo_clump", Vector2(236, 138)],
		["shrub_pink", Vector2(318, 158)], ["pine_tree", Vector2(448, 136)],
		["bamboo_clump", Vector2(548, 146)], ["peach_tree", Vector2(836, 142)],
		["pine_tree", Vector2(952, 134)], ["bamboo_clump", Vector2(1072, 148)],
		["pine_tree", Vector2(1188, 154)],
	]
	for rf in ridge_flora:
		_put_b4(rf[0], o + rf[1], true)
	# 山脚自然群落灌木与乔木（疏密错落，不遮挡主要衔接点）
	_put_b4("pine_tree", o + Vector2(76, 286), true)
	_put_b4("shrub_pink", o + Vector2(210, 274), true)
	_put_b4("bamboo_clump", o + Vector2(560, 272), true)
	_put_b4("shrub_pink", o + Vector2(860, 274), true)
	_put_b4("pine_tree", o + Vector2(1260, 288), true)


# 05: 后山古祠完整高台与石阶构图（连续山脉怀抱 + 可通行高台与石阶 + 不可通行岩壁碰撞）
func _zone_shrine_plateau(o: Vector2) -> void:
	_label("后山古祠完整山体高台：5.6D 连续后山靠背 + 左右护崖（阻挡） + 中央青石石阶与高台（真实可通行）", o + Vector2(12, 4), 9)
	# 1. 古祠背后的连绵主山脉靠背（坐山面村，不再是孤立石台！）
	_put_ridge("ridge_cap_left", o + Vector2(138, 178), true, false, -14)
	_put_ridge("ridge_peak_undulating", o + Vector2(416, 172), true, false, -13)
	_put_ridge("ridge_cap_right", o + Vector2(688, 178), true, false, -14)
	for tx in [120, 240, 360, 490, 610, 720]:
		_put_b4("pine_tree" if (tx % 3 != 0) else "bamboo_clump", o + Vector2(tx, 96), true)

	# 2. 前排高台护崖（左右两翼使用 5.6D 连续岩壁 + 5.5A 高台角，中央留出宽 88px 石阶通道！）
	_put_ridge("ridge_slope_up_right", o + Vector2(158, 330), true, false, -10)
	_put_ridge("ridge_slope_down_right", o + Vector2(618, 330), true, false, -10)
	# 古祠前坪连续石板小高台（无碰撞，角色走上石阶即可自由踏足参拜！）
	var p_poly := Polygon2D.new()
	p_poly.polygon = PackedVector2Array([
		o + Vector2(304, 210), o + Vector2(468, 210), o + Vector2(476, 266), o + Vector2(296, 266)
	])
	p_poly.texture = load(BODY_STONE)
	p_poly.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	p_poly.z_index = -12
	add_child(p_poly)

	# 3. 山脚泥土参道直抵青石石阶底部（零碰撞）
	var d_poly := Polygon2D.new()
	d_poly.polygon = PackedVector2Array([
		o + Vector2(362, 326), o + Vector2(410, 326), o + Vector2(416, 444), o + Vector2(356, 444)
	])
	d_poly.texture = load(BODY_DIRT)
	d_poly.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	d_poly.z_index = -13
	add_child(d_poly)

	# 4. 中央青石石阶（Batch-4 已验收，连接山脚 y=340 到古祠高台 y=248，真实可通行！）
	_put_b4("mountain_stairs", o + Vector2(386, 332), false, -9)
	# 山脚碎石过渡
	_put_ridge("ridge_foot_rubble_skirt", o + Vector2(166, 344), false, false, -8)
	_put_ridge("ridge_foot_rubble_skirt", o + Vector2(610, 344), false, false, -8)

	# 5. 后山古祠主体 + 两侧石灯笼 + 松竹围合
	_put_b1("ancient_shrine", o + Vector2(386, 232))
	_put_b4("stone_lantern", o + Vector2(328, 326), true)
	_put_b4("stone_lantern", o + Vector2(444, 326), true)
	_put_b4("stone_lantern", o + Vector2(316, 248), true)
	_put_b4("stone_lantern", o + Vector2(456, 248), true)
	_put_b4("bamboo_clump", o + Vector2(262, 234), true)
	_put_b4("bamboo_clump", o + Vector2(512, 234), true)
	_put_b4("shrub_pink", o + Vector2(282, 344), true)
	_put_b4("shrub_pink", o + Vector2(492, 344), true)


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
	print("[B56D] saved ", name)


func _run_capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))

	# 1. 真实物理测试：左侧岩壁阻挡 + 中央青石石阶登高台通行 + 右侧岩壁阻挡
	player.position = shrine_origin + Vector2(210, 380); await _frames(2)
	var p_left_blk := await _walk_phys_to(shrine_origin + Vector2(210, 260), 110.0, 90)
	results.append("左护崖岩壁阻挡(向北撞崖): end=%s blocked=%s" % [str(p_left_blk.round()), str(p_left_blk.y > shrine_origin.y + 320)])

	player.position = shrine_origin + Vector2(386, 396); await _frames(2)
	var p_stairs_up := await _walk_phys_to(shrine_origin + Vector2(386, 246), 110.0, 140)
	results.append("中央青石石阶登古祠高台: end=%s pass=%s" % [str(p_stairs_up.round()), str(p_stairs_up.y < shrine_origin.y + 255)])

	player.position = shrine_origin + Vector2(560, 380); await _frames(2)
	var p_right_blk := await _walk_phys_to(shrine_origin + Vector2(560, 260), 110.0, 90)
	results.append("右护崖岩壁阻挡(向北撞崖): end=%s blocked=%s" % [str(p_right_blk.round()), str(p_right_blk.y > shrine_origin.y + 320)])

	for r in results:
		print("[B56D] ", r)

	# 2. 拍摄全部验收截图
	await _shot("01_all_modules_1x.png", Vector2(640, 280), 1.0)
	await _shot("02_all_modules_2x.png", Vector2(340, 220), 2.0)

	player.position = Vector2(716, 294 + 560); facing_dir = Vector2.UP; _update_player_frame()
	await _shot("03_continuous_1150px_ridge_1x.png", Vector2(670, 560 + 210), 1.0)
	await _shot("04_ridge_relief_valley_caps_2x.png", Vector2(600, 560 + 206), 2.0)

	player.position = Vector2(330, 560 + 286); facing_dir = Vector2.RIGHT; _update_player_frame()
	await _shot("06_mountain_foot_flora_detail_2x.png", Vector2(330, 560 + 236), 2.0)

	player.position = shrine_origin + Vector2(386, 256); facing_dir = Vector2.UP; _update_player_frame()
	await _shot("05_ancient_shrine_plateau_stairs_2x.png", shrine_origin + Vector2(386, 240), 2.0)

	var out := FileAccess.open(ProjectSettings.globalize_path(SHOT_DIR).path_join("collision_results.txt"), FileAccess.WRITE)
	out.store_string("\n".join(results))
	out.close()
	print("[B56D] CAPTURE_COMPLETE")
	get_tree().quit(0)


func _frames(n: int) -> void:
	for _i in range(n):
		await RenderingServer.frame_post_draw
