extends Node2D
## 阶段 C 第一次检查点（C1~C3）正式青石村样板地图独立预览与验收截图入口
## 直接实例化 res://scenes/world/maps/qingshi_village.tscn，不改动旧地图与任何业务逻辑

const MAP_SCENE_PATH: String = "res://scenes/world/maps/qingshi_village.tscn"
const B2_META_PATH: String = "res://assets/art_test/protagonist_batch2/protagonist_batch2_meta.json"
const SHOT_DIR: String = "res://docs/screenshots/stage_c_checkpoint1"
const SHOT_DIR_REV2: String = "res://docs/screenshots/stage_c_checkpoint1_rev2"

var map_inst: QingshiVillageMap
var player: CharacterBody2D
var player_sprite: Sprite2D
var camera: Camera2D
var info_label: Label
var facing_dir: Vector2 = Vector2.DOWN
var walk_timer: float = 0.0
var is_moving: bool = false
var scripted_mode: bool = false


func _ready() -> void:
	var map_res: PackedScene = load(MAP_SCENE_PATH)
	map_inst = map_res.instantiate() as QingshiVillageMap
	add_child(map_inst)

	_spawn_lin_fan()
	_build_hud()

	var args: PackedStringArray = OS.get_cmdline_user_args()
	if "--capture-c1" in args:
		scripted_mode = true
		call_deferred("_run_checkpoint1_capture")
	elif "--capture-c1-rev2" in args:
		scripted_mode = true
		call_deferred("_run_checkpoint1_rev2_capture")
	elif "--record-walkthrough" in args:
		scripted_mode = true
		call_deferred("_run_walkthrough_recording")


func _physics_process(delta: float) -> void:
	if player == null or scripted_mode:
		return
	var iv := Vector2(
		Input.get_axis("ui_left", "ui_right"),
		Input.get_axis("ui_up", "ui_down")
	)
	if Input.is_key_pressed(KEY_A): iv.x -= 1.0
	if Input.is_key_pressed(KEY_D): iv.x += 1.0
	if Input.is_key_pressed(KEY_W): iv.y -= 1.0
	if Input.is_key_pressed(KEY_S): iv.y += 1.0
	if iv.length() > 0.01:
		iv = iv.normalized()
		facing_dir = iv
		is_moving = true
		player.velocity = iv * 132.0
		player.move_and_slide()
		walk_timer += delta * 6.0
	else:
		is_moving = false
		walk_timer = 0.0
		player.velocity = Vector2.ZERO
	_update_frame()


func _update_frame() -> void:
	if player_sprite == null:
		return
	var d_idx: int = 0
	if abs(facing_dir.x) > abs(facing_dir.y):
		d_idx = 1 if facing_dir.x < 0.0 else 2
	else:
		d_idx = 3 if facing_dir.y < 0.0 else 0
	player_sprite.frame = ((1 + d_idx) * 4 + (int(walk_timer) % 4)) if is_moving else d_idx


