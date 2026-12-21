class_name SystemWindows
extends Control
## 古风独立功能界面总成：修炼(丹田周天)、功法(玉简法阁)、储物袋(6x6品质图标格+装备)、修仙百艺(丹/器/符独立工坊)、任务书卷、舆图与玉牒存档

signal window_visibility_changed(is_open: bool)
signal return_to_main_menu_requested()

var current_tab: String = ""
var current_craft_cat: String = "alchemy"
var selected_inv_index: int = -1
var selected_recipe_id: String = ""
var selected_quest_id: String = ""
var use_stone_guard_breakthrough: bool = true
var load_only_mode: bool = false

var root_panel: PanelContainer
var tab_bar_hbox: HBoxContainer
var body_host: Control


func _ready() -> void:
	anchor_right = 1.0
	anchor_bottom = 1.0
	theme = UITheme.get_xianxia_theme()
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.06, 0.62)
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	add_child(dim)

	root_panel = PanelContainer.new()
	root_panel.anchor_left = 0.5
	root_panel.anchor_right = 0.5
	root_panel.anchor_top = 0.5
	root_panel.anchor_bottom = 0.5
	root_panel.offset_left = -500
	root_panel.offset_right = 500
	root_panel.offset_top = -300
	root_panel.offset_bottom = 300
	add_child(root_panel)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 10)
	root_panel.add_child(main_vb)

	tab_bar_hbox = HBoxContainer.new()
	tab_bar_hbox.add_theme_constant_override("separation", 6)
	main_vb.add_child(tab_bar_hbox)

	main_vb.add_child(HSeparator.new())

	body_host = VBoxContainer.new()
	body_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vb.add_child(body_host)


func open_tab(tab_name: String, from_main_menu_load: bool = false) -> void:
	load_only_mode = from_main_menu_load
	if visible and current_tab == tab_name and not from_main_menu_load:
		close_window()
		return
	current_tab = tab_name
	if tab_name == "crafting":
		if GameState.nearby_station == "alchemy_furnace":
			current_craft_cat = "alchemy"
		elif GameState.nearby_station == "forging_anvil":
			current_craft_cat = "forging"
	visible = true
	window_visibility_changed.emit(true)
	refresh_current_tab()


func close_window() -> void:
	visible = false
	current_tab = ""
	load_only_mode = false
	window_visibility_changed.emit(false)


func refresh_current_tab() -> void:
	if not visible:
		return
	_rebuild_top_tabs()
	for ch in body_host.get_children():
		body_host.remove_child(ch)
		ch.queue_free()

	match current_tab:
		"cultivation":
			_build_cultivation_view()
		"techniques":
			_build_techniques_view()
		"inventory":
			_build_inventory_view()
		"crafting":
			_build_crafting_view()
		"quests":
			_build_quests_view()
		"map":
			_build_map_view()
		"system":
			_build_system_view()


func _rebuild_top_tabs() -> void:
	for ch in tab_bar_hbox.get_children():
		ch.queue_free()

	if not load_only_mode:
		var tabs := [
			["cultivation", "吐纳修炼 [C]"],
			["techniques", "功法玉简 [G]"],
			["inventory", "储物法囊 [B]"],
			["crafting", "百艺工坊 [K]"],
			["quests", "仙途纪事 [L]"],
			["map", "山河舆图 [M]"],
			["system", "玉牒设置 [Esc]"]
		]
		for td in tabs:
			var key: String = td[0]
			var b := Button.new()
			b.text = td[1]
			b.add_theme_font_size_override("font_size", 13)
			if key == current_tab:
				var active_sb := StyleBoxFlat.new()
				active_sb.bg_color = Color(0.20, 0.34, 0.34, 0.98)
				active_sb.border_color = Color(0.88, 0.74, 0.40, 1.0)
				active_sb.set_border_width_all(2)
				active_sb.set_corner_radius_all(3)
				active_sb.content_margin_left = 10
				active_sb.content_margin_right = 10
				active_sb.content_margin_top = 5
				active_sb.content_margin_bottom = 5
				b.add_theme_stylebox_override("normal", active_sb)
			b.pressed.connect(func():
				AudioManager.play_sfx("ui_click")
				current_tab = key
				refresh_current_tab()
			)
			tab_bar_hbox.add_child(b)
	else:
		var t := Label.new()
		t.text = "仙途玉牒 · 择取过往存档"
		t.add_theme_font_size_override("font_size", 18)
		t.add_theme_color_override("font_color", Color(0.92, 0.82, 0.54))
		tab_bar_hbox.add_child(t)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_bar_hbox.add_child(spacer)

	var close_b := Button.new()
	close_b.text = "合卷 [Esc]"
	close_b.add_theme_font_size_override("font_size", 13)
	close_b.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		close_window()
	)
	tab_bar_hbox.add_child(close_b)


