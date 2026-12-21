class_name WorldMapBuilder
extends Node2D
## 青云凡域七大无缝连通像素地图构建器（自然弯曲道路/溪流自动边缘过渡、青石村精雕景观、景物Y排序遮挡与动态环境光影）

static var default_qingshi_version: String = "rev3"

var current_map_id: String = ""
var map_size: Vector2 = Vector2(1280, 800)
var qingshi_map_version: String = "rev3"
var last_migration_info: Dictionary = {}
var _rev3_layer: QingshiRev3MapLayer = null

var ground_layer: Node2D
var water_anim_layer: Node2D
var ysort_layer: Node2D
var ambient_effects: AmbientEffectsLayer
var ambient_modulate: CanvasModulate

var _inner_barrier_node: StaticBody2D = null
var _trap_entries: Array = []
var _trap_clock: float = 0.0
var _water_sprites: Array[Sprite2D] = []
var _water_anim_clock: float = 0.0

var _textures: Dictionary = {}


func _ready() -> void:
	add_to_group("world_map_builder")
	qingshi_map_version = default_qingshi_version
	for arg in OS.get_cmdline_user_args():
		if arg == "--qingshi-version=rev2":
			qingshi_map_version = "rev2"
			default_qingshi_version = "rev2"
		elif arg == "--qingshi-version=rev3":
			qingshi_map_version = "rev3"
			default_qingshi_version = "rev3"

	ground_layer = Node2D.new()
	ground_layer.name = "GroundLayer"
	add_child(ground_layer)

	water_anim_layer = Node2D.new()
	water_anim_layer.name = "WaterAnimLayer"
	add_child(water_anim_layer)

	ysort_layer = Node2D.new()
	ysort_layer.name = "YSortLayer"
	ysort_layer.y_sort_enabled = true
	add_child(ysort_layer)

	ambient_effects = AmbientEffectsLayer.new()
	ambient_effects.name = "AmbientEffects"
	ambient_effects.z_index = 25
	add_child(ambient_effects)

	ambient_modulate = CanvasModulate.new()
	add_child(ambient_modulate)

	EventBus.time_updated.connect(_on_time_updated)


func _get_tex(path: String) -> Texture2D:
	if not _textures.has(path):
		if ResourceLoader.exists(path):
			_textures[path] = load(path)
		else:
			_textures[path] = null
	return _textures[path]


func set_qingshi_map_version(ver: String) -> void:
	qingshi_map_version = "rev2" if ver == "rev2" else "rev3"
	default_qingshi_version = qingshi_map_version


func load_map(map_id: String, player: PlayerController, spawn_pos: Vector2) -> void:
	var cfg := DataManager.get_map(map_id)
	if cfg.is_empty():
		push_error("未知地图 ID: " + map_id)
		return

	var prev_map_id: String = current_map_id
	var from_save: bool = GameState.pending_save_load
	GameState.pending_save_load = false

	current_map_id = map_id
	GameState.current_map_id = map_id
	var use_rev3: bool = (map_id == "qingshi_village" and qingshi_map_version == "rev3")
	var sz: Array = cfg.get("size", [1280, 800])
	map_size = QingshiRev3MapLayer.MAP_SIZE if use_rev3 else Vector2(float(sz[0]), float(sz[1]))

	if player.get_parent() == ysort_layer:
		ysort_layer.remove_child(player)
	for ch in ground_layer.get_children():
		ch.queue_free()
	for ch in water_anim_layer.get_children():
		ch.queue_free()
	for ch in ysort_layer.get_children():
		ch.queue_free()

	_inner_barrier_node = null
	_rev3_layer = null
	_trap_entries.clear()
	_water_sprites.clear()
	_trap_clock = 0.0
	last_migration_info = {}

	var smoke_pts: Array[Vector2] = []
	var lantern_pts: Array[Vector2] = []
	var spirit_pts: Array[Vector2] = []
	var final_spawn: Vector2 = spawn_pos

	if use_rev3:
		_rev3_layer = QingshiRev3MapLayer.new()
		_rev3_layer.build_into(ground_layer, ysort_layer, smoke_pts, lantern_pts, spirit_pts)
		var rev3_ent: Dictionary = QingshiRev3MapLayer.get_rev3_entity_layout()
		var rev3_cfg: Dictionary = cfg.duplicate(true)
		rev3_cfg["portals"] = rev3_ent["portals"]
		rev3_cfg["gather_nodes"] = rev3_ent["gather_nodes"]
		rev3_cfg["chests"] = rev3_ent["chests"]
		_build_portals(rev3_cfg, spirit_pts)
		_build_gather_nodes(rev3_cfg)
		_build_chests(rev3_cfg)
		_build_rev3_interactive_props(rev3_ent["interactive_props"], spirit_pts)
		_build_npcs(map_id, rev3_ent["npcs"])
		final_spawn = _resolve_rev3_spawn(spawn_pos, from_save, prev_map_id, rev3_ent["return_portal_remap"])
	else:
		_build_organic_terrain_and_borders(cfg)
		_build_scenery_trees(cfg)
		_build_buildings(cfg, smoke_pts, lantern_pts, spirit_pts)
		_build_portals(cfg, spirit_pts)
		_build_gather_nodes(cfg)
		_build_chests(cfg)
		_build_npcs(map_id)
		_build_enemies(cfg)
		if map_id == "qingshi_village":
			final_spawn = _resolve_rev2_spawn(spawn_pos, from_save, cfg)

	if map_id == "ancient_cave":
		_build_ancient_cave_mechanisms(cfg, spirit_pts)

	ambient_effects.configure(map_size, smoke_pts, lantern_pts, spirit_pts, map_id == "ancient_cave")

	ysort_layer.add_child(player)
	player.global_position = final_spawn
	GameState.player_pos = final_spawn
	player.set_camera_limits(map_size)

	_update_ambient_lighting()
	AudioManager.play_bgm(str(cfg.get("bgm", "peaceful")))
	QuestSystem.notify_map_visited(map_id)
	EventBus.map_loaded.emit(map_id)

	# 普通地点与灵气已在小地图顶部更新；底部只保留真正需要注意的入区警示。
	if bool(cfg.get("high_risk_warning", false)):
		var qi_val := float(cfg.get("ambient_qi", 0.5))
		EventBus.push_notify("【高危区域警示】踏入【%s】（天地灵气浓度 %.2f）" % [cfg.get("name", map_id), qi_val], "warn")


