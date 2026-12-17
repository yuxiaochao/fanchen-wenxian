extends Node2D
## 青石村 Rev3 首个可走动整村预览场景（严格隔离，不改正式青石村地图/TileSet/玩法/存档）
## 基线：3a4e506c91dac4bd97dc81e83b7119fc36b320de | 规格：1600x1024 (50x32格, 32px), 2.0x 整数相机, Nearest 采样
## 角色碰撞严格沿用项目真实 PlayerController 配置：CircleShape2D radius=9.5, layer=2, mask=1, speed=132 px/s
## 运行方式：
##   交互试玩：godot --path . res://scenes/tests/qingshi_rev3_preview.tscn
##   灰盒预检：godot --path . res://scenes/tests/qingshi_rev3_preview.tscn -- --greybox-check
##   整图验收：godot --path . res://scenes/tests/qingshi_rev3_preview.tscn -- --capture-rev3
##   连续录像：godot --path . res://scenes/tests/qingshi_rev3_preview.tscn -- --record-walkthrough --video-dir <dir>

const MAP_SIZE := Vector2(1600.0, 1024.0)
const DEFAULT_SPAWN := Vector2(704.0, 520.0)
const PLAYER_SPEED: float = 132.0
const PLAYER_RADIUS: float = 9.5

const B1_META: String = "res://assets/art_test/qingshi_batch1/batch1_meta.json"
const B2_META: String = "res://assets/art_test/protagonist_batch2/protagonist_batch2_meta.json"
const B4_META: String = "res://assets/art_test/environment_batch4/batch4_meta.json"
const B5_META: String = "res://assets/art_test/buildings_batch5/batch5_meta.json"
const B55_META: String = "res://assets/art_test/batch5_5/batch5_5_meta.json"
const META_56A_R1: String = "res://assets/art_test/batch5_6/fences/batch5_6a_meta.json"
const META_56A_R2: String = "res://assets/art_test/batch5_6/fences_rev2/batch5_6a_rev2_meta.json"
const META_56B_R21: String = "res://assets/art_test/batch5_6/riverbanks_rev2_1/batch5_6b_rev2_1_meta.json"
const META_56D: String = "res://assets/art_test/batch5_6/mountain_ridges/batch5_6d_meta.json"
const META_56E: String = "res://assets/art_test/batch5_6/southern_flora/batch5_6e_meta.json"

const GRASS_TEX: String = "res://assets/tilesets/qingshi_stage_c/qingshi_grass_base.png"
const WATER_ANIM_TEX: String = "res://assets/tilesets/qingshi_stage_c/qingshi_water_anim_4f.png"
const BODY_STONE_128: String = "res://assets/art_test/batch5_6/ground_transitions_rev2_1/body_stone_4x4_varied_128.png"
const BODY_DIRT_32: String = "res://assets/art_test/batch5_6/ground_transitions_rev2_1/body_dirt_seamless_32.png"
const TUFT_DIR: String = "res://assets/art_test/batch5_6/ground_transitions_rev2_1/"
const FARM_DIR: String = "res://assets/art_test/batch5_5/farmland/"
const BUILDING_PROP_SCENE: String = "res://scenes/world/components/building_prop.tscn"
const SHOT_DIR: String = "res://docs/screenshots/qingshi_rev3_preview"

# 八栋固定建筑锚点（严格与 Rev2 构建脚本一致，零移位）
const BUILDING_SPECS: Array = [
	{"id": "PlayerHouse", "src": "b5", "key": "player_house", "anchor": Vector2(240, 312), "door": Vector2(254, 318)},
	{"id": "GeneralStore", "src": "b5", "key": "general_store", "anchor": Vector2(248, 496), "door": Vector2(258, 502)},
	{"id": "MedicalHall", "src": "b5", "key": "medical_hall", "anchor": Vector2(500, 360), "door": Vector2(500, 366)},
	{"id": "ElderHouse", "src": "b1", "key": "house_elder", "anchor": Vector2(848, 326), "door": Vector2(848, 344)},
	{"id": "Blacksmith", "src": "b5", "key": "blacksmith", "anchor": Vector2(624, 720), "door": Vector2(602, 726)},
	{"id": "Watermill", "src": "b5", "key": "watermill", "anchor": Vector2(958, 488), "door": Vector2(932, 496)},
	{"id": "VillagerHouseAhu", "src": "b1", "key": "house_village", "anchor": Vector2(1344, 524), "door": Vector2(1344, 542)},
	{"id": "AncientShrine", "src": "b1", "key": "ancient_shrine", "anchor": Vector2(1372, 204), "door": Vector2(1372, 220)},
]

# 桥美术锚点 (1072, 610) 使西落脚点=(998,595)、东落脚点=(1146,594) 与 R2 蓝图控制点(984,594)/(1152,594)精准吻合
const BRIDGE_POS := Vector2(1072.0, 610.0)
const STAIRS_POS := Vector2(1372.0, 282.0)
const FARM_ORIGIN := Vector2(128.0, 672.0)  # X=[128,352), Y=[672,864) (7x6 格)

var b1: Dictionary = {}
var b4: Dictionary = {}
var b5: Dictionary = {}
var b55: Dictionary = {}
var fa1: Dictionary = {}
var fa2: Dictionary = {}
var mb_root: Dictionary = {}
var mb: Dictionary = {}
var md: Dictionary = {}
var me: Dictionary = {}

var tex_stone: Texture2D
var tex_dirt: Texture2D
var tuft_texs: Array[Texture2D] = []
var water_frame_texs: Array[ImageTexture] = []
var water_poly: Polygon2D = null
var water_time: float = 0.0

var ysort: Node2D
var overlay_layer: Node2D
var camera: Camera2D
var player: CharacterBody2D
var player_sprite: Sprite2D
var facing_dir: Vector2 = Vector2.DOWN
var walk_timer: float = 0.0
var is_moving: bool = false
var scripted_mode: bool = false

# 用于灰盒碰撞叠图记录
var debug_rects: Array = []       # {rect: Rect2, color: Color, label: String}
var debug_tex_rects: Array = []   # {rect: Rect2, color: Color}
var debug_segments: Array = []    # {a: Vector2, b: Vector2, color: Color}
var debug_points: Array = []      # {pos: Vector2, color: Color, label: String}
var test_logs: Array[String] = []


func _ready() -> void:
	_load_all_metadata()
	_init_water_frames()

	_build_map_boundaries()
	_build_grass_base()

	ysort = Node2D.new()
	ysort.name = "YSortObjects"
	ysort.y_sort_enabled = true
	add_child(ysort)

	overlay_layer = Node2D.new()
	overlay_layer.name = "DebugCollisionOverlay"
	overlay_layer.z_index = 200
	overlay_layer.visible = false
	add_child(overlay_layer)

	_build_creek_and_bridge()
	_build_roads_and_plaza()
	_build_northern_mountains_and_shrine()
	_build_all_buildings()
	_build_plaza_and_village_props()
	_build_sw_farmland()
	_build_southern_and_eastern_flora()
	_spawn_real_player(DEFAULT_SPAWN)

	camera = Camera2D.new()
	camera.zoom = Vector2(2.0, 2.0)
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(MAP_SIZE.x)
	camera.limit_bottom = int(MAP_SIZE.y)
	player.add_child(camera)
	camera.make_current()

	var args: PackedStringArray = OS.get_cmdline_user_args()
	if "--greybox-check" in args:
		scripted_mode = true
		call_deferred("_run_greybox_check")
	elif "--capture-rev3" in args:
		scripted_mode = true
		call_deferred("_run_capture_rev3")
	elif "--record-walkthrough" in args:
		scripted_mode = true
		call_deferred("_run_record_walkthrough")
	elif "--supplement-verify" in args:
		scripted_mode = true
		call_deferred("_run_supplement_verify")


func _load_all_metadata() -> void:
	b1 = JSON.parse_string(FileAccess.open(B1_META, FileAccess.READ).get_as_text())["buildings"]
	b4 = JSON.parse_string(FileAccess.open(B4_META, FileAccess.READ).get_as_text())["assets"]
	b5 = JSON.parse_string(FileAccess.open(B5_META, FileAccess.READ).get_as_text())["buildings"]
	var b55_raw: Dictionary = JSON.parse_string(FileAccess.open(B55_META, FileAccess.READ).get_as_text())
	for cat_val in b55_raw.get("categories", {}).values():
		if typeof(cat_val) == TYPE_DICTIONARY:
			for k in cat_val.keys():
				b55[k] = cat_val[k]
	fa1 = JSON.parse_string(FileAccess.open(META_56A_R1, FileAccess.READ).get_as_text())["items"]
	fa2 = JSON.parse_string(FileAccess.open(META_56A_R2, FileAccess.READ).get_as_text())["items"]
	mb_root = JSON.parse_string(FileAccess.open(META_56B_R21, FileAccess.READ).get_as_text())
	mb = mb_root["items"]
	md = JSON.parse_string(FileAccess.open(META_56D, FileAccess.READ).get_as_text())["items"]
	me = JSON.parse_string(FileAccess.open(META_56E, FileAccess.READ).get_as_text())["items"]
	tex_stone = load(BODY_STONE_128)
	tex_dirt = load(BODY_DIRT_32)
	for i in range(1, 5):
		tuft_texs.append(load(TUFT_DIR + "micro_grass_tuft_%02d.png" % i))


func _init_water_frames() -> void:
	var src_img: Image = (load(WATER_ANIM_TEX) as Texture2D).get_image()
	for i in range(4):
		var sub := Image.create(32, 32, false, src_img.get_format())
		sub.blit_rect(src_img, Rect2i(i * 32, 0, 32, 32), Vector2i.ZERO)
		water_frame_texs.append(ImageTexture.create_from_image(sub))


func _process(delta: float) -> void:
	water_time += delta
	if water_poly != null and water_frame_texs.size() == 4:
		water_poly.texture = water_frame_texs[int(floor(water_time * 4.0)) % 4]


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
		player.velocity = iv * PLAYER_SPEED
		player.move_and_slide()
		_update_player_anim(iv, true, delta)
	else:
		player.velocity = Vector2.ZERO
		_update_player_anim(facing_dir, false, delta)


