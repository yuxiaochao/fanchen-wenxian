class_name QingshiRev3MapLayer
extends RefCounted
## 青石村 Rev3 正式接入地图构建模块（严格复用 3130878 已验收整村美术与碰撞，零美术返工）
## 负责：将 1600x1024 Rev3 地形/灵溪/分层石桥/双层山脉/八栋建筑/农田/群落植被构建进 WorldMapBuilder 的 ground_layer 与 ysort_layer，
## 并提供精确障碍检测与旧存档安全坐标迁移能力。

const MAP_SIZE := Vector2(1600.0, 1024.0)
const DEFAULT_SPAWN := Vector2(704.0, 520.0)
const BRIDGE_POS := Vector2(1072.0, 610.0)
const STAIRS_POS := Vector2(1372.0, 282.0)
const FARM_ORIGIN := Vector2(128.0, 672.0)

const B1_META: String = "res://assets/art_test/qingshi_batch1/batch1_meta.json"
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

var ground_root: Node2D
var ysort_root: Node2D
var solid_rects: Array[Rect2] = []
var water_polygon_pts: PackedVector2Array = PackedVector2Array()


func build_into(p_ground: Node2D, p_ysort: Node2D, smoke_pts: Array[Vector2], lantern_pts: Array[Vector2], spirit_pts: Array[Vector2]) -> void:
	ground_root = p_ground
	ysort_root = p_ysort
	ground_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ysort_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	solid_rects.clear()
	water_polygon_pts = PackedVector2Array()
	water_poly = null
	water_time = 0.0

	_load_all_metadata()
	_init_water_frames()
	_build_map_boundaries()
	_build_grass_base()
	_build_creek_and_bridge()
	_build_roads_and_plaza()
	_build_northern_mountains_and_shrine()
	_build_all_buildings(smoke_pts, lantern_pts)
	_build_plaza_and_village_props(lantern_pts, spirit_pts)
	_build_sw_farmland()
	_build_southern_and_eastern_flora()


func tick_water(delta: float) -> void:
	if water_poly == null or not is_instance_valid(water_poly) or water_frame_texs.size() != 4:
		return
	water_time += delta
	water_poly.texture = water_frame_texs[int(floor(water_time * 4.0)) % 4]


func is_position_blocked(pos: Vector2, radius: float = 9.5) -> bool:
	if pos.x < radius + 8.0 or pos.x > MAP_SIZE.x - radius - 8.0 or pos.y < radius + 8.0 or pos.y > MAP_SIZE.y - radius - 8.0:
		return true
	for r in solid_rects:
		var expanded: Rect2 = r.grow(radius)
		if expanded.has_point(pos):
			return true
	# 检查是否落入灵溪水面（桥面走廊 y=[560, 600], x=[992, 1152] 除外）
	if water_polygon_pts.size() >= 3:
		var on_bridge_corridor: bool = (pos.x >= 992.0 and pos.x <= 1152.0 and pos.y >= 554.0 and pos.y <= 602.0)
		if not on_bridge_corridor:
			if Geometry2D.is_point_in_polygon(pos, water_polygon_pts):
				return true
			for ang_i in range(8):
				var a: float = TAU * float(ang_i) / 8.0
				if Geometry2D.is_point_in_polygon(pos + Vector2(cos(a), sin(a)) * radius, water_polygon_pts):
					return true
	return false


func find_nearest_safe_position(pos: Vector2, radius: float = 9.5) -> Vector2:
	if not is_position_blocked(pos, radius):
		return pos
	for dist in [18.0, 32.0, 48.0, 68.0, 96.0, 128.0, 168.0]:
		for i in range(16):
			var a: float = TAU * float(i) / 16.0
			var cand: Vector2 = pos + Vector2(cos(a), sin(a)) * dist
			if not is_position_blocked(cand, radius):
				return cand.round()
	return DEFAULT_SPAWN