func _process(delta: float) -> void:
	if _rev3_layer != null:
		_rev3_layer.tick_water(delta)
	# 流动溪水水波帧动画
	if not _water_sprites.is_empty():
		_water_anim_clock += delta * 3.5
		var wf := int(_water_anim_clock) % 4
		for ws in _water_sprites:
			if is_instance_valid(ws):
				ws.frame = wf

	if _trap_entries.is_empty():
		return
	_trap_clock += delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	for tr in _trap_entries:
		var period := float(tr["period"])
		var phase := float(tr["phase"])
		var cycle := fmod(_trap_clock + phase, period)
		var is_active := cycle > (period * 0.58)
		var spr: Sprite2D = tr["sprite"]
		spr.frame = 1 if is_active else 0
		tr["hit_cd"] = maxf(0.0, float(tr["hit_cd"]) - delta)

		if is_active and float(tr["hit_cd"]) <= 0.0:
			var tpos: Vector2 = tr["pos"]
			var dmg := int(tr["damage"])
			var triggered := false
			if player != null and player.global_position.distance_to(tpos) < 20.0:
				CombatSystem.apply_damage_to_player({"atk": dmg, "major_order": 1, "layer": 4}, 1.0, "古修洞府地火机关")
				triggered = true
			for en in get_tree().get_nodes_in_group("enemies"):
				if en is EnemyActor and en.global_position.distance_to(tpos) < 24.0:
					en.take_trap_damage(dmg * 2)
					triggered = true
			if triggered:
				tr["hit_cd"] = 0.85


func _on_time_updated(_t: Dictionary) -> void:
	_update_ambient_lighting()


func _update_ambient_lighting() -> void:
	if current_map_id == "ancient_cave":
		ambient_modulate.color = Color(0.76, 0.84, 0.92, 1.0)
	else:
		ambient_modulate.color = TimeManager.get_ambient_light_color()


