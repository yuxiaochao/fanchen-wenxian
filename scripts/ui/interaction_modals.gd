class_name InteractionModals
extends Control
## NPC 深度对话（含多结局任务交付、赠礼结交）、动态供需商店、古修洞府机缘三选一祭坛、高危秘境确认弹窗

signal modal_visibility_changed(is_open: bool)

var backdrop: ColorRect
var dialogue_panel: PanelContainer
var shop_panel: PanelContainer
var altar_panel: PanelContainer
var danger_panel: PanelContainer

var _current_npc: Dictionary = {}
var _current_shop_id: String = ""
var _current_shop_title: String = ""

var _dlg_portrait: TextureRect
var _dlg_header: Label
var _dlg_title: Label
var _dlg_meta: Label
var _dlg_body: Label
var _dlg_actions: VBoxContainer

var _shop_header: Label
var _shop_wallet: Label
var _shop_buy_vbox: VBoxContainer
var _shop_sell_vbox: VBoxContainer

var _altar_vbox: VBoxContainer
var _danger_desc: Label
var _pending_danger_map: String = ""
var _pending_danger_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	anchor_right = 1.0
	anchor_bottom = 1.0
	theme = UITheme.get_xianxia_theme()
	visible = false

	backdrop = ColorRect.new()
	backdrop.color = Color(0, 0, 0, 0.55)
	backdrop.anchor_right = 1.0
	backdrop.anchor_bottom = 1.0
	add_child(backdrop)

	_build_dialogue_panel()
	_build_shop_panel()
	_build_altar_panel()
	_build_danger_panel()


func close_all() -> void:
	dialogue_panel.visible = false
	shop_panel.visible = false
	altar_panel.visible = false
	danger_panel.visible = false
	visible = false
	modal_visibility_changed.emit(false)


func _open_only(target: Control) -> void:
	dialogue_panel.visible = (target == dialogue_panel)
	shop_panel.visible = (target == shop_panel)
	altar_panel.visible = (target == altar_panel)
	danger_panel.visible = (target == danger_panel)
	visible = true
	modal_visibility_changed.emit(true)


# =====================================================================
# 1. NPC 对话、好感互动、任务接取与多分支交付
# =====================================================================
func _build_dialogue_panel() -> void:
	dialogue_panel = PanelContainer.new()
	dialogue_panel.set_anchors_preset(Control.PRESET_CENTER)
	dialogue_panel.offset_left = -442
	dialogue_panel.offset_right = 442
	dialogue_panel.offset_top = -176
	dialogue_panel.offset_bottom = 248
	add_child(dialogue_panel)

	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 16)
	dialogue_panel.add_child(split)

	var identity := PanelContainer.new()
	identity.custom_minimum_size.x = 184
	identity.add_theme_stylebox_override("panel", UITheme.make_xuan_panel_style())
	split.add_child(identity)
	var profile := VBoxContainer.new()
	profile.add_theme_constant_override("separation", 8)
	identity.add_child(profile)
	profile.add_child(UITheme.make_section_caption("人物小传"))

	var center := CenterContainer.new()
	profile.add_child(center)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UITheme.make_ink_panel_style())
	center.add_child(frame)
	_dlg_portrait = TextureRect.new()
	_dlg_portrait.custom_minimum_size = Vector2(110, 110)
	_dlg_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dlg_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(_dlg_portrait)

	_dlg_header = Label.new()
	_dlg_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dlg_header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_header.add_theme_font_size_override("font_size", 23)
	_dlg_header.add_theme_color_override("font_color", Color("f5dc9f"))
	profile.add_child(_dlg_header)

	_dlg_title = Label.new()
	_dlg_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dlg_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_title.add_theme_font_size_override("font_size", 13)
	_dlg_title.add_theme_color_override("font_color", Color("a4c4bc"))
	profile.add_child(_dlg_title)
	profile.add_child(HSeparator.new())

	_dlg_meta = Label.new()
	_dlg_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_meta.add_theme_font_size_override("font_size", 12)
	_dlg_meta.add_theme_color_override("font_color", Color("bbcdc5"))
	profile.add_child(_dlg_meta)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 9)
	split.add_child(content)
	content.add_child(UITheme.make_section_caption("交谈"))

	var paper := PanelContainer.new()
	paper.custom_minimum_size.y = 116
	var style := StyleBoxFlat.new()
	style.bg_color = Color("d8c5a0")
	style.border_color = Color("9a744e")
	style.set_border_width_all(1)
	style.border_width_left = 4
	style.set_content_margin_all(15)
	paper.add_theme_stylebox_override("panel", style)
	content.add_child(paper)

	var speech_scroll := ScrollContainer.new()
	speech_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	paper.add_child(speech_scroll)
	_dlg_body = Label.new()
	_dlg_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dlg_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_body.add_theme_font_size_override("font_size", 18)
	_dlg_body.add_theme_constant_override("line_spacing", 6)
	_dlg_body.add_theme_color_override("font_color", Color("30231a"))
	speech_scroll.add_child(_dlg_body)

	content.add_child(UITheme.make_section_caption("回 应"))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dlg_actions = VBoxContainer.new()
	_dlg_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dlg_actions.add_theme_constant_override("separation", 6)
	scroll.add_child(_dlg_actions)
	content.add_child(scroll)

	var close_btn := Button.new()
	close_btn.text = "拱手告辞 [Esc]"
	close_btn.custom_minimum_size.y = 34
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_btn.pressed.connect(close_all)
	content.add_child(close_btn)