# ============================================================
# 1. 地图边界 (0<=X<1600, 0<=Y<1024) 与 Batch-3 Rev2 基础草地
# ============================================================
func _build_map_boundaries() -> void:
	var body := StaticBody2D.new()
	body.name = "MapBoundaries"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var walls: Array = [
		Rect2(-32, -32, MAP_SIZE.x + 64, 32),
		Rect2(-32, MAP_SIZE.y, MAP_SIZE.x + 64, 32),
		Rect2(-32, 0, 32, MAP_SIZE.y),
		Rect2(MAP_SIZE.x, 0, 32, MAP_SIZE.y),
	]
	for w in walls:
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = w.size
		cs.shape = rs
		cs.position = w.position + w.size * 0.5
		body.add_child(cs)


func _build_grass_base() -> void:
	var tex: Texture2D = load(GRASS_TEX)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260303
	for ty in range(32):
		for tx in range(50):
			var s := Sprite2D.new()
			s.texture = tex
			s.centered = false
			s.region_enabled = true
			s.region_rect = Rect2((rng.randi() % 4) * 32, 0, 32, 32)
			s.position = Vector2(tx * 32, ty * 32)
			s.z_index = -30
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


func _erode_offset(idx: int, seed_f: float, amp_px: float) -> float:
	var v: float = sin(float(idx) * 0.85 + seed_f) * 0.45 \
		+ sin(float(idx) * 2.15 + seed_f * 1.7) * 0.35 \
		+ cos(float(idx) * 4.3 + seed_f * 0.6) * 0.20
	return round(v * amp_px)


# ============================================================
# 2. 灵溪（蓝图 10 组断面 + 5.6B Rev2.1 共享曲线水体）与分层石桥
# ============================================================
func _put_bank(id: String, pos: Vector2) -> void:
	var it: Dictionary = mb[id]
	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	var anc: Array = it["anchor_px"]
	s.offset = Vector2(-float(anc[0]), -float(anc[1]))
	s.position = pos.round()
	s.z_index = -12
	add_child(s)


func _add_segment_chain(origin: Vector2, pts: Array[Vector2], skip_y_min: float = -99999.0, skip_y_max: float = -99999.0, dbg_col: Color = Color(0.1, 0.7, 1.0, 0.9)) -> void:
	var body := StaticBody2D.new()
	body.position = origin
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var my: float = (a.y + b.y) * 0.5 + origin.y
		if my >= skip_y_min and my <= skip_y_max:
			continue
		var cs := CollisionShape2D.new()
		var seg := SegmentShape2D.new()
		seg.a = a
		seg.b = b
		cs.shape = seg
		body.add_child(cs)
		debug_segments.append({"a": origin + a, "b": origin + b, "color": dbg_col})


