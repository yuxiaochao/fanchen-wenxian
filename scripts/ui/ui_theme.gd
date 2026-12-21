class_name UITheme
extends RefCounted
## 东方古典修仙 UI 组件库：深墨青描暗金回纹九宫格、宣纸微纹书卷、品质边框物品格与统一中文字体栈

static var _cached_theme: Theme = null


static func get_quality_color(quality: String) -> Color:
	match quality:
		"下品":
			return Color(0.42, 0.72, 0.54)
		"中品":
			return Color(0.38, 0.64, 0.80)
		"上品":
			return Color(0.68, 0.48, 0.82)
		"极品":
			return Color(0.88, 0.72, 0.34)
	return Color(0.62, 0.66, 0.66)


static func make_ink_panel_style() -> StyleBox:
	if ResourceLoader.exists("res://assets/ui/ui_panel_ink.png"):
		var sb := StyleBoxTexture.new()
		sb.texture = load("res://assets/ui/ui_panel_ink.png")
		sb.texture_margin_left = 14
		sb.texture_margin_top = 14
		sb.texture_margin_right = 14
		sb.texture_margin_bottom = 14
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 12
		sb.content_margin_bottom = 12
		return sb
	var fb := StyleBoxFlat.new()
	fb.bg_color = Color(0.07, 0.10, 0.13, 0.94)
	fb.border_color = Color(0.74, 0.62, 0.34, 0.92)
	fb.set_border_width_all(2)
	fb.set_content_margin_all(12)
	return fb


static func make_xuan_panel_style() -> StyleBox:
	if ResourceLoader.exists("res://assets/ui/ui_panel_xuan.png"):
		var sb := StyleBoxTexture.new()
		sb.texture = load("res://assets/ui/ui_panel_xuan.png")
		sb.texture_margin_left = 10
		sb.texture_margin_top = 10
		sb.texture_margin_right = 10
		sb.texture_margin_bottom = 10
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 10
		sb.content_margin_bottom = 10
		return sb
	return make_ink_panel_style()


static func make_slot_button(
	item_id: String,
	count: int,
	meta: Dictionary = {},
	selected: bool = false,
	slot_size: int = 54
) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(slot_size, slot_size)
	btn.focus_mode = Control.FOCUS_NONE

	var icfg := DataManager.get_item(item_id) if item_id != "" else {}
	var q_str: String = str(icfg.get("quality", "凡品"))
	var q_col := get_quality_color(q_str) if item_id != "" else Color(0.32, 0.38, 0.40, 0.65)

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.12, 0.15, 0.92) if not selected else Color(0.15, 0.24, 0.26, 0.96)
	sb.border_color = Color(0.95, 0.82, 0.42, 1.0) if selected else q_col
	sb.set_border_width_all(2 if (item_id != "" or selected) else 1)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(4)
	btn.add_theme_stylebox_override("normal", sb)

	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = Color(0.14, 0.22, 0.25, 0.96)
	sb_h.border_color = Color(0.95, 0.84, 0.48, 1.0)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)

	if item_id != "":
		var icon_path: String = str(icfg.get("icon", ""))
		if icon_path != "" and ResourceLoader.exists(icon_path):
			var tr := TextureRect.new()
			tr.texture = load(icon_path)
			tr.anchor_right = 1.0
			tr.anchor_bottom = 1.0
			tr.offset_left = 7
			tr.offset_top = 7
			tr.offset_right = -7
			tr.offset_bottom = -7
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(tr)

		if count > 1:
			var cnt_l := Label.new()
			cnt_l.text = str(count)
			cnt_l.anchor_left = 1.0
			cnt_l.anchor_top = 1.0
			cnt_l.anchor_right = 1.0
			cnt_l.anchor_bottom = 1.0
			cnt_l.offset_left = -28
			cnt_l.offset_top = -18
			cnt_l.offset_right = -3
			cnt_l.offset_bottom = -1
			cnt_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			cnt_l.add_theme_font_size_override("font_size", 11)
			cnt_l.add_theme_color_override("font_color", Color(0.96, 0.92, 0.78))
			cnt_l.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.08, 1.0))
			cnt_l.add_theme_constant_override("outline_size", 3)
			cnt_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(cnt_l)

		var aff_txt := ("\n炼器词条：" + str(meta["summary"])) if meta.has("summary") else ""
		btn.tooltip_text = "【%s】(%s)\n%s\n来源：%s\n参考价值：%s%s" % [
			str(icfg.get("name", item_id)),
			q_str,
			str(icfg.get("usage", "")),
			str(icfg.get("source", "")),
			InventorySystem.format_currency(int(icfg.get("price", 1))),
			aff_txt
		]
	return btn


