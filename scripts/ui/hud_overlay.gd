class_name HUDOverlay
extends Control
## 古风东方仙侠主菜单、精简状态栏（含古典像素立绘与境界印章）、实时小地图、任务书签与底部图标快捷栏

signal open_tab_requested(tab_name: String)
signal continue_latest_requested()
signal open_load_menu_requested()

var main_menu_root: Control
var name_input: LineEdit
var diff_option: OptionButton
var btn_continue: Button

var hud_root: Control
var player_portrait_rect: TextureRect
var lbl_name_age: Label
var seal_realm_label: Label
var bar_hp: ProgressBar
var lbl_hp: Label
var bar_mp: ProgressBar
var lbl_mp: Label
var bar_exp: ProgressBar
var lbl_exp: Label
var lbl_currency: Label

var minimap: MinimapWidget
var lbl_time_weather: Label
var lbl_location_qi: Label
var lbl_quest_tracker: Label
var lbl_quest_caption: Label
var autosave_badge: PanelContainer
var _autosave_tween: Tween
var hotbar_hbox: HBoxContainer
var toast_vbox: VBoxContainer


func _ready() -> void:
	anchor_right = 1.0
	anchor_bottom = 1.0
	mouse_filter = Control.MOUSE_FILTER_PASS
	theme = UITheme.get_xianxia_theme()

	_build_hud()
	_build_main_menu()

	EventBus.player_stats_changed.connect(refresh_hud)
	EventBus.currency_changed.connect(func(_v): refresh_hud())
	EventBus.equipment_changed.connect(refresh_hud)
	EventBus.technique_changed.connect(func(_t): refresh_hud())
	EventBus.realm_changed.connect(func(_id, _n): refresh_hud())
	EventBus.time_updated.connect(func(_d): refresh_hud())
	EventBus.map_loaded.connect(func(_m): refresh_hud())
	EventBus.quest_updated.connect(func(_q): refresh_hud())
	EventBus.quest_completed.connect(func(_q, _t): refresh_hud())
	EventBus.notification_pushed.connect(_on_notification_pushed)
	EventBus.game_saved.connect(_on_game_saved)