# =====================================================================
# 有机地形自动过渡合成：弯曲道路、蜿蜒溪流、鹅卵石岸边与药圃农田（彻底消除方块拼缝！）
# =====================================================================
func _build_organic_terrain_and_borders(cfg: Dictionary) -> void:
	var theme_key: String = cfg.get("theme", "grass")
	var strip_map := {
		"grass": "res://assets/tilesets/grass_tiles.png",
		"forest": "res://assets/tilesets/forest_floor.png",
		"mountain": "res://assets/tilesets/mountain_floor.png",
		"cave": "res://assets/tilesets/cave_floor.png",
		"market": "res://assets/tilesets/market_pavement.png"
	}
	var base_tex := _get_tex(strip_map.get(theme_key, strip_map["grass"]))
	var path_tex := _get_tex("res://assets/tilesets/terrain_path_dirt.png")
	var farm_tex := _get_tex("res://assets/tilesets/terrain_farmland.png")
	var water_tex := _get_tex("res://assets/tilesets/water_tile.png")
	var bridge_tex := _get_tex("res://assets/environments/stone_bridge.png")
	var wall_tex := _get_tex("res://assets/tilesets/cave_wall.png" if theme_key == "cave" else "res://assets/tilesets/cliff_wall.png")

	var w_i := int(map_size.x)
	var h_i := int(map_size.y)
	var cols := w_i / 32
	var rows := h_i / 32

	# 1) 绘制低饱和基础地表底图（单张合成 Image 消除道路/岸边方块接缝）
	var base_img := base_tex.get_image() if base_tex != null else null
	var path_img := path_tex.get_image() if path_tex != null else null
	var farm_img := farm_tex.get_image() if farm_tex != null else null

	if base_img != null and path_img != null and theme_key in ["grass", "forest", "mountain"]:
		# 以 2px 粒度合成地形过渡纹理（速度快、保留 2px 高精度像素羽化边缘！）
		var scale_div := 2
		var gw := w_i / scale_div
		var gh := h_i / scale_div
		var canvas := Image.create(gw, gh, false, Image.FORMAT_RGBA8)

		for py in range(gh):
			var wy := float(py * scale_div)
			for px_i in range(gw):
				var wx := float(px_i * scale_div)
				var tx := (px_i * scale_div) % 32
				var ty := (py * scale_div) % 32
				var tile_v := ((px_i * scale_div / 32) * 7 + (py * scale_div / 32) * 13) % 4
				var col := base_img.get_pixel(tile_v * 32 + tx, ty)

				# 农田药圃区（仅青石村西南角）
				if current_map_id == "qingshi_village" and farm_img != null:
					if wx >= 120.0 and wx <= 315.0 and wy >= 525.0 and wy <= 665.0:
						var edge_d := minf(minf(wx - 120.0, 315.0 - wx), minf(wy - 525.0, 665.0 - wy))
						var fcol := farm_img.get_pixel(((px_i / 16) % 2) * 32 + tx, ty)
						if edge_d > 8.0 or ((px_i * 11 + py * 7) % 5) < int(edge_d * 0.6):
							col = fcol

				# 弯曲乡间土路自动过渡计算
				var road_dist := _get_road_distance(wx, wy, theme_key)
				var jitter := sin(wx * 0.08) * 3.5 + cos(wy * 0.09) * 3.5
				var eff_rd := road_dist + jitter
				if eff_rd < 24.0:
					var pcol := path_img.get_pixel(tile_v * 32 + tx, ty)
					if eff_rd < 16.0:
						col = pcol
					else:
						# 边缘有机像素抖动与微草过渡（无方块硬边！）
						var blend_t := clampf((eff_rd - 16.0) / 8.0, 0.0, 1.0)
						var dither := float((px_i * 17 + py * 31) % 10) / 10.0
						col = pcol.lerp(col, blend_t * 0.65) if dither > blend_t * 0.5 else col.lerp(pcol, 0.35)

				# 蜿蜒溪流潮湿岸泥与青石护岸过渡
				if current_map_id in ["qingshi_village", "luoxia_forest"]:
					var sx := _get_creek_center_x(wy)
					var cd := absf(wx - sx) + sin(wy * 0.07) * 3.0
					if cd < 34.0 and cd >= 21.0:
						var bank_col := Color(0.42, 0.40, 0.34, 1.0)
						var bt := clampf((34.0 - cd) / 13.0, 0.0, 1.0)
						col = col.lerp(bank_col, bt * 0.72)

				canvas.set_pixel(px_i, py, col)

		var ground_spr := Sprite2D.new()
		ground_spr.texture = ImageTexture.create_from_image(canvas)
		ground_spr.centered = false
		ground_spr.scale = Vector2(scale_div, scale_div)
		ground_layer.add_child(ground_spr)
	else:
		# 城镇广场与古修洞府：整齐大气的青玉石板/玄色古砖
		for gy in range(rows):
			for gx in range(cols):
				var spr := Sprite2D.new()
				spr.texture = base_tex
				spr.hframes = 4
				spr.frame = (gx * 5 + gy * 11) % 4
				spr.position = Vector2(gx * 32 + 16, gy * 32 + 16)
				ground_layer.add_child(spr)

	# 2) 蜿蜒动态灵溪水面与古典青石拱桥
	if current_map_id in ["qingshi_village", "luoxia_forest"]:
		var bridge_y := 415.0 if current_map_id == "qingshi_village" else map_size.y * 0.5
		var bridge_x := _get_creek_center_x(bridge_y)
		for gy in range(1, rows - 1):
			var wy := float(gy * 32 + 16)
			var sx := _get_creek_center_x(wy)
			var ws := Sprite2D.new()
			ws.texture = water_tex
			ws.hframes = 4
			ws.position = Vector2(sx, wy)
			ws.scale = Vector2(1.45, 1.05)
			water_anim_layer.add_child(ws)
			_water_sprites.append(ws)
			if absf(wy - bridge_y) > 36.0:
				_add_invisible_blocker(Vector2(sx, wy), Vector2(40, 30))

		# 架设古典青石拱桥（横跨灵溪，可安全通行）
		if bridge_tex != null:
			var br := Sprite2D.new()
			br.texture = bridge_tex
			br.position = Vector2(bridge_x, bridge_y)
			water_anim_layer.add_child(br)

	# 3) 边界岩壁/古洞石墙碰撞
	for gy in range(rows):
		for gx in range(cols):
			var is_border := (gx == 0 or gy == 0 or gx == cols - 1 or gy == rows - 1)
			var pos := Vector2(gx * 32 + 16, gy * 32 + 16)
			if is_border and not _is_near_portal(pos, cfg.get("portals", []), 58.0):
				_add_wall_block(pos, wall_tex)


func _get_creek_center_x(wy: float) -> float:
	if current_map_id == "qingshi_village":
		return 655.0 + sin(wy * 0.0085) * 44.0
	return map_size.x * 0.48 + sin(wy * 0.01) * 48.0


func _get_road_distance(wx: float, wy: float, theme_key: String) -> float:
	if current_map_id == "qingshi_village":
		# 主干弯曲村道（西门 -> 村口石井广场 -> 青石拱桥 -> 东门落霞森林）
		var main_y := 420.0 + sin(wx * 0.006) * 28.0
		var d_main := absf(wy - main_y)
		# 村中石井小广场圆形汇合区
		var d_plaza := Vector2(wx, wy).distance_to(Vector2(445.0, 425.0)) - 42.0
		# 通往后山古祠的蜿蜒山路（桥东向东北弯曲延伸至古祠石阶）
		var d_shrine := 999.0
		if wx >= 730.0 and wx <= 1040.0 and wy >= 280.0 and wy <= 440.0:
			var target_y := 425.0 - (wx - 730.0) * 0.42 + sin((wx - 730.0) * 0.025) * 14.0
			d_shrine = absf(wy - target_y)
		# 通往自家瓦舍与陈村长宅院的入户石径
		var d_home := absf(wx - 250.0) if (wy >= 300.0 and wy <= 430.0) else 999.0
		var d_elder := absf(wx - 505.0) if (wy >= 280.0 and wy <= 425.0) else 999.0
		return minf(minf(d_main, d_plaza), minf(d_shrine, minf(d_home, d_elder)))

	# 森林与隐雾山脉自然蜿蜒山径
	var mid_y := map_size.y * 0.5 + sin(wx * 0.007) * 34.0
	var d := absf(wy - mid_y)
	if theme_key == "forest" and wy <= map_size.y * 0.52:
		var mid_x := map_size.x * 0.5 + cos(wy * 0.009) * 24.0
		d = minf(d, absf(wx - mid_x))
	return d