func _place_continuous_bank(pts: Array[Vector2], is_west: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3061 if is_west else 3062
	var acc_dist: float = 0.0
	var next_place: float = 8.0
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


func _build_creek_and_bridge() -> void:
	# 严格采用蓝图第 3 节 10 组起始断面 (Y, center_x, width)
	# 局部修正：北端水线从 y=102 起始并由连续北岸石坎 + 跌水瀑布 + 岸石自然收口，消除水平平切感
	var sections: Array = [
		[102.0, 1160.0, 120.0],
		[208.0, 1144.0, 140.0],
		[320.0, 1120.0, 128.0],
		[416.0, 1136.0, 112.0],
		[480.0, 1130.0, 96.0],
		[594.0, 1072.0, 96.0],
		[720.0, 1056.0, 132.0],
		[832.0, 1064.0, 148.0],
		[944.0, 1104.0, 136.0],
		[1024.0, 1112.0, 128.0],
	]
	var west_ctrl: Array = []
	var east_ctrl: Array = []
	for sec in sections:
		var y: float = float(sec[0])
		var cx: float = float(sec[1])
		var hw: float = float(sec[2]) * 0.5
		west_ctrl.append(Vector2(cx - hw, y))
		east_ctrl.append(Vector2(cx + hw, y))

	var west_pts: Array[Vector2] = _sample_catmull_rom(west_ctrl, 12)
	var east_pts: Array[Vector2] = _sample_catmull_rom(east_ctrl, 12)

	# 1. 统一 4 FPS 动态水体 Polygon2D
	var outer_pts := PackedVector2Array()
	for p in west_pts:
		outer_pts.append(p)
	for i in range(east_pts.size() - 1, -1, -1):
		outer_pts.append(east_pts[i])
	water_poly = Polygon2D.new()
	water_poly.polygon = outer_pts
	water_poly.texture = water_frame_texs[0]
	water_poly.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	water_poly.z_index = -20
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
		sp.z_index = -19
		add_child(sp)
	var cp := Polygon2D.new()
	cp.polygon = core_pts
	cp.color = Color(0.04, 0.18, 0.24, 0.15)
	cp.z_index = -19
	add_child(cp)

	# 3. 已剥离静态水体的 5.6B Rev2.1 四向连续河岸 + 北端自然石坎/跌水瀑布收口（消除水平平切水缘）
	_place_continuous_bank(west_pts, true)
	_place_continuous_bank(east_pts, false)
	_put_bank("straight_n_01", Vector2(1118, 102))
	_put_bank("straight_n_02", Vector2(1202, 102))
	_put_bank("arc_concave_04", Vector2(1160, 104))
	_put_bank("prop_04", Vector2(1106, 110))
	_put_bank("prop_03", Vector2(1214, 110))
	if b55.has("water_waterfall_2tier"):
		var wf: Dictionary = b55["water_waterfall_2tier"]
		var wfs := Sprite2D.new()
		wfs.texture = load(str(wf["res_path"]))
		wfs.centered = false
		var wfo: Array = wf["sprite_offset_uncentered"]
		wfs.offset = Vector2(float(wfo[0]), float(wfo[1]))
		wfs.position = Vector2(1160, 132)
		wfs.z_index = -10
		add_child(wfs)

	# 4. 共享样条水线物理碰撞：仅在桥面实测走廊 y=[564, 598] 切开阻挡，紧邻桥南北的水体严格挡人！
	_add_segment_chain(Vector2.ZERO, west_pts, 564.0, 598.0, Color(0.05, 0.65, 1.0, 0.95))
	_add_segment_chain(Vector2.ZERO, east_pts, 564.0, 598.0, Color(0.05, 0.65, 1.0, 0.95))

	# 5. 分层石桥（5.6B Rev2.1）：底层桥面 + Y-Sort 前护栏 + 适配 radius=9.5 真实角色的 ±13px 护栏导轨
	var bl: Dictionary = mb_root["bridge_layers"]
	var b_anc: Array = bl["anchor_px"]
	var back_s := Sprite2D.new()
	back_s.name = "BridgeBackAndDeck"
	back_s.texture = load(str(bl["back_and_deck_res"]))
	back_s.centered = false
	back_s.offset = Vector2(-float(b_anc[0]), -float(b_anc[1]))
	back_s.position = BRIDGE_POS
	back_s.z_index = -6
	add_child(back_s)

	var front_s := Sprite2D.new()
	front_s.name = "BridgeFrontRailing"
	front_s.texture = load(str(bl["front_railing_res"]))
	front_s.centered = false
	front_s.offset = Vector2(-float(b_anc[0]), -float(b_anc[1]) + 8.0)
	front_s.position = BRIDGE_POS + Vector2(0, -8)
	ysort.add_child(front_s)

	var deck_pts: Array = bl["walkable_deck_centerline_local"]
	var rail_n: Array[Vector2] = []
	var rail_s: Array[Vector2] = []
	for dp in deck_pts:
		var v := Vector2(float(dp[0]), float(dp[1]))
		rail_n.append(v + Vector2(0, -13))
		rail_s.append(v + Vector2(0, 13))
	_add_segment_chain(BRIDGE_POS, rail_n, -99999.0, -99999.0, Color(1.0, 0.55, 0.05, 0.95))
	_add_segment_chain(BRIDGE_POS, rail_s, -99999.0, -99999.0, Color(1.0, 0.55, 0.05, 0.95))

	# 记录桥面西/东落脚点供叠图核验
	debug_points.append({"pos": BRIDGE_POS + Vector2(-74, -15), "color": Color(0.2, 1.0, 0.9), "label": "BridgeW"})
	debug_points.append({"pos": BRIDGE_POS + Vector2(74, -16), "color": Color(0.2, 1.0, 0.9), "label": "BridgeE"})

	# 6. 水面克制自然点缀（远离桥下水线，绝不遮盖河岸接缝）
	_put_bank("prop_13", Vector2(1078, 742))  # 南湾荷花
	_put_bank("prop_12", Vector2(1046, 764))  # 荷叶
	_put_bank("prop_13", Vector2(1092, 868))  # 南端荷花
	_put_bank("prop_12", Vector2(1134, 244))  # 北潭荷叶


# ============================================================
# 3. 道路与古树广场（5.6C Rev2.1 三层地表：像素咬边 + 世界坐标纹理对齐）
# ============================================================
func _make_road_strip(ctrl: Array, half_w: float, tex: Texture2D, z_ord: int, seed_f: float, add_tufts: bool = true) -> void:
	var center: Array[Vector2] = _sample_catmull_rom(ctrl, 12, false)
	var left_pts: Array[Vector2] = []
	var right_pts: Array[Vector2] = []
	var n: int = center.size()
	for i in range(n):
		var pa: Vector2 = center[maxi(0, i - 1)]
		var pb: Vector2 = center[mini(n - 1, i + 1)]
		var tang: Vector2 = (pb - pa).normalized()
		var norm: Vector2 = Vector2(-tang.y, tang.x)
		var e_l: float = _erode_offset(i, seed_f, 3.0)
		var e_r: float = _erode_offset(i, seed_f + 3.1, 3.0)
		left_pts.append((center[i] + norm * (half_w + e_l)).round())
		right_pts.append((center[i] - norm * (half_w + e_r)).round())
	var poly_pts := PackedVector2Array()
	for p in left_pts:
		poly_pts.append(p)
	for i in range(right_pts.size() - 1, -1, -1):
		poly_pts.append(right_pts[i])
	var poly := Polygon2D.new()
	poly.polygon = poly_pts
	poly.texture = tex
	poly.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	poly.z_index = z_ord
	add_child(poly)

	if add_tufts:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(seed_f * 1000.0)
		for i in range(3, n - 3, 8):
			for side in [left_pts[i], right_pts[i]]:
				if rng.randf() < 0.52:
					var ts := Sprite2D.new()
					ts.texture = tuft_texs[rng.randi() % tuft_texs.size()]
					ts.position = side + Vector2(rng.randf_range(-2.5, 2.5), rng.randf_range(-2.0, 2.0))
					ts.z_index = z_ord + 2
					add_child(ts)


func _make_organic_blob(ctrl: Array, tex: Texture2D, z_ord: int, seed_f: float) -> void:
	var pts: Array[Vector2] = _sample_catmull_rom(ctrl, 12, true)
	var c := Vector2.ZERO
	for p in pts:
		c += p
	c /= float(pts.size())
	var poly_pts := PackedVector2Array()
	for i in range(pts.size()):
		var dir: Vector2 = (pts[i] - c).normalized()
		var e: float = _erode_offset(i, seed_f, 3.5)
		poly_pts.append((pts[i] + dir * e).round())
	var poly := Polygon2D.new()
	poly.polygon = poly_pts
	poly.texture = tex
	poly.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	poly.z_index = z_ord
	add_child(poly)


func _build_roads_and_plaza() -> void:
	# 1. 泥土支路底层 (z=-17，自然收敛在石板主路 z=-15 下方，彻底消除斜向矩形硬覆盖)
	# R3: 商街 -> 农田东口 (352, 768)
	_make_road_strip([Vector2(448, 538), Vector2(448, 672), Vector2(416, 744), Vector2(384, 768), Vector2(342, 768)], 21.0, tex_dirt, -17, 3.1)
	# R4: 农田支路 -> 铁匠铺门前 (602, 726)
	_make_road_strip([Vector2(416, 744), Vector2(488, 773), Vector2(560, 773), Vector2(602, 752), Vector2(602, 720)], 23.0, tex_dirt, -17, 4.2)
	# R5: 广场 -> 南林空地 -> 西岸观水坪 (940, 872)
	_make_road_strip([Vector2(752, 548), Vector2(752, 664), Vector2(704, 784), Vector2(748, 856), Vector2(864, 904), Vector2(936, 876)], 20.0, tex_dirt, -17, 5.3)
	# 南林空地 & 西岸观水坪（真实目的地，与水线保持陆侧余量）
	_make_organic_blob([Vector2(708, 836), Vector2(772, 828), Vector2(796, 868), Vector2(754, 896), Vector2(704, 876)], tex_dirt, -17, 5.8)
	_make_organic_blob([Vector2(906, 846), Vector2(968, 844), Vector2(976, 888), Vector2(944, 912), Vector2(900, 890)], tex_stone, -16, 5.9)
	# R6: 东岸 -> 竹林 -> 林中空地 (1380, 880)
	_make_road_strip([Vector2(1248, 580), Vector2(1280, 704), Vector2(1404, 792), Vector2(1380, 880)], 19.0, tex_dirt, -17, 6.4)
	_make_organic_blob([Vector2(1340, 856), Vector2(1414, 852), Vector2(1426, 898), Vector2(1382, 922), Vector2(1336, 898)], tex_dirt, -17, 6.8)
	# 建筑支路：林凡住所、水磨坊前坪、医馆支路、阿虎前庭
	_make_road_strip([Vector2(352, 540), Vector2(342, 430), Vector2(304, 356), Vector2(254, 326)], 18.0, tex_dirt, -17, 7.1)
	_make_organic_blob([Vector2(198, 306), Vector2(304, 306), Vector2(308, 344), Vector2(204, 346)], tex_dirt, -17, 7.2)
	_make_road_strip([Vector2(928, 568), Vector2(920, 526), Vector2(932, 496)], 22.0, tex_dirt, -17, 7.3)
	_make_organic_blob([Vector2(884, 484), Vector2(986, 484), Vector2(990, 524), Vector2(886, 524)], tex_dirt, -17, 7.4)
	_make_organic_blob([Vector2(552, 718), Vector2(674, 718), Vector2(678, 754), Vector2(556, 756)], tex_dirt, -17, 7.5)

	# 2. 连续石板主路与古树广场 (z=-15，复用 128x128 4x4 石板变体，零随机旋转)
	# 古树不规则连续广场（环绕古树 (688,434) 与出生点 (704,520)）
	_make_organic_blob([
		Vector2(572, 466), Vector2(632, 396), Vector2(746, 392), Vector2(856, 422),
		Vector2(886, 502), Vector2(852, 578), Vector2(738, 594), Vector2(604, 580)
	], tex_stone, -15, 1.1)
	# 杂货铺前庭 + 医馆支路 + 村长前庭 + 阿虎前庭 + 古祠高台前庭
	_make_organic_blob([Vector2(182, 494), Vector2(320, 494), Vector2(326, 548), Vector2(186, 548)], tex_stone, -15, 1.2)
	_make_road_strip([Vector2(486, 536), Vector2(494, 444), Vector2(500, 368)], 22.0, tex_stone, -15, 1.3)
	_make_organic_blob([Vector2(436, 354), Vector2(562, 354), Vector2(564, 392), Vector2(438, 392)], tex_stone, -15, 1.4)
	_make_road_strip([Vector2(834, 434), Vector2(844, 386), Vector2(848, 344)], 22.0, tex_stone, -15, 1.5)
	_make_organic_blob([Vector2(768, 326), Vector2(928, 326), Vector2(932, 366), Vector2(772, 366)], tex_stone, -15, 1.6)
	_make_organic_blob([Vector2(1284, 526), Vector2(1408, 526), Vector2(1412, 572), Vector2(1288, 572)], tex_stone, -15, 1.7)
	# 古祠石板前庭（高台平坦区域 y=198..244，与石阶顶无缝对接）
	_make_organic_blob([Vector2(1284, 196), Vector2(1460, 196), Vector2(1466, 242), Vector2(1282, 242)], tex_stone, -15, 1.8)

	# R1: 西村口 -> 商街 -> 古树广场 (宽 68~76px)
	_make_road_strip([
		Vector2(0, 544), Vector2(112, 552), Vector2(240, 552), Vector2(352, 544),
		Vector2(480, 536), Vector2(608, 544), Vector2(704, 544)
	], 36.0, tex_stone, -15, 2.1)

	# R2 西段：广场 -> 桥西落脚点 (998, 595)
	_make_road_strip([
		Vector2(704, 544), Vector2(800, 532), Vector2(864, 540), Vector2(928, 568), Vector2(984, 594), Vector2(1012, 594)
	], 33.0, tex_stone, -15, 2.2)

	# R2 东段：桥东落脚点 (1146, 594) -> 东岸 -> 东村口 (1600, 576)
	_make_road_strip([
		Vector2(1134, 594), Vector2(1152, 594), Vector2(1248, 580), Vector2(1408, 570), Vector2(1600, 576)
	], 33.0, tex_stone, -15, 2.3)

	# R7: 东岸 -> 石阶底部 (1372, 294)，平滑曲线防自交，精确对齐石阶中线 x=1372（5.6D 备忘④）
	_make_road_strip([
		Vector2(1248, 578), Vector2(1254, 464), Vector2(1292, 376), Vector2(1344, 326), Vector2(1372, 294)
	], 24.0, tex_stone, -14, 2.4)


# ============================================================
# 4. 北部双层连续山脉与后山古祠石阶（严格落实 5.6D 五条备忘）
# ============================================================
func _put_ridge(id: String, pos: Vector2, collide: bool = true, z_ord: int = -10, col_override: Rect2 = Rect2()) -> void:
	var it: Dictionary = md[id]
	var root: Node2D = StaticBody2D.new() if collide else Node2D.new()
	root.position = pos.round()
	if collide:
		(root as StaticBody2D).collision_layer = 1
		(root as StaticBody2D).collision_mask = 0
	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	var off: Array = it["sprite_offset_uncentered"]
	s.offset = Vector2(float(off[0]), float(off[1]))
	root.add_child(s)
	if collide and bool(it["blocks_movement"]):
		var r: Rect2 = col_override
		if r.size == Vector2.ZERO:
			var cr: Array = it["collision_rect"]
			r = Rect2(float(cr[0]), float(cr[1]), float(cr[2]), float(cr[3]))
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = r.size
		cs.shape = rs
		cs.position = r.position + r.size * 0.5
		root.add_child(cs)
		debug_rects.append({"rect": Rect2(root.position + r.position, r.size), "color": Color(0.75, 0.35, 0.95, 0.45), "label": ""})
	root.z_index = z_ord
	add_child(root)


func _build_northern_mountains_and_shrine() -> void:
	# 后排上层山脊（左/右收尾 + 主峰 + 凹谷组合，彻底避免等高直墙；5.6D 备忘①②）
	_put_ridge("ridge_cap_left", Vector2(136, 114), true, -24)
	_put_ridge("ridge_peak_undulating", Vector2(414, 108), true, -23)
	_put_ridge("ridge_valley_concave", Vector2(692, 118), true, -24)
	_put_ridge("ridge_peak_undulating", Vector2(968, 108), true, -23)
	_put_ridge("ridge_valley_concave", Vector2(1158, 116), true, -24)  # 瀑布源头凹谷
	_put_ridge("ridge_cap_right", Vector2(1468, 112), true, -24)

	# 前排中层岩壁（西段起伏收束至水系西岸；不阻挡林凡住所/医馆/村长宅院）
	_put_ridge("ridge_slope_down_right", Vector2(118, 206), true, -18)
	_put_ridge("ridge_low_straight", Vector2(404, 194), true, -18)
	_put_ridge("ridge_valley_concave", Vector2(674, 202), true, -18)
	_put_ridge("ridge_cap_right", Vector2(928, 200), true, -18)
	# 山脚碎石过渡裙边（无碰撞）
	_put_ridge("ridge_foot_rubble_skirt", Vector2(214, 218), false, -16)
	_put_ridge("ridge_foot_rubble_skirt", Vector2(560, 212), false, -16)
	_put_ridge("ridge_foot_rubble_skirt", Vector2(896, 214), false, -16)

	# 东段后山古祠高台护崖（左右两翼精确留出 x=1326..1418 共 92px 宽的石阶通行通道，允许斜向切入！5.6D 备忘⑤）
	# 左侧岩壁按东岸水线 x=1188 裁剪左侧尾缘，绝不伸入溪水！
	_put_ridge("ridge_slope_up_right", Vector2(1224, 286), true, -16, Rect2(-36, -64, 138, 62))
	var left_cliff_node: Node2D = get_child(get_child_count() - 1) as Node2D
	for ch in left_cliff_node.get_children():
		if ch is Sprite2D:
			var sp := ch as Sprite2D
			sp.region_enabled = true
			sp.region_rect = Rect2(122, 0, 189, 121)
			sp.offset = Vector2(-33, -117)
	_put_ridge("ridge_slope_down_right", Vector2(1556, 286), true, -16, Rect2(-138, -64, 260, 62)) # 碰撞左端 = 1556-138 = 1418
	_put_ridge("ridge_foot_rubble_skirt", Vector2(1264, 294), false, -15)
	_put_ridge("ridge_foot_rubble_skirt", Vector2(1524, 294), false, -15)

	# 古祠石阶（Batch-4，锚点 (1372, 282)，无碰撞，真实可上下通行与斜向进出）
	var st: Dictionary = b4["mountain_stairs"]
	var ss := Sprite2D.new()
	ss.name = "AncientShrineStairs"
	ss.texture = load(str(st["res_path"]))
	ss.centered = false
	var soff: Array = st["sprite_offset_uncentered"]
	ss.offset = Vector2(float(soff[0]), float(soff[1]))
	ss.position = STAIRS_POS
	ss.z_index = -13
	add_child(ss)
	debug_points.append({"pos": Vector2(1372, 308), "color": Color(1.0, 0.9, 0.2), "label": "StairsBot"})
	debug_points.append({"pos": Vector2(1372, 224), "color": Color(1.0, 0.9, 0.2), "label": "StairsTop"})

	# 崖顶与山脊收尾松竹（5.6D 备忘②③：树根严格内缩至山顶实地，绝不悬空压岩壁）
	for p in [Vector2(56, 108), Vector2(228, 92), Vector2(416, 86), Vector2(582, 98), Vector2(834, 96), Vector2(1012, 86), Vector2(1288, 94), Vector2(1518, 96)]:
		_put_b4_prop("pine_tree", p, false)
	for p in [Vector2(154, 104), Vector2(746, 102), Vector2(1468, 104)]:
		_put_b4_prop("peach_tree", p, false)


# ============================================================
# 5. 八栋固定建筑（复用 BuildingProp 组件，严格固定锚点）
# ============================================================
func _build_all_buildings() -> void:
	var b_scene: PackedScene = load(BUILDING_PROP_SCENE)
	for spec in BUILDING_SPECS:
		var meta: Dictionary = b5[spec["key"]] if spec["src"] == "b5" else b1[spec["key"]]
		var bp: BuildingProp = b_scene.instantiate() as BuildingProp
		bp.name = str(spec["id"])
		bp.building_id = str(spec["key"])
		bp.display_name = str(meta.get("name", spec["id"]))
		bp.texture_path = str(meta["res_path"])
		var off: Array = meta["sprite_offset_uncentered"]
		bp.sprite_offset = Vector2(float(off[0]), float(off[1]))
		var cr: Array = meta["collision_rect"]
		bp.collision_rect = Rect2(float(cr[0]), float(cr[1]), float(cr[2]), float(cr[3]))
		bp.light_points = meta.get("light_points", [])
		if meta.has("water_chute_layer"):
			bp.water_chute_path = str(meta["water_chute_layer"])
		if meta.has("wheel_mount_offset"):
			bp.wheel_texture_path = str(b4["waterwheel_wheel"]["res_path"])
			var wm: Array = meta["wheel_mount_offset"]
			bp.wheel_mount_offset = Vector2(float(wm[0]), float(wm[1]))
		bp.position = spec["anchor"]
		ysort.add_child(bp)
		bp.rebuild_visuals()

		# 记录灰盒碰撞叠图元数据
		var tsz: Array = meta["target_size"]
		debug_tex_rects.append({"rect": Rect2(bp.position + bp.sprite_offset, Vector2(float(tsz[0]), float(tsz[1]))), "color": Color(1.0, 1.0, 1.0, 0.35)})
		debug_rects.append({"rect": Rect2(bp.position + bp.collision_rect.position, bp.collision_rect.size), "color": Color(1.0, 0.2, 0.2, 0.45), "label": str(spec["id"])})
		debug_points.append({"pos": spec["door"], "color": Color(0.2, 1.0, 0.3), "label": str(spec["id"]) + "_Door"})


# ============================================================
# 6. 中央古树广场、西村口双柱门楼与村落生活物件
# ============================================================
func _put_b4_prop(id: String, pos: Vector2, collide: bool = true, col_override: Vector2 = Vector2.ZERO) -> Node2D:
	var it: Dictionary = b4[id]
	var root: Node2D = StaticBody2D.new() if collide else Node2D.new()
	root.position = pos.round()
	if collide:
		(root as StaticBody2D).collision_layer = 1
		(root as StaticBody2D).collision_mask = 0
	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	var off: Array = it["sprite_offset_uncentered"]
	s.offset = Vector2(float(off[0]), float(off[1]))
	root.add_child(s)
	if collide:
		var r: Rect2
		if col_override != Vector2.ZERO:
			r = Rect2(-col_override.x * 0.5, -col_override.y, col_override.x, col_override.y)
		else:
			var cr: Array = it.get("collision_rect", [])
			if cr.size() == 4:
				r = Rect2(float(cr[0]), float(cr[1]), float(cr[2]), float(cr[3]))
		if r.size.x > 0.0 and r.size.y > 0.0:
			var cs := CollisionShape2D.new()
			var rs := RectangleShape2D.new()
			rs.size = r.size
			cs.shape = rs
			cs.position = r.position + r.size * 0.5
			root.add_child(cs)
			debug_rects.append({"rect": Rect2(root.position + r.position, r.size), "color": Color(1.0, 0.8, 0.2, 0.45), "label": ""})
	ysort.add_child(root)
	return root


func _put_b55_prop(id: String, pos: Vector2, collide: bool = true, col_sz: Vector2 = Vector2(22, 8)) -> void:
	if not b55.has(id):
		return
	var it: Dictionary = b55[id]
	var root: Node2D = StaticBody2D.new() if collide else Node2D.new()
	root.position = pos.round()
	if collide:
		(root as StaticBody2D).collision_layer = 1
		(root as StaticBody2D).collision_mask = 0
	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	var off: Array = it["sprite_offset_uncentered"]
	s.offset = Vector2(float(off[0]), float(off[1]))
	root.add_child(s)
	if collide:
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = col_sz
		cs.shape = rs
		cs.position = Vector2(0, -col_sz.y * 0.5)
		root.add_child(cs)
		debug_rects.append({"rect": Rect2(root.position + Vector2(-col_sz.x * 0.5, -col_sz.y), col_sz), "color": Color(1.0, 0.8, 0.2, 0.45), "label": ""})
	ysort.add_child(root)


func _build_plaza_and_village_props() -> void:
	# 中央祈福古树（固定锚点 (688, 434)）+ 错位成组设施（不卡住 R2 桥向主路与绕树动线！）
	_put_b4_prop("ancient_tree", Vector2(688, 434), true, Vector2(44, 18))
	_put_b4_prop("village_stele", Vector2(772, 464), true, Vector2(14, 7))
	_put_b4_prop("village_well", Vector2(820, 488), true, Vector2(26, 10))
	_put_b4_prop("herb_stall", Vector2(582, 474), true, Vector2(36, 10))
	_put_b4_prop("stone_table", Vector2(804, 588), true, Vector2(32, 10))
	_put_b55_prop("court_wood_bench", Vector2(618, 584), true, Vector2(22, 7))

	# 西村口牌坊（双柱紧贴门楼北侧立柱，R1 主路从门楼正前开阔穿过，零阻挡！）
	var gate_body := StaticBody2D.new()
	gate_body.name = "WestVillageGate"
	gate_body.position = Vector2(96, 524)
	gate_body.collision_layer = 1
	gate_body.collision_mask = 0
	var gs := Sprite2D.new()
	gs.texture = load(str(b4["village_gate"]["res_path"]))
	gs.centered = false
	var goff: Array = b4["village_gate"]["sprite_offset_uncentered"]
	gs.offset = Vector2(float(goff[0]), float(goff[1]))
	gate_body.add_child(gs)
	for px in [-34.0, 34.0]:
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = Vector2(12, 10)
		cs.shape = rs
		cs.position = Vector2(px, -4)
		gate_body.add_child(cs)
		debug_rects.append({"rect": Rect2(gate_body.position + Vector2(px - 6, -9), Vector2(12, 10)), "color": Color(1.0, 0.8, 0.2, 0.55), "label": ""})
	ysort.add_child(gate_body)

	_put_b4_prop("stone_wall", Vector2(52, 492), true, Vector2(32, 8))
	_put_b4_prop("stone_wall", Vector2(52, 608), true, Vector2(32, 8))

	# 建筑周边庭院与生活物件（严禁挡住任何门前目标与主支路！）
	_put_b4_prop("stone_lantern", Vector2(148, 502), true, Vector2(10, 6))
	_put_b4_prop("stone_lantern", Vector2(404, 500), true, Vector2(10, 6))
	_put_b4_prop("firewood", Vector2(350, 308), true, Vector2(20, 8))
	_put_b4_prop("ceramic_jars", Vector2(138, 316), true, Vector2(20, 8))
	_put_b4_prop("firewood", Vector2(516, 728), true, Vector2(20, 8))
	_put_b4_prop("ceramic_jars", Vector2(478, 726), true, Vector2(20, 8))
	_put_b4_prop("stone_lantern", Vector2(968, 552), true, Vector2(10, 6))
	_put_b4_prop("stone_lantern", Vector2(1176, 552), true, Vector2(10, 6))
	_put_b4_prop("firewood", Vector2(1456, 530), true, Vector2(20, 8))
	_put_b4_prop("ceramic_jars", Vector2(1272, 526), true, Vector2(20, 8))
	_put_b4_prop("stone_lantern", Vector2(1312, 276), true, Vector2(10, 6))
	_put_b4_prop("stone_lantern", Vector2(1432, 276), true, Vector2(10, 6))
	_put_b55_prop("court_planter_pink", Vector2(360, 496), true, Vector2(24, 8))
	_put_b55_prop("court_planter_yellow", Vector2(736, 336), true, Vector2(24, 8))
	_put_b55_prop("court_water_basin", Vector2(598, 368), true, Vector2(16, 6))
	# 西岸观水坪石灯与长凳（R5 明确目的地标识）
	_put_b55_prop("court_wood_bench", Vector2(924, 856), true, Vector2(22, 7))
	_put_b4_prop("stone_lantern", Vector2(964, 852), true, Vector2(10, 6))

	# 原有出生点 & 东西出口标记（仅作灰盒叠图展示，不触发任何切场逻辑）
	debug_points.append({"pos": DEFAULT_SPAWN, "color": Color(0.2, 0.9, 1.0), "label": "Spawn(704,520)"})
	debug_points.append({"pos": Vector2(24, 546), "color": Color(1.0, 0.4, 0.9), "label": "WestExit"})
	debug_points.append({"pos": Vector2(1576, 576), "color": Color(1.0, 0.4, 0.9), "label": "EastExit"})


# ============================================================
# 7. 西南农田与药圃（X=[128,352), Y=[672,864) + 冻结 Batch-5.6A 围栏）
# ============================================================
func _put_fence(dict: Dictionary, id: String, pos: Vector2) -> void:
	var it: Dictionary = dict[id]
	var body := StaticBody2D.new()
	body.position = pos.round()
	body.collision_layer = 1
	body.collision_mask = 0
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
	debug_rects.append({"rect": Rect2(body.position + Vector2(float(cr[0]), float(cr[1])), rs.size), "color": Color(0.95, 0.65, 0.15, 0.5), "label": ""})


func _build_sw_farmland() -> void:
	var fo: Vector2 = FARM_ORIGIN  # (128, 672), 224x192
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
			s.z_index = -16
			add_child(s)

	var w: float = 224.0
	var h: float = 192.0
	# 北边：Rev1 东西向（端柱重合收角）
	_put_fence(fa1, "fence_h_long_a", fo + Vector2(32, 0))
	_put_fence(fa1, "fence_h_long_a", fo + Vector2(96, 0))
	_put_fence(fa1, "fence_h_long_a", fo + Vector2(160, 0))
	_put_fence(fa1, "fence_u_short", fo + Vector2(209, 0))
	# 西边：Rev2 南北向连续闭合（5 段）
	for i in range(5):
		_put_fence(fa2, "fence_v_3post", fo + Vector2(-2, 38 + i * 38))
	# 东边：上 2 段 + 中间宽 46px 开放缺口 (y=746..790，中心 y=768，精准对接 R3！) + 下 2 段
	_put_fence(fa2, "fence_v_3post", fo + Vector2(w + 2, 36))
	_put_fence(fa2, "fence_v_3post", fo + Vector2(w + 2, 74))
	_put_fence(fa2, "fence_v_3post", fo + Vector2(w + 2, 158))
	_put_fence(fa2, "fence_v_3post", fo + Vector2(w + 2, 190))
	# 南边：SW/SE 专用转角 + Rev1 东西向完全闭合
	_put_fence(fa2, "corner_sw_a", fo + Vector2(8, h + 2))
	_put_fence(fa2, "corner_se_a", fo + Vector2(w - 8, h + 2))
	_put_fence(fa1, "fence_h_long_a", fo + Vector2(60, h + 2))
	_put_fence(fa1, "fence_h_long_a", fo + Vector2(124, h + 2))
	_put_fence(fa1, "fence_u_short", fo + Vector2(174, h + 2))

	_put_b4_prop("scarecrow", fo + Vector2(108, 96), true, Vector2(14, 6))
	debug_points.append({"pos": Vector2(352, 768), "color": Color(0.3, 1.0, 0.5), "label": "FarmEastGate"})


# ============================================================
# 8. 南部阔叶林、西南柿树林、东岸竹林与全局群落植被（Batch-5.6E 备忘⑥⑦）
# ============================================================
func _put_flora(id: String, pos: Vector2, flip_h: bool = false) -> void:
	var it: Dictionary = me[id]
	var blocks: bool = bool(it["blocks_movement"])
	var root: Node2D = StaticBody2D.new() if blocks else Node2D.new()
	root.position = pos.round()
	if blocks:
		(root as StaticBody2D).collision_layer = 1
		(root as StaticBody2D).collision_mask = 0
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
			cs.position = Vector2(0.0, -ch * 0.5)
			root.add_child(cs)
			debug_rects.append({"rect": Rect2(root.position + Vector2(-cw * 0.5, -ch), Vector2(cw, ch)), "color": Color(0.2, 0.85, 0.35, 0.45), "label": ""})
	if str(it["kind"]) == "grass":
		root.z_index = -5
		add_child(root)
	else:
		ysort.add_child(root)


func _build_southern_and_eastern_flora() -> void:
	# --- A. 西南农田边缘柿树群落（紧贴农田西北/西南，严格避开东口 (352,768)）---
	_put_flora("persimmon", Vector2(74, 668))
	_put_flora("persimmon", Vector2(58, 768), true)
	_put_flora("persimmon", Vector2(96, 916))
	_put_flora("sapling", Vector2(182, 922))
	_put_flora("persimmon", Vector2(276, 932), true)
	_put_flora("tea_shrub", Vector2(78, 842))
	_put_flora("daisies", Vector2(160, 892))
	_put_flora("daisies", Vector2(368, 730))
	_put_flora("daisies", Vector2(374, 804))

	# --- B. 南部阔叶林（明显密林 / 林缘 / 林间空地层次，绝非均匀树阵！）---
	# 密林团 1（西南林角 y=920..1010）
	_put_flora("camphor", Vector2(52, 990))
	_put_flora("oak", Vector2(168, 1004))
	_put_flora("elm", Vector2(356, 964))
	_put_flora("camphor", Vector2(452, 988), true)
	_put_flora("hedge", Vector2(246, 976))
	# 密林团 2（铁匠铺南侧至中南林带，留出 R5 (704,784)->(748,856)->(864,904) 宽敞空地）
	_put_flora("oak", Vector2(552, 918))
	_put_flora("camphor", Vector2(632, 972))
	_put_flora("elm", Vector2(512, 858))
	_put_flora("sapling", Vector2(458, 868))
	_put_flora("tea_shrub", Vector2(584, 848))
	_put_flora("moss_log", Vector2(648, 838))
	_put_flora("oak", Vector2(796, 996), true)
	_put_flora("camphor", Vector2(912, 996))
	# 林缘疏散带（R5 北侧与铁匠铺东侧）
	_put_flora("elm", Vector2(838, 696))
	_put_flora("sapling", Vector2(898, 738))
	_put_flora("camphor", Vector2(854, 796), true)
	_put_flora("tea_shrub", Vector2(806, 766))
	_put_flora("hedge", Vector2(782, 932))
	# 西岸溪边低矮植被（绝不遮盖水线！）
	_put_flora("fern_rocks", Vector2(972, 742))
	_put_flora("bamboo", Vector2(948, 702))
	_put_flora("fern_rocks", Vector2(1002, 944))
	_put_flora("seed_grass", Vector2(736, 874))
	_put_flora("daisies", Vector2(768, 842))
	_put_flora("seed_grass", Vector2(842, 880))
	_put_flora("daisies", Vector2(920, 892))
	_put_flora("seed_grass", Vector2(692, 748))
	_put_flora("daisies", Vector2(642, 788))

	# --- C. 东岸竹林群落与阿虎民居周边（住宅前留空，竹林沿 R6 成组分布）---
	# 东岸溪边垂柳与竹丛（避开桥头与水线接缝，树根稳落东岸草地）
	_put_b4_prop("willow_tree", Vector2(1214, 428), true, Vector2(22, 12))
	_put_b4_prop("willow_tree", Vector2(1194, 732), true, Vector2(22, 12))
	# 竹林组 1（R6 西侧）
	_put_flora("bamboo", Vector2(1214, 756))
	_put_flora("bamboo", Vector2(1254, 804), true)
	_put_flora("bamboo", Vector2(1196, 864))
	_put_flora("fern_rocks", Vector2(1184, 792))
	_put_flora("moss_log", Vector2(1234, 922))
	# 竹林组 2（R6 东侧与东南角）
	_put_flora("bamboo", Vector2(1468, 686))
	_put_flora("bamboo", Vector2(1514, 734), true)
	_put_flora("bamboo", Vector2(1488, 822))
	_put_flora("elm", Vector2(1538, 888))
	_put_flora("camphor", Vector2(1462, 968))
	_put_flora("oak", Vector2(1292, 984), true)
	_put_flora("sapling", Vector2(1426, 734))
	_put_flora("tea_shrub", Vector2(1300, 796))
	# 林中空地 (1380, 880) 细节
	_put_flora("moss_log", Vector2(1344, 838))
	_put_flora("daisies", Vector2(1372, 902))
	_put_flora("seed_grass", Vector2(1408, 872))
	_put_flora("seed_grass", Vector2(1272, 654))

	# --- D. 西北/中北建筑间林缘点缀（保持商街、医馆、林凡家与村长家门前开阔）---
	_put_b4_prop("peach_tree", Vector2(114, 344), true, Vector2(22, 12))
	_put_b4_prop("peach_tree", Vector2(394, 314), true, Vector2(22, 12))
	_put_b4_prop("peach_tree", Vector2(674, 316), true, Vector2(22, 12))
	_put_b4_prop("peach_tree", Vector2(1486, 488), true, Vector2(22, 12))
	_put_b4_prop("peach_tree", Vector2(1276, 198), true, Vector2(22, 12))
	_put_b4_prop("peach_tree", Vector2(1476, 204), true, Vector2(22, 12))
	_put_flora("camphor", Vector2(64, 424))
	_put_flora("sapling", Vector2(148, 608))
	_put_flora("tea_shrub", Vector2(368, 608))
	_put_flora("daisies", Vector2(316, 444))
	_put_flora("seed_grass", Vector2(562, 434))


# ============================================================
# 9. 真实玩家角色（严格复用 PlayerController 的碰撞半径 9.5、层级与移速）
# ============================================================
func _spawn_real_player(pos: Vector2) -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.open(B2_META, FileAccess.READ).get_as_text())
	player = CharacterBody2D.new()
	player.name = "LinFanRealCollider"
	player.position = pos
	player.collision_layer = 2
	player.collision_mask = 1

	var col := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = PLAYER_RADIUS
	col.shape = c
	player.add_child(col)

	var shadow := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(16):
		var a: float = TAU * float(i) / 16.0
		pts.append(Vector2(cos(a) * 9.0, sin(a) * 3.8 + 1.0))
	shadow.polygon = pts
	shadow.color = Color(0.086, 0.125, 0.165, 0.36)
	player.add_child(shadow)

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