# =====================================================================
# 1. 修炼独立界面：左·丹田周天八卦灵根图阵  |  右·吐纳闭关与破境祭坛
# =====================================================================
func _build_cultivation_view() -> void:
	var rdata := GameState.get_realm_data()
	var rate_base := CultivationSystem.calculate_cultivation_rate_per_shichen(false)
	var rate_stone := CultivationSystem.calculate_cultivation_rate_per_shichen(true)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 16)
	body_host.add_child(split)

	# 左侧：丹田周天视觉阵图 + 灵根珠印
	var left_p := PanelContainer.new()
	left_p.custom_minimum_size = Vector2(360, 0)
	left_p.add_theme_stylebox_override("panel", UITheme.make_xuan_panel_style())
	var lv := VBoxContainer.new()
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	lv.add_theme_constant_override("separation", 10)
	left_p.add_child(lv)

	var realm_row := HBoxContainer.new()
	realm_row.alignment = BoxContainer.ALIGNMENT_CENTER
	realm_row.add_child(UITheme.make_seal_label(str(rdata.get("name", "凡人")), Color(0.22, 0.42, 0.40, 0.95)))
	lv.add_child(realm_row)

	var dantian_box := CenterContainer.new()
	var d_holder := Control.new()
	d_holder.custom_minimum_size = Vector2(236, 236)
	if ResourceLoader.exists("res://assets/ui/ui_dantian_bg.png"):
		var d_tex := TextureRect.new()
		d_tex.texture = load("res://assets/ui/ui_dantian_bg.png")
		d_tex.anchor_right = 1.0
		d_tex.anchor_bottom = 1.0
		d_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		d_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		d_holder.add_child(d_tex)
	var center_l := Label.new()
	center_l.text = "%s\n%.0f / %.0f" % [rdata.get("major_realm", "凡人"), GameState.cultivation_exp, float(rdata.get("max_exp", 100))]
	center_l.anchor_right = 1.0
	center_l.anchor_bottom = 1.0
	center_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	center_l.add_theme_font_size_override("font_size", 14)
	center_l.add_theme_color_override("font_color", Color(0.94, 0.88, 0.68))
	d_holder.add_child(center_l)
	dantian_box.add_child(d_holder)
	lv.add_child(dantian_box)

	# 灵根珠印横排
	var root_hb := HBoxContainer.new()
	root_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	root_hb.add_theme_constant_override("separation", 6)
	if not GameState.spirit_root_awakened:
		root_hb.add_child(UITheme.make_seal_label("灵根未测（请往后山古祠）", Color(0.28, 0.30, 0.32, 0.9)))
	else:
		for r in GameState.spirit_roots:
			var el: Dictionary = DataManager.spirit_elements.get(r, {})
			var c := Color.html(str(el.get("color", "#6BB384"))).darkened(0.45)
			root_hb.add_child(UITheme.make_seal_label(str(el.get("name", r)), c))
	lv.add_child(root_hb)

	var tier_l := Label.new()
	tier_l.text = "%s · 丹效 %.2fx · 寿元 %.1f / %d 载" % [
		GameState.spirit_root_tier_title,
		CultivationSystem.get_pill_absorption_multiplier(),
		GameState.get_age_years(),
		int(rdata.get("lifespan_years", 65))
	]
	tier_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tier_l.add_theme_font_size_override("font_size", 13)
	lv.add_child(tier_l)
	split.add_child(left_p)

	# 右侧：环境灵气吐纳 + 破境祭坛 + 个人洞府状态
	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.add_theme_constant_override("separation", 12)
	split.add_child(right_vb)

	var env_p := PanelContainer.new()
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 8)
	env_p.add_child(ev)

	var env_t := Label.new()
	env_t.text = "引气吐纳 · 灵气效率"
	env_t.add_theme_font_size_override("font_size", 17)
	env_t.add_theme_color_override("font_color", Color(0.92, 0.82, 0.54))
	ev.add_child(env_t)

	var tech_name := "未运转功法"
	if GameState.active_technique_id != "":
		tech_name = str(DataManager.get_technique(GameState.active_technique_id).get("name", ""))
	var env_info := Label.new()
	env_info.text = "主修功法：%s   |   当前地脉灵气：%.2f\n自然吐纳：+%.1f 修为/时辰   |   灵石催化：+%.1f 修为/时辰" % [
		tech_name, GameState.get_current_ambient_qi(), float(rate_base["rate"]), float(rate_stone["rate"])
	]
	env_info.add_theme_font_size_override("font_size", 14)
	ev.add_child(env_info)

	var med_hb := HBoxContainer.new()
	med_hb.add_theme_constant_override("separation", 10)
	var b1 := Button.new()
	b1.text = "吐纳二时辰"
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b1.custom_minimum_size = Vector2(0, 38)
	b1.pressed.connect(func(): CultivationSystem.meditate(2, false); refresh_current_tab())
	med_hb.add_child(b1)

	var b2 := Button.new()
	b2.text = "灵石助修 (+65%)"
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b2.custom_minimum_size = Vector2(0, 38)
	b2.pressed.connect(func(): CultivationSystem.meditate(2, true); refresh_current_tab())
	med_hb.add_child(b2)

	var b3 := Button.new()
	b3.text = "闭关六时辰"
	b3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b3.custom_minimum_size = Vector2(0, 38)
	b3.pressed.connect(func(): CultivationSystem.meditate(6, true); refresh_current_tab())
	med_hb.add_child(b3)
	ev.add_child(med_hb)
	right_vb.add_child(env_p)

	# 破境祭坛面板
	var brk_p := PanelContainer.new()
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 8)
	brk_p.add_child(bv)

	var bt := Label.new()
	bt.text = "境界瓶颈 · 破关斩枷"
	bt.add_theme_font_size_override("font_size", 17)
	bt.add_theme_color_override("font_color", Color(0.92, 0.82, 0.54))
	bv.add_child(bt)

	var chance_val := CultivationSystem.calculate_breakthrough_chance(use_stone_guard_breakthrough)
	var chance_bar := ProgressBar.new()
	chance_bar.max_value = 100.0
	chance_bar.value = chance_val * 100.0
	chance_bar.custom_minimum_size = Vector2(0, 22)
	bv.add_child(chance_bar)

	var chk := CheckBox.new()
	chk.text = "消耗 2 枚下品灵石布护脉阵（破境成功率 +10%）"
	chk.button_pressed = use_stone_guard_breakthrough
	chk.toggled.connect(func(v): use_stone_guard_breakthrough = v; refresh_current_tab())
	bv.add_child(chk)

	var b_brk := Button.new()
	b_brk.text = "冲击下一境界（当前成功率 %d%%）" % int(round(chance_val * 100.0))
	b_brk.custom_minimum_size = Vector2(0, 42)
	b_brk.disabled = not CultivationSystem.is_at_realm_cap()
	b_brk.pressed.connect(func(): CultivationSystem.attempt_breakthrough(use_stone_guard_breakthrough); refresh_current_tab())
	bv.add_child(b_brk)
	right_vb.add_child(brk_p)

	var ab_p := PanelContainer.new()
	ab_p.add_theme_stylebox_override("panel", UITheme.make_xuan_panel_style())
	var ab_l := Label.new()
	ab_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ab_l.add_theme_font_size_override("font_size", 13)
	if bool(GameState.personal_abode.get("unlocked", false)):
		ab_l.text = "个人洞府【%s】已开启：聚灵阵 %d 阶（洞府内灵气 +0.25）· 灵田 %d 垄 · 专属紫金丹房已启用" % [
			GameState.personal_abode.get("name", "太虚小筑"),
			int(GameState.personal_abode.get("spirit_array_level", 1)),
			int(GameState.personal_abode.get("herb_field_slots", 2))
		]
	else:
		ab_l.text = "个人洞府：通关隐雾山脉【古修洞府】并承继太虚祭坛道统后，即可将古洞收为专属修炼洞府。"
	ab_p.add_child(ab_l)
	right_vb.add_child(ab_p)