func open_dialogue(npc_cfg: Dictionary) -> void:
	_current_npc = npc_cfg
	var story := str(QuestSystem.get_npc_story_context(str(npc_cfg.get("id", ""))).get("line", ""))
	_refresh_dialogue_content(str(npc_cfg.get("greeting", "道友请了。")) if story.is_empty() else story)
	_open_only(dialogue_panel)


func _refresh_dialogue_content(speech_text: String) -> void:
	var npc_id: String = _current_npc.get("id", "")
	var fac_id: String = _current_npc.get("faction", "mortal_folk")
	var fac_name: String = DataManager.factions.get(fac_id, {}).get("name", "散修")
	var aff := int(GameState.npc_affinities.get(npc_id, 15))

	var port_path: String = _current_npc.get("portrait", "")
	_dlg_portrait.texture = load(port_path) if not port_path.is_empty() and ResourceLoader.exists(port_path) else null
	_dlg_header.text = str(_current_npc.get("name", ""))
	_dlg_title.text = str(_current_npc.get("title", ""))
	_dlg_meta.text = "%s · %s\n灵根 %s · 好感 %d\n%s\n\n当前目标\n%s" % [
		_current_npc.get("realm", "凡人"), fac_name,
		_current_npc.get("spirit_root", "未知"), aff,
		_current_npc.get("personality", "平和"), _current_npc.get("current_goal", "静候机缘")
	]
	_dlg_body.text = speech_text

	for ch in _dlg_actions.get_children():
		_dlg_actions.remove_child(ch)
		ch.queue_free()

	# 1) 可交付任务按钮（支持多结局分支按钮）
	for qid in QuestSystem.get_turn_in_quests_for_npc(npc_id):
		var q := DataManager.get_quest(qid)
		var choices: Array = q.get("choices", [])
		if choices.is_empty():
			var btn := Button.new()
			var story: Dictionary = q.get("npc_dialogue", {}).get(npc_id, {})
			btn.text = str(story.get("turn_in_action", "【交付仙途任务】%s·%s" % [q.get("chapter", ""), q.get("title", "")]))
			btn.pressed.connect(func():
				var res := QuestSystem.complete_quest(qid)
				var continuation := str(story.get("completed", ""))
				var message := str(res["msg"])
				if bool(res.get("ok", false)) and not continuation.is_empty():
					message += "\n\n" + continuation
				_refresh_dialogue_content(message)
			)
			_add_dialogue_action(btn, true)
		else:
			for choice in choices:
				var cbtn := Button.new()
				cbtn.text = "【交付抉择·%s】%s" % [q.get("title", ""), choice.get("label", "")]
				var cid: String = choice.get("id", "")
				cbtn.pressed.connect(func():
					var res := QuestSystem.complete_quest(qid, cid)
					_refresh_dialogue_content(res["msg"])
				)
				_add_dialogue_action(cbtn, true)

	# 原创开场对白的回应只关闭对话，不接受新任务或发放物品。
	var continue_action := str(QuestSystem.get_npc_story_context(npc_id).get("continue_action", ""))
	if not continue_action.is_empty() and _dlg_actions.get_child_count() == 0:
		var continue_btn := Button.new()
		continue_btn.text = continue_action
		continue_btn.pressed.connect(close_all)
		_add_dialogue_action(continue_btn, true)

	# 2) 可接取支线/隐藏任务
	for qid in QuestSystem.get_available_quests_for_npc(npc_id):
		var q := DataManager.get_quest(qid)
		var abtn := Button.new()
		abtn.text = "【接取委托】%s·%s" % [q.get("chapter", "支线"), q.get("title", "")]
		abtn.pressed.connect(func():
			QuestSystem.start_quest(qid)
			_refresh_dialogue_content(q.get("description", "有劳小友了！"))
		)
		_add_dialogue_action(abtn, true)

	# 3) 商铺交易入口
	var shop_id: String = _current_npc.get("shop_id", "")
	if shop_id != "":
		var sbtn := Button.new()
		sbtn.text = "【交易灵物】开启%s货架" % DataManager.shops.get(shop_id, {}).get("name", "商铺")
		sbtn.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			open_shop(shop_id, _current_npc.get("name", "掌柜"))
		)
		_add_dialogue_action(sbtn, _dlg_actions.get_child_count() == 0)

	# 4) 赠礼提升好感度互动
	var gift_btn := Button.new()
	gift_btn.text = "【赠礼结交】奉上 10 碎灵石当量茶资（提升好感与打听秘闻）"
	gift_btn.pressed.connect(func():
		if InventorySystem.spend_currency(10):
			GameState.npc_affinities[npc_id] = aff + 10
			AudioManager.play_sfx("pickup")
			_refresh_dialogue_content("多谢道友盛情！悄悄告诉你：古修洞府北侧石壁藏有幻阵裂隙，破开后可得青玄升仙令；且洞府地火机关亦可用来反杀青铜傀儡！")
		else:
			_refresh_dialogue_content("道友囊中羞涩，心意领了便是，留着灵石修行要紧。")
	)
	_add_dialogue_action(gift_btn, false)


