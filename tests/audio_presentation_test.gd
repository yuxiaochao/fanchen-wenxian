extends Node

var failures: int = 0
var checks: int = 0


func _ready() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
	print("%s %s" % ["PASS" if condition else "FAIL", label])


func _run() -> void:
	var audio := AudioManager
	var wait_time := audio.FADE_SECONDS + 0.15
	var main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await get_tree().create_timer(wait_time).timeout
	_check(audio.current_bgm_key == "bgm_title" and audio._deck_keys.count("bgm_title") == 1, "main scene starts title music")
	for key in audio.TRACK_TRIM_DB:
		var stream: AudioStreamOggVorbis = audio._streams.get(key)
		_check(stream != null and stream.loop and stream.get_length() > 20.0, "%s loads and loops" % key)

	_check(DataManager.get_map("luoxia_forest").get("bgm") == "forest", "Luoxia Forest uses its own score")
	main.ui_manager.sys_win.open_tab("system", true)
	var sliders: Array[Node] = main.ui_manager.sys_win.find_children("*", "HSlider", true, false)
	_check(sliders.size() == 1, "music slider is available in the system panel")
	if sliders.size() == 1:
		(sliders[0] as HSlider).value = 35.0
		_check(is_equal_approx(audio.music_level, 0.35), "system volume slider changes the music level")
		audio.set_music_level(0.8)
	main.ui_manager.sys_win.close_window()

	audio.play_bgm("peaceful")
	await get_tree().create_timer(0.30).timeout
	_check(audio._gains[0] > 0.0 and audio._gains[1] > 0.0, "title and village overlap during transition")
	await get_tree().create_timer(wait_time).timeout
	var village_index := audio._deck_keys.find("bgm_peaceful")
	_check(village_index >= 0 and not audio._decks[1 - village_index].playing, "outgoing title stops")
	if village_index >= 0:
		var previous_position: float = audio._decks[village_index].get_playback_position()
		audio.play_bgm("peaceful")
		await get_tree().create_timer(0.12).timeout
		_check(audio._decks[village_index].get_playback_position() >= previous_position, "same track does not restart")

	audio.play_bgm("forest")
	await get_tree().create_timer(0.18).timeout
	audio.play_bgm("peaceful")
	await get_tree().create_timer(wait_time).timeout
	_check(audio._deck_keys.count("bgm_peaceful") == 1 and audio._deck_keys.count("") == 1, "rapid return reverses fade without leaving an extra track")

	audio.play_bgm("forest")
	await get_tree().create_timer(0.12).timeout
	audio.play_bgm("cave")
	await get_tree().create_timer(wait_time).timeout
	_check(audio._deck_keys.count("bgm_cave") == 1 and audio._deck_keys.count("") == 1, "third track interrupts and cleans up earlier fade")
	var cave_index := audio._deck_keys.find("bgm_cave")
	audio.set_music_level(0.0)
	_check(cave_index >= 0 and audio._decks[cave_index].volume_db <= -79.0 and audio.sfx_volume_db == -4.0, "0% music leaves SFX level intact")
	audio.set_music_level(0.8)
	if cave_index >= 0:
		_check(audio._decks[cave_index].volume_db > -20.0, "raising music level restores audio without loading a new track")

	audio.play_sfx("ui_click")
	audio.set_mute(true)
	_check(audio._deck_keys.count("") == 2 and not audio.sfx_players[0].playing, "master mute stops current music and effects")
	audio.play_bgm("market")
	_check(audio._deck_keys.count("") == 2 and audio.current_bgm_key == "bgm_market", "muted scene change only queues music")
	audio.set_mute(false)
	await get_tree().create_timer(wait_time).timeout
	_check(audio._deck_keys.count("bgm_market") == 1, "unmute starts the latest scene's music")
	audio.set_mute(true)
	main.queue_free()
	await get_tree().create_timer(0.20).timeout
	print("Audio presentation: %d/%d passed" % [checks - failures, checks])
	get_tree().quit(1 if failures else 0)