# ============================================================
# 10. 碰撞叠图绘制器（灰盒预检 + 桥头/田门/石阶特写）
# ============================================================
func _build_debug_overlay() -> void:
	for c in overlay_layer.get_children():
		c.queue_free()

	for tr in debug_tex_rects:
		var lr := Line2D.new()
		var r: Rect2 = tr["rect"]
		lr.points = PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.position + r.size, r.position + Vector2(0, r.size.y), r.position])
		lr.width = 1.5
		lr.default_color = tr["color"]
		overlay_layer.add_child(lr)

	for dr in debug_rects:
		var r: Rect2 = dr["rect"]
		var poly := Polygon2D.new()
		poly.polygon = PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.position + r.size, r.position + Vector2(0, r.size.y)])
		poly.color = dr["color"]
		overlay_layer.add_child(poly)
		if str(dr["label"]) != "":
			var lb := Label.new()
			lb.text = str(dr["label"])
			lb.position = r.position + Vector2(2, 2)
			lb.add_theme_font_size_override("font_size", 11)
			lb.add_theme_color_override("font_color", Color.WHITE)
			lb.add_theme_color_override("font_outline_color", Color.BLACK)
			lb.add_theme_constant_override("outline_size", 3)
			overlay_layer.add_child(lb)

	for ds in debug_segments:
		var ln := Line2D.new()
		ln.points = PackedVector2Array([ds["a"], ds["b"]])
		ln.width = 2.5
		ln.default_color = ds["color"]
		overlay_layer.add_child(ln)

	for dp in debug_points:
		var p: Vector2 = dp["pos"]
		var dot := Polygon2D.new()
		var pts := PackedVector2Array()
		for i in range(12):
			var a: float = TAU * float(i) / 12.0
			pts.append(p + Vector2(cos(a) * 5.0, sin(a) * 5.0))
		dot.polygon = pts
		dot.color = dp["color"]
		overlay_layer.add_child(dot)
		var lb := Label.new()
		lb.text = str(dp["label"])
		lb.position = p + Vector2(6, -8)
		lb.add_theme_font_size_override("font_size", 10)
		lb.add_theme_color_override("font_color", dp["color"])
		lb.add_theme_color_override("font_outline_color", Color.BLACK)
		lb.add_theme_constant_override("outline_size", 3)
		overlay_layer.add_child(lb)


