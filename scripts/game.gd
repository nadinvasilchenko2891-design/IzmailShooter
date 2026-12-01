extends Node
## Глобальное состояние игрока: валюта, скины, прогресс. Сохраняется в файл.

const D := preload("res://scripts/data.gd")
const SAVE_PATH := "user://save.json"

var data: Dictionary = {}


func _ready() -> void:
	load_game()


func _defaults() -> Dictionary:
	var eq := {}
	for hid in D.HERO_ORDER:
		eq[hid] = {"hero": "", "weapon": "", "gun": "", "armor": ""}
	return {
		"coins": 150,
		"crystals": 10,
		"owned": [],
		"equipped": eq,
		"selected_hero": "sasha",
		"completed": [],
	}


func load_game() -> void:
	data = _defaults()
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for k in data.keys():
		if parsed.has(k) and typeof(parsed[k]) == typeof(data[k]):
			data[k] = parsed[k]
	if typeof(parsed.get("coins")) == TYPE_FLOAT or typeof(parsed.get("coins")) == TYPE_INT:
		data["coins"] = int(parsed["coins"])
	if typeof(parsed.get("crystals")) == TYPE_FLOAT or typeof(parsed.get("crystals")) == TYPE_INT:
		data["crystals"] = int(parsed["crystals"])
	var eq: Dictionary = data["equipped"]
	for hid in D.HERO_ORDER:
		if not eq.has(hid) or typeof(eq[hid]) != TYPE_DICTIONARY:
			eq[hid] = {"hero": "", "weapon": ""}
		var slot: Dictionary = eq[hid]
		for key in ["hero", "weapon", "gun", "armor"]:
			if not slot.has(key):
				slot[key] = ""
	if not D.HEROES.has(data["selected_hero"]):
		data["selected_hero"] = "sasha"


func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))


# --- Валюта ---

func coins() -> int:
	return int(data["coins"])


func crystals() -> int:
	return int(data["crystals"])


func add_coins(amount: int) -> void:
	data["coins"] = coins() + amount
	save_game()


func add_crystals(amount: int) -> void:
	data["crystals"] = crystals() + amount
	save_game()


# --- Герои и скины ---

func selected_hero() -> String:
	return String(data["selected_hero"])


func select_hero(hid: String) -> void:
	if D.HEROES.has(hid):
		data["selected_hero"] = hid
		save_game()


func owned() -> Array:
	return data["owned"]


func _equipped_slot(hid: String) -> Dictionary:
	var eq: Dictionary = data["equipped"]
	return eq[hid]


func hero_color(hid: String) -> Color:
	var skin: String = String(_equipped_slot(hid).get("hero", ""))
	if skin != "" and D.ITEMS.has(skin):
		return D.ITEMS[skin]["color"]
	return D.HEROES[hid]["color"]


func weapon_color(hid: String) -> Color:
	var skin: String = String(_equipped_slot(hid).get("weapon", ""))
	if skin != "" and D.ITEMS.has(skin):
		return D.ITEMS[skin]["color"]
	return D.DEFAULT_WEAPON_COLOR


func _equipped_item(hid: String, slot_name: String) -> Dictionary:
	var id: String = String(_equipped_slot(hid).get(slot_name, ""))
	if id != "" and D.ITEMS.has(id) and id in owned():
		return D.ITEMS[id]
	return {}


## Оружие героя: из кейса, если надето, иначе родное
func hero_weapon(hid: String) -> Dictionary:
	var g := _equipped_item(hid, "gun")
	if not g.is_empty():
		return g["stats"]
	return D.HEROES[hid]["weapon"]


## Броня героя: {"name", "hp", "defense"}
func hero_armor(hid: String) -> Dictionary:
	var a := _equipped_item(hid, "armor")
	if not a.is_empty():
		return {"name": a["name"], "hp": float(a["hp"]), "defense": float(a["defense"])}
	return {"name": "", "hp": 0.0, "defense": 0.0}


