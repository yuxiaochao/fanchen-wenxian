extends Node
## 管理场景配乐与音效；切图时保留正在播放的曲目并做交叉淡化。

const FADE_SECONDS := 1.20
const SILENT_DB := -80.0
# 以青石村原曲的响度为基准，压低原本偏响的标题、坊市和洞府曲目。
const TRACK_TRIM_DB := {
	"bgm_title": -5.5, "bgm_market": -3.6, "bgm_cave": -3.8,
	"bgm_peaceful": 0.0, "bgm_forest": 0.0,
}

var sfx_players: Array[AudioStreamPlayer] = []
var current_bgm_key: String = ""
var muted: bool = false
var music_level: float = 0.8
var sfx_volume_db: float = -4.0

var _streams: Dictionary = {}
var _decks: Array[AudioStreamPlayer] = []
var _deck_keys: Array[String] = ["", ""]
var _gains: Array[float] = [0.0, 0.0]
var _fade: Tween


func _ready() -> void:
	for i in range(2):
		var deck := AudioStreamPlayer.new()
		deck.volume_db = SILENT_DB
		add_child(deck)
		_decks.append(deck)

	for i in range(6):
		var sp := AudioStreamPlayer.new()
		sp.volume_db = sfx_volume_db
		add_child(sp)
		sfx_players.append(sp)

	var files := {
		"bgm_title": "res://assets/audio/bgm_title.ogg",
		"bgm_peaceful": "res://assets/audio/bgm_peaceful.ogg",
		"bgm_market": "res://assets/audio/bgm_market.ogg",
		"bgm_cave": "res://assets/audio/bgm_cave.ogg",
		"bgm_forest": "res://assets/audio/bgm_forest.ogg",
		"attack": "res://assets/audio/sfx_attack.wav",
		"sword_fly": "res://assets/audio/sfx_sword_fly.wav",
		"spell": "res://assets/audio/sfx_spell.wav",
		"hit": "res://assets/audio/sfx_hit.wav",
		"pickup": "res://assets/audio/sfx_pickup.wav",
		"meditate": "res://assets/audio/sfx_meditate.wav",
		"breakthrough": "res://assets/audio/sfx_breakthrough.wav",
		"craft": "res://assets/audio/sfx_craft.wav",
		"ui_click": "res://assets/audio/sfx_ui_click.wav",
	}
	for key in files:
		var stream := ResourceLoader.load(files[key], "AudioStream") as AudioStream
		if stream == null:
			continue
		if stream is AudioStreamOggVorbis:
			stream.loop = true
		_streams[key] = stream


func play_bgm(key: String) -> void:
	var full_key := "bgm_" + key if not key.begins_with("bgm_") else key
	if not TRACK_TRIM_DB.has(full_key) or not _streams.has(full_key):
		return
	if current_bgm_key == full_key:
		return
	current_bgm_key = full_key
	if not muted:
		_transition(full_key)


func _transition(key: String) -> void:
	_cancel_fade()
	var incoming := _deck_keys.find(key)
	if incoming == -1:
		# 快速连切三个场景时保留占比更高的一路，复用已更轻的一路。
		incoming = 0 if _gains[0] <= _gains[1] else 1
		_decks[incoming].stop()
		_deck_keys[incoming] = key
		_decks[incoming].stream = _streams[key]
		_set_gain(incoming, 0.0)
		_decks[incoming].play()

	var outgoing := 1 - incoming
	_fade = create_tween().set_parallel()
	_fade.tween_method(func(value: float): _set_gain(incoming, value), _gains[incoming], 1.0, FADE_SECONDS)
	_fade.tween_method(func(value: float): _set_gain(outgoing, value), _gains[outgoing], 0.0, FADE_SECONDS)
	_fade.chain().tween_callback(_stop_deck.bind(outgoing))


func _stop_deck(index: int) -> void:
	_decks[index].stop()
	_deck_keys[index] = ""
	_set_gain(index, 0.0)


func _cancel_fade() -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()


func set_music_level(value: float) -> void:
	music_level = clampf(value, 0.0, 1.0)
	for i in range(_decks.size()):
		_set_gain(i, _gains[i])


func _set_gain(index: int, gain: float) -> void:
	_gains[index] = gain
	var amplitude := gain * music_level
	_decks[index].volume_db = SILENT_DB if amplitude <= 0.0001 else (
		-6.0 + linear_to_db(amplitude) + float(TRACK_TRIM_DB.get(_deck_keys[index], 0.0))
	)


func play_sfx(key: String) -> void:
	if muted or not _streams.has(key) or key.begins_with("bgm_"):
		return
	for sp in sfx_players:
		if not sp.playing:
			sp.stream = _streams[key]
			sp.volume_db = sfx_volume_db
			sp.play()
			return
	sfx_players[0].stream = _streams[key]
	sfx_players[0].play()


func set_mute(is_muted: bool) -> void:
	if muted == is_muted:
		return
	muted = is_muted
	if muted:
		_cancel_fade()
		for i in range(_decks.size()):
			_stop_deck(i)
		for sp in sfx_players:
			sp.stop()
	elif not current_bgm_key.is_empty():
		_transition(current_bgm_key)