func _is_near_portal(pos: Vector2, portals: Array, radius: float) -> bool:
	for p in portals:
		var pp := Vector2(float(p["pos"][0]), float(p["pos"][1]))
		if pos.distance_to(pp) <= radius:
			return true
	return false


func _add_wall_block(pos: Vector2, tex: Texture2D) -> void:
	var sb := StaticBody2D.new()
	sb.position = pos
	var spr := Sprite2D.new()
	spr.texture = tex
	sb.add_child(spr)
	var col := CollisionShape2D.new()
	var rect_sh := RectangleShape2D.new()
	rect_sh.size = Vector2(32, 32)
	col.shape = rect_sh
	sb.add_child(col)
	ground_layer.add_child(sb)


func _add_invisible_blocker(pos: Vector2, sz: Vector2) -> StaticBody2D:
	var sb := StaticBody2D.new()
	sb.position = pos
	var col := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = sz
	col.shape = r
	sb.add_child(col)
	ground_layer.add_child(sb)
	return sb


# =====================================================================
# 苍松、翠竹、溪畔垂柳植被布局（青石村精心构图 + 其余地图自然分布）
# =====================================================================
func _build_scenery_trees(cfg: Dictionary) -> void:
	var theme_key: String = cfg.get("theme", "grass")
	if theme_key == "cave":
		return
	var pine_tex := _get_tex("res://assets/environments/pine_tree.png")
	var bamboo_tex := _get_tex("res://assets/environments/bamboo_clump.png")
	var willow_tex := _get_tex("res://assets/environments/willow_tree.png")
	var rock_tex := _get_tex("res://assets/environments/rock_boulder.png")

	if current_map_id == "qingshi_village":
		# 青石村匠心手工构图：溪畔垂柳、后山古祠翠竹林、村界迎客古松
		var placements := [
			[willow_tex, Vector2(585, 295)],
			[willow_tex, Vector2(610, 545)],
			[willow_tex, Vector2(735, 315)],
			[bamboo_tex, Vector2(885, 195)],
			[bamboo_tex, Vector2(1135, 175)],
			[bamboo_tex, Vector2(1170, 290)],
			[bamboo_tex, Vector2(960, 140)],
			[bamboo_tex, Vector2(1070, 130)],
			[pine_tex, Vector2(120, 215)],
			[pine_tex, Vector2(380, 165)],
			[pine_tex, Vector2(125, 695)],
			[pine_tex, Vector2(465, 675)],
			[pine_tex, Vector2(1025, 650)],
			[pine_tex, Vector2(1155, 585)],
		]
		for pl in placements:
			_spawn_tree_prop(pl[0], pl[1])
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = hash(current_map_id)
	var count := 28 if theme_key == "forest" else (16 if theme_key == "mountain" else 10)
	for _i in range(count):
		var cand := Vector2(rng.randf_range(86, map_size.x - 86), rng.randf_range(94, map_size.y - 86))
		if _get_road_distance(cand.x, cand.y, theme_key) < 58.0:
			continue
		if theme_key == "market" and absf(cand.x - map_size.x * 0.5) < 130.0:
			continue
		if _is_near_building_or_portal(cand, cfg, 110.0):
			continue
		var tex: Texture2D = pine_tex
		var r := rng.randf()
		if theme_key == "mountain":
			tex = rock_tex if r < 0.55 else pine_tex
		elif theme_key == "forest":
			tex = bamboo_tex if r < 0.42 else (willow_tex if r < 0.65 else pine_tex)
		else:
			tex = willow_tex if r < 0.45 else bamboo_tex
		_spawn_tree_prop(tex, cand)


func _spawn_tree_prop(tex: Texture2D, pos: Vector2) -> void:
	if tex == null:
		return
	var prop := StaticBody2D.new()
	prop.position = pos
	var spr := Sprite2D.new()
	spr.texture = tex
	# 锚定树根于 pos，实现自然的景物前后景 Y 排序遮挡
	spr.position = Vector2(0, -tex.get_height() * 0.40)
	prop.add_child(spr)

	var col := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 12.0
	col.shape = c
	prop.add_child(col)
	ysort_layer.add_child(prop)


func _is_near_building_or_portal(pos: Vector2, cfg: Dictionary, min_dist: float) -> bool:
	for b in cfg.get("buildings", []):
		if pos.distance_to(Vector2(float(b["pos"][0]), float(b["pos"][1]))) < min_dist:
			return true
	for p in cfg.get("portals", []):
		if pos.distance_to(Vector2(float(p["pos"][0]), float(p["pos"][1]))) < min_dist:
			return true
	return false