# =====================================================================
# 2. 功法独立界面（玉简法阁 + 三槽五行法术神通装配）
# =====================================================================
func _build_techniques_view() -> void:
	var vb := VBoxContainer.new()
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 12)
	body_host.add_child(vb)

	var title := Label.new()
	title.text = "功法玉简阁（切换主修功法以契合自身灵根）"
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color(0.92, 0.82, 0.54))
	vb.add_child(title)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	vb.add_child(grid)

	if GameState.learned_techniques.is_empty():
		var empty_p := PanelContainer.new()
		empty_p.add_theme_stylebox_override("panel", UITheme.make_xuan_panel_style())
		var el := Label.new()
		el.text = "尚未参悟任何修仙功法。\n请先在青石村采摘止血草，前往后山残破古祠救助玄尘道人，获赠《引气诀》玉简！"
		empty_p.add_child(el)
		grid.add_child(empty_p)
	else:
		for tid_var in GameState.learned_techniques:
			var tid: String = str(tid_var)
			var tcfg := DataManager.get_technique(tid)
			var is_cur: bool = (GameState.active_technique_id == tid)
			var mult := CultivationSystem.get_technique_affinity_multiplier(tid)

			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.add_theme_stylebox_override("panel", UITheme.make_xuan_panel_style())
			var cv := VBoxContainer.new()
			cv.add_theme_constant_override("separation", 6)
			card.add_child(cv)

			var head := HBoxContainer.new()
			var tn := Label.new()
			tn.text = str(tcfg.get("name", tid))
			tn.add_theme_font_size_override("font_size", 16)
			tn.add_theme_color_override("font_color", Color(0.94, 0.86, 0.56))
			tn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			head.add_child(tn)
			head.add_child(UITheme.make_seal_label(str(tcfg.get("grade", "凡阶")), Color(0.24, 0.42, 0.42)))
			cv.add_child(head)

			var td := Label.new()
			td.text = "契合吐纳倍率：%.2fx\n%s" % [mult, str(tcfg.get("description", ""))]
			td.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			td.add_theme_font_size_override("font_size", 13)
			cv.add_child(td)

			var btn := Button.new()
			btn.text = "当前主修运转中" if is_cur else "切换为主修功法"
			btn.disabled = is_cur
			var tcopy: String = tid
			btn.pressed.connect(func():
				CultivationSystem.set_active_technique(tcopy)
				AudioManager.play_sfx("meditate")
				refresh_current_tab()
			)
			cv.add_child(btn)
			grid.add_child(card)

	# 底部五行法术神通装配栏
	var sp_panel := PanelContainer.new()
	var sp_vb := VBoxContainer.new()
	sp_vb.add_theme_constant_override("separation", 6)
	sp_panel.add_child(sp_vb)
	var sp_h := Label.new()
	sp_h.text = "五行法术快捷槽装配（对应战斗按键 1 / 2 / 3）"
	sp_h.add_theme_color_override("font_color", Color(0.90, 0.82, 0.56))
	sp_vb.add_child(sp_h)

	var sp_row := HBoxContainer.new()
	sp_row.add_theme_constant_override("separation", 10)
	for sk_var in GameState.unlocked_skills:
		var sk_id: String = str(sk_var)
		if sk_id in ["basic_slash", "flying_sword_basic", "wind_dash"]:
			continue
		var sk := DataManager.get_skill(sk_id)
		var sk_box := VBoxContainer.new()
		var sl := Label.new()
		sl.text = str(sk.get("name", sk_id))
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.add_theme_font_size_override("font_size", 13)
		sk_box.add_child(sl)
		var btn_r := HBoxContainer.new()
		for s_i in range(3):
			var b := Button.new()
			b.text = "[%d]" % (s_i + 1)
			b.add_theme_font_size_override("font_size", 12)
			var scopy: String = sk_id
			var idx_copy: int = s_i
			b.pressed.connect(func():
				GameState.equipped_spells[idx_copy] = scopy
				EventBus.player_stats_changed.emit()
				refresh_current_tab()
			)
			btn_r.add_child(b)
		sk_box.add_child(btn_r)
		sp_row.add_child(sk_box)
	sp_vb.add_child(sp_row)
	vb.add_child(sp_panel)