# =====================================================================
# 1. 古风沉浸式主菜单（完整呈现左侧云海仙亭剑修原画，右侧精致墨金书卷铭牌）
# =====================================================================
func _build_main_menu() -> void:
	main_menu_root = Control.new()
	main_menu_root.anchor_right = 1.0
	main_menu_root.anchor_bottom = 1.0
	add_child(main_menu_root)

	if ResourceLoader.exists("res://assets/ui/title_bg.png"):
		var bg_tex := TextureRect.new()
		bg_tex.texture = load("res://assets/ui/title_bg.png")
		bg_tex.anchor_right = 1.0
		bg_tex.anchor_bottom = 1.0
		bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		main_menu_root.add_child(bg_tex)
		var shade_overlay := ColorRect.new()
		shade_overlay.color = Color(0.03, 0.06, 0.09, 0.22)
		shade_overlay.anchor_right = 1.0
		shade_overlay.anchor_bottom = 1.0
		main_menu_root.add_child(shade_overlay)
	else:
		var bg := ColorRect.new()
		bg.color = Color(0.06, 0.09, 0.12, 0.96)
		bg.anchor_right = 1.0
		bg.anchor_bottom = 1.0
		main_menu_root.add_child(bg)

	var card := PanelContainer.new()
	card.anchor_left = 1.0
	card.anchor_right = 1.0
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -450
	card.offset_right = -48
	card.offset_top = -248
	card.offset_bottom = 248
	main_menu_root.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	var seal_row := HBoxContainer.new()
	seal_row.alignment = BoxContainer.ALIGNMENT_CENTER
	seal_row.add_child(UITheme.make_seal_label("九州灵域 · 青云凡尘篇", Color(0.46, 0.20, 0.18, 0.92)))
	vbox.add_child(seal_row)

	var title := Label.new()
	title.text = "凡 尘 问 仙"
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color(0.92, 0.82, 0.56))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var poem := Label.new()
	poem.text = "一介凡胎入青云，积灵石、习百艺、探古洞\n逆旅争渡，拾阶问长生"
	poem.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	poem.add_theme_font_size_override("font_size", 13)
	poem.add_theme_color_override("font_color", Color(0.74, 0.82, 0.78))
	vbox.add_child(poem)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	var form_vb := VBoxContainer.new()
	form_vb.add_theme_constant_override("separation", 8)
	var row_name := HBoxContainer.new()
	var lbl_n := Label.new()
	lbl_n.text = "道号姓名"
	lbl_n.custom_minimum_size = Vector2(78, 0)
	lbl_n.add_theme_font_size_override("font_size", 14)
	row_name.add_child(lbl_n)
	name_input = LineEdit.new()
	name_input.text = "韩立凡"
	name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_name.add_child(name_input)
	form_vb.add_child(row_name)

	var row_diff := HBoxContainer.new()
	var lbl_d := Label.new()
	lbl_d.text = "仙途磨砺"
	lbl_d.custom_minimum_size = Vector2(78, 0)
	lbl_d.add_theme_font_size_override("font_size", 14)
	row_diff.add_child(lbl_d)
	diff_option = OptionButton.new()
	diff_option.add_item("休闲 · 逍遥凡尘", 0)
	diff_option.add_item("标准 · 凡人问道", 1)
	diff_option.add_item("硬核 · 弱肉强食", 2)
	diff_option.selected = 1
	diff_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_diff.add_child(diff_option)
	form_vb.add_child(row_diff)
	vbox.add_child(form_vb)

	var btn_new := Button.new()
	btn_new.text = "踏 入 凡 尘（开始新游戏）"
	btn_new.custom_minimum_size = Vector2(0, 42)
	btn_new.pressed.connect(_on_start_new_game_pressed)
	vbox.add_child(btn_new)

	btn_continue = Button.new()
	btn_continue.text = "再 续 仙 缘（继续最近进度）"
	btn_continue.custom_minimum_size = Vector2(0, 38)
	btn_continue.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		continue_latest_requested.emit()
	)
	vbox.add_child(btn_continue)

	var btn_load := Button.new()
	btn_load.text = "仙 途 玉 牒（读取存档槽）"
	btn_load.custom_minimum_size = Vector2(0, 36)
	btn_load.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		open_load_menu_requested.emit()
	)
	vbox.add_child(btn_load)

	var btn_quit := Button.new()
	btn_quit.text = "归 隐 山 林（退出）"
	btn_quit.pressed.connect(func(): get_tree().quit())
	vbox.add_child(btn_quit)

	refresh_main_menu_state()


func refresh_main_menu_state() -> void:
	if btn_continue != null:
		btn_continue.disabled = not SaveManager.has_any_save()


func show_main_menu(visible_flag: bool) -> void:
	main_menu_root.visible = visible_flag
	hud_root.visible = not visible_flag
	if visible_flag:
		refresh_main_menu_state()
		TimeManager.paused = true
		AudioManager.play_bgm("title")


func _on_start_new_game_pressed() -> void:
	AudioManager.play_sfx("breakthrough")
	var diffs := ["casual", "standard", "hardcore"]
	var d: String = diffs[clampi(diff_option.selected, 0, 2)]
	show_main_menu(false)
	GameState.start_new_game(name_input.text, d)
	refresh_hud()