static func get_rev3_entity_layout() -> Dictionary:
	return {
		"portals": [
			{"pos": [36, 546], "target_map": "linchuan_city", "target_pos": [930, 340], "label": "西行：往【临川城】"},
			{"pos": [1560, 576], "target_map": "luoxia_forest", "target_pos": [90, 340], "label": "东行：入【落霞森林】"},
		],
		"gather_nodes": [
			{"id": "qs_herb_1", "item_id": "zhixue_herb", "sprite": "mortal_herb_node", "pos": [280, 748], "respawn_days": 2},
			{"id": "qs_herb_2", "item_id": "zhixue_herb", "sprite": "mortal_herb_node", "pos": [280, 812], "respawn_days": 2},
			{"id": "qs_herb_3", "item_id": "qingxin_grass", "sprite": "mortal_herb_node", "pos": [748, 856], "respawn_days": 2},
			{"id": "qs_herb_4", "item_id": "ninglu_herb", "sprite": "spirit_herb_node", "pos": [1380, 880], "respawn_days": 4},
		],
		"chests": [
			{"id": "chest_qs_shrine", "pos": [1414, 224], "items": [{"item_id": "stone_chipped", "count": 6}, {"item_id": "qingxin_grass", "count": 2}]},
		],
		"npcs": {
			"elder_chen": {"spawn_pos": [848, 356], "work_pos": [732, 504], "patrol_pos": [812, 514]},
			"villager_ahu": {"spawn_pos": [1344, 550], "work_pos": [1280, 668], "patrol_pos": [1380, 862]},
			"taoist_xuanchen": {"spawn_pos": [1334, 226], "work_pos": [1336, 228], "patrol_pos": [1396, 224]},
		},
		"interactive_props": [
			{"type": "village_well", "pos": Vector2(820, 496), "prompt": "按 E 掬饮青石古井山泉（气血 +20）"},
			{"type": "village_stele", "pos": Vector2(772, 472), "prompt": "按 E 查阅青石村碑铭文"},
			{"type": "meditation_mat", "pos": Vector2(1372, 224), "label": "古祠聚灵蒲团", "qi_bonus": 0.45},
		],
		"return_portal_remap": [
			{"old_pos": Vector2(110, 340), "rev3_pos": Vector2(68, 546)},   # 临川城返回青石村西口
			{"old_pos": Vector2(910, 340), "rev3_pos": Vector2(1520, 576)}, # 落霞森林返回青石村东口
		],
	}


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
	tuft_texs.clear()
	for i in range(1, 5):
		tuft_texs.append(load(TUFT_DIR + "micro_grass_tuft_%02d.png" % i))


func _init_water_frames() -> void:
	water_frame_texs.clear()
	var src_img: Image = (load(WATER_ANIM_TEX) as Texture2D).get_image()
	for i in range(4):
		var sub := Image.create(32, 32, false, src_img.get_format())
		sub.blit_rect(src_img, Rect2i(i * 32, 0, 32, 32), Vector2i.ZERO)
		water_frame_texs.append(ImageTexture.create_from_image(sub))


func _build_map_boundaries() -> void:
	var body := StaticBody2D.new()
	body.name = "Rev3MapBoundaries"
	body.collision_layer = 1
	body.collision_mask = 0
	ground_root.add_child(body)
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
			ground_root.add_child(s)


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


func _put_bank(id: String, pos: Vector2) -> void:
	var it: Dictionary = mb[id]
	var s := Sprite2D.new()
	s.texture = load(str(it["res_path"]))
	s.centered = false
	var anc: Array = it["anchor_px"]
	s.offset = Vector2(-float(anc[0]), -float(anc[1]))
	s.position = pos.round()
	s.z_index = -12
	ground_root.add_child(s)