# =====================================================================
# 3. 储物法囊独立界面：左·角色装备槽与五阶灵石  |  右·6×6 品质图标格子 + 详览条
# =====================================================================
func _build_inventory_view() -> void:
	if selected_inv_index >= InventorySystem.slots.size():
		selected_inv_index = -1

	var title_row := HBoxContainer.new()
	var title := Label.new()
	title.text = "储物法囊"
	title.add_theme_font_size_override("font_size", 23)
	title.add_theme_color_override("font_color", Color("f5dc9f"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	title_row.add_child(UITheme.make_seal_label("灵石袋  %s" % InventorySystem.format_currency(), Color("263c37")))
	body_host.add_child(title_row)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	body_host.add_child(split)

	var outfit := _inventory_card(split, 202)
	outfit.add_child(UITheme.make_section_caption("随身装配"))
	var portrait_center := CenterContainer.new()
	var portrait := TextureRect.new()
	var path := "res://assets/portraits/player_cultivator.png" if GameState.get_realm_order() >= 1 else "res://assets/portraits/player_mortal.png"
	if ResourceLoader.exists(path):
		portrait.texture = load(path)
	portrait.custom_minimum_size = Vector2(78, 78)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait_center.add_child(portrait)
	outfit.add_child(portrait_center)

	var identity := _inventory_text(GameState.player_name, 16, Color("f4dfb0"))
	identity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outfit.add_child(identity)
	var stats := _inventory_text("攻击 %d · 防御 %d · 神识 %d\n气血 %d/%d · 灵力 %d/%d" % [
		GameState.get_attack(), GameState.get_defense(), GameState.get_spirit_sense(),
		GameState.hp, GameState.get_max_hp(), GameState.mp, GameState.get_max_mp()
	], 12, Color("bdcdc6"))
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outfit.add_child(stats)
	outfit.add_child(HSeparator.new())

	for def in [["weapon", "兵刃"], ["defense_artifact", "护身"], ["talisman", "灵符"]]:
		var slot: String = def[0]
		var item_id := str(GameState.equipment.get(slot, ""))
		var affixes: Dictionary = GameState.equipment_affixes.get(slot, {})
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var equipped := UITheme.make_slot_button(item_id, 1, affixes, false, 40)
		equipped.disabled = item_id.is_empty()
		equipped.pressed.connect(func():
			if slot == "talisman":
				GameState.equipment[slot] = ""
			elif InventorySystem.add_item(item_id, 1, affixes):
				GameState.equipment[slot] = ""
				GameState.equipment_affixes[slot] = {}
			GameState.recalculate_and_clamp_vitals(false)
			EventBus.equipment_changed.emit()
			refresh_current_tab()
		)
		row.add_child(equipped)
		var equip_name := "未装配" if item_id.is_empty() else str(DataManager.get_item(item_id).get("name", item_id))
		var note := _inventory_text("%s\n%s" % [def[1], equip_name], 12, Color("d1c5a6"))
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(note)
		outfit.add_child(row)

	var slots := _inventory_card(split, 359, true)
	slots.add_child(UITheme.make_section_caption("灵物  %02d / %d" % [InventorySystem.slots.size(), InventorySystem.MAX_SLOTS]))
	var grid_scroll := ScrollContainer.new()
	grid_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	grid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var grid := GridContainer.new()
	grid.columns = 6
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 7)
	grid_scroll.add_child(grid)
	slots.add_child(grid_scroll)

	for i in range(InventorySystem.MAX_SLOTS):
		if i >= InventorySystem.slots.size():
			var empty := UITheme.make_slot_button("", 0, {}, false, 48)
			empty.disabled = true
			grid.add_child(empty)
			continue
		var entry: Dictionary = InventorySystem.slots[i]
		var slot_button := UITheme.make_slot_button(str(entry["item_id"]), int(entry["count"]), entry.get("meta", {}), i == selected_inv_index, 48)
		slot_button.name = "InventorySlot%d" % i
		slot_button.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			selected_inv_index = i
			refresh_current_tab()
		)
		grid.add_child(slot_button)

	var detail := _inventory_card(split, 304)
	detail.add_child(UITheme.make_section_caption("灵物详览"))
	detail.add_child(HSeparator.new())
	if selected_inv_index < 0:
		detail.add_child(_inventory_text("请选择一件灵物", 17, Color("efdfbb")))
		detail.add_child(_inventory_text("点击左侧格子，这里会显示它的用途、来源和可执行的操作。", 14, Color("aebeb5")))
		return

	var selected: Dictionary = InventorySystem.slots[selected_inv_index]
	var item_id := str(selected["item_id"])
	var cfg := DataManager.get_item(item_id)
	var quality := str(cfg.get("quality", "凡品"))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	detail.add_child(head)
	var icon := UITheme.make_slot_button(item_id, int(selected["count"]), selected.get("meta", {}), true, 54)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(icon)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	names.add_child(_inventory_text(str(cfg.get("name", item_id)), 19, Color("f5dc9f")))
	names.add_child(_inventory_text("%s · 持有 %d" % [quality, int(selected["count"])], 13, UITheme.get_quality_color(quality).lightened(0.19)))

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_child(scroll)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 8)
	scroll.add_child(info)
	info.add_child(UITheme.make_section_caption("用途"))
	info.add_child(_inventory_text(str(cfg.get("usage", "无额外说明")), 14, Color("e9dcc0")))
	info.add_child(HSeparator.new())
	info.add_child(UITheme.make_section_caption("来源"))
	info.add_child(_inventory_text(str(cfg.get("source", "未知")), 13, Color("bacbc2")))
	var meta: Dictionary = selected.get("meta", {})
	if meta.has("summary"):
		info.add_child(UITheme.make_section_caption("炼器词条"))
		info.add_child(_inventory_text(str(meta["summary"]), 13, Color("e5cca1")))

	var verb := _get_item_action_verb(str(cfg.get("type", "")), cfg.get("effects", {}))
	if verb == "查看":
		detail.add_child(_inventory_text("此物可查看详情，不能直接使用。", 12, Color("aebeb5")))
	else:
		var item_index := selected_inv_index
		var use := Button.new()
		use.name = "InventoryUse"
		use.text = verb
		use.custom_minimum_size.y = 42
		UITheme.style_primary_action(use)
		use.pressed.connect(func():
			InventorySystem.use_item(item_index)
			if item_index >= InventorySystem.slots.size() or str(InventorySystem.slots[item_index]["item_id"]) != item_id:
				selected_inv_index = -1
			refresh_current_tab()
		)
		detail.add_child(use)