# =====================================================================
# 2. 古风精简 HUD：左上角色立绘与气血灵力修为、右上实时小地图与时辰、底部纯图标快捷栏
# =====================================================================
func _build_hud() -> void:
	hud_root = Control.new()
	hud_root.anchor_right = 1.0
	hud_root.anchor_bottom = 1.0
	hud_root.mouse_filter = Control.MOUSE_FILTER_PASS
	hud_root.visible = false
	add_child(hud_root)

	# --- 左上：古风角色头像状态牌 ---
	var left_panel := PanelContainer.new()
	left_panel.position = Vector2(14, 14)
	left_panel.custom_minimum_size = Vector2(368, 126)
	hud_root.add_child(left_panel)

	var left_hb := HBoxContainer.new()
	left_hb.add_theme_constant_override("separation", 10)
	left_panel.add_child(left_hb)

	var port_frame := PanelContainer.new()
	port_frame.custom_minimum_size = Vector2(82, 82)
	port_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var p_sb := StyleBoxFlat.new()
	p_sb.bg_color = Color(0.08, 0.11, 0.14, 1.0)
	p_sb.border_color = Color(0.76, 0.64, 0.36, 0.95)
	p_sb.set_border_width_all(2)
	p_sb.set_content_margin_all(3)
	port_frame.add_theme_stylebox_override("panel", p_sb)
	player_portrait_rect = TextureRect.new()
	player_portrait_rect.custom_minimum_size = Vector2(72, 72)
	player_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	player_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	port_frame.add_child(player_portrait_rect)
	left_hb.add_child(port_frame)

	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 4)
	left_hb.add_child(lv)

	var id_row := HBoxContainer.new()
	id_row.add_theme_constant_override("separation", 6)
	lbl_name_age = Label.new()
	lbl_name_age.add_theme_font_size_override("font_size", 14)
	lbl_name_age.add_theme_color_override("font_color", Color(0.95, 0.89, 0.72))
	lbl_name_age.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_row.add_child(lbl_name_age)
	var seal_p := UITheme.make_seal_label("凡人", Color(0.24, 0.42, 0.40, 0.95))
	seal_realm_label = seal_p.get_child(0) as Label
	id_row.add_child(seal_p)
	lv.add_child(id_row)

	bar_hp = _make_stat_bar(lv, Color(0.68, 0.24, 0.22))
	lbl_hp = bar_hp.get_child(0) as Label
	bar_mp = _make_stat_bar(lv, Color(0.24, 0.48, 0.66))
	lbl_mp = bar_mp.get_child(0) as Label
	bar_exp = _make_stat_bar(lv, Color(0.28, 0.58, 0.48))
	lbl_exp = bar_exp.get_child(0) as Label

	var cur_row := HBoxContainer.new()
	cur_row.add_theme_constant_override("separation", 5)
	if ResourceLoader.exists("res://assets/icons/stone_low.png"):
		var sic := TextureRect.new()
		sic.texture = load("res://assets/icons/stone_low.png")
		sic.custom_minimum_size = Vector2(18, 18)
		sic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cur_row.add_child(sic)
	lbl_currency = Label.new()
	lbl_currency.add_theme_font_size_override("font_size", 12)
	lbl_currency.add_theme_color_override("font_color", Color(0.70, 0.90, 0.84))
	cur_row.add_child(lbl_currency)
	lv.add_child(cur_row)

	# --- 右上：实时小地图 + 时辰灵气 + 精简古风卷签导航 + 任务追踪 ---
	var right_box := VBoxContainer.new()
	right_box.anchor_left = 1.0
	right_box.anchor_right = 1.0
	right_box.offset_left = -286
	right_box.offset_top = 14
	right_box.offset_right = -14
	right_box.offset_bottom = 420
	right_box.add_theme_constant_override("separation", 8)
	hud_root.add_child(right_box)

	var map_card := PanelContainer.new()
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 5)
	map_card.add_child(mv)

	lbl_location_qi = Label.new()
	lbl_location_qi.add_theme_font_size_override("font_size", 13)
	lbl_location_qi.add_theme_color_override("font_color", Color(0.92, 0.84, 0.58))
	lbl_location_qi.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(lbl_location_qi)

	minimap = MinimapWidget.new()
	minimap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mv.add_child(minimap)

	lbl_time_weather = Label.new()
	lbl_time_weather.add_theme_font_size_override("font_size", 11)
	lbl_time_weather.add_theme_color_override("font_color", Color(0.74, 0.84, 0.82))
	lbl_time_weather.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(lbl_time_weather)

	# 两行紧凑古风功能印签，绝不拥挤溢出
	var nav_grid := GridContainer.new()
	nav_grid.columns = 4
	nav_grid.add_theme_constant_override("h_separation", 4)
	nav_grid.add_theme_constant_override("v_separation", 4)
	var nav_defs := [
		["修炼", "cultivation", "打坐与破境 [C]"],
		["功法", "techniques", "功法玉简与法术 [G]"],
		["法囊", "inventory", "储物袋与装备 [B]"],
		["百艺", "crafting", "炼丹/炼器/制符 [K]"],
		["纪事", "quests", "仙途任务志 [L]"],
		["舆图", "map", "青云凡域舆图 [M]"],
		["玉牒", "system", "存档与设置 [Esc]"]
	]
	for nd in nav_defs:
		var b := Button.new()
		b.text = nd[0]
		b.tooltip_text = nd[2]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 12)
		var tkey: String = nd[1]
		b.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			open_tab_requested.emit(tkey)
		)
		nav_grid.add_child(b)
	mv.add_child(nav_grid)
	right_box.add_child(map_card)

	var quest_panel := PanelContainer.new()
	quest_panel.add_theme_stylebox_override("panel", UITheme.make_xuan_panel_style())
	var quest_box := VBoxContainer.new()
	quest_box.add_theme_constant_override("separation", 4)
	quest_panel.add_child(quest_box)
	lbl_quest_caption = UITheme.make_section_caption("下一步")
	lbl_quest_caption.add_theme_font_size_override("font_size", 12)
	lbl_quest_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	quest_box.add_child(lbl_quest_caption)
	lbl_quest_tracker = Label.new()
	lbl_quest_tracker.add_theme_font_size_override("font_size", 15)
	lbl_quest_tracker.add_theme_color_override("font_color", Color("f6e8ca"))
	lbl_quest_tracker.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_box.add_child(lbl_quest_tracker)
	right_box.add_child(quest_panel)

	# --- 底部中央：纯图标古风斗法快捷栏（带快捷键角标与悬浮详情）---
	var bottom_panel := PanelContainer.new()
	bottom_panel.anchor_left = 0.5
	bottom_panel.anchor_right = 0.5
	bottom_panel.anchor_top = 1.0
	bottom_panel.anchor_bottom = 1.0
	bottom_panel.offset_left = -255
	bottom_panel.offset_right = 255
	bottom_panel.offset_top = -76
	bottom_panel.offset_bottom = -12
	hud_root.add_child(bottom_panel)

	hotbar_hbox = HBoxContainer.new()
	hotbar_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hotbar_hbox.add_theme_constant_override("separation", 8)
	bottom_panel.add_child(hotbar_hbox)

	# 底部消息轻提示流
	toast_vbox = VBoxContainer.new()
	toast_vbox.anchor_left = 0.5
	toast_vbox.anchor_right = 0.5
	toast_vbox.anchor_top = 1.0
	toast_vbox.anchor_bottom = 1.0
	toast_vbox.offset_left = -280
	toast_vbox.offset_right = 280
	toast_vbox.offset_top = -205
	toast_vbox.offset_bottom = -86
	toast_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_vbox.alignment = BoxContainer.ALIGNMENT_END
	hud_root.add_child(toast_vbox)

	autosave_badge = UITheme.make_seal_label("已自动存档", Color("263b34"))
	autosave_badge.name = "AutosaveBadge"
	autosave_badge.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	autosave_badge.offset_left = 16
	autosave_badge.offset_top = -40
	autosave_badge.offset_right = 108
	autosave_badge.offset_bottom = -13
	autosave_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	autosave_badge.hide()
	hud_root.add_child(autosave_badge)