# =====================================================================
# 建筑、石井、石灯笼、蒲团、炉鼎、传送门、采集点、宝箱与 NPC/怪物生成
# =====================================================================
func _build_buildings(
	cfg: Dictionary,
	smoke_pts: Array[Vector2],
	lantern_pts: Array[Vector2],
	spirit_pts: Array[Vector2]
) -> void:
	for b in cfg.get("buildings", []):
		var btype: String = b.get("type", "house_village")
		var pos := Vector2(float(b["pos"][0]), float(b["pos"][1]))
		var tex := _get_tex("res://assets/environments/%s.png" % btype)

		var node := Node2D.new()
		node.position = pos
		var spr := Sprite2D.new()
		spr.texture = tex
		var is_flat := (btype == "meditation_mat")
		var tex_h := float(tex.get_height()) if tex != null else 64.0
		spr.position = Vector2(0, 0 if is_flat else -tex_h * 0.42)
		node.add_child(spr)

		# 绑定动态环境粒子源（烟囱炊烟、暖光灯笼、古祠灵气）
		if bool(b.get("chimney", false)):
			smoke_pts.append(pos + Vector2(36, -tex_h * 0.85))
			lantern_pts.append(pos + Vector2(22, -24))
		elif btype == "stone_lantern":
			lantern_pts.append(pos + Vector2(0, -28))
		elif btype in ["pavilion_market", "pavilion_jade"]:
			lantern_pts.append(pos + Vector2(-36, -26))
			lantern_pts.append(pos + Vector2(36, -26))
		elif btype in ["ancient_shrine", "meditation_mat"]:
			spirit_pts.append(pos + Vector2(0, -18))

		var b_label: String = str(b.get("label", ""))
		if b_label != "":
			var lbl := Label.new()
			lbl.text = b_label
			lbl.add_theme_font_size_override("font_size", 10)
			lbl.add_theme_color_override("font_color", Color(0.92, 0.86, 0.68))
			lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.10, 0.95))
			lbl.add_theme_constant_override("outline_size", 3)
			lbl.position = Vector2(-65, 16 if is_flat else (-tex_h * 0.90))
			lbl.custom_minimum_size = Vector2(130, 16)
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			node.add_child(lbl)

		if not is_flat:
			var sb := StaticBody2D.new()
			var col := CollisionShape2D.new()
			var r := RectangleShape2D.new()
			var w := 116.0 if btype in ["house_village", "house_elder", "house_town", "ancient_shrine"] else (126.0 if btype in ["pavilion_market", "pavilion_jade", "sect_gate"] else (42.0 if btype == "village_well" else 26.0))
			var h := 40.0 if btype in ["house_village", "house_elder", "house_town", "pavilion_market", "pavilion_jade", "ancient_shrine", "sect_gate"] else 24.0
			r.size = Vector2(w, h)
			col.shape = r
			col.position = Vector2(0, -10)
			sb.add_child(col)
			node.add_child(sb)

		if b.has("qi_bonus") or b.has("station") or btype in ["notice_board", "village_well"]:
			node.add_to_group("context_zones")
			if b.has("qi_bonus"):
				node.set_meta("qi_bonus", float(b["qi_bonus"]))
			if b.has("station"):
				node.set_meta("station", str(b["station"]))
			var inter := _create_callback_interactable(
				pos + Vector2(0, 16),
				_get_building_prompt(b),
				func(): _on_building_interacted(b)
			)
			ysort_layer.add_child(inter)

		if is_flat:
			ground_layer.add_child(node)
		else:
			ysort_layer.add_child(node)


func _get_building_prompt(b: Dictionary) -> String:
	var btype: String = str(b.get("type", ""))
	if btype == "village_well":
		return "按 E 汲取【古井清泉】润喉回神"
	if b.has("station"):
		return "按 E 使用【%s】开炉" % b.get("label", "炉鼎")
	if b.has("qi_bonus"):
		return "按 E 在【%s】打坐吐纳 (灵气+%.2f)" % [b.get("label", "蒲团"), float(b["qi_bonus"])]
	return "按 E 查阅【%s】" % b.get("label", "石碑")


func _on_building_interacted(b: Dictionary) -> void:
	if str(b.get("type", "")) == "village_well":
		GameState.hp = mini(GameState.get_max_hp(), GameState.hp + 20)
		AudioManager.play_sfx("pickup")
		EventBus.player_stats_changed.emit()
		EventBus.push_notify("掬饮一捧青石古井山泉，清冽甘甜，气血恢复 +20。", "good")
	elif b.has("station"):
		var st := str(b["station"])
		EventBus.crafting_requested.emit("alchemy" if st == "alchemy_furnace" else "forging")
	elif b.has("qi_bonus"):
		CultivationSystem.meditate(2, true)
	else:
		EventBus.push_notify("【村碑铭文】西行通临川城，东过石桥入落霞森林；后山古祠常有灵气异象，凡人慎入。", "info")


func get_minimap_water_polygon() -> PackedVector2Array:
	return _rev3_layer.water_polygon_pts if _rev3_layer != null else PackedVector2Array()


