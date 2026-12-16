class_name InteractablePoint
extends Node2D
## 轻量通用场景交互锚点（用于采集草药/灵矿、宝箱、石碑机关、丹鼎器炉、传送阵、传承祭坛）

var prompt_text: String = "按 E 交互"
var on_interact: Callable


func setup_point(p_prompt: String, p_cb: Callable) -> void:
	prompt_text = p_prompt
	on_interact = p_cb
	add_to_group("interactables")


func get_interact_prompt() -> String:
	if has_meta("prompt"):
		return str(get_meta("prompt"))
	return prompt_text


func interact() -> void:
	if on_interact.is_valid():
		on_interact.call()