func _spawn_lin_fan() -> void:
	var f := FileAccess.open(B2_META_PATH, FileAccess.READ)
	var meta: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()

	player = CharacterBody2D.new()
	player.name = "LinFan"
	player.collision_layer = 2
	player.collision_mask = 1
	var col := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 9.5
	col.shape = c
	player.add_child(col)

	var shadow := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(16):
		var a: float = TAU * float(i) / 16.0
		pts.append(Vector2(cos(a) * 9.0, sin(a) * 3.8 + 1.0))
	shadow.polygon = pts
	shadow.color = Color(0.086, 0.125, 0.165, 0.38)
	player.add_child(shadow)

	player_sprite = Sprite2D.new()
	player_sprite.texture = load(str(meta["spritesheet"]))
	player_sprite.hframes = 4
	player_sprite.vframes = 5
	player_sprite.centered = false
	var off: Array = meta["sprite_offset_uncentered"]
	player_sprite.offset = Vector2(float(off[0]), float(off[1]))
	player.add_child(player_sprite)

	camera = Camera2D.new()
	camera.zoom = Vector2(2.0, 2.0)
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(QingshiVillageMap.MAP_PIXEL_SIZE.x)
	camera.limit_bottom = int(QingshiVillageMap.MAP_PIXEL_SIZE.y)
	player.add_child(camera)

	map_inst.mount_player(player, QingshiVillageMap.DEFAULT_SPAWN)


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "PreviewHUD"
	add_child(canvas)
	var panel := PanelContainer.new()
	panel.position = Vector2(14, 12)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.11, 0.14, 0.80)
	sb.border_color = Color(0.76, 0.65, 0.40, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", sb)
	canvas.add_child(panel)

	info_label = Label.new()
	info_label.add_theme_font_size_override("font_size", 13)
	info_label.add_theme_color_override("font_color", Color(0.95, 0.91, 0.80))
	info_label.text = "正式青石村样板地图 (qingshi_village.tscn) | 50x32 瓦片 | 2.0x"
	panel.add_child(info_label)


func _run_checkpoint1_capture() -> void:
	var abs_dir: String = ProjectSettings.globalize_path(SHOT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	# 1. 全地图俯视总览图（1600x1024 完整 1:1 渲染到独立 SubViewport，确保全村 50x32 一览无余）
	var svp := SubViewport.new()
	svp.size = Vector2i(1600, 1024)
	svp.render_target_update_mode = SubViewport.UPDATE_ONCE
	svp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	var overview_map: Node = load(MAP_SCENE_PATH).instantiate()
	svp.add_child(overview_map)
	add_child(svp)
	await _wait_frames(4)
	var ov_img: Image = svp.get_texture().get_image()
	ov_img.save_png(abs_dir.path_join("01_full_map_overview_1600x1024.png"))
	print("[STAGE_C1] Saved full map overview (", ov_img.get_width(), "x", ov_img.get_height(), ")")
	svp.queue_free()

	# 2. 七张 1280x720 实机 2.0x 视角截图
	var shots: Array = [
		["02_central_plaza_ancient_tree.png", Vector2(748, 536), Vector2.DOWN,  "阶段 C1~C3 正式青石村：中央千年古树广场、青石碑、古石井与药材摊 | 2.0x"],
		["03_commercial_lane_store_clinic.png", Vector2(364, 520), Vector2.DOWN, "阶段 C1~C3 正式青石村：商业街巷（杂货铺、医馆、西村口与桃树）| 2.0x"],
		["04_player_house_courtyard.png", Vector2(256, 344), Vector2.DOWN,      "阶段 C1~C3 正式青石村：林凡住所、松竹北崖与农家柴堆小院 | 2.0x"],
		["05_creek_bridge_watermill.png", Vector2(1060, 560), Vector2.RIGHT,    "阶段 C1~C3 正式青石村：弯曲灵溪、跨溪青石拱桥、水磨坊旋转水车与垂柳 | 2.0x"],
		["06_hillside_shrine_cliffs_stairs.png", Vector2(1344, 286), Vector2.UP,"阶段 C1~C3 正式青石村：后山古祠、连续山体岩壁高台、青石石阶与翠竹 | 2.0x"],
		["07_southwest_farmland_garden.png", Vector2(348, 772), Vector2.LEFT,   "阶段 C1~C3 正式青石村：西南农田药圃（完整围栏、入口小径、稻草人与菜畦）| 2.0x"],
		["08_blacksmith_and_east_village.png", Vector2(620, 756), Vector2.UP,   "阶段 C1~C3 正式青石村：铁匠铺工坊与炉火暖光（环境建筑预留）| 2.0x"],
	]

	for s in shots:
		player.position = s[1]
		facing_dir = s[2]
		is_moving = false
		_update_frame()
		info_label.text = str(s[3])
		await _wait_frames(5)
		var img: Image = get_viewport().get_texture().get_image()
		var out_p: String = abs_dir.path_join(str(s[0]))
		img.save_png(out_p)
		print("[STAGE_C1] Saved (", img.get_width(), "x", img.get_height(), "): ", out_p)

	print("[STAGE_C1] CHECKPOINT_1_CAPTURE_COMPLETE")
	get_tree().quit(0)


func _run_checkpoint1_rev2_capture() -> void:
	var abs_dir: String = ProjectSettings.globalize_path(SHOT_DIR_REV2)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	# 1. 全地图俯视总览图（1600x1024 完整 1:1）
	var svp := SubViewport.new()
	svp.size = Vector2i(1600, 1024)
	svp.render_target_update_mode = SubViewport.UPDATE_ONCE
	svp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	var overview_map: Node = load(MAP_SCENE_PATH).instantiate()
	svp.add_child(overview_map)
	add_child(svp)
	await _wait_frames(4)
	var ov_img: Image = svp.get_texture().get_image()
	ov_img.save_png(abs_dir.path_join("01_full_map_overview_1600x1024.png"))
	print("[STAGE_C1_REV2] Saved full map overview (", ov_img.get_width(), "x", ov_img.get_height(), ")")
	svp.queue_free()

	# 2. 八张 1280x720 实机 2.0x 视角截图（与 Checkpoint 1 同视角便于直接对比）
	var shots: Array = [
		["02_central_plaza_ancient_tree.png", Vector2(748, 536), Vector2.DOWN,   "CP1 Rev2 正式青石村：中央古树广场（非规则石板/古井/石碑/药材摊/石桌）| 2.0x"],
		["03_commercial_lane_store_clinic.png", Vector2(364, 520), Vector2.DOWN, "CP1 Rev2 正式青石村：商业街巷（杂货铺/医馆/石墙花坛/西村口）| 2.0x"],
		["04_player_house_courtyard.png", Vector2(256, 344), Vector2.DOWN,       "CP1 Rev2 正式青石村：林凡住所庭院与连续北部山脉 | 2.0x"],
		["05_creek_bridge_watermill.png", Vector2(1060, 560), Vector2.RIGHT,     "CP1 Rev2 正式青石村：自然灵溪/青石拱桥/水磨坊水车/北山瀑布 | 2.0x"],
		["06_hillside_shrine_cliffs_stairs.png", Vector2(1344, 286), Vector2.UP, "CP1 Rev2 正式青石村：后山古祠/连续山体岩壁高台与青石石阶 | 2.0x"],
		["07_southwest_farmland_garden.png", Vector2(348, 772), Vector2.LEFT,    "CP1 Rev2 正式青石村：西南连续农田/麦田菜畦/稻草人与茅草门 | 2.0x"],
		["08_blacksmith_yard.png", Vector2(620, 756), Vector2.UP,                "CP1 Rev2 正式青石村：铁匠铺庭院与石板工坊 | 2.0x"],
		["08b_east_bank_village.png", Vector2(1340, 620), Vector2.LEFT,          "CP1 Rev2 正式青石村：东岸民居生活区与东村口道路 | 2.0x"],
	]

	for s in shots:
		player.position = s[1]
		facing_dir = s[2]
		is_moving = false
		_update_frame()
		info_label.text = str(s[3])
		await _wait_frames(5)
		var img: Image = get_viewport().get_texture().get_image()
		var out_p: String = abs_dir.path_join(str(s[0]))
		img.save_png(out_p)
		print("[STAGE_C1_REV2] Saved (", img.get_width(), "x", img.get_height(), "): ", out_p)

	print("[STAGE_C1_REV2] CHECKPOINT_1_REV2_CAPTURE_COMPLETE")
	get_tree().quit(0)


func _run_walkthrough_recording() -> void:
	var frame_dir: String = "C:/Users/10703/.gemini/antigravity/brain/594e63e9-154b-4e18-b648-8219f6712486/scratch/walkthrough_frames"
	DirAccess.make_dir_recursive_absolute(frame_dir)

	# 65 秒连续探索路线（15 FPS，共 975 帧）
	# 路线：西村口 -> 商业街巷 -> 林凡住所庭院 -> 医馆 -> 中央古树广场 -> 西南农田 -> 铁匠铺 -> 灵溪拱桥与水磨坊 -> 东岸民居 -> 后山石阶与古祠 -> 瀑布远眺
	var waypoints: Array = [
		[Vector2(88, 528),   "西村口踏入青石村"],
		[Vector2(240, 528),  "途经杂货铺与商业街巷"],
		[Vector2(240, 356),  "探访林凡住所小院"],
		[Vector2(256, 344),  "林凡小院驻足"],
		[Vector2(256, 528),  "回到主干道经过医馆"],
		[Vector2(476, 528),  "医馆门前石板路"],
		[Vector2(692, 536),  "步入中央千年古树广场"],
		[Vector2(760, 536),  "古石井与药材摊"],
		[Vector2(760, 624),  "经南路前往西南农田"],
		[Vector2(488, 624),  "转入农田小径"],
		[Vector2(488, 768),  "抵达西南农田茅草门"],
		[Vector2(356, 768),  "穿梭麦田与药圃菜畦"],
		[Vector2(488, 768),  "离开农田前往铁匠铺"],
		[Vector2(620, 768),  "铁匠铺石板庭院"],
		[Vector2(760, 768),  "折返主干道走向灵溪"],
		[Vector2(760, 560),  "向东前往青石拱桥"],
		[Vector2(1010, 560), "踏上青石拱桥跨越灵溪"],
		[Vector2(1152, 560), "跨过拱桥途经水磨坊"],
		[Vector2(1292, 560), "步入东岸民居生活区"],
		[Vector2(1380, 636), "东岸民居前院"],
		[Vector2(1248, 560), "沿东岸土路北上后山"],
		[Vector2(1248, 376), "柳岸山道"],
		[Vector2(1376, 376), "抵达后山石阶山脚"],
		[Vector2(1376, 300), "拾级而上登后山高台"],
		[Vector2(1376, 250), "抵达后山古祠参拜"],
		[Vector2(1210, 268), "远眺北部山脉与瀑布溪源"],
	]

	var total_frames: int = 975  # 975 / 15fps = 65.0 seconds
	var seg_lens: Array[float] = []
	var total_dist: float = 0.0
	for i in range(waypoints.size() - 1):
		var d: float = (waypoints[i + 1][0] as Vector2).distance_to(waypoints[i][0] as Vector2)
		seg_lens.append(maxf(d, 40.0))
		total_dist += maxf(d, 40.0)

	player.position = waypoints[0][0]
	facing_dir = Vector2.RIGHT
	is_moving = true
	await _wait_frames(3)

	var dt: float = 1.0 / 15.0
	for f_idx in range(total_frames):
		var t: float = float(f_idx) / float(total_frames - 1)
		var target_dist: float = t * total_dist
		var acc: float = 0.0
		var seg_i: int = 0
		while seg_i < seg_lens.size() - 1 and acc + seg_lens[seg_i] < target_dist:
			acc += seg_lens[seg_i]
			seg_i += 1
		var local_t: float = clampf((target_dist - acc) / seg_lens[seg_i], 0.0, 1.0)
		var p0: Vector2 = waypoints[seg_i][0]
		var p1: Vector2 = waypoints[seg_i + 1][0]
		var next_pos: Vector2 = p0.lerp(p1, local_t)
		var delta_v: Vector2 = next_pos - player.position
		if delta_v.length() > 0.2:
			facing_dir = delta_v.normalized()
			is_moving = true
			walk_timer += dt * 7.0
		else:
			is_moving = false
		player.position = next_pos
		_update_frame()
		var sec_cur: int = int(float(f_idx) / 15.0)
		info_label.text = "青石村实机探索录像 (%02d:%02d / 01:05) | %s" % [sec_cur / 60, sec_cur % 60, str(waypoints[seg_i + 1][1])]
		await _wait_frames(1)
		var img: Image = get_viewport().get_texture().get_image()
		img.save_jpg(frame_dir.path_join("frame_%04d.jpg" % f_idx), 0.94)
		if f_idx % 150 == 0:
			print("[WALKTHROUGH] Captured frame ", f_idx, " / ", total_frames)

	print("[WALKTHROUGH] WALKTHROUGH_RECORD_COMPLETE frames=", total_frames)
	get_tree().quit(0)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await RenderingServer.frame_post_draw
