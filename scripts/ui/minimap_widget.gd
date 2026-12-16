class_name MinimapWidget
extends Control
## 右上角实时古风舆图缩略小地图：动态绘制当前区域地形、溪流、建筑、传送点、NPC、妖兽与玩家实时方位

var _pulse: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(186, 112)


func _process(delta: float) -> void:
	if not visible or not GameState.is_in_game:
		return
	_pulse += delta * 4.0
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var mcfg := DataManager.get_map(GameState.current_map_id)
	var theme_key: String = str(mcfg.get("theme", "grass"))

	var bg_col := Color(0.22, 0.30, 0.22, 0.92)
	match theme_key:
		"forest":
			bg_col = Color(0.16, 0.24, 0.18, 0.92)
		"mountain":
			bg_col = Color(0.24, 0.27, 0.29, 0.92)
		"market":
			bg_col = Color(0.28, 0.31, 0.30, 0.92)
		"cave":
			bg_col = Color(0.12, 0.15, 0.19, 0.95)
	draw_rect(rect, bg_col)

	var sz_arr: Array = mcfg.get("size", [1280, 800])
	var mw := maxf(1.0, float(sz_arr[0]))
	var mh := maxf(1.0, float(sz_arr[1]))
	var sx := size.x / mw
	var sy := size.y / mh

	# 绘制弯曲溪流轨迹
	if GameState.current_map_id in ["qingshi_village", "luoxia_forest"]:
		var pts := PackedVector2Array()
		for i in range(16):
			var wy := float(i) * (mh / 15.0)
			var wx := (655.0 + sin(wy * 0.0085) * 44.0) if GameState.current_map_id == "qingshi_village" else (mw * 0.48 + sin(wy * 0.01) * 48.0)
			pts.append(Vector2(wx * sx, wy * sy))
		draw_polyline(pts, Color(0.28, 0.54, 0.58, 0.9), 4.0)

	# 绘制建筑点位
	for b in mcfg.get("buildings", []):
		var bp := Vector2(float(b["pos"][0]) * sx, float(b["pos"][1]) * sy)
		var btype: String = str(b.get("type", ""))
		if btype == "stone_lantern":
			continue
		var bcol := Color(0.66, 0.56, 0.42, 0.92) if btype != "ancient_shrine" else Color(0.42, 0.78, 0.74, 0.95)
		draw_rect(Rect2(bp - Vector2(4, 3), Vector2(8, 6)), bcol)

	# 绘制区域连通传送点
	for p in mcfg.get("portals", []):
		var pp := Vector2(float(p["pos"][0]) * sx, float(p["pos"][1]) * sy)
		draw_circle(pp, 3.6, Color(0.45, 0.86, 0.82, 0.9))

	# 绘制 NPC（金点）与敌人（朱砂红点）
	for npc in get_tree().get_nodes_in_group("npcs"):
		if npc is Node2D:
			var np := Vector2(npc.global_position.x * sx, npc.global_position.y * sy)
			draw_circle(np, 2.8, Color(0.92, 0.78, 0.36, 0.95))

	for en in get_tree().get_nodes_in_group("enemies"):
		if en is Node2D:
			var ep := Vector2(en.global_position.x * sx, en.global_position.y * sy)
			draw_circle(ep, 2.8, Color(0.84, 0.30, 0.26, 0.95))

	# 绘制玩家实时位置脉冲光点
	var pl_p := Vector2(clampf(GameState.player_pos.x * sx, 3.0, size.x - 3.0), clampf(GameState.player_pos.y * sy, 3.0, size.y - 3.0))
	draw_circle(pl_p, 4.5 + sin(_pulse) * 1.2, Color(0.96, 0.94, 0.76, 0.35))
	draw_circle(pl_p, 2.8, Color(1.0, 0.98, 0.86, 1.0))

	# 暗金描边边框
	draw_rect(rect, Color(0.74, 0.62, 0.34, 0.9), false, 1.5)