func _make_stat_bar(parent: Node, fill_col: Color) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 17)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.08, 0.10, 0.92)
	bg.border_color = Color(0.38, 0.36, 0.26, 0.8)
	bg.set_border_width_all(1)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fg)

	var lbl := Label.new()
	lbl.anchor_right = 1.0
	lbl.anchor_bottom = 1.0
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	pb.add_child(lbl)
	parent.add_child(pb)
	return pb


func refresh_hud() -> void:
	if not GameState.is_in_game or hud_root == null:
		return
	if player_portrait_rect != null:
		var p_path := "res://assets/portraits/player_cultivator.png" if GameState.get_realm_order() >= 1 else "res://assets/portraits/player_mortal.png"
		if ResourceLoader.exists(p_path):
			player_portrait_rect.texture = load(p_path)

	var rdata := GameState.get_realm_data()
	var rname: String = str(rdata.get("name", "凡人"))
	var age_y := int(GameState.get_age_years())
	var max_y := int(rdata.get("lifespan_years", 65))
	lbl_name_age.text = "%s · 骨龄 %d/%d载" % [GameState.player_name, age_y, max_y]
	seal_realm_label.text = rname

	var mhp := GameState.get_max_hp()
	bar_hp.max_value = mhp
	bar_hp.value = GameState.hp
	lbl_hp.text = ("气血 %d/%d (+盾%d)" % [GameState.hp, mhp, GameState.shield_hp]) if GameState.shield_hp > 0 else ("气血 %d / %d" % [GameState.hp, mhp])

	var mmp := maxi(1, GameState.get_max_mp())
	bar_mp.max_value = mmp
	bar_mp.value = GameState.mp
	lbl_mp.text = ("灵力 %d/%d · 神识%d" % [GameState.mp, GameState.get_max_mp(), GameState.get_spirit_sense()]) if GameState.get_realm_order() >= 1 else ("凡胎未辟气海 · 神识%d" % GameState.get_spirit_sense())

	var mexp := float(rdata.get("max_exp", 100))
	bar_exp.max_value = mexp
	bar_exp.value = GameState.cultivation_exp
	lbl_exp.text = ("修为圆满 · 可按C破境" if (CultivationSystem.is_at_realm_cap() and GameState.active_technique_id != "") else ("修为 %.0f / %.0f" % [GameState.cultivation_exp, mexp]))

	lbl_currency.text = "%s  |  %s" % [InventorySystem.format_currency(), CultivationSystem.get_spirit_root_summary()]

	var tsum := TimeManager.get_time_summary()
	lbl_time_weather.text = str(tsum.get("formatted", ""))

	var mcfg := DataManager.get_map(GameState.current_map_id)
	lbl_location_qi.text = "%s · 灵气 %.2f" % [mcfg.get("name", ""), GameState.get_current_ambient_qi()]
	var guidance := QuestSystem.get_hud_guidance()
	var next_exit := minimap.set_task_destination(str(guidance.get("map", "")))
	lbl_quest_caption.text = "下一步" if guidance.is_empty() else ("下一步  ·  %s" % guidance["title"])
	lbl_quest_tracker.text = next_exit if not next_exit.is_empty() else str(guidance.get("step", "自由探索 · 纪事 [L]"))

	_refresh_icon_hotbar()