func _add_segment_chain(origin: Vector2, pts: Array[Vector2], skip_y_min: float = -99999.0, skip_y_max: float = -99999.0) -> void:
	var body := StaticBody2D.new()
	body.position = origin
	body.collision_layer = 1
	body.collision_mask = 0
	ground_root.add_child(body)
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

	var outer_pts := PackedVector2Array()
	for p in west_pts:
		outer_pts.append(p)
	for i in range(east_pts.size() - 1, -1, -1):
		outer_pts.append(east_pts[i])
	water_polygon_pts = outer_pts
	water_poly = Polygon2D.new()
	water_poly.polygon = outer_pts
	water_poly.texture = water_frame_texs[0]
	water_poly.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	water_poly.z_index = -20
	ground_root.add_child(water_poly)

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
		ground_root.add_child(sp)
	var cp := Polygon2D.new()
	cp.polygon = core_pts
	cp.color = Color(0.04, 0.18, 0.24, 0.15)
	cp.z_index = -19
	ground_root.add_child(cp)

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
		ground_root.add_child(wfs)

	_add_segment_chain(Vector2.ZERO, west_pts, 564.0, 598.0)
	_add_segment_chain(Vector2.ZERO, east_pts, 564.0, 598.0)

	var bl: Dictionary = mb_root["bridge_layers"]
	var b_anc: Array = bl["anchor_px"]
	var back_s := Sprite2D.new()
	back_s.name = "BridgeBackAndDeck"
	back_s.texture = load(str(bl["back_and_deck_res"]))
	back_s.centered = false
	back_s.offset = Vector2(-float(b_anc[0]), -float(b_anc[1]))
	back_s.position = BRIDGE_POS
	back_s.z_index = -6
	ground_root.add_child(back_s)

	var front_s := Sprite2D.new()
	front_s.name = "BridgeFrontRailing"
	front_s.texture = load(str(bl["front_railing_res"]))
	front_s.centered = false
	front_s.offset = Vector2(-float(b_anc[0]), -float(b_anc[1]) + 8.0)
	front_s.position = BRIDGE_POS + Vector2(0, -8)
	ysort_root.add_child(front_s)

	var deck_pts: Array = bl["walkable_deck_centerline_local"]
	var rail_n: Array[Vector2] = []
	var rail_s: Array[Vector2] = []
	for dp in deck_pts:
		var v := Vector2(float(dp[0]), float(dp[1]))
		rail_n.append(v + Vector2(0, -13))
		rail_s.append(v + Vector2(0, 13))
	_add_segment_chain(BRIDGE_POS, rail_n)
	_add_segment_chain(BRIDGE_POS, rail_s)

	_put_bank("prop_13", Vector2(1078, 742))
	_put_bank("prop_12", Vector2(1046, 764))
	_put_bank("prop_13", Vector2(1092, 868))
	_put_bank("prop_12", Vector2(1134, 244))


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
	ground_root.add_child(poly)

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
					ground_root.add_child(ts)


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
	ground_root.add_child(poly)