# ============================================================
# 11. 真实物理路由驱动与全部蓝图第 6 节硬验收测试
# ============================================================
func _walk_to(target: Vector2, max_ticks: int = 360, tol: float = 5.0) -> bool:
	for _i in range(max_ticks):
		var diff: Vector2 = target - player.position
		if diff.length() <= tol:
			player.velocity = Vector2.ZERO
			return true
		var dir: Vector2 = diff.normalized()
		player.velocity = dir * PLAYER_SPEED
		player.move_and_slide()
		_update_player_anim(dir, true, 1.0 / 60.0)
		await get_tree().physics_frame
	player.velocity = Vector2.ZERO
	return (target - player.position).length() <= tol


func _walk_path(wps: Array, tol: float = 6.0) -> bool:
	for wp in wps:
		var ok: bool = await _walk_to(wp, 360, tol)
		if not ok:
			return false
	return true


func _push_dir(dir: Vector2, ticks: int = 45) -> Vector2:
	var v: Vector2 = dir.normalized() * PLAYER_SPEED
	for _i in range(ticks):
		player.velocity = v
		player.move_and_slide()
		_update_player_anim(dir, true, 1.0 / 60.0)
		await get_tree().physics_frame
	player.velocity = Vector2.ZERO
	return player.position


func _run_all_physics_tests() -> void:
	test_logs.clear()
	await get_tree().process_frame
	await get_tree().physics_frame

	# 1. 出生点起步 + 村口到广场往返 + 绕古树一周
	player.position = DEFAULT_SPAWN
	var ok_spawn: bool = await _walk_path([Vector2(608, 544), Vector2(240, 552), Vector2(36, 546), Vector2(240, 552), Vector2(704, 544)])
	test_logs.append("T01_SPAWN_AND_WEST_GATE_ROUNDTRIP: start=(704,520) end=%s result=%s" % [str(player.position.round()), "PASS" if ok_spawn else "FAIL"])

	var ok_tree_loop: bool = await _walk_path([Vector2(620, 490), Vector2(620, 404), Vector2(752, 404), Vector2(752, 490), Vector2(704, 520)])
	test_logs.append("T02_PLAZA_ANCIENT_TREE_LOOP: start=(704,544) end=%s result=%s" % [str(player.position.round()), "PASS" if ok_tree_loop else "FAIL"])

	# 2. 八栋建筑门前站位真实抵达校验
	var door_routes: Array = [
		["PlayerHouse", Vector2(352, 544), [Vector2(342, 430), Vector2(304, 356), Vector2(254, 318)]],
		["GeneralStore", Vector2(240, 552), [Vector2(258, 502)]],
		["MedicalHall", Vector2(486, 536), [Vector2(494, 444), Vector2(500, 366)]],
		["ElderHouse", Vector2(834, 434), [Vector2(844, 386), Vector2(848, 344)]],
		["Blacksmith", Vector2(448, 538), [Vector2(448, 672), Vector2(416, 744), Vector2(488, 773), Vector2(560, 773), Vector2(602, 752), Vector2(602, 726)]],
		["Watermill", Vector2(928, 568), [Vector2(920, 526), Vector2(932, 496)]],
		["VillagerHouseAhu", Vector2(1248, 580), [Vector2(1344, 570), Vector2(1344, 542)]],
		["AncientShrine", Vector2(1248, 580), [Vector2(1248, 416), Vector2(1312, 336), Vector2(1372, 308), Vector2(1372, 220)]],
	]
	for dr in door_routes:
		player.position = dr[1]
		var ok_d: bool = await _walk_path(dr[2], 6.0)
		var tgt: Vector2 = dr[2][dr[2].size() - 1]
		test_logs.append("T03_DOOR_%s: start=%s target=%s end=%s result=%s" % [str(dr[0]), str(dr[1].round()), str(tgt.round()), str(player.position.round()), "PASS" if ok_d else "FAIL"])

	# 3. 石桥双向过桥（西->东，东->西）+ 桥北/桥南尝试下水被挡
	var deck_pts: Array = mb_root["bridge_layers"]["walkable_deck_centerline_local"]
	var bridge_w2e: Array = [Vector2(968, 594)]
	for dp in deck_pts:
		bridge_w2e.append(BRIDGE_POS + Vector2(float(dp[0]), float(dp[1])))
	bridge_w2e.append(Vector2(1176, 594))
	player.position = Vector2(968, 594)
	var ok_b_w2e: bool = await _walk_path(bridge_w2e, 5.0)
	test_logs.append("T04A_BRIDGE_WEST_TO_EAST: start=(968,594) end=%s result=%s" % [str(player.position.round()), "PASS" if ok_b_w2e else "FAIL"])

	var bridge_e2w: Array = bridge_w2e.duplicate()
	bridge_e2w.reverse()
	var ok_b_e2w: bool = await _walk_path(bridge_e2w, 5.0)
	test_logs.append("T04B_BRIDGE_EAST_TO_WEST: start=(1176,594) end=%s result=%s" % [str(player.position.round()), "PASS" if ok_b_e2w else "FAIL"])

	player.position = Vector2(996, 540)
	var end_bn: Vector2 = await _push_dir(Vector2.RIGHT, 45)
	var ok_bn: bool = end_bn.x < 1045.0
	test_logs.append("T04C_WATER_BLOCK_NORTH_OF_BRIDGE: start=(996,540) end=%s result=%s" % [str(end_bn.round()), "PASS" if ok_bn else "FAIL"])

	player.position = Vector2(992, 636)
	var end_bs: Vector2 = await _push_dir(Vector2.RIGHT, 45)
	var ok_bs: bool = end_bs.x < 1035.0
	test_logs.append("T04D_WATER_BLOCK_SOUTH_OF_BRIDGE: start=(992,636) end=%s result=%s" % [str(end_bs.round()), "PASS" if ok_bs else "FAIL"])

	# 4. 农田东门实走进出 + 非入口四周阻挡校验
	player.position = Vector2(384, 768)
	var ok_farm_io: bool = await _walk_path([Vector2(352, 768), Vector2(280, 768), Vector2(352, 768), Vector2(384, 768)], 6.0)
	test_logs.append("T05A_FARMLAND_EAST_GATE_IN_OUT: start=(384,768) end=%s result=%s" % [str(player.position.round()), "PASS" if ok_farm_io else "FAIL"])

	player.position = Vector2(240, 646)
	var fn_end: Vector2 = await _push_dir(Vector2.DOWN, 40)
	var ok_fn: bool = fn_end.y < 674.0
	player.position = Vector2(240, 892)
	var fs_end: Vector2 = await _push_dir(Vector2.UP, 40)
	var ok_fs: bool = fs_end.y > 858.0
	player.position = Vector2(104, 768)
	var fw_end: Vector2 = await _push_dir(Vector2.RIGHT, 40)
	var ok_fw: bool = fw_end.x < 128.0
	test_logs.append("T05B_FARMLAND_PERIMETER_BLOCK: N_y=%.1f(%s) S_y=%.1f(%s) W_x=%.1f(%s)" % [fn_end.y, "PASS" if ok_fn else "FAIL", fs_end.y, "PASS" if ok_fs else "FAIL", fw_end.x, "PASS" if ok_fw else "FAIL"])

	# 5. 南部植被：树干阻挡 + 树冠可绕 + 花草可踩 + 南林直达西岸观水坪
	player.position = Vector2(552, 942)
	var tk_end: Vector2 = await _push_dir(Vector2.UP, 40)
	var ok_tk: bool = tk_end.y >= 918.0
	player.position = Vector2(506, 892)
	var ok_canopy: bool = await _walk_to(Vector2(604, 892), 180, 6.0)
	player.position = Vector2(752, 548)
	var ok_r5: bool = await _walk_path([Vector2(752, 664), Vector2(704, 784), Vector2(748, 856), Vector2(864, 904), Vector2(936, 876)], 7.0)
	test_logs.append("T06_SOUTH_FLORA_AND_R5_VIEWPOINT: trunk_block=%s canopy_pass=%s r5_viewpoint=%s" % ["PASS" if ok_tk else "FAIL", "PASS" if ok_canopy else "FAIL", "PASS" if ok_r5 else "FAIL"])

	# 6. 古祠石阶上下通行 + 斜向切入阶顶/阶底 + 左右崖面阻挡 + 地图边界不掉出
	player.position = Vector2(1372, 308)
	var ok_st_up: bool = await _walk_to(Vector2(1372, 220), 220, 6.0)
	var ok_st_dn: bool = await _walk_to(Vector2(1372, 308), 220, 6.0)
	player.position = Vector2(1344, 308)
	var ok_diag_bot: bool = await _walk_to(Vector2(1372, 268), 180, 6.0)
	player.position = Vector2(1400, 224)
	var ok_diag_top: bool = await _walk_to(Vector2(1372, 268), 180, 6.0)
	player.position = Vector2(1284, 312)
	var cl_end: Vector2 = await _push_dir(Vector2.UP, 40)
	var ok_cliff_l: bool = cl_end.y > 282.0
	player.position = Vector2(1468, 312)
	var cr_end: Vector2 = await _push_dir(Vector2.UP, 40)
	var ok_cliff_r: bool = cr_end.y > 282.0
	player.position = Vector2(1580, 576)
	var bd_end: Vector2 = await _push_dir(Vector2.RIGHT, 40)
	var ok_bound: bool = bd_end.x <= 1592.0
	test_logs.append("T07_SHRINE_STAIRS_CLIFF_BOUND: up=%s dn=%s diag_bot=%s diag_top=%s cliffL=%s cliffR=%s bound=%s" % [
		"PASS" if ok_st_up else "FAIL", "PASS" if ok_st_dn else "FAIL",
		"PASS" if ok_diag_bot else "FAIL", "PASS" if ok_diag_top else "FAIL",
		"PASS" if ok_cliff_l else "FAIL", "PASS" if ok_cliff_r else "FAIL",
		"PASS" if ok_bound else "FAIL"
	])

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	var f := FileAccess.open(ProjectSettings.globalize_path(SHOT_DIR + "/collision_and_route_results.txt"), FileAccess.WRITE)
	for l in test_logs:
		print(l)
		f.store_line(l)
	f.close()


