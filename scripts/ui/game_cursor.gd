extends RefCounted
## 原生光标：窗口外仍用系统光标，不做随帧移动的覆盖图层。

const ARROW := "res://assets/ui/cursors/ink_arrow.svg"
const HAND := "res://assets/ui/cursors/jade_hand.svg"


static func install(tree: SceneTree) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.set_custom_mouse_cursor(load(ARROW), Input.CURSOR_ARROW, Vector2(2, 2))
	Input.set_custom_mouse_cursor(load(HAND), Input.CURSOR_POINTING_HAND, Vector2(12, 2))
	if not tree.node_added.is_connected(_configure_button):
		tree.node_added.connect(_configure_button)


static func _configure_button(node: Node) -> void:
	if node is BaseButton and node.mouse_default_cursor_shape == Control.CURSOR_ARROW:
		node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