func _refresh_icon_hotbar() -> void:
	for c in hotbar_hbox.get_children():
		c.queue_free()

	# 1. 武器/飞剑
	var w_id: String = str(GameState.equipment.get("weapon", ""))
	var w_icon: String = str(DataManager.get_item(w_id).get("icon", "res://assets/icons/sword_iron.png")) if w_id != "" else "res://assets/icons/sword_iron.png"
	var w_tip := "左键 / J：凡武劈砍" if w_id == "" else ("左键 / J：" + str(DataManager.get_item(w_id).get("name", "")))
	hotbar_hbox.add_child(_make_hotbar_cell("左键", w_icon, 0, w_tip))

	# 2. 五行法术 [1][2][3]
	for i in range(3):
		var sk_id: String = str(GameState.equipped_spells[i])
		var sk_cfg := DataManager.get_skill(sk_id) if sk_id != "" else {}
		var s_icon: String = str(sk_cfg.get("sprite", "")) if sk_id != "" else ""
		var s_tip := ("按键 %d：【%s】\n%s" % [i + 1, sk_cfg.get("name", ""), sk_cfg.get("description", "")]) if sk_id != "" else ("法术槽 %d（空，参悟五行功法后解锁）" % (i + 1))
		hotbar_hbox.add_child(_make_hotbar_cell(str(i + 1), s_icon, 0, s_tip))

	# 3. 灵符 [Q]
	var tal_id: String = str(GameState.equipment.get("talisman", ""))
	var tal_cnt := InventorySystem.get_item_count(tal_id) if tal_id != "" else 0
	var tal_icon: String = str(DataManager.get_item(tal_id).get("icon", "")) if tal_id != "" else ""
	hotbar_hbox.add_child(_make_hotbar_cell("Q", tal_icon, tal_cnt, "按键 Q：激发快捷灵符"))

	# 4. 护身法器 [R]
	var def_id: String = str(GameState.equipment.get("defense_artifact", ""))
	var def_icon: String = str(DataManager.get_item(def_id).get("icon", "")) if def_id != "" else ""
	hotbar_hbox.add_child(_make_hotbar_cell("R", def_icon, 0, "按键 R：催动防御法器护罩"))

	# 5. 御风遁术 [Shift]
	hotbar_hbox.add_child(_make_hotbar_cell("遁", "res://assets/icons/talisman_speed.png", 0, "Shift：御风遁术 / 闪避"))

	# 6. 快捷恢复丹药 [F]
	var heal_cnt := InventorySystem.get_item_count("pill_huichun") + InventorySystem.get_item_count("zhixue_herb")
	var heal_icon := "res://assets/icons/pill_heal.png" if InventorySystem.get_item_count("pill_huichun") > 0 else "res://assets/icons/herb_common.png"
	hotbar_hbox.add_child(_make_hotbar_cell("F", heal_icon, heal_cnt, "按键 F：服用回春丹或止血草"))