# ============================================================
# 12. 截图辅助与三模式入口
# ============================================================
func _snap_view(filename: String, center: Vector2, zoom_val: float) -> void:
	# 临时挂载自由相机以精准定格构图（不触发限位偏移）
	var cap_cam := Camera2D.new()
	cap_cam.position = center.round()
	cap_cam.zoom = Vector2(zoom_val, zoom_val)
	add_child(cap_cam)
	cap_cam.make_current()
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	img.save_png(ProjectSettings.globalize_path(SHOT_DIR + "/" + filename))
	cap_cam.queue_free()
	camera.make_current()
	print("SAVED: ", filename)


func _snap_full_1600x1024(filename: String) -> void:
	# 考虑 project.godot 的 canvas_items 缩放（基准 1280x720 -> 窗口 1600x1024 时自动缩放 1.25x），
	# 设置 zoom=0.8 使 1600x1024 窗口精确 1:1 完整囊括 0..1600 x 0..1024 全图！
	get_window().size = Vector2i(1600, 1024)
	await get_tree().process_frame
	var cap_cam := Camera2D.new()
	cap_cam.position = Vector2(800, 512)
	cap_cam.zoom = Vector2(0.8, 0.8)
	add_child(cap_cam)
	cap_cam.make_current()
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	img.save_png(ProjectSettings.globalize_path(SHOT_DIR + "/" + filename))
	cap_cam.queue_free()
	get_window().size = Vector2i(1280, 720)
	await get_tree().process_frame
	camera.make_current()
	print("SAVED FULL: ", filename, " ", img.get_size())