func _inventory_card(parent: HBoxContainer, minimum: float, grow: bool = false) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = minimum
	if grow:
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UITheme.make_xuan_panel_style())
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	panel.add_child(box)
	return box


func _inventory_text(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _get_item_action_verb(itype: String, effects: Dictionary) -> String:
	match itype:
		"currency":
			return "兑入灵石袋"
		"manual":
			return "贴额参悟"
		"weapon", "defense_artifact", "talisman":
			return "装配法器"
	if effects.has("cultivation_exp"):
		return "炼化灵物" if itype != "pill" else "服用丹药"
	for key in ["heal_hp", "heal_mp", "perm_spirit_sense", "breakthrough_buff", "cure_weakness"]:
		if effects.has(key):
			return "服用丹药" if itype == "pill" else "服用灵物"
	return "查看"


# =====================================================================
# 4. 修仙百艺独立工坊界面（炼丹鼎 / 炼器炉 / 制符案 视觉化工作台）
# =====================================================================
func _build_crafting_view() -> void:
	var vb := VBoxContainer.new()
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	body_host.add_child(vb)

	var mode_hb := HBoxContainer.new()
	mode_hb.add_theme_constant_override("separation", 10)
	for cd in [["alchemy", "岐黄炼丹房"], ["forging", "天工炼器炉"], ["talisman", "朱砂制符案"]]:
		var ck: String = cd[0]
		var b := Button.new()
		b.text = cd[1]
		b.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			current_craft_cat = ck
			selected_recipe_id = ""
			refresh_current_tab()
		)
		mode_hb.add_child(b)

	var st_tag := "随身符案（无需炉鼎）" if current_craft_cat == "talisman" else (
		"炉火正旺（已就位炉鼎旁）" if (
			(current_craft_cat == "alchemy" and GameState.nearby_station == "alchemy_furnace")
			or (current_craft_cat == "forging" and GameState.nearby_station == "forging_anvil")
		) else "需前往青云坊市或古修洞府炉鼎旁开炉"
	)
	mode_hb.add_child(UITheme.make_seal_label(st_tag, Color(0.22, 0.38, 0.36)))
	vb.add_child(mode_hb)

	var recipes := CraftingSystem.get_recipes_by_category(current_craft_cat)
	if selected_recipe_id == "" and not recipes.is_empty():
		selected_recipe_id = str(recipes[0]["id"])

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	vb.add_child(split)

	# 左侧：丹方/图谱索引列表
	var list_p := PanelContainer.new()
	list_p.custom_minimum_size = Vector2(280, 0)
	var list_vb := VBoxContainer.new()
	list_vb.add_theme_constant_override("separation", 6)
	list_p.add_child(list_vb)
	for rc in recipes:
		var rid: String = str(rc["id"])
		var b := Button.new()
		b.text = str(rc.get("name", rid))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 38)
		var rcopy: String = rid
		b.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			selected_recipe_id = rcopy
			refresh_current_tab()
		)
		list_vb.add_child(b)
	split.add_child(list_p)

	# 右侧：专属工坊炉鼎台 + 材料图标方格 + 成率槽
	var bench_p := PanelContainer.new()
	bench_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bench_p.add_theme_stylebox_override("panel", UITheme.make_xuan_panel_style())
	var bv := VBoxContainer.new()
	bv.alignment = BoxContainer.ALIGNMENT_CENTER
	bv.add_theme_constant_override("separation", 12)
	bench_p.add_child(bv)

	if selected_recipe_id != "" and DataManager.recipes.has(selected_recipe_id):
		var rc: Dictionary = DataManager.recipes[selected_recipe_id]
		var out_id: String = str(rc["output_item"])
		var out_cfg := DataManager.get_item(out_id)

		var head := Label.new()
		head.text = "%s  →  产出【%s】x%d" % [str(rc.get("name", "")), str(out_cfg.get("name", out_id)), int(rc.get("output_count", 1))]
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.add_theme_font_size_override("font_size", 18)
		head.add_theme_color_override("font_color", Color(0.94, 0.84, 0.54))
		bv.add_child(head)

		# 产出与工坊意象图标行
		var visual_hb := HBoxContainer.new()
		visual_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		visual_hb.add_theme_constant_override("separation", 24)

		var ing_hb := HBoxContainer.new()
		ing_hb.add_theme_constant_override("separation", 10)
		for ing in rc.get("ingredients", []):
			var iid: String = str(ing["item_id"])
			var need := int(ing["count"])
			var have := InventorySystem.get_item_count(iid)
			var ivb := VBoxContainer.new()
			var sbtn := UITheme.make_slot_button(iid, have, {}, have >= need, 58)
			ivb.add_child(sbtn)
			var cnt_l := Label.new()
			cnt_l.text = "%d/%d" % [have, need]
			cnt_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cnt_l.add_theme_font_size_override("font_size", 12)
			cnt_l.add_theme_color_override("font_color", Color(0.62, 0.90, 0.68) if have >= need else Color(0.90, 0.46, 0.42))
			ivb.add_child(cnt_l)
			ing_hb.add_child(ivb)
		visual_hb.add_child(ing_hb)

		var arrow := Label.new()
		arrow.text = "══▶"
		arrow.add_theme_font_size_override("font_size", 20)
		arrow.add_theme_color_override("font_color", Color(0.84, 0.72, 0.42))
		visual_hb.add_child(arrow)

		visual_hb.add_child(UITheme.make_slot_button(out_id, int(rc.get("output_count", 1)), {}, true, 66))
		bv.add_child(visual_hb)

		var rate := CraftingSystem.calculate_success_rate(selected_recipe_id)
		var info_l := Label.new()
		info_l.text = "预计成率：%d%%   |   耗灵力：%d   |   耗时：%d 时辰\n%s" % [
			int(round(rate * 100.0)), int(rc.get("mp_cost", 15)), int(rc.get("shichen_cost", 1)), str(rc.get("description", ""))
		]
		info_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_l.add_theme_font_size_override("font_size", 13)
		bv.add_child(info_l)

		var chk := CraftingSystem.can_craft(selected_recipe_id)
		var craft_b := Button.new()
		craft_b.text = ("开炉炼制" if current_craft_cat != "talisman" else "落笔制符") if chk["ok"] else str(chk["msg"])
		craft_b.custom_minimum_size = Vector2(240, 44)
		craft_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var rid_exec: String = selected_recipe_id
		craft_b.pressed.connect(func():
			var res := CraftingSystem.execute_craft(rid_exec)
			if not res["ok"]:
				EventBus.push_notify(res["msg"], "warn")
			refresh_current_tab()
		)
		bv.add_child(craft_b)
	split.add_child(bench_p)