func _make_hotbar_cell(key_tag: String, icon_path: String, count: int, tip: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(46, 46)
	p.tooltip_text = tip
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.12, 0.15, 0.94)
	sb.border_color = Color(0.68, 0.58, 0.34, 0.90) if icon_path != "" else Color(0.32, 0.38, 0.40, 0.65)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(2)
	p.add_theme_stylebox_override("panel", sb)

	var box := Control.new()
	box.custom_minimum_size = Vector2(40, 40)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(box)

	if icon_path != "" and ResourceLoader.exists(icon_path):
		var tr := TextureRect.new()
		tr.texture = load(icon_path)
		tr.position = Vector2(5, 5)
		tr.size = Vector2(30, 30)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(tr)

	var kl := Label.new()
	kl.text = key_tag
	kl.position = Vector2(2, 0)
	kl.add_theme_font_size_override("font_size", 10)
	kl.add_theme_color_override("font_color", Color(0.88, 0.78, 0.48))
	kl.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.07, 1.0))
	kl.add_theme_constant_override("outline_size", 2)
	kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(kl)

	if count > 0:
		var cl := Label.new()
		cl.text = str(count)
		cl.position = Vector2(18, 24)
		cl.size = Vector2(20, 14)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cl.add_theme_font_size_override("font_size", 10)
		cl.add_theme_color_override("font_color", Color(0.95, 0.93, 0.84))
		cl.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.07, 1.0))
		cl.add_theme_constant_override("outline_size", 2)
		cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(cl)

	return p


func _on_game_saved(slot: int) -> void:
	if slot != 0 or autosave_badge == null or not GameState.is_in_game:
		return
	if _autosave_tween != null and _autosave_tween.is_valid():
		_autosave_tween.kill()
	autosave_badge.modulate.a = 1.0
	autosave_badge.show()
	_autosave_tween = autosave_badge.create_tween()
	_autosave_tween.tween_interval(1.6)
	_autosave_tween.tween_property(autosave_badge, "modulate:a", 0.0, 0.35)
	_autosave_tween.tween_callback(autosave_badge.hide)


func _on_notification_pushed(msg: String, color_type: String) -> void:
	if toast_vbox == null:
		return
	while toast_vbox.get_child_count() >= 3:
		var old_child := toast_vbox.get_child(0)
		toast_vbox.remove_child(old_child)
		old_child.queue_free()

	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := Label.new()
	lbl.text = msg
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 13)
	var col := Color(0.90, 0.88, 0.80)
	match color_type:
		"good":
			col = Color(0.62, 0.88, 0.68)
		"warn":
			col = Color(0.92, 0.78, 0.44)
		"danger":
			col = Color(0.90, 0.46, 0.42)
	lbl.add_theme_color_override("font_color", col)
	p.add_child(lbl)
	toast_vbox.add_child(p)

	var tw := p.create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.55)
	tw.tween_callback(p.queue_free)
