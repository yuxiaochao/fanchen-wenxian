class_name AmbientEffectsLayer
extends Node2D
## 东方古典环境动态光影与粒子层：袅袅炊烟、溪畔落叶、古祠灵气微尘、暖色灯笼柔光与斜阳丁达尔光束

var map_size: Vector2 = Vector2(1280, 800)
var smoke_sources: Array[Vector2] = []
var lantern_points: Array[Vector2] = []
var spirit_points: Array[Vector2] = []
var is_cave: bool = false

var _smoke_particles: Array[Dictionary] = []
var _leaf_particles: Array[Dictionary] = []
var _spirit_particles: Array[Dictionary] = []
var _time: float = 0.0
var _smoke_spawn_cd: float = 0.0


func configure(
	p_map_size: Vector2,
	p_smoke_sources: Array[Vector2],
	p_lantern_points: Array[Vector2],
	p_spirit_points: Array[Vector2],
	p_is_cave: bool
) -> void:
	map_size = p_map_size
	smoke_sources = p_smoke_sources
	lantern_points = p_lantern_points
	spirit_points = p_spirit_points
	is_cave = p_is_cave
	_smoke_particles.clear()
	_leaf_particles.clear()
	_spirit_particles.clear()

	# 预置飘落竹叶/柳叶与灵气微尘
	var leaf_count := 0 if is_cave else 26
	for _i in range(leaf_count):
		_leaf_particles.append({
			"pos": Vector2(randf_range(0.0, map_size.x), randf_range(0.0, map_size.y)),
			"vel": Vector2(randf_range(10.0, 22.0), randf_range(6.0, 14.0)),
			"phase": randf() * TAU,
			"size": randf_range(2.0, 3.2),
			"col": Color(0.42, 0.56, 0.38, 0.72) if randf() < 0.7 else Color(0.68, 0.58, 0.36, 0.65)
		})

	for sp in spirit_points:
		for _j in range(10):
			_spirit_particles.append({
				"origin": sp,
				"pos": sp + Vector2(randf_range(-42.0, 42.0), randf_range(-24.0, 24.0)),
				"age": randf() * 3.0,
				"life": randf_range(2.4, 4.2)
			})
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	_smoke_spawn_cd -= delta
	if _smoke_spawn_cd <= 0.0 and not smoke_sources.is_empty():
		_smoke_spawn_cd = 0.42
		for src in smoke_sources:
			_smoke_particles.append({
				"pos": src + Vector2(randf_range(-2.0, 2.0), 0.0),
				"vel": Vector2(randf_range(5.0, 11.0), randf_range(-16.0, -11.0)),
				"age": 0.0,
				"life": randf_range(2.8, 4.0),
				"r": randf_range(3.5, 5.5)
			})

	for i in range(_smoke_particles.size() - 1, -1, -1):
		var s: Dictionary = _smoke_particles[i]
		s["age"] = float(s["age"]) + delta
		if float(s["age"]) >= float(s["life"]):
			_smoke_particles.remove_at(i)
		else:
			var p: Vector2 = s["pos"]
			var v: Vector2 = s["vel"]
			s["pos"] = p + Vector2(v.x + sin(_time * 1.5 + float(s["age"])) * 4.0, v.y) * delta

	for lf in _leaf_particles:
		var p: Vector2 = lf["pos"]
		var v: Vector2 = lf["vel"]
		var ph: float = float(lf["phase"])
		p += Vector2(v.x + sin(_time * 1.8 + ph) * 8.0, v.y + cos(_time * 2.2 + ph) * 4.0) * delta
		if p.x > map_size.x + 12.0:
			p.x = -8.0
		if p.y > map_size.y + 12.0:
			p.y = -8.0
		lf["pos"] = p

	for sp in _spirit_particles:
		sp["age"] = float(sp["age"]) + delta
		var p: Vector2 = sp["pos"]
		p.y -= 10.0 * delta
		p.x += sin(_time * 2.0 + float(sp["age"]) * 3.0) * 5.0 * delta
		if float(sp["age"]) >= float(sp["life"]):
			sp["age"] = 0.0
			var org: Vector2 = sp["origin"]
			sp["pos"] = org + Vector2(randf_range(-40.0, 40.0), randf_range(-16.0, 22.0))
		else:
			sp["pos"] = p

	queue_redraw()


func _draw() -> void:
	# 1. 左上方向柔和斜阳丁达尔光束（仅白昼非洞府）
	var shichen := TimeManager.shichen_index
	if not is_cave and shichen >= 3 and shichen <= 9:
		var ray_alpha := 0.055 if (shichen >= 5 and shichen <= 7) else 0.042
		var ray_col := Color(0.98, 0.90, 0.68, ray_alpha) if shichen >= 8 else Color(0.96, 0.95, 0.84, ray_alpha)
		for rx in [140.0, 460.0, 820.0, 1120.0]:
			var sway := sin(_time * 0.35 + rx * 0.01) * 14.0
			var poly := PackedVector2Array([
				Vector2(rx + sway, 0.0),
				Vector2(rx + 95.0 + sway, 0.0),
				Vector2(rx + 285.0 + sway, map_size.y),
				Vector2(rx + 175.0 + sway, map_size.y)
			])
			draw_colored_polygon(poly, ray_col)

	# 2. 暖色灯笼与石灯柔光光晕（傍晚/夜晚/洞府愈发明亮温暖）
	var night_boost := 1.0 if (is_cave or shichen <= 2 or shichen >= 9) else 0.42
	for lp in lantern_points:
		var pulse := 1.0 + sin(_time * 3.2 + lp.x * 0.05) * 0.08
		draw_circle(lp, 34.0 * pulse, Color(0.96, 0.72, 0.36, 0.11 * night_boost))
		draw_circle(lp, 16.0 * pulse, Color(1.0, 0.84, 0.48, 0.18 * night_boost))

	# 3. 袅袅炊烟（温柔渐变上升）
	for s in _smoke_particles:
		var t := float(s["age"]) / float(s["life"])
		var alpha := sin(t * PI) * 0.34
		var rad := float(s["r"]) * (1.0 + t * 2.1)
		draw_circle(s["pos"], rad, Color(0.84, 0.86, 0.84, alpha))

	# 4. 随风微落竹叶与柳叶
	for lf in _leaf_particles:
		var p: Vector2 = lf["pos"]
		var sz: float = float(lf["size"])
		draw_rect(Rect2(p, Vector2(sz, sz * 0.65)), lf["col"])

	# 5. 古祠与聚灵蒲团幽青灵气微尘
	for sp in _spirit_particles:
		var t := float(sp["age"]) / float(sp["life"])
		var alpha := sin(t * PI) * 0.78
		var p: Vector2 = sp["pos"]
		draw_circle(p, 2.2, Color(0.54, 0.88, 0.84, alpha))
		draw_circle(p, 4.6, Color(0.45, 0.80, 0.78, alpha * 0.25))