func _build_portals(cfg: Dictionary, spirit_pts: Array[Vector2]) -> void:
	for p in cfg.get("portals", []):
		var pos := Vector2(float(p["pos"][0]), float(p["pos"][1]))
		var t_map: String = p["target_map"]
		var t_pos := Vector2(float(p["target_pos"][0]), float(p["target_pos"][1]))
		var label_txt: String = p.get("label", "前往下一区域")
		var warn_danger := bool(p.get("warn_danger", false))

		spirit_pts.append(pos)
		var plbl := Label.new()
		plbl.text = label_txt
		plbl.add_theme_font_size_override("font_size", 10)
		plbl.add_theme_color_override("font_color", Color(0.96, 0.66, 0.52) if warn_danger else Color(0.76, 0.92, 0.86))
		plbl.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.10, 0.95))
		plbl.add_theme_constant_override("outline_size", 3)
		plbl.position = pos + Vector2(-75, -24)
		plbl.custom_minimum_size = Vector2(150, 16)
		plbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ground_layer.add_child(plbl)

		var inter := _create_callback_interactable(
			pos,
			"按 E " + label_txt,
			func():
				if warn_danger:
					EventBus.danger_portal_confirm_requested.emit(t_map, t_pos, label_txt)
				else:
					EventBus.map_change_requested.emit(t_map, t_pos)
		)
		inter.set_meta("portal_destination", t_map)
		inter.set_meta("portal_label", label_txt)
		inter.add_to_group("map_portals")
		ysort_layer.add_child(inter)


func _build_gather_nodes(cfg: Dictionary) -> void:
	for g in cfg.get("gather_nodes", []):
		var nid: String = g["id"]
		var respawn_day := int(GameState.harvested_nodes.get(nid, 0))
		if TimeManager.total_days < respawn_day:
			continue
		var item_id: String = g["item_id"]
		var item_name: String = DataManager.get_item(item_id).get("name", item_id)
		var pos := Vector2(float(g["pos"][0]), float(g["pos"][1]))
		var spr_name: String = g.get("sprite", "mortal_herb_node")

		var holder_ref: Array = [null]
		var holder := _create_callback_interactable(
			pos,
			"按 E 采集【%s】" % item_name,
			func():
				if InventorySystem.add_item(item_id, 1):
					AudioManager.play_sfx("pickup")
					GameState.harvested_nodes[nid] = TimeManager.total_days + int(g.get("respawn_days", 2))
					EventBus.spawn_float_text(pos + Vector2(0, -16), "+1 %s" % item_name, Color(0.62, 0.92, 0.72))
					if is_instance_valid(holder_ref[0]):
						holder_ref[0].queue_free()
		)
		holder_ref[0] = holder
		var spr := Sprite2D.new()
		spr.texture = _get_tex("res://assets/environments/%s.png" % spr_name)
		spr.position = Vector2(0, -8)
		holder.add_child(spr)
		ysort_layer.add_child(holder)


func _build_chests(cfg: Dictionary) -> void:
	for ch in cfg.get("chests", []):
		_spawn_chest_node(ch)


func _spawn_chest_node(ch: Dictionary) -> Node2D:
	var cid: String = ch["id"]
	var pos := Vector2(float(ch["pos"][0]), float(ch["pos"][1]))
	var already_open := bool(GameState.opened_chests.get(cid, false))
	var spr := Sprite2D.new()
	spr.texture = _get_tex("res://assets/environments/chest_open.png" if already_open else "res://assets/environments/chest_closed.png")
	spr.position = Vector2(0, -6)

	var holder_ref: Array = [null]
	var holder := _create_callback_interactable(
		pos,
		"宝箱已开启" if already_open else "按 E 开启古旧宝箱",
		func():
			if bool(GameState.opened_chests.get(cid, false)):
				EventBus.push_notify("此宝箱已被搜刮一空。", "info")
				return
			GameState.opened_chests[cid] = true
			spr.texture = _get_tex("res://assets/environments/chest_open.png")
			if is_instance_valid(holder_ref[0]):
				holder_ref[0].set_meta("prompt", "宝箱已开启")
			var got_list: Array[String] = []
			for it in ch.get("items", []):
				InventorySystem.add_item(it["item_id"], int(it["count"]))
				got_list.append("%sx%d" % [DataManager.get_item(it["item_id"]).get("name", ""), int(it["count"])])
			AudioManager.play_sfx("pickup")
			EventBus.push_notify("开启宝箱获得：%s" % "、".join(got_list), "good")
	)
	holder_ref[0] = holder
	holder.add_child(spr)
	ysort_layer.add_child(holder)
	return holder


func _build_rev3_interactive_props(props_list: Array, spirit_pts: Array[Vector2]) -> void:
	for p in props_list:
		var ptype: String = str(p["type"])
		var pos: Vector2 = p["pos"]
		if ptype == "meditation_mat":
			var b_cfg: Dictionary = {"type": "meditation_mat", "label": str(p.get("label", "古祠聚灵蒲团")), "qi_bonus": float(p.get("qi_bonus", 0.45))}
			var node := Node2D.new()
			node.position = pos
			node.z_index = -10
			var spr := Sprite2D.new()
			spr.texture = _get_tex("res://assets/environments/meditation_mat.png")
			node.add_child(spr)
			var lbl := Label.new()
			lbl.text = str(b_cfg["label"])
			lbl.add_theme_font_size_override("font_size", 10)
			lbl.add_theme_color_override("font_color", Color(0.92, 0.86, 0.68))
			lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.10, 0.95))
			lbl.add_theme_constant_override("outline_size", 3)
			lbl.position = Vector2(-65, 16)
			lbl.custom_minimum_size = Vector2(130, 16)
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			node.add_child(lbl)
			node.add_to_group("context_zones")
			node.set_meta("qi_bonus", float(b_cfg["qi_bonus"]))
			ground_layer.add_child(node)
			spirit_pts.append(pos + Vector2(0, -18))
			var inter := _create_callback_interactable(pos, _get_building_prompt(b_cfg), func(): _on_building_interacted(b_cfg))
			ysort_layer.add_child(inter)
		else:
			var b_copy: Dictionary = {"type": ptype}
			var inter := _create_callback_interactable(pos, str(p["prompt"]), func(): _on_building_interacted(b_copy))
			ysort_layer.add_child(inter)