func _run_greybox_check() -> void:
	_build_debug_overlay()
	overlay_layer.visible = true
	await _run_all_physics_tests()

	player.position = DEFAULT_SPAWN
	_update_player_anim(Vector2.DOWN, false, 0.0)
	await _snap_full_1600x1024("00_greybox_collision_overlay.png")
	await _snap_view("00b_collision_bridge_2x.png", Vector2(1072, 560), 2.0)
	await _snap_view("00c_collision_farm_gate_2x.png", Vector2(280, 768), 2.0)
	await _snap_view("00d_collision_shrine_stairs_2x.png", Vector2(1372, 260), 2.0)
	get_tree().quit()


func _run_capture_rev3() -> void:
	overlay_layer.visible = false
	await _run_all_physics_tests()

	# 1. 1600x1024 整图（摆拍：林凡立于出生点 (704, 520)）
	player.position = DEFAULT_SPAWN
	_update_player_anim(Vector2.DOWN, false, 0.0)
	await _snap_full_1600x1024("01_full_map_1600x1024.png")

	# 2. 七区同一 2.0x 相机关键实机截图（1280x720）
	player.position = Vector2(1372, 224)
	_update_player_anim(Vector2.DOWN, false, 0.0)
	await _snap_view("02_zone_north_mountains_shrine_2x.png", Vector2(1280, 224), 2.0)

	player.position = DEFAULT_SPAWN
	_update_player_anim(Vector2.DOWN, false, 0.0)
	await _snap_view("03_zone_ancient_tree_plaza_2x.png", Vector2(720, 480), 2.0)

	player.position = Vector2(258, 536)
	_update_player_anim(Vector2.RIGHT, false, 0.0)
	await _snap_view("04_zone_west_gate_commercial_2x.png", Vector2(320, 444), 2.0)

	player.position = Vector2(1072, 564)
	_update_player_anim(Vector2.RIGHT, false, 0.0)
	await _snap_view("05_zone_creek_bridge_watermill_2x.png", Vector2(1040, 520), 2.0)

	player.position = Vector2(344, 768)
	_update_player_anim(Vector2.LEFT, false, 0.0)
	await _snap_view("06_zone_sw_farmland_2x.png", Vector2(336, 756), 2.0)

	player.position = Vector2(760, 862)
	_update_player_anim(Vector2.RIGHT, false, 0.0)
	await _snap_view("07_zone_south_broadleaf_woodland_2x.png", Vector2(720, 844), 2.0)

	player.position = Vector2(1344, 548)
	_update_player_anim(Vector2.DOWN, false, 0.0)
	await _snap_view("08_zone_east_bamboo_ahu_2x.png", Vector2(1280, 668), 2.0)

	get_tree().quit()


# ============================================================
# 13. 连续正常速度实机试玩录像（西村口 -> 广场 -> 水磨坊前坪 -> 回桥引道 -> 过桥 -> 古祠）
# ============================================================
func _run_record_walkthrough() -> void:
	overlay_layer.visible = false
	await get_tree().process_frame
	await get_tree().physics_frame

	var out_dir: String = ""
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == "--video-dir":
			out_dir = args[i + 1]
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path(SHOT_DIR + "/tmp_walk")
	DirAccess.make_dir_recursive_absolute(out_dir)

	player.position = Vector2(44, 548)
	camera.position_smoothing_enabled = false
	camera.make_current()

	var deck_pts: Array = mb_root["bridge_layers"]["walkable_deck_centerline_local"]
	var route: Array[Vector2] = [
		Vector2(112, 550),
		Vector2(240, 550),
		Vector2(352, 544),
		Vector2(480, 536),
		Vector2(608, 542),
		Vector2(704, 538),
		Vector2(800, 532),
		Vector2(864, 540),
		Vector2(928, 566),
		Vector2(920, 526),
		Vector2(932, 496),   # 水磨坊前坪
		Vector2(920, 526),
		Vector2(928, 568),
		Vector2(984, 594),   # 回桥引道
	]
	for dp in deck_pts:
		route.append(BRIDGE_POS + Vector2(float(dp[0]), float(dp[1])))
	route.append_array([
		Vector2(1152, 594),
		Vector2(1248, 580),
		Vector2(1248, 416),
		Vector2(1312, 336),
		Vector2(1372, 308),
		Vector2(1372, 220),  # 后山古祠前庭
	])

	var phys_tick: int = 0
	var frame_idx: int = 0
	var wp_idx: int = 0
	while wp_idx < route.size() and frame_idx < 480:
		var target: Vector2 = route[wp_idx]
		var diff: Vector2 = target - player.position
		if diff.length() <= 5.0:
			wp_idx += 1
			continue
		var dir: Vector2 = diff.normalized()
		player.velocity = dir * PLAYER_SPEED
		player.move_and_slide()
		_update_player_anim(dir, true, 1.0 / 60.0)
		await get_tree().physics_frame
		phys_tick += 1
		if phys_tick % 4 == 0:  # 15 FPS 实机采集
			await RenderingServer.frame_post_draw
			var img: Image = get_viewport().get_texture().get_image()
			img.save_png("%s/frame_%04d.png" % [out_dir, frame_idx])
			frame_idx += 1

	print("WALKTHROUGH_FRAMES: ", frame_idx, " FINAL_POS: ", player.position.round())
	get_tree().quit()


# ============================================================
# 14. --supplement-verify：使用项目真实 PlayerController + 真实 InputMap 按键驱动补测与 1:1 实时录像
# ============================================================
func _ensure_move_actions() -> void:
	var key_map: Dictionary = {
		"move_left": KEY_A, "move_right": KEY_D, "move_up": KEY_W, "move_down": KEY_S
	}
	for act in key_map.keys():
		if not InputMap.has_action(act):
			InputMap.add_action(act)
			var ev := InputEventKey.new()
			ev.keycode = key_map[act]
			InputMap.action_add_event(act, ev)


func _release_move_actions() -> void:
	for act in ["move_left", "move_right", "move_up", "move_down"]:
		if Input.is_action_pressed(act):
			Input.action_release(act)


func _press_dir_actions(dir: Vector2) -> void:
	_release_move_actions()
	if dir.x < -0.22:
		Input.action_press("move_left", clampf(-dir.x, 0.25, 1.0))
	elif dir.x > 0.22:
		Input.action_press("move_right", clampf(dir.x, 0.25, 1.0))
	if dir.y < -0.22:
		Input.action_press("move_up", clampf(-dir.y, 0.25, 1.0))
	elif dir.y > 0.22:
		Input.action_press("move_down", clampf(dir.y, 0.25, 1.0))


func _pc_walk_to(pc: PlayerController, target: Vector2, max_ticks: int = 360, tol: float = 6.0) -> bool:
	for _i in range(max_ticks):
		var diff: Vector2 = target - pc.global_position
		if diff.length() <= tol:
			_release_move_actions()
			return true
		_press_dir_actions(diff.normalized())
		await get_tree().physics_frame
	_release_move_actions()
	return (target - pc.global_position).length() <= tol


func _pc_walk_path(pc: PlayerController, wps: Array, tol: float = 6.0) -> bool:
	for wp in wps:
		if not await _pc_walk_to(pc, wp, 360, tol):
			return false
	return true


func _pc_push_dir(pc: PlayerController, dir: Vector2, ticks: int = 45) -> Vector2:
	_press_dir_actions(dir.normalized())
	for _i in range(ticks):
		await get_tree().physics_frame
	_release_move_actions()
	return pc.global_position


