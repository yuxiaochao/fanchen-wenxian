class_name UIManager
extends CanvasLayer
## 统一 UI 总控：管理主菜单、HUD、六大功能书卷界面与 NPC/商店/洞府祭坛交互模态框

var hud: HUDOverlay
var sys_win: SystemWindows
var modals: InteractionModals


func _ready() -> void:
	layer = 10

	hud = HUDOverlay.new()
	add_child(hud)

	sys_win = SystemWindows.new()
	add_child(sys_win)

	modals = InteractionModals.new()
	add_child(modals)
	_sync_root_control_sizes()
	get_viewport().size_changed.connect(_sync_root_control_sizes)

	hud.open_tab_requested.connect(func(tab): sys_win.open_tab(tab, false))
	hud.continue_latest_requested.connect(_on_continue_latest)
	hud.open_load_menu_requested.connect(func(): sys_win.open_tab("system", true))

	sys_win.window_visibility_changed.connect(func(_v): _sync_player_input_lock())
	sys_win.return_to_main_menu_requested.connect(_on_return_main_menu)
	modals.modal_visibility_changed.connect(func(_v): _sync_player_input_lock())

	EventBus.game_started.connect(func():
		hud.show_main_menu(false)
		hud.refresh_hud()
		_sync_player_input_lock()
	)
	EventBus.dialogue_requested.connect(func(npc_cfg):
		sys_win.close_window()
		modals.open_dialogue(npc_cfg)
	)
	EventBus.shop_requested.connect(func(sid, nname):
		sys_win.close_window()
		modals.open_shop(sid, nname)
	)
	EventBus.crafting_requested.connect(func(cat):
		modals.close_all()
		sys_win.current_craft_cat = cat
		sys_win.open_tab("crafting", false)
	)
	EventBus.legacy_altar_requested.connect(func(acfg):
		sys_win.close_window()
		modals.open_legacy_altar(acfg)
	)
	EventBus.danger_portal_confirm_requested.connect(func(tmap, tpos, lbl):
		sys_win.close_window()
		modals.open_danger_confirm(tmap, tpos, lbl)
	)


func _unhandled_input(event: InputEvent) -> void:
	if not GameState.is_in_game:
		if event.is_action_pressed("pause_menu") and sys_win.visible:
			sys_win.close_window()
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("pause_menu"):
		if modals.visible:
			modals.close_all()
		elif sys_win.visible:
			sys_win.close_window()
		else:
			sys_win.open_tab("system", false)
		get_viewport().set_input_as_handled()
		return

	if modals.visible:
		return

	if event.is_action_pressed("toggle_cultivation"):
		sys_win.open_tab("cultivation", false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_techniques"):
		sys_win.open_tab("techniques", false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_inventory"):
		sys_win.open_tab("inventory", false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_crafting"):
		sys_win.open_tab("crafting", false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_quests"):
		sys_win.open_tab("quests", false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_map"):
		sys_win.open_tab("map", false)
		get_viewport().set_input_as_handled()


func _on_continue_latest() -> void:
	var slot := SaveManager.get_latest_save_slot()
	if slot >= 0:
		hud.show_main_menu(false)
		SaveManager.load_game(slot)


func _on_return_main_menu() -> void:
	GameState.is_in_game = false
	hud.show_main_menu(true)
	_sync_player_input_lock()


func _sync_root_control_sizes() -> void:
	var vp_size := get_viewport().get_visible_rect().size
	if vp_size.x < 10.0:
		vp_size = Vector2(1280, 720)
	for c in [hud, sys_win, modals]:
		if c != null:
			c.position = Vector2.ZERO
			c.set_deferred("size", vp_size)


func _sync_player_input_lock() -> void:
	var blocked := (not GameState.is_in_game) or sys_win.visible or modals.visible
	TimeManager.paused = blocked
	var p := get_tree().get_first_node_in_group("player") as PlayerController
	if p != null:
		p.ui_blocking_input = blocked