func _is_rev2_pos_blocked(pos: Vector2, cfg: Dictionary) -> bool:
	if pos.x < 48.0 or pos.x > map_size.x - 48.0 or pos.y < 48.0 or pos.y > map_size.y - 48.0:
		return true
	for b in cfg.get("buildings", []):
		var btype: String = str(b.get("type", ""))
		if btype == "meditation_mat":
			continue
		var bp := Vector2(float(b["pos"][0]), float(b["pos"][1]))
		var hw: float = 68.0 if btype in ["house_village", "house_elder", "house_town", "ancient_shrine"] else 30.0
		var hh: float = 30.0 if btype in ["house_village", "house_elder", "house_town", "ancient_shrine"] else 22.0
		if absf(pos.x - bp.x) <= hw and absf(pos.y - (bp.y - 10.0)) <= hh:
			return true
	return false


func _resolve_rev2_spawn(raw_pos: Vector2, from_save: bool, cfg: Dictionary) -> Vector2:
	if not from_save:
		return raw_pos
	var layout_ver: String = str(GameState.map_layout_versions.get("qingshi_village", ""))
	var blocked: bool = _is_rev2_pos_blocked(raw_pos, cfg)
	if layout_ver == "rev2" and not blocked:
		last_migration_info = {"mode": "already_rev2_skip", "raw_pos": raw_pos, "final_pos": raw_pos, "migrated": false}
		return raw_pos
	var safe_pos: Vector2 = Vector2(240, 340) if blocked else raw_pos
	GameState.map_layout_versions["qingshi_village"] = "rev2"
	last_migration_info = {
		"mode": "rev3_to_rev2_migrated_safe" if blocked else "rev3_to_rev2_kept_valid",
		"raw_pos": raw_pos,
		"final_pos": safe_pos,
		"was_blocked": blocked,
		"migrated": blocked
	}
	return safe_pos


func _resolve_rev3_spawn(raw_pos: Vector2, from_save: bool, prev_map_id: String, remap_list: Array) -> Vector2:
	# 1. 跨图回程传送口自动映射到 Rev3 对应村口
	if not from_save and prev_map_id != "" and prev_map_id != "qingshi_village":
		for rm in remap_list:
			if raw_pos.distance_to(rm["old_pos"]) <= 12.0:
				last_migration_info = {"mode": "return_portal_remap", "raw_pos": raw_pos, "final_pos": rm["rev3_pos"], "migrated": true}
				return rm["rev3_pos"]
		return raw_pos

	# 2. 读档旧坐标一次性安全迁移：合法无障碍坐标尽量保留，仅在落入障碍/越界时移至最近安全点；同档二次读取绝不重复迁移
	if from_save:
		var layout_ver: String = str(GameState.map_layout_versions.get("qingshi_village", ""))
		if layout_ver == "rev3":
			last_migration_info = {"mode": "already_rev3_skip", "raw_pos": raw_pos, "final_pos": raw_pos, "migrated": false}
			return raw_pos
		var blocked: bool = _rev3_layer.is_position_blocked(raw_pos, 9.5)
		var safe_pos: Vector2 = _rev3_layer.find_nearest_safe_position(raw_pos, 9.5) if blocked else raw_pos
		GameState.map_layout_versions["qingshi_village"] = "rev3"
		last_migration_info = {
			"mode": "old_save_migrated_safe" if blocked else "old_save_kept_valid",
			"raw_pos": raw_pos,
			"final_pos": safe_pos,
			"was_blocked": blocked,
			"migrated": blocked
		}
		return safe_pos

	return raw_pos


func _build_npcs(map_id: String, overrides: Dictionary = {}) -> void:
	for nid in DataManager.npcs.keys():
		var ncfg: Dictionary = DataManager.npcs[nid]
		if ncfg.get("home_map", "") == map_id:
			var actor := NPCActor.new()
			ysort_layer.add_child(actor)
			actor.setup(nid, overrides.get(nid, {}))


func _build_enemies(cfg: Dictionary) -> void:
	for en in cfg.get("enemies", []):
		var actor := EnemyActor.new()
		ysort_layer.add_child(actor)
		actor.setup(en["enemy_id"], Vector2(float(en["pos"][0]), float(en["pos"][1])))


