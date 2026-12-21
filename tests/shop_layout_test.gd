extends Node
## 运行：godot --headless --path . res://tests/shop_layout_test.tscn -- --test-save-dir=user://tmp_shop_layout


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	AudioManager.set_mute(true)
	GameState.start_new_game("商店布局测试", "standard")
	InventorySystem.add_currency(500)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	add_child(viewport)

	var modal := InteractionModals.new()
	viewport.add_child(modal)
	modal.open_shop("wanbao_pavilion", "钱万钧")
	await _settle()

	var buy_list := modal._shop_buy_vbox
	var sell_list := modal._shop_sell_vbox
	var ok := _buttons_fit(buy_list, "购入")
	# 确认价格按钮可点，而不只是几何上可见。
	var item := "cinnabar_ink"
	var button := _find_buy_button(buy_list, str(DataManager.get_item(item).get("name", "")))
	if button == null:
		push_error("未找到朱砂灵墨的购入按钮")
		get_tree().quit(1)
		return

	var before_money := InventorySystem.spirit_stones_chipped
	var before_count := InventorySystem.get_item_count(item)
	var price := InventorySystem.get_shop_buy_price("wanbao_pavilion", item)
	var click := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = click
	motion.global_position = click
	viewport.push_input(motion)
	for is_down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = click
		event.global_position = click
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = is_down
		viewport.push_input(event)
		await get_tree().process_frame
	await _settle()

	var correct_purchase := InventorySystem.spirit_stones_chipped == before_money - price \
		and InventorySystem.get_item_count(item) == before_count + 1
	if not correct_purchase:
		push_error("购入未正确扣款或入包")
	ok = _buttons_fit(buy_list, "购入后") and ok
	ok = _buttons_fit(sell_list, "出售") and ok
	if ok and correct_purchase:
		print("PASS shop_layout 1280x720: 买卖价格完整、鼠标可购入、扣款与入包正确")
	get_tree().quit(0 if ok and correct_purchase else 1)


func _settle() -> void:
	for i in range(5):
		await get_tree().process_frame


func _find_buy_button(rows: VBoxContainer, item_name: String) -> Button:
	if item_name.is_empty():
		return null
	for row in rows.get_children():
		for child in row.get_children():
			if child is Label and child.text.begins_with(item_name + " "):
				return row.get_child(-1) as Button
	return null


func _buttons_fit(rows: VBoxContainer, label: String) -> bool:
	var scroll := rows.get_parent() as ScrollContainer
	var bounds := scroll.get_global_rect()
	var visible_right := bounds.end.x
	var scrollbar := scroll.get_v_scroll_bar()
	if scrollbar.visible:
		visible_right = scrollbar.get_global_rect().position.x
	var ok := not scroll.get_h_scroll_bar().visible
	var count := 0
	for row in rows.get_children():
		for child in row.get_children():
			if child is Button:
				count += 1
				var rect: Rect2 = child.get_global_rect()
				if rect.position.x < bounds.position.x - 1.0 or rect.end.x > visible_right + 1.0:
					push_error("%s按钮 '%s' 被裁切: rect=%s, 限制 x≤%.1f" % [label, child.text, rect, visible_right])
					ok = false
	print("%s: %d 个按钮, 完整可见=%s" % [label, count, str(ok and count > 0)])
	return ok and count > 0