func _build_roads_and_plaza() -> void:
	_make_road_strip([Vector2(448, 538), Vector2(448, 672), Vector2(416, 744), Vector2(384, 768), Vector2(342, 768)], 21.0, tex_dirt, -17, 3.1)
	_make_road_strip([Vector2(416, 744), Vector2(488, 773), Vector2(560, 773), Vector2(602, 752), Vector2(602, 720)], 23.0, tex_dirt, -17, 4.2)
	_make_road_strip([Vector2(752, 548), Vector2(752, 664), Vector2(704, 784), Vector2(748, 856), Vector2(864, 904), Vector2(936, 876)], 20.0, tex_dirt, -17, 5.3)
	_make_organic_blob([Vector2(708, 836), Vector2(772, 828), Vector2(796, 868), Vector2(754, 896), Vector2(704, 876)], tex_dirt, -17, 5.8)
	_make_organic_blob([Vector2(906, 846), Vector2(968, 844), Vector2(976, 888), Vector2(944, 912), Vector2(900, 890)], tex_stone, -16, 5.9)
	_make_road_strip([Vector2(1248, 580), Vector2(1280, 704), Vector2(1404, 792), Vector2(1380, 880)], 19.0, tex_dirt, -17, 6.4)
	_make_organic_blob([Vector2(1340, 856), Vector2(1414, 852), Vector2(1426, 898), Vector2(1382, 922), Vector2(1336, 898)], tex_dirt, -17, 6.8)
	_make_road_strip([Vector2(352, 540), Vector2(342, 430), Vector2(304, 356), Vector2(254, 326)], 18.0, tex_dirt, -17, 7.1)
	_make_organic_blob([Vector2(198, 306), Vector2(304, 306), Vector2(308, 344), Vector2(204, 346)], tex_dirt, -17, 7.2)
	_make_road_strip([Vector2(928, 568), Vector2(920, 526), Vector2(932, 496)], 22.0, tex_dirt, -17, 7.3)
	_make_organic_blob([Vector2(884, 484), Vector2(986, 484), Vector2(990, 524), Vector2(886, 524)], tex_dirt, -17, 7.4)
	_make_organic_blob([Vector2(552, 718), Vector2(674, 718), Vector2(678, 754), Vector2(556, 756)], tex_dirt, -17, 7.5)

	_make_organic_blob([
		Vector2(572, 466), Vector2(632, 396), Vector2(746, 392), Vector2(856, 422),
		Vector2(886, 502), Vector2(852, 578), Vector2(738, 594), Vector2(604, 580)
	], tex_stone, -15, 1.1)
	_make_organic_blob([Vector2(182, 494), Vector2(320, 494), Vector2(326, 548), Vector2(186, 548)], tex_stone, -15, 1.2)
	_make_road_strip([Vector2(486, 536), Vector2(494, 444), Vector2(500, 368)], 22.0, tex_stone, -15, 1.3)
	_make_organic_blob([Vector2(436, 354), Vector2(562, 354), Vector2(564, 392), Vector2(438, 392)], tex_stone, -15, 1.4)
	_make_road_strip([Vector2(834, 434), Vector2(844, 386), Vector2(848, 344)], 22.0, tex_stone, -15, 1.5)
	_make_organic_blob([Vector2(768, 326), Vector2(928, 326), Vector2(932, 366), Vector2(772, 366)], tex_stone, -15, 1.6)
	_make_organic_blob([Vector2(1284, 526), Vector2(1408, 526), Vector2(1412, 572), Vector2(1288, 572)], tex_stone, -15, 1.7)
	_make_organic_blob([Vector2(1284, 196), Vector2(1460, 196), Vector2(1466, 242), Vector2(1282, 242)], tex_stone, -15, 1.8)

	_make_road_strip([Vector2(0, 544), Vector2(112, 552), Vector2(240, 552), Vector2(352, 544), Vector2(480, 536), Vector2(608, 544), Vector2(704, 544)], 36.0, tex_stone, -15, 2.1)
	_make_road_strip([Vector2(704, 544), Vector2(800, 532), Vector2(864, 540), Vector2(928, 568), Vector2(984, 594), Vector2(1012, 594)], 33.0, tex_stone, -15, 2.2)
	_make_road_strip([Vector2(1134, 594), Vector2(1152, 594), Vector2(1248, 580), Vector2(1408, 570), Vector2(1600, 576)], 33.0, tex_stone, -15, 2.3)
	_make_road_strip([Vector2(1248, 578), Vector2(1254, 464), Vector2(1292, 376), Vector2(1344, 326), Vector2(1372, 294)], 24.0, tex_stone, -14, 2.4)


func _put_ridge(id: String, pos: Vector2, collide: bool = true, z_ord: int = -10, col_override: Rect2 = Rect2(), crop_left_px: int = 0) -> void:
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
	if crop_left_px > 0:
		var sz: Array = it["size"]
		s.region_enabled = true
		s.region_rect = Rect2(crop_left_px, 0, int(sz[0]) - crop_left_px, int(sz[1]))
		s.offset = Vector2(float(off[0]) + float(crop_left_px), float(off[1]))
	else:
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
		solid_rects.append(Rect2(root.position + r.position, r.size))
	root.z_index = z_ord
	ground_root.add_child(root)