func _add_dialogue_action(button: Button, primary: bool) -> void:
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.tooltip_text = button.text
	button.custom_minimum_size.y = 38
	if primary:
		UITheme.style_primary_action(button)
	_dlg_actions.add_child(button)


# =====================================================================
# 2. 坊市与药铺动态供需交易面板
# =====================================================================
func _build_shop_panel() -> void:
	shop_panel = PanelContainer.new()
	shop_panel.anchor_left = 0.5
	shop_panel.anchor_right = 0.5
	shop_panel.anchor_top = 0.5
	shop_panel.anchor_bottom = 0.5
	shop_panel.offset_left = -460
	shop_panel.offset_right = 460
	shop_panel.offset_top = -270
	shop_panel.offset_bottom = 270
	add_child(shop_panel)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	shop_panel.add_child(root_vb)

	var top_hb := HBoxContainer.new()
	_shop_header = Label.new()
	_shop_header.add_theme_font_size_override("font_size", 20)
	_shop_header.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	_shop_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(_shop_header)

	_shop_wallet = Label.new()
	_shop_wallet.add_theme_color_override("font_color", Color(0.62, 0.98, 0.90))
	top_hb.add_child(_shop_wallet)

	var btn_x := Button.new()
	btn_x.text = "关闭商铺"
	btn_x.pressed.connect(close_all)
	top_hb.add_child(btn_x)
	root_vb.add_child(top_hb)

	var tip := Label.new()
	tip.text = "提示：坊市物价随供需实时波动（大量扫货单价上浮，出售充盈物资收购价回落；每数日自动补货刷新）。"
	tip.add_theme_font_size_override("font_size", 12)
	tip.add_theme_color_override("font_color", Color(0.75, 0.82, 0.84))
	root_vb.add_child(tip)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	root_vb.add_child(split)

	# 左侧买入列
	var left_box := VBoxContainer.new()
	left_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var l_title := Label.new()
	l_title.text = "【商铺在售灵物】"
	l_title.add_theme_color_override("font_color", Color(0.96, 0.86, 0.58))
	left_box.add_child(l_title)
	var l_scroll := ScrollContainer.new()
	l_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_shop_buy_vbox = VBoxContainer.new()
	_shop_buy_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_scroll.add_child(_shop_buy_vbox)
	left_box.add_child(l_scroll)
	split.add_child(left_box)

	# 右侧卖出列
	var right_box := VBoxContainer.new()
	right_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var r_title := Label.new()
	r_title.text = "【储物袋可售物资】"
	r_title.add_theme_color_override("font_color", Color(0.68, 0.94, 0.78))
	right_box.add_child(r_title)
	var r_scroll := ScrollContainer.new()
	r_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_shop_sell_vbox = VBoxContainer.new()
	_shop_sell_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_scroll.add_child(_shop_sell_vbox)
	right_box.add_child(r_scroll)
	split.add_child(right_box)


