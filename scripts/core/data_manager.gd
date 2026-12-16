extends Node
## 核心配置数据中心 (DataManager) —— 统一加载并索引 res://data/ 下所有 JSON 数据

var realms: Dictionary = {}
var realm_order_list: Array = []
var spirit_elements: Dictionary = {}
var spirit_count_tiers: Dictionary = {}
var techniques: Dictionary = {}
var items: Dictionary = {}
var currency_rates: Dictionary = {}
var skills: Dictionary = {}
var recipes: Dictionary = {}
var enemies: Dictionary = {}
var factions: Dictionary = {}
var shops: Dictionary = {}
var npcs: Dictionary = {}
var quests: Dictionary = {}
var maps: Dictionary = {}
var regions_roadmap: Array = []


func _ready() -> void:
	load_all_data()


func load_all_data() -> void:
	var realms_doc := _read_json("res://data/cultivation/realms.json")
	realms.clear()
	realm_order_list.clear()
	for r in realms_doc.get("realms", []):
		realms[r["id"]] = r
		realm_order_list.append(r["id"])

	var roots_doc := _read_json("res://data/cultivation/spirit_roots.json")
	spirit_elements = roots_doc.get("elements", {})
	spirit_count_tiers = roots_doc.get("count_tiers", {})

	var tech_doc := _read_json("res://data/cultivation/techniques.json")
	techniques.clear()
	for t in tech_doc.get("techniques", []):
		techniques[t["id"]] = t

	var items_doc := _read_json("res://data/items/items.json")
	currency_rates = items_doc.get("currency_rates", {})
	items.clear()
	for it in items_doc.get("items", []):
		items[it["id"]] = it

	var skills_doc := _read_json("res://data/skills/skills.json")
	skills.clear()
	for sk in skills_doc.get("skills", []):
		skills[sk["id"]] = sk

	var recipes_doc := _read_json("res://data/crafting/recipes.json")
	recipes.clear()
	for rc in recipes_doc.get("recipes", []):
		recipes[rc["id"]] = rc

	var enemies_doc := _read_json("res://data/enemies/enemies.json")
	enemies.clear()
	for en in enemies_doc.get("enemies", []):
		enemies[en["id"]] = en

	var npcs_doc := _read_json("res://data/npcs/npcs.json")
	factions.clear()
	for fc in npcs_doc.get("factions", []):
		factions[fc["id"]] = fc
	shops = npcs_doc.get("shops", {})
	npcs.clear()
	for np in npcs_doc.get("npcs", []):
		npcs[np["id"]] = np

	var quests_doc := _read_json("res://data/quests/quests.json")
	quests.clear()
	for q in quests_doc.get("quests", []):
		quests[q["id"]] = q

	var maps_doc := _read_json("res://data/maps/maps.json")
	regions_roadmap = maps_doc.get("regions_roadmap", [])
	maps = maps_doc.get("maps", {})


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("DataManager: 缺少配置文件 " + path)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	push_error("DataManager: JSON 解析失败 " + path)
	return {}


func get_realm(realm_id: String) -> Dictionary:
	return realms.get(realm_id, realms.get("mortal", {}))


func get_item(item_id: String) -> Dictionary:
	return items.get(item_id, {})


func get_technique(tech_id: String) -> Dictionary:
	return techniques.get(tech_id, {})


func get_skill(skill_id: String) -> Dictionary:
	return skills.get(skill_id, {})


func get_enemy(enemy_id: String) -> Dictionary:
	return enemies.get(enemy_id, {})


func get_npc(npc_id: String) -> Dictionary:
	return npcs.get(npc_id, {})


func get_quest(quest_id: String) -> Dictionary:
	return quests.get(quest_id, {})


func get_map(map_id: String) -> Dictionary:
	return maps.get(map_id, {})