func _build_northern_mountains_and_shrine() -> void:
	_put_ridge("ridge_cap_left", Vector2(136, 114), true, -24)
	_put_ridge("ridge_peak_undulating", Vector2(414, 108), true, -23)
	_put_ridge("ridge_valley_concave", Vector2(692, 118), true, -24)
	_put_ridge("ridge_peak_undulating", Vector2(968, 108), true, -23)
	_put_ridge("ridge_valley_concave", Vector2(1158, 116), true, -24)
	_put_ridge("ridge_cap_right", Vector2(1468, 112), true, -24)

	_put_ridge("ridge_slope_down_right", Vector2(118, 206), true, -18)
	_put_ridge("ridge_low_straight", Vector2(404, 194), true, -18)
	_put_ridge("ridge_valley_concave", Vector2(674, 202), true, -18)
	_put_ridge("ridge_cap_right", Vector2(928, 200), true, -18)
	_put_ridge("ridge_foot_rubble_skirt", Vector2(214, 218), false, -16)
	_put_ridge("ridge_foot_rubble_skirt", Vector2(560, 212), false, -16)
	_put_ridge("ridge_foot_rubble_skirt", Vector2(896, 214), false, -16)

	_put_ridge("ridge_slope_up_right", Vector2(1224, 286), true, -16, Rect2(-36, -64, 138, 62), 122)
	_put_ridge("ridge_slope_down_right", Vector2(1556, 286), true, -16, Rect2(-138, -64, 260, 62))
	_put_ridge("ridge_foot_rubble_skirt", Vector2(1264, 294), false, -15)
	_put_ridge("ridge_foot_rubble_skirt", Vector2(1524, 294), false, -15)

	var st: Dictionary = b4["mountain_stairs"]
	var ss := Sprite2D.new()
	ss.name = "AncientShrineStairs"
	ss.texture = load(str(st["res_path"]))
	ss.centered = false
	var soff: Array = st["sprite_offset_uncentered"]
	ss.offset = Vector2(float(soff[0]), float(soff[1]))
	ss.position = STAIRS_POS
	ss.z_index = -13
	ground_root.add_child(ss)

	for p in [Vector2(56, 108), Vector2(228, 92), Vector2(416, 86), Vector2(582, 98), Vector2(834, 96), Vector2(1012, 86), Vector2(1288, 94), Vector2(1518, 96)]:
		_put_b4_prop("pine_tree", p, false)
	for p in [Vector2(154, 104), Vector2(746, 102), Vector2(1468, 104)]:
		_put_b4_prop("peach_tree", p, false)


func _build_all_buildings(smoke_pts: Array[Vector2], lantern_pts: Array[Vector2]) -> void:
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
		ysort_root.add_child(bp)
		bp.rebuild_visuals()
		solid_rects.append(Rect2(bp.position + bp.collision_rect.position, bp.collision_rect.size))
		if spec["id"] in ["PlayerHouse", "Blacksmith", "ElderHouse"]:
			smoke_pts.append(bp.position + Vector2(20, -110))
		lantern_pts.append(bp.position + Vector2(0, -40))


func _put_b4_prop(id: String, pos: Vector2, collide: bool = true, col_override: Vector2 = Vector2.ZERO) -> void:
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
			solid_rects.append(Rect2(root.position + r.position, r.size))
	ysort_root.add_child(root)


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
		solid_rects.append(Rect2(root.position + Vector2(-col_sz.x * 0.5, -col_sz.y), col_sz))
	ysort_root.add_child(root)