# =====================================================================
# 5. 仙途纪事两栏古籍书卷
# =====================================================================
func _build_quests_view() -> void:
	var all_qids: Array = QuestSystem.active_quests.keys() + QuestSystem.completed_quests.keys()
	if selected_quest_id == "" and not all_qids.is_empty():
		selected_quest_id = str(all_qids[0])

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	body_host.add_child(split)

	var left_p := PanelContainer.new()
	left_p.custom_minimum_size = Vector2(270, 0)
	var lsc := ScrollContainer.new()
	var lvb := VBoxContainer.new()
	lvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lvb.add_theme_constant_override("separation", 6)
	lsc.add_child(lvb)
	left_p.add_child(lsc)

	for qid_var in all_qids:
		var qid: String = str(qid_var)
		var q := DataManager.get_quest(qid)
		var done := QuestSystem.completed_quests.has(qid)
		var b := Button.new()
		b.text = ("%s · %s%s" % [q.get("chapter", ""), q.get("title", qid), " (已成)" if done else ""])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var qcopy: String = qid
		b.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			selected_quest_id = qcopy
			refresh_current_tab()
		)
		lvb.add_child(b)
	split.add_child(left_p)

	var right_p := PanelContainer.new()
	right_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_p.add_theme_stylebox_override("panel", UITheme.make_xuan_panel_style())
	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 10)
	right_p.add_child(rvb)

	if selected_quest_id != "" and DataManager.quests.has(selected_quest_id):
		var q := DataManager.get_quest(selected_quest_id)
		var h := Label.new()
		h.text = "%s · %s" % [q.get("chapter", ""), q.get("title", "")]
		h.add_theme_font_size_override("font_size", 20)
		h.add_theme_color_override("font_color", Color(0.94, 0.84, 0.54))
		rvb.add_child(h)

		var d := Label.new()
		d.text = str(q.get("description", ""))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rvb.add_child(d)

		if QuestSystem.active_quests.has(selected_quest_id):
			QuestSystem._recheck_state_objectives(selected_quest_id)
			var prog: Array = QuestSystem.active_quests[selected_quest_id]["progress"]
			var objs: Array = q.get("objectives", [])
			for i in range(objs.size()):
				var ok := int(prog[i]) >= int(objs[i]["count"])
				var ol := Label.new()
				ol.text = "%s %s (%d/%d)" % ["[已达]" if ok else "[待成]", objs[i]["label"], int(prog[i]), int(objs[i]["count"])]
				ol.add_theme_color_override("font_color", Color(0.62, 0.90, 0.68) if ok else Color(0.90, 0.86, 0.74))
				rvb.add_child(ol)

		# 奖励道具图标格展示
		var rew: Dictionary = q.get("rewards", {})
		var r_hb := HBoxContainer.new()
		r_hb.add_theme_constant_override("separation", 8)
		var rl := Label.new()
		rl.text = "机缘赏赐："
		r_hb.add_child(rl)
		for it in rew.get("items", []):
			r_hb.add_child(UITheme.make_slot_button(str(it["item_id"]), int(it["count"]), {}, false, 48))
		if int(rew.get("spirit_stones", 0)) > 0:
			r_hb.add_child(UITheme.make_seal_label("灵石 +" + InventorySystem.format_currency(int(rew["spirit_stones"])), Color(0.24, 0.42, 0.42)))
		rvb.add_child(r_hb)
	split.add_child(right_p)