func _run_supplement_verify() -> void:
	_ensure_move_actions()
	overlay_layer.visible = false
	# 隐藏原预览占位角色，挂载项目真实 PlayerController（严格隔离，不触发存档/剧情/切场）
	player.visible = false
	player.position = Vector2(-500, -500)

	GameState.is_in_game = true
	GameState.spirit_roots = []
	GameState.speed_buff_mult = 0.0
	GameState.shield_hp = 0

	var pc := PlayerController.new()
	pc.name = "RealProjectPlayerController"
	pc.position = DEFAULT_SPAWN
	ysort.add_child(pc)
	pc.set_camera_limits(MAP_SIZE)
	pc.camera.position_smoothing_enabled = false
	pc.camera.make_current()
	await get_tree().process_frame
	await get_tree().physics_frame

	var sup_logs: Array[String] = []
	sup_logs.append("PLAYER_CONTROLLER_CLASS: %s (radius=9.5, layer=%d, mask=%d, base_speed=%.1f)" % [
		pc.get_script().resource_path, pc.collision_layer, pc.collision_mask, PlayerController.BASE_MOVE_SPEED
	])

	# 1A/1B: 真实 PlayerController 双向过桥
	var deck_pts: Array = mb_root["bridge_layers"]["walkable_deck_centerline_local"]
	var bridge_w2e: Array = [Vector2(968, 594)]
	for dp in deck_pts:
		bridge_w2e.append(BRIDGE_POS + Vector2(float(dp[0]), float(dp[1])))
	bridge_w2e.append(Vector2(1176, 594))

	pc.global_position = Vector2(968, 594)
	var ok_w2e: bool = await _pc_walk_path(pc, bridge_w2e, 6.0)
	sup_logs.append("S1A_PC_BRIDGE_WEST_TO_EAST: start=(968,594) end=%s result=%s" % [str(pc.global_position.round()), "PASS" if ok_w2e else "FAIL"])

	var bridge_e2w: Array = bridge_w2e.duplicate()
	bridge_e2w.reverse()
	var ok_e2w: bool = await _pc_walk_path(pc, bridge_e2w, 6.0)
	sup_logs.append("S1B_PC_BRIDGE_EAST_TO_WEST: start=(1176,594) end=%s result=%s" % [str(pc.global_position.round()), "PASS" if ok_e2w else "FAIL"])

	# 1C~1F: 真实 PlayerController 古祠石阶上下 + 斜向切入阶底/阶顶
	pc.global_position = Vector2(1372, 308)
	var ok_up: bool = await _pc_walk_to(pc, Vector2(1372, 220), 220, 6.0)
	sup_logs.append("S1C_PC_SHRINE_STAIRS_UP: start=(1372,308) end=%s result=%s" % [str(pc.global_position.round()), "PASS" if ok_up else "FAIL"])
	var ok_dn: bool = await _pc_walk_to(pc, Vector2(1372, 308), 220, 6.0)
	sup_logs.append("S1D_PC_SHRINE_STAIRS_DOWN: start=(1372,220) end=%s result=%s" % [str(pc.global_position.round()), "PASS" if ok_dn else "FAIL"])

	pc.global_position = Vector2(1344, 308)
	var ok_db: bool = await _pc_walk_to(pc, Vector2(1372, 266), 180, 6.0)
	sup_logs.append("S1E_PC_SHRINE_STAIRS_DIAG_BOT: start=(1344,308) end=%s result=%s" % [str(pc.global_position.round()), "PASS" if ok_db else "FAIL"])
	pc.global_position = Vector2(1400, 224)
	var ok_dt: bool = await _pc_walk_to(pc, Vector2(1372, 266), 180, 6.0)
	sup_logs.append("S1F_PC_SHRINE_STAIRS_DIAG_TOP: start=(1400,224) end=%s result=%s" % [str(pc.global_position.round()), "PASS" if ok_dt else "FAIL"])

	# 1G~1I: 农田东篱开口上段挡人 + 下段挡人 + 开口双向进出
	pc.global_position = Vector2(382, 718)
	var eu_end: Vector2 = await _pc_push_dir(pc, Vector2.LEFT, 45)
	var ok_eu: bool = eu_end.x >= 356.0
	sup_logs.append("S1G_PC_FARM_EAST_FENCE_UPPER_BLOCK: start=(382,718) end=%s result=%s" % [str(eu_end.round()), "PASS" if ok_eu else "FAIL"])

	pc.global_position = Vector2(382, 826)
	var el_end: Vector2 = await _pc_push_dir(pc, Vector2.LEFT, 45)
	var ok_el: bool = el_end.x >= 356.0
	sup_logs.append("S1H_PC_FARM_EAST_FENCE_LOWER_BLOCK: start=(382,826) end=%s result=%s" % [str(el_end.round()), "PASS" if ok_el else "FAIL"])

	pc.global_position = Vector2(384, 768)
	var ok_gio: bool = await _pc_walk_path(pc, [Vector2(352, 768), Vector2(280, 768), Vector2(352, 768), Vector2(384, 768)], 6.0)
	sup_logs.append("S1I_PC_FARM_EAST_GATE_IN_OUT: start=(384,768) end=%s result=%s" % [str(pc.global_position.round()), "PASS" if ok_gio else "FAIL"])

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	var sf := FileAccess.open(ProjectSettings.globalize_path(SHOT_DIR + "/supplement_verify_results.txt"), FileAccess.WRITE)
	for l in sup_logs:
		print(l)
		sf.store_line(l)
	sf.close()

	# 2. 1:1 实际游戏时间连续试玩录像（真实 PlayerController + 真实 InputMap + 内存暂存帧，零 I/O 卡顿、零加速、零跳剪！）
	var out_dir: String = ""
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == "--video-dir":
			out_dir = args[i + 1]
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path(SHOT_DIR + "/tmp_rt_walk")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var named_route: Array = [
		["WP01_WestGate", Vector2(112, 550)],
		["WP02_CommercialStreet", Vector2(240, 550)],
		["WP03_MidStreet", Vector2(352, 544)],
		["WP04_ClinicRoad", Vector2(480, 536)],
		["WP05_PlazaWest", Vector2(608, 542)],
		["WP06_AncientTreePlaza", Vector2(704, 538)],
		["WP07_PlazaEast", Vector2(800, 532)],
		["WP08_BridgeBranch", Vector2(864, 540)],
		["WP09_WatermillTurn", Vector2(928, 566)],
		["WP10_WatermillLane", Vector2(920, 526)],
		["WP11_WatermillForecourt", Vector2(932, 496)],
		["WP12_WatermillBack", Vector2(920, 526)],
		["WP13_BridgeApproach", Vector2(928, 568)],
		["WP14_BridgeWestLanding", Vector2(984, 594)],
	]
	for idx_d in range(deck_pts.size()):
		var dp: Array = deck_pts[idx_d]
		named_route.append(["WP15_BridgeDeck_%d" % idx_d, BRIDGE_POS + Vector2(float(dp[0]), float(dp[1]))])
	named_route.append_array([
		["WP16_BridgeEastLanding", Vector2(1152, 594)],
		["WP17_EastBankJunction", Vector2(1248, 580)],
		["WP18_EastRoadNorth", Vector2(1248, 416)],
		["WP19_ShrineTrailBend", Vector2(1312, 336)],
		["WP20_ShrineStairsBot", Vector2(1372, 308)],
		["WP21_AncientShrineForecourt", Vector2(1372, 220)],
	])

	pc.global_position = Vector2(44, 548)
	await get_tree().process_frame
	await get_tree().physics_frame

	var captured_imgs: Array[Image] = []
	var rt_logs: Array[String] = []
	rt_logs.append("WALKTHROUGH_CONTROLLER: %s" % pc.get_script().resource_path)
	rt_logs.append("RAW_CAPTURE_FPS: 15.0 (1 frame per 4 physics ticks @ 60 Hz, 1:1 real-time)")
	rt_logs.append("START: t=0.00s tick=0 pos=%s" % str(pc.global_position.round()))

	var phys_ticks: int = 0
	var wp_idx: int = 0
	var max_total_ticks: int = 2400  # 40s 充裕上限，不加速
	while wp_idx < named_route.size() and phys_ticks < max_total_ticks:
		var wp_name: String = str(named_route[wp_idx][0])
		var wp_pos: Vector2 = named_route[wp_idx][1]
		var diff: Vector2 = wp_pos - pc.global_position
		if diff.length() <= 7.0:
			rt_logs.append("REACHED %s: t=%.2fs tick=%d pos=%s" % [wp_name, float(phys_ticks) / 60.0, phys_ticks, str(pc.global_position.round())])
			wp_idx += 1
			continue
		_press_dir_actions(diff.normalized())
		await get_tree().physics_frame
		phys_ticks += 1
		if phys_ticks % 4 == 0:
			captured_imgs.append(get_viewport().get_texture().get_image())

	_release_move_actions()
	var route_complete: bool = (wp_idx >= named_route.size())
	var elapsed_s: float = float(phys_ticks) / 60.0
	rt_logs.append("ROUTE_STATUS: %s (waypoints=%d/%d)" % ["PASS" if route_complete else "FAIL", wp_idx, named_route.size()])
	rt_logs.append("TOTAL_PHYSICS_TICKS: %d" % phys_ticks)
	rt_logs.append("IN_GAME_ELAPSED_SECONDS: %.2f" % elapsed_s)
	rt_logs.append("CAPTURED_FRAMES: %d (video_duration_at_15fps=%.2fs)" % [captured_imgs.size(), float(captured_imgs.size()) / 15.0])
	rt_logs.append("FINAL_POS: %s" % str(pc.global_position.round()))

	var rf := FileAccess.open(ProjectSettings.globalize_path(SHOT_DIR + "/walkthrough_realtime_log.txt"), FileAccess.WRITE)
	for l in rt_logs:
		print(l)
		rf.store_line(l)
	rf.close()

	# 录像结束后再落盘全部内存帧，确保录制过程零 I/O 卡顿
	for fi in range(captured_imgs.size()):
		captured_imgs[fi].save_png("%s/frame_%04d.png" % [out_dir, fi])
	print("RT_FRAMES_WRITTEN: ", captured_imgs.size())

	# 3. 同步更新北端溪水修复后的同视角 2x 截图与 1600x1024 整图
	pc.visible = false
	player.visible = true
	player.position = Vector2(1372, 224)
	_update_player_anim(Vector2.DOWN, false, 0.0)
	await _snap_view("02_zone_north_mountains_shrine_2x.png", Vector2(1280, 224), 2.0)

	player.position = DEFAULT_SPAWN
	_update_player_anim(Vector2.DOWN, false, 0.0)
	await _snap_full_1600x1024("01_full_map_1600x1024.png")

	get_tree().quit()