func _build_plaza_and_village_props(lantern_pts: Array[Vector2], spirit_pts: Array[Vector2]) -> void:
	_put_b4_prop("ancient_tree", Vector2(688, 434), true, Vector2(44, 18))
	spirit_pts.append(Vector2(688, 420))
	_put_b4_prop("village_stele", Vector2(772, 464), true, Vector2(14, 7))
	_put_b4_prop("village_well", Vector2(820, 488), true, Vector2(26, 10))
	_put_b4_prop("herb_stall", Vector2(582, 474), true, Vector2(36, 10))
	_put_b4_prop("stone_table", Vector2(804, 588), true, Vector2(32, 10))
	_put_b55_prop("court_wood_bench", Vector2(618, 584), true, Vector2(22, 7))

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
		solid_rects.append(Rect2(gate_body.position + Vector2(px - 6, -9), Vector2(12, 10)))
	ysort_root.add_child(gate_body)

	_put_b4_prop("stone_wall", Vector2(52, 492), true, Vector2(32, 8))
	_put_b4_prop("stone_wall", Vector2(52, 608), true, Vector2(32, 8))
	for lp in [Vector2(148, 502), Vector2(404, 500), Vector2(968, 552), Vector2(1176, 552), Vector2(1312, 276), Vector2(1432, 276), Vector2(964, 852)]:
		_put_b4_prop("stone_lantern", lp, true, Vector2(10, 6))
		lantern_pts.append(lp + Vector2(0, -36))
	_put_b4_prop("firewood", Vector2(350, 308), true, Vector2(20, 8))
	_put_b4_prop("ceramic_jars", Vector2(138, 316), true, Vector2(20, 8))
	_put_b4_prop("firewood", Vector2(516, 728), true, Vector2(20, 8))
	_put_b4_prop("ceramic_jars", Vector2(478, 726), true, Vector2(20, 8))
	_put_b4_prop("firewood", Vector2(1456, 530), true, Vector2(20, 8))
	_put_b4_prop("ceramic_jars", Vector2(1272, 526), true, Vector2(20, 8))
	_put_b55_prop("court_planter_pink", Vector2(360, 496), true, Vector2(24, 8))
	_put_b55_prop("court_planter_yellow", Vector2(736, 336), true, Vector2(24, 8))
	_put_b55_prop("court_water_basin", Vector2(598, 368), true, Vector2(16, 6))
	_put_b55_prop("court_wood_bench", Vector2(924, 856), true, Vector2(22, 7))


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
	ysort_root.add_child(body)
	solid_rects.append(Rect2(body.position + Vector2(float(cr[0]), float(cr[1])), rs.size))


func _build_sw_farmland() -> void:
	var fo: Vector2 = FARM_ORIGIN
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
			ground_root.add_child(s)

	var w: float = 224.0
	var h: float = 192.0
	_put_fence(fa1, "fence_h_long_a", fo + Vector2(32, 0))
	_put_fence(fa1, "fence_h_long_a", fo + Vector2(96, 0))
	_put_fence(fa1, "fence_h_long_a", fo + Vector2(160, 0))
	_put_fence(fa1, "fence_u_short", fo + Vector2(209, 0))
	for i in range(5):
		_put_fence(fa2, "fence_v_3post", fo + Vector2(-2, 38 + i * 38))
	_put_fence(fa2, "fence_v_3post", fo + Vector2(w + 2, 36))
	_put_fence(fa2, "fence_v_3post", fo + Vector2(w + 2, 74))
	_put_fence(fa2, "fence_v_3post", fo + Vector2(w + 2, 158))
	_put_fence(fa2, "fence_v_3post", fo + Vector2(w + 2, 190))
	_put_fence(fa2, "corner_sw_a", fo + Vector2(8, h + 2))
	_put_fence(fa2, "corner_se_a", fo + Vector2(w - 8, h + 2))
	_put_fence(fa1, "fence_h_long_a", fo + Vector2(60, h + 2))
	_put_fence(fa1, "fence_h_long_a", fo + Vector2(124, h + 2))
	_put_fence(fa1, "fence_u_short", fo + Vector2(174, h + 2))
	_put_b4_prop("scarecrow", fo + Vector2(108, 96), true, Vector2(14, 6))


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
			solid_rects.append(Rect2(root.position + Vector2(-cw * 0.5, -ch), Vector2(cw, ch)))
	if str(it["kind"]) == "grass":
		root.z_index = -5
		ground_root.add_child(root)
	else:
		ysort_root.add_child(root)