# =====================================================================
# 6. 山河舆图与势力名录
# =====================================================================
func _build_map_view() -> void:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	sc.add_child(vb)
	body_host.add_child(sc)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	vb.add_child(grid)

	for mid_var in ["qingshi_village", "linchuan_city", "luoxia_forest", "qingyun_market", "yinwu_mountains", "ancient_cave", "qingxuan_outskirts"]:
		var mid: String = str(mid_var)
		var mcfg := DataManager.get_map(mid)
		var is_here: bool = (GameState.current_map_id == mid)
		var visited: bool = is_here or bool(GameState.world_flags.get("visited_" + mid, false))
		var can_fast: bool = visited and (not is_here) and int(mcfg.get("danger_level", 0)) == 0

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UITheme.make_xuan_panel_style())
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 5)
		card.add_child(cv)

		var row := HBoxContainer.new()
		var ml := Label.new()
		ml.text = str(mcfg.get("name", mid))
		ml.add_theme_font_size_override("font_size", 16)
		ml.add_theme_color_override("font_color", Color(0.94, 0.84, 0.54) if is_here else Color(0.88, 0.88, 0.82))
		ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(ml)
		row.add_child(UITheme.make_seal_label("灵气 %.2f" % float(mcfg.get("ambient_qi", 0.5)), Color(0.24, 0.42, 0.40)))
		cv.add_child(row)

		var desc := Label.new()
		desc.text = str(mcfg.get("description", ""))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 12)
		cv.add_child(desc)

		var fb := Button.new()
		fb.text = "当前所在" if is_here else ("御风赶路 (1时辰)" if can_fast else ("需徒步涉险" if visited else "尚未探明"))
		fb.disabled = not can_fast
		var tmid: String = mid
		var sp: Array = mcfg.get("player_default_spawn", [340, 430])
		fb.pressed.connect(func():
			TimeManager.advance_shichen(1)
			close_window()
			EventBus.map_change_requested.emit(tmid, Vector2(float(sp[0]), float(sp[1])))
		)
		cv.add_child(fb)
		grid.add_child(card)


