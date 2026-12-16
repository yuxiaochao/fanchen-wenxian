extends Node
## 古风五声音效与背景音乐管理器 (AudioManager)

var bgm_player: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []
var current_bgm_key: String = ""
var muted: bool = false
var bgm_volume_db: float = -7.0
var sfx_volume_db: float = -4.0

var _streams: Dictionary = {}


func _ready() -> void:
	bgm_player = AudioStreamPlayer.new()
	bgm_player.volume_db = bgm_volume_db
	add_child(bgm_player)
	bgm_player.finished.connect(_on_bgm_finished)

	for i in range(6):
		var sp := AudioStreamPlayer.new()
		sp.volume_db = sfx_volume_db
		add_child(sp)
		sfx_players.append(sp)

	# 预加载 CC0 原声配乐 (.ogg) 与音效 (.wav)
	var files := {
		"bgm_title": "res://assets/audio/bgm_title.ogg",
		"bgm_peaceful": "res://assets/audio/bgm_peaceful.ogg",
		"bgm_market": "res://assets/audio/bgm_market.ogg",
		"bgm_cave": "res://assets/audio/bgm_cave.ogg",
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
	for k in files.keys():
		if ResourceLoader.exists(files[k]):
			_streams[k] = load(files[k])


func play_bgm(key: String) -> void:
	var full_key := "bgm_" + key if not key.begins_with("bgm_") else key
	if current_bgm_key == full_key and bgm_player.playing:
		return
	current_bgm_key = full_key
	if muted or not _streams.has(full_key):
		return
	bgm_player.stream = _streams[full_key]
	bgm_player.volume_db = bgm_volume_db
	bgm_player.play()


func _on_bgm_finished() -> void:
	if not muted and current_bgm_key != "" and _streams.has(current_bgm_key):
		bgm_player.play()


func play_sfx(key: String) -> void:
	if muted or not _streams.has(key):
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
	muted = is_muted
	if muted:
		bgm_player.stop()
	elif current_bgm_key != "":
		play_bgm(current_bgm_key)