func open_shop(shop_id: String, npc_name: String) -> void:
	_current_shop_id = shop_id
	_current_shop_title = "%s（主事：%s）" % [DataManager.shops.get(shop_id, {}).get("name", shop_id), npc_name]
	_refresh_shop_lists()
	_open_only(shop_panel)


func _refresh_shop_lists() -> void:
	_shop_header.text = _current_shop_title
	_shop_wallet.text = "灵石余额：" + InventorySystem.format_currency()

	for c in _shop_buy_vbox.get_children():
		c.queue_free()
	for c in _shop_sell_vbox.get_children():
		c.queue_free()

	var st: Dictionary = GameState.shop_states.get(_current_shop_id, {})
	var stock_map: Dictionary = st.get("stock", {})
	for item_id in stock_map.keys():
		var cnt := int(stock_map[item_id])
		if cnt <= 0:
			continue
		var icfg := DataManager.get_item(item_id)
		var price := InventorySystem.get_shop_buy_price(_current_shop_id, item_id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var b_icon_path: String = str(icfg.get("icon", ""))
		if b_icon_path != "" and ResourceLoader.exists(b_icon_path):
			var b_ic := TextureRect.new()
			b_ic.texture = load(b_icon_path)
			b_ic.custom_minimum_size = Vector2(28, 28)
			b_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(b_ic)
		# 商品文字换行，让按钮保留显示完整价格所需的最小宽度。
		var lbl := Label.new()
		lbl.text = "%s [%s] 库存:%d\n%s" % [
			icfg.get("name", item_id),
			icfg.get("quality", "凡品"),
			cnt,
			icfg.get("usage", "").substr(0, 26)
		]
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(lbl)

		var bbtn := Button.new()
		bbtn.text = "购入 (%s)" % InventorySystem.format_currency(price)
		var iid: String = item_id
		bbtn.pressed.connect(func():
			var res := InventorySystem.buy_from_shop(_current_shop_id, iid, 1)
			EventBus.push_notify(res["msg"], "good" if res["ok"] else "warn")
			_refresh_shop_lists()
		)
		row.add_child(bbtn)
		_shop_buy_vbox.add_child(row)

	for s in InventorySystem.slots:
		var iid: String = s["item_id"]
		var icfg := DataManager.get_item(iid)
		if icfg.get("type", "") == "currency":
			continue
		var is_bound: bool = bool(icfg.get("bound", false)) or str(icfg.get("type", "")) == "quest_item"
		var sprice := InventorySystem.get_shop_sell_price(_current_shop_id, iid)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var b_icon_path: String = str(icfg.get("icon", ""))
		if b_icon_path != "" and ResourceLoader.exists(b_icon_path):
			var b_ic := TextureRect.new()
			b_ic.texture = load(b_icon_path)
			b_ic.custom_minimum_size = Vector2(28, 28)
			b_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(b_ic)
		var lbl := Label.new()
		lbl.text = "%s x%d %s" % [icfg.get("name", iid), int(s["count"]), "[仙缘绑定]" if is_bound else ""]
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(lbl)

		var sbtn := Button.new()
		sbtn.text = "不可售" if is_bound else ("出售 (+%s)" % InventorySystem.format_currency(sprice))
		sbtn.disabled = is_bound
		sbtn.pressed.connect(func():
			var res := InventorySystem.sell_to_shop(_current_shop_id, iid, 1)
			EventBus.push_notify(res["msg"], "good" if res["ok"] else "warn")
			_refresh_shop_lists()
		)
		row.add_child(sbtn)
		_shop_sell_vbox.add_child(row)


# =====================================================================
# 3. 古修洞府·太虚散人核心机缘抉择祭坛 & 险地风险确认框
# =====================================================================
func _build_altar_panel() -> void:
	altar_panel = PanelContainer.new()
	altar_panel.anchor_left = 0.5
	altar_panel.anchor_right = 0.5
	altar_panel.anchor_top = 0.5
	altar_panel.anchor_bottom = 0.5
	altar_panel.offset_left = -320
	altar_panel.offset_right = 320
	altar_panel.offset_top = -200
	altar_panel.offset_bottom = 200
	add_child(altar_panel)

	_altar_vbox = VBoxContainer.new()
	_altar_vbox.add_theme_constant_override("separation", 10)
	altar_panel.add_child(_altar_vbox)


func open_legacy_altar(altar_cfg: Dictionary) -> void:
	for c in _altar_vbox.get_children():
		c.queue_free()

	var t := Label.new()
	t.text = "【太虚散人坐化祭坛 · 仙缘三选一】"
	t.add_theme_font_size_override("font_size", 20)
	t.add_theme_color_override("font_color", Color(0.98, 0.86, 0.52))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_altar_vbox.add_child(t)

	var desc := Label.new()
	desc.text = "石台玉案上静置着古修遗蜕与本命混元功法《太虚引灵篇》古玉简。\n护道大阵仅余最后一缕灵机，除必得《太虚引灵篇》与【太虚小筑个人洞府】地契外，三件遗宝仅可择取其一："
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_altar_vbox.add_child(desc)

	var base_manual: String = altar_cfg.get("base_manual", "item_manual_taixu")
	for opt in altar_cfg.get("options", []):
		var b := Button.new()
		b.text = str(opt.get("label", "择取机缘"))
		b.custom_minimum_size = Vector2(0, 38)
		var o_dict: Dictionary = opt
		b.pressed.connect(func():
			GameState.world_flags["cave_legacy_claimed"] = true
			GameState.personal_abode["unlocked"] = true
			InventorySystem.add_item(base_manual, 1)
			InventorySystem.add_item(o_dict["item_id"], int(o_dict.get("count", 1)))
			if o_dict.has("extra_item"):
				InventorySystem.add_item(o_dict["extra_item"], int(o_dict.get("extra_count", 1)))
			AudioManager.play_sfx("breakthrough")
			QuestSystem.refresh_all_active()
			EventBus.push_notify("承继太虚道统！获《太虚引灵篇》、所选秘宝，并正式解锁个人洞府【太虚小筑】！", "good")
			close_all()
		)
		_altar_vbox.add_child(b)

	var cancel_b := Button.new()
	cancel_b.text = "暂缓抉择"
	cancel_b.pressed.connect(close_all)
	_altar_vbox.add_child(cancel_b)
	_open_only(altar_panel)


func _build_danger_panel() -> void:
	danger_panel = PanelContainer.new()
	danger_panel.anchor_left = 0.5
	danger_panel.anchor_right = 0.5
	danger_panel.anchor_top = 0.5
	danger_panel.anchor_bottom = 0.5
	danger_panel.offset_left = -280
	danger_panel.offset_right = 280
	danger_panel.offset_top = -140
	danger_panel.offset_bottom = 140
	add_child(danger_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	danger_panel.add_child(vb)

	var title := Label.new()
	title.text = "【高危秘境 · 陨落风险警示】"
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color(1.0, 0.56, 0.44))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	_danger_desc = Label.new()
	_danger_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_danger_desc)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 20)

	var btn_go := Button.new()
	btn_go.text = "道心已决 · 踏入秘境"
	btn_go.pressed.connect(func():
		var m := _pending_danger_map
		var p := _pending_danger_pos
		close_all()
		EventBus.map_change_requested.emit(m, p)
	)
	hb.add_child(btn_go)

	var btn_back := Button.new()
	btn_back.text = "谨慎退回 · 再作准备"
	btn_back.pressed.connect(close_all)
	hb.add_child(btn_back)
	vb.add_child(hb)


func open_danger_confirm(target_map: String, target_pos: Vector2, label_txt: String) -> void:
	_pending_danger_map = target_map
	_pending_danger_pos = target_pos
	var diff_rule := "当前【休闲难度】：重伤脱险不损失灵石与物品。"
	if GameState.difficulty == "standard":
		diff_rule = "当前【标准难度】：秘境重伤将遗失 25% 随身灵石！"
	elif GameState.difficulty == "hardcore":
		diff_rule = "当前【硬核难度】：秘境陨落将遗失 45% 灵石及一件未绑定随身物品！（关键剧情信物受保护）"
	_danger_desc.text = "即将%s。\n内有上古五行禁制、地火毒刺机关与炼气中期青铜傀儡卫！建议备妥回春丹、烈焰火球符与护身法器。\n%s" % [label_txt, diff_rule]
	_open_only(danger_panel)