# =====================================================================
# 7. 仙途玉牒（四槽位存档与系统设置）
# =====================================================================
func _build_system_view() -> void:
	var vb := VBoxContainer.new()
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	body_host.add_child(vb)

	for slot_var in [0, 1, 2, 3]:
		var slot: int = int(slot_var)
		var info := SaveManager.get_slot_summary(slot)
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UITheme.make_xuan_panel_style())
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		p.add_child(hb)

		var slot_title := "自动存档 (槽位 0)" if slot == 0 else ("仙途玉牒 · 槽位 %d" % slot)
		var desc_txt := "空置槽位 · 尚无铭刻记录"
		if bool(info.get("exists", false)):
			desc_txt = "%s · 【%s】 所在：%s | %s" % [
				info.get("player_name", ""), info.get("realm_name", ""), info.get("map_name", ""), info.get("time_str", "")
			]

		var lbl := Label.new()
		lbl.text = "%s\n%s" % [slot_title, desc_txt]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(lbl)

		if not load_only_mode and slot > 0:
			var sb := Button.new()
			sb.text = "铭刻存档"
			var s_idx: int = slot
			sb.pressed.connect(func(): SaveManager.save_game(s_idx); refresh_current_tab())
			hb.add_child(sb)

		var lb := Button.new()
		lb.text = "读取进度"
		lb.disabled = not bool(info.get("exists", false))
		var l_idx: int = slot
		lb.pressed.connect(func():
			var was_menu := load_only_mode
			close_window()
			var res := SaveManager.load_game(l_idx)
			if res["ok"] and was_menu:
				EventBus.game_started.emit()
		)
		hb.add_child(lb)
		vb.add_child(p)

	var set_p := PanelContainer.new()
	var shb := HBoxContainer.new()
	shb.add_theme_constant_override("separation", 16)
	set_p.add_child(shb)

	var mute_chk := CheckBox.new()
	mute_chk.text = "静音全部配乐与音效"
	mute_chk.button_pressed = AudioManager.muted
	mute_chk.toggled.connect(func(v): AudioManager.set_mute(v))
	shb.add_child(mute_chk)

	var music_row := HBoxContainer.new()
	music_row.add_theme_constant_override("separation", 10)
	var music_label := Label.new()
	music_label.text = "配乐 %d%%" % roundi(AudioManager.music_level * 100.0)
	music_row.add_child(music_label)
	var music_slider := HSlider.new()
	music_slider.min_value = 0
	music_slider.max_value = 100
	music_slider.step = 5
	music_slider.value = AudioManager.music_level * 100.0
	music_slider.custom_minimum_size.x = 120
	music_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	music_slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	music_slider.value_changed.connect(func(value: float):
		AudioManager.set_music_level(value / 100.0)
		music_label.text = "配乐 %d%%" % roundi(value)
	)
	music_row.add_child(music_slider)

	if not load_only_mode:
		var diff_btn := Button.new()
		diff_btn.text = "当前磨砺难度：%s（点击切换）" % GameState.difficulty
		diff_btn.pressed.connect(func():
			var order := ["casual", "standard", "hardcore"]
			GameState.difficulty = order[(order.find(GameState.difficulty) + 1) % order.size()]
			refresh_current_tab()
		)
		shb.add_child(diff_btn)

		var menu_btn := Button.new()
		menu_btn.text = "自动保存并返回主菜单"
		menu_btn.pressed.connect(func():
			SaveManager.save_game(0)
			close_window()
			return_to_main_menu_requested.emit()
		)
		shb.add_child(menu_btn)
	vb.add_child(set_p)
	vb.add_child(music_row)