func _build_southern_and_eastern_flora() -> void:
	_put_flora("persimmon", Vector2(74, 668))
	_put_flora("persimmon", Vector2(58, 768), true)
	_put_flora("persimmon", Vector2(96, 916))
	_put_flora("sapling", Vector2(182, 922))
	_put_flora("persimmon", Vector2(276, 932), true)
	_put_flora("tea_shrub", Vector2(78, 842))
	_put_flora("daisies", Vector2(160, 892))
	_put_flora("daisies", Vector2(368, 730))
	_put_flora("daisies", Vector2(374, 804))

	_put_flora("camphor", Vector2(52, 990))
	_put_flora("oak", Vector2(168, 1004))
	_put_flora("elm", Vector2(356, 964))
	_put_flora("camphor", Vector2(452, 988), true)
	_put_flora("hedge", Vector2(246, 976))
	_put_flora("oak", Vector2(552, 918))
	_put_flora("camphor", Vector2(632, 972))
	_put_flora("elm", Vector2(512, 858))
	_put_flora("sapling", Vector2(458, 868))
	_put_flora("tea_shrub", Vector2(584, 848))
	_put_flora("moss_log", Vector2(648, 838))
	_put_flora("oak", Vector2(796, 996), true)
	_put_flora("camphor", Vector2(912, 996))
	_put_flora("elm", Vector2(838, 696))
	_put_flora("sapling", Vector2(898, 738))
	_put_flora("camphor", Vector2(854, 796), true)
	_put_flora("tea_shrub", Vector2(806, 766))
	_put_flora("hedge", Vector2(782, 932))
	_put_flora("fern_rocks", Vector2(972, 742))
	_put_flora("bamboo", Vector2(948, 702))
	_put_flora("fern_rocks", Vector2(1002, 944))
	_put_flora("seed_grass", Vector2(736, 874))
	_put_flora("daisies", Vector2(768, 842))
	_put_flora("seed_grass", Vector2(842, 880))
	_put_flora("daisies", Vector2(920, 892))
	_put_flora("seed_grass", Vector2(692, 748))
	_put_flora("daisies", Vector2(642, 788))

	_put_b4_prop("willow_tree", Vector2(1214, 428), true, Vector2(22, 12))
	_put_b4_prop("willow_tree", Vector2(1194, 732), true, Vector2(22, 12))
	_put_flora("bamboo", Vector2(1214, 756))
	_put_flora("bamboo", Vector2(1254, 804), true)
	_put_flora("bamboo", Vector2(1196, 864))
	_put_flora("fern_rocks", Vector2(1184, 792))
	_put_flora("moss_log", Vector2(1234, 922))
	_put_flora("bamboo", Vector2(1468, 686))
	_put_flora("bamboo", Vector2(1514, 734), true)
	_put_flora("bamboo", Vector2(1488, 822))
	_put_flora("elm", Vector2(1538, 888))
	_put_flora("camphor", Vector2(1462, 968))
	_put_flora("oak", Vector2(1292, 984), true)
	_put_flora("sapling", Vector2(1426, 734))
	_put_flora("tea_shrub", Vector2(1300, 796))
	_put_flora("moss_log", Vector2(1344, 838))
	_put_flora("daisies", Vector2(1372, 902))
	_put_flora("seed_grass", Vector2(1408, 872))
	_put_flora("seed_grass", Vector2(1272, 654))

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