## Внешний вид солдата-героя для рисования
func hero_style(hid: String) -> Dictionary:
	var h: Dictionary = D.HEROES[hid]
	var w := hero_weapon(hid)
	var vest: Color = h["vest"]
	var helmet: Color = hero_color(hid).darkened(0.15)
	var a := _equipped_item(hid, "armor")
	if not a.is_empty():
		vest = a["color"]
		helmet = vest.lightened(0.1)
	var gun_col := weapon_color(hid)
	var g := _equipped_item(hid, "gun")
	if not g.is_empty() and String(_equipped_slot(hid).get("weapon", "")) == "":
		gun_col = g["color"]
	return {
		"uniform": hero_color(hid),
		"vest": vest,
		"helmet": helmet,
		"gun": gun_col,
		"weapon": w["kind"],
		"head": "helmet",
		"camo": true,
		"band": Color(1.0, 0.85, 0.1),
		"backpack": true,
	}


func is_equipped(item_id: String) -> bool:
	var it: Dictionary = D.ITEMS[item_id]
	if it["type"] == "hero":
		return String(_equipped_slot(String(it["hero"])).get("hero", "")) == item_id
	return String(_equipped_slot(selected_hero()).get(String(it["type"]), "")) == item_id


## Надеть или снять скин. Скин оружия надевается на выбранного героя.
func toggle_equip(item_id: String) -> void:
	if not (item_id in owned()):
		return
	var it: Dictionary = D.ITEMS[item_id]
	if it["type"] == "hero":
		var slot := _equipped_slot(String(it["hero"]))
		slot["hero"] = "" if slot.get("hero", "") == item_id else item_id
	else:
		var slot := _equipped_slot(selected_hero())
		var key: String = it["type"]
		slot[key] = "" if slot.get(key, "") == item_id else item_id
	save_game()


# --- Кейсы ---

func can_afford(case_id: String) -> bool:
	var c: Dictionary = D.CASES[case_id]
	return int(data[c["currency"]]) >= int(c["price"])


func _roll_rarity(odds: Dictionary) -> String:
	var r := randf()
	var acc := 0.0
	var last := "common"
	for rarity in D.RARITY_ORDER:
		var ch: float = float(odds.get(rarity, 0.0))
		if ch <= 0.0:
			continue
		last = rarity
		acc += ch
		if r < acc:
			return rarity
	return last


## Открывает кейс. Возвращает {"item", "duplicate", "refund"} или {} если не хватает валюты.
func open_case(case_id: String) -> Dictionary:
	if not can_afford(case_id):
		return {}
	var c: Dictionary = D.CASES[case_id]
	var cur: String = c["currency"]
	data[cur] = int(data[cur]) - int(c["price"])
	var rarity := _roll_rarity(c["odds"])
	var pool: Array = D.items_of_rarity(rarity)
	var item_id: String = pool.pick_random()
	var dup: bool = item_id in owned()
	var refund := 0
	if dup:
		refund = int(D.DUPLICATE_REFUND[rarity])
		data["coins"] = coins() + refund
	else:
		owned().append(item_id)
	save_game()
	return {"item": item_id, "duplicate": dup, "refund": refund}


# --- Миссии ---

func is_mission_done(index: int) -> bool:
	var m: Dictionary = D.MISSIONS[index]
	return m["id"] in data["completed"]


func is_mission_unlocked(index: int) -> bool:
	return index == 0 or is_mission_done(index - 1)


## Засчитывает победу. Возвращает количество кристаллов за первое прохождение.
func complete_mission(index: int, earned_coins: int) -> int:
	var m: Dictionary = D.MISSIONS[index]
	var gained := 0
	if not is_mission_done(index):
		var completed: Array = data["completed"]
		completed.append(m["id"])
		gained = int(m["crystals"])
		data["crystals"] = crystals() + gained
	data["coins"] = coins() + earned_coins
	save_game()
	return gained