static func make_seal_label(text_val: String, bg_col: Color = Color(0.56, 0.22, 0.18, 0.92)) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = Color(0.84, 0.72, 0.42, 0.9)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text_val
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color(0.96, 0.92, 0.82))
	p.add_child(l)
	return p


static func make_section_caption(value: String) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("cfaa66"))
	return label


static func style_primary_action(button: Button) -> void:
	var base := StyleBoxFlat.new()
	base.bg_color = Color("223c35")
	base.border_color = Color("b08c4f")
	base.set_border_width_all(1)
	base.border_width_left = 3
	base.set_corner_radius_all(3)
	base.set_content_margin_all(9)
	button.add_theme_stylebox_override("normal", base)
	var hover := base.duplicate() as StyleBoxFlat
	hover.bg_color = Color("335447")
	hover.border_color = Color("edcb86")
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_color_override("font_color", Color("f7e4ad"))
	button.add_theme_color_override("font_hover_color", Color("fff1cb"))


static func get_xianxia_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme

	var th := Theme.new()
	for font_path in [
		"C:/Windows/Fonts/simkai.ttf",
		"C:/Windows/Fonts/msyh.ttc",
		"C:/Windows/Fonts/simhei.ttf",
		"C:/Windows/Fonts/simsun.ttc"
	]:
		if FileAccess.file_exists(font_path):
			var ff := FontFile.new()
			if ff.load_dynamic_font(font_path) == OK:
				th.default_font = ff
				break
	th.default_font_size = 16

	var panel_sb := make_ink_panel_style()
	th.set_stylebox("panel", "PanelContainer", panel_sb)
	th.set_stylebox("panel", "Panel", panel_sb)

	# 悬浮提示古风宣纸墨框
	var tip_sb := StyleBoxFlat.new()
	tip_sb.bg_color = Color(0.08, 0.12, 0.15, 0.97)
	tip_sb.border_color = Color(0.76, 0.64, 0.36, 0.95)
	tip_sb.set_border_width_all(1)
	tip_sb.set_corner_radius_all(3)
	tip_sb.set_content_margin_all(8)
	th.set_stylebox("panel", "TooltipPanel", tip_sb)
	th.set_color("font_color", "TooltipLabel", Color(0.92, 0.88, 0.78))

	# 古典玉青描暗金按钮
	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color(0.11, 0.17, 0.21, 0.94)
	btn_normal.border_width_left = 1
	btn_normal.border_width_top = 1
	btn_normal.border_width_right = 1
	btn_normal.border_width_bottom = 2
	btn_normal.border_color = Color(0.62, 0.54, 0.32, 0.88)
	btn_normal.set_corner_radius_all(3)
	btn_normal.content_margin_left = 12
	btn_normal.content_margin_right = 12
	btn_normal.content_margin_top = 6
	btn_normal.content_margin_bottom = 6

	var btn_hover := btn_normal.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color(0.17, 0.28, 0.30, 0.98)
	btn_hover.border_color = Color(0.86, 0.74, 0.42, 1.0)

	var btn_pressed := btn_normal.duplicate() as StyleBoxFlat
	btn_pressed.bg_color = Color(0.08, 0.13, 0.16, 1.0)
	btn_pressed.border_color = Color(0.45, 0.78, 0.76, 1.0)

	var btn_disabled := btn_normal.duplicate() as StyleBoxFlat
	btn_disabled.bg_color = Color(0.09, 0.11, 0.13, 0.60)
	btn_disabled.border_color = Color(0.28, 0.32, 0.34, 0.5)

	th.set_stylebox("normal", "Button", btn_normal)
	th.set_stylebox("hover", "Button", btn_hover)
	th.set_stylebox("pressed", "Button", btn_pressed)
	th.set_stylebox("disabled", "Button", btn_disabled)
	th.set_color("font_color", "Button", Color(0.92, 0.88, 0.76))
	th.set_color("font_hover_color", "Button", Color(0.98, 0.92, 0.68))
	th.set_color("font_disabled_color", "Button", Color(0.48, 0.52, 0.52))
	th.set_color("font_color", "Label", Color(0.90, 0.87, 0.79))

	_cached_theme = th
	return _cached_theme
