extends Node
## 九州历游戏时间、四季、天气、昼夜与寿元管理系统 (TimeManager)

const SHICHEN_NAMES: Array[String] = [
	"子时", "丑时", "寅时", "卯时", "辰时", "巳时",
	"午时", "未时", "申时", "酉时", "戌时", "亥时"
]
const SEASON_NAMES: Array[String] = ["春", "夏", "秋", "冬"]
const WEATHER_TYPES: Array[Dictionary] = [
	{"id": "clear", "name": "晴朗", "qi_bonus": 0.0, "tint": Color(1.0, 1.0, 1.0, 1.0)},
	{"id": "mist", "name": "云雾", "qi_bonus": 0.12, "tint": Color(0.90, 0.96, 1.0, 1.0)},
	{"id": "spirit_rain", "name": "灵雨", "qi_bonus": 0.25, "tint": Color(0.82, 0.94, 0.98, 1.0)},
	{"id": "gale", "name": "山风", "qi_bonus": 0.05, "tint": Color(0.94, 0.93, 0.88, 1.0)}
]

# 每 10 秒真实游玩时间推进 1 个时辰（打坐与炼丹可加速推进）
const SECONDS_PER_SHICHEN: float = 10.0
const DAYS_PER_SEASON: int = 15
const DAYS_PER_YEAR: int = 60

var paused: bool = true
var _accum: float = 0.0

var total_days: int = 1
var shichen_index: int = 3  # 初始卯时清晨
var weather_index: int = 0
var _lifespan_warned_5y: bool = false
var _lifespan_warned_1y: bool = false


func _process(delta: float) -> void:
	if paused or not GameState.is_in_game:
		return
	_accum += delta
	if _accum >= SECONDS_PER_SHICHEN:
		_accum -= SECONDS_PER_SHICHEN
		advance_shichen(1)


func reset_new_game() -> void:
	total_days = 1
	shichen_index = 3
	weather_index = 0
	_accum = 0.0
	_lifespan_warned_5y = false
	_lifespan_warned_1y = false
	paused = false
	_emit_all()


func advance_shichen(count: int) -> void:
	for _i in range(max(0, count)):
		shichen_index += 1
		if shichen_index >= 12:
			shichen_index = 0
			total_days += 1
			_on_new_day()
		EventBus.shichen_changed.emit(shichen_index, SHICHEN_NAMES[shichen_index])
	EventBus.time_updated.emit(get_time_summary())


func _on_new_day() -> void:
	# 天气随游戏日变化
	var rng_val := (total_days * 37 + 13) % 100
	if rng_val < 50:
		weather_index = 0
	elif rng_val < 74:
		weather_index = 1
	elif rng_val < 90:
		weather_index = 2
	else:
		weather_index = 3
	var w := WEATHER_TYPES[weather_index]
	EventBus.weather_changed.emit(w["id"], w["name"])
	EventBus.day_changed.emit(total_days)

	# 寿元自然推进（每60游戏日增长1岁）
	if GameState.is_in_game:
		GameState.age_days += 1
		_check_lifespan()
		GameState.on_new_day(total_days)


func _check_lifespan() -> void:
	var rem_years := GameState.get_remaining_lifespan_years()
	if rem_years <= 5.0 and not _lifespan_warned_5y:
		_lifespan_warned_5y = true
		EventBus.push_notify("【寿元警示】气血渐衰，余寿不足五载！尽快突破境界可延增寿元。", "warn")
	elif rem_years <= 1.0 and not _lifespan_warned_1y:
		_lifespan_warned_1y = true
		EventBus.push_notify("【寿元垂危】大限将至（余寿不足一载），亟需破境续命！", "danger")
	elif rem_years <= 0.0:
		# 第一版温和寿元保护：避免玩家莫名暴毙，扣减气血上限并给予缓冲提示
		GameState.age_days = max(0, GameState.max_lifespan_years * DAYS_PER_YEAR - 15)
		GameState.hp = max(10, int(GameState.hp * 0.5))
		EventBus.push_notify("【寿元耗竭】天人五衰侵体，气血大损！幸赖一口残气吊命，速寻机缘突破境界！", "danger")
		EventBus.player_stats_changed.emit()


func get_year() -> int:
	return 1 + (total_days - 1) / DAYS_PER_YEAR


func get_season_index() -> int:
	return ((total_days - 1) % DAYS_PER_YEAR) / DAYS_PER_SEASON


func get_day_of_season() -> int:
	return 1 + ((total_days - 1) % DAYS_PER_SEASON)


func get_schedule_slot() -> String:
	# 寅卯辰(2,3,4)=morning, 巳午未(5,6,7)=noon, 申酉戌(8,9,10)=evening, 亥子丑(11,0,1)=night
	if shichen_index >= 2 and shichen_index <= 4:
		return "morning"
	elif shichen_index >= 5 and shichen_index <= 7:
		return "noon"
	elif shichen_index >= 8 and shichen_index <= 10:
		return "evening"
	return "night"


func get_weather_qi_bonus() -> float:
	return float(WEATHER_TYPES[weather_index]["qi_bonus"])


func get_ambient_light_color() -> Color:
	var base_w: Color = WEATHER_TYPES[weather_index]["tint"]
	var day_tint := Color(1.0, 1.0, 1.0, 1.0)
	match shichen_index:
		0, 1, 11:
			day_tint = Color(0.52, 0.58, 0.78, 1.0) # 子丑亥深夜月色
		2:
			day_tint = Color(0.76, 0.78, 0.88, 1.0) # 寅时破晓
		3, 4:
			day_tint = Color(0.96, 0.96, 0.94, 1.0) # 卯辰晨曦
		5, 6, 7:
			day_tint = Color(1.0, 1.0, 0.98, 1.0)   # 巳午未正午
		8, 9:
			day_tint = Color(0.98, 0.86, 0.76, 1.0) # 申酉落霞
		10:
			day_tint = Color(0.68, 0.68, 0.84, 1.0) # 戌时暮色
	return Color(base_w.r * day_tint.r, base_w.g * day_tint.g, base_w.b * day_tint.b, 1.0)


func get_time_summary() -> Dictionary:
	return {
		"year": get_year(),
		"season": SEASON_NAMES[get_season_index()],
		"day": get_day_of_season(),
		"total_days": total_days,
		"shichen_index": shichen_index,
		"shichen_name": SHICHEN_NAMES[shichen_index],
		"weather_id": WEATHER_TYPES[weather_index]["id"],
		"weather_name": WEATHER_TYPES[weather_index]["name"],
		"schedule_slot": get_schedule_slot(),
		"formatted": "九州历%d年·%s季第%d日·%s【%s】" % [
			get_year(),
			SEASON_NAMES[get_season_index()],
			get_day_of_season(),
			SHICHEN_NAMES[shichen_index],
			WEATHER_TYPES[weather_index]["name"]
		]
	}


func serialize() -> Dictionary:
	return {
		"total_days": total_days,
		"shichen_index": shichen_index,
		"weather_index": weather_index
	}


func deserialize(data: Dictionary) -> void:
	total_days = int(data.get("total_days", 1))
	shichen_index = clampi(int(data.get("shichen_index", 3)), 0, 11)
	weather_index = clampi(int(data.get("weather_index", 0)), 0, WEATHER_TYPES.size() - 1)
	paused = false
	_emit_all()


func _emit_all() -> void:
	var w := WEATHER_TYPES[weather_index]
	EventBus.weather_changed.emit(w["id"], w["name"])
	EventBus.shichen_changed.emit(shichen_index, SHICHEN_NAMES[shichen_index])
	EventBus.time_updated.emit(get_time_summary())