func _build_ancient_cave_mechanisms(cfg: Dictionary, spirit_pts: Array[Vector2]) -> void:
	var trap_tex := _get_tex("res://assets/environments/trap_tile.png")
	for tr in cfg.get("traps", []):
		var tpos := Vector2(float(tr["pos"][0]), float(tr["pos"][1]))
		var tspr := Sprite2D.new()
		tspr.texture = trap_tex
		tspr.hframes = 2
		tspr.position = tpos
		ground_layer.add_child(tspr)
		_trap_entries.append({
			"pos": tpos,
			"period": float(tr.get("period", 2.5)),
			"phase": float(tr.get("phase", 0.0)),
			"damage": int(tr.get("damage", 28)),
			"sprite": tspr,
			"hit_cd": 0.0
		})

	if not bool(GameState.world_flags.get("cave_puzzle_solved", false)):
		_inner_barrier_node = _add_invisible_blocker(Vector2(950, 384), Vector2(24, 720))
		for by in range(64, 720, 48):
			var bs := Sprite2D.new()
			bs.texture = _get_tex("res://assets/effects/shield_aura.png")
			bs.position = Vector2(0, by - 384)
			bs.modulate = Color(0.45, 0.85, 0.90, 0.65)
			_inner_barrier_node.add_child(bs)

	var order_seq := ["gold", "water", "wood", "fire", "earth"]
	var pillar_tex := _get_tex("res://assets/environments/element_pillar.png")
	for pil in cfg.get("puzzle_pillars", []):
		var elem: String = pil["element"]
		var ppos := Vector2(float(pil["pos"][0]), float(pil["pos"][1]))
		var plabel: String = pil["label"]
		var frame_idx := int(pil["index"])
		spirit_pts.append(ppos)

		var pnode := _create_callback_interactable(
			ppos,
			"按 E 注入灵力激活【%s】" % plabel,
			func():
				if bool(GameState.world_flags.get("cave_puzzle_solved", false)):
					EventBus.push_notify("五行大阵已破，内殿禁制尽消。", "info")
					return
				var expected: String = order_seq[GameState.cave_pillar_progress]
				if elem == expected:
					GameState.cave_pillar_progress += 1
					AudioManager.play_sfx("meditate")
					EventBus.spawn_float_text(ppos + Vector2(0, -28), "%s碑共鸣 (%d/5)" % [plabel, GameState.cave_pillar_progress], Color(0.54, 0.92, 0.82))
					if GameState.cave_pillar_progress >= 5:
						GameState.world_flags["cave_puzzle_solved"] = true
						if _inner_barrier_node != null:
							_inner_barrier_node.queue_free()
							_inner_barrier_node = null
						AudioManager.play_sfx("breakthrough")
						QuestSystem.refresh_all_active()
						EventBus.push_notify("五行相生周天圆满！古修洞府内殿封印光幕轰然洞开！", "good")
				else:
					GameState.cave_pillar_progress = 0
					CombatSystem.apply_damage_to_player({"atk": 16, "major_order": 1, "layer": 2}, 1.0, "五行反噬阵力")
					EventBus.push_notify("石碑灵序错乱（提示：金生水、水生木、木生火、火生土）！", "warn")
		)
		var pspr := Sprite2D.new()
		pspr.texture = pillar_tex
		pspr.hframes = 5
		pspr.frame = frame_idx
		pspr.position = Vector2(0, -14)
		pnode.add_child(pspr)
		ysort_layer.add_child(pnode)

	var sec: Dictionary = cfg.get("secret_room", {})
	if not sec.is_empty():
		var spos := Vector2(float(sec["seal_pos"][0]), float(sec["seal_pos"][1]))
		var secret_chest_cfg := {"id": sec["chest_id"], "pos": sec["chest_pos"], "items": sec["items"]}
		if bool(GameState.world_flags.get("cave_secret_opened", false)):
			_spawn_chest_node(secret_chest_cfg)
		else:
			var seal_inter: Node2D = null
			seal_inter = _create_callback_interactable(
				spos,
				"按 E 以神识探查北壁隐晦阵纹裂隙",
				func():
					GameState.world_flags["cave_secret_opened"] = true
					AudioManager.play_sfx("breakthrough")
					_spawn_chest_node(secret_chest_cfg)
					EventBus.push_notify("轰隆！北壁幻阵碎裂，现出一间藏有【青玄升仙令】与古玉佩的隐藏密室！", "good")
					seal_inter.queue_free()
			)
			var wspr := Sprite2D.new()
			wspr.texture = _get_tex("res://assets/tilesets/cave_wall.png")
			wspr.modulate = Color(0.75, 0.90, 0.94, 0.9)
			seal_inter.add_child(wspr)
			ysort_layer.add_child(seal_inter)

	var altar: Dictionary = cfg.get("legacy_altar", {})
	if not altar.is_empty():
		var apos := Vector2(float(altar["pos"][0]), float(altar["pos"][1]))
		spirit_pts.append(apos)
		var ainter := _create_callback_interactable(
			apos,
			"按 E 参拜【太虚散人传承祭坛】",
			func():
				if bool(GameState.world_flags.get("cave_legacy_claimed", false)):
					EventBus.push_notify("你已承继太虚道统，此间【太虚小筑】个人洞府灵脉永为你敞开！", "info")
					return
				EventBus.legacy_altar_requested.emit(altar)
		)
		var aspr := Sprite2D.new()
		aspr.texture = _get_tex("res://assets/environments/ancient_shrine.png")
		aspr.scale = Vector2(0.72, 0.72)
		aspr.position = Vector2(0, -32)
		ainter.add_child(aspr)
		ysort_layer.add_child(ainter)


func _create_callback_interactable(pos: Vector2, prompt: String, cb: Callable) -> Node2D:
	var script_node := InteractablePoint.new()
	script_node.position = pos
	script_node.setup_point(prompt, cb)
	return script_node
