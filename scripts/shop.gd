extends Control
## Кейсы и инвентарь скинов.

const UI := preload("res://scripts/ui.gd")
const D := preload("res://scripts/data.gd")
const Preview := preload("res://scripts/preview.gd")

var main
var auto_open := ""
var busy := false
var currency_label: Label
var result_label: Label
var result_sub: Label
var inv_list: VBoxContainer
var hint_label: Label
var buttons: Array = []
var overlay: Control = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UI.background(self, Color(0.09, 0.1, 0.12))
	var m := UI.margin(self, 24)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	m.add_child(root)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	root.add_child(top)
	var back := UI.button("< Назад", 24, Vector2(160, 60))
	back.pressed.connect(_on_back)
	buttons.append(back)
	top.add_child(back)
	var title := UI.label("Кейсы и предметы", 34, Color(1.0, 0.8, 0.25))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	currency_label = UI.label("", 24, Color(1.0, 0.9, 0.5))
	top.add_child(currency_label)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 24)
	root.add_child(body)

	# Левая часть: кейсы и результат
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 14)
	left.custom_minimum_size = Vector2(600, 0)
	body.add_child(left)
	var cases := HBoxContainer.new()
	cases.add_theme_constant_override("separation", 12)
	left.add_child(cases)
	for cid in D.CASE_ORDER:
		cases.add_child(_case_card(String(cid)))

	var res_panel := UI.panel(Color(0.14, 0.15, 0.19))
	res_panel.custom_minimum_size = Vector2(0, 130)
	left.add_child(res_panel)
	var res_box := VBoxContainer.new()
	res_box.alignment = BoxContainer.ALIGNMENT_CENTER
	res_panel.add_child(res_box)
	result_label = UI.label("Открой кейс: скины, оружие и броня", 28)
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	res_box.add_child(result_label)
	result_sub = UI.label("", 18, Color(0.8, 0.8, 0.8))
	result_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	res_box.add_child(result_sub)

	var note := UI.label("Шансы выпадения есть в каждом кейсе (кнопка «Шансы»). Повторный предмет превращается в монеты. Кристаллы даются за первое прохождение миссий.", 15, Color(0.6, 0.62, 0.66))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(600, 0)
	left.add_child(note)

	# Правая часть: инвентарь
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	body.add_child(right)
	right.add_child(UI.label("Мои предметы", 26))
	hint_label = UI.label("", 15, Color(0.65, 0.67, 0.7))
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(hint_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	inv_list = VBoxContainer.new()
	inv_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv_list.add_theme_constant_override("separation", 8)
	scroll.add_child(inv_list)

	_refresh()
	if auto_open != "" and D.CASES.has(auto_open):
		_open(auto_open)


func _case_card(cid: String) -> Control:
	var c: Dictionary = D.CASES[cid]
	var p := UI.panel(Color(0.16, 0.17, 0.22))
	p.custom_minimum_size = Vector2(190, 0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	p.add_child(vb)
	var icon = Preview.new()
	icon.mode = "case"
	icon.body_color = c["color"]
	icon.custom_minimum_size = Vector2(0, 90)
	vb.add_child(icon)
	var n := UI.label(String(c["name"]), 21)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(n)
	var price := UI.label(D.currency_name(String(c["currency"]), int(c["price"])), 18, Color(1.0, 0.9, 0.5))
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(price)
	var open_btn := UI.button("Открыть", 24, Vector2(0, 62), Color(0.22, 0.55, 0.32))
	open_btn.pressed.connect(_open.bind(cid))
	buttons.append(open_btn)
	vb.add_child(open_btn)
	var odds_btn := UI.button("Шансы", 19, Vector2(0, 48))
	odds_btn.pressed.connect(_show_odds.bind(cid))
	buttons.append(odds_btn)
	vb.add_child(odds_btn)
	return p


func _refresh() -> void:
	currency_label.text = "Монеты: %d    Кристаллы: %d" % [Game.coins(), Game.crystals()]
	var hero_name: String = D.HEROES[Game.selected_hero()]["name"]
	hint_label.text = "Скин героя — на своего героя. Оружие, броня и скины оружия — на выбранного героя (%s)." % hero_name
	for ch in inv_list.get_children():
		ch.queue_free()
	var items: Array = Game.owned().duplicate()
	if items.is_empty():
		inv_list.add_child(UI.label("Пока пусто. Открой первый кейс!", 20, Color(0.7, 0.7, 0.7)))
		return
	items.sort_custom(_sort_items)
	for iid in items:
		if D.ITEMS.has(iid):
			inv_list.add_child(_item_row(String(iid)))


func _sort_items(a, b) -> bool:
	var ra: int = D.RARITY_ORDER.find(D.ITEMS[a]["rarity"]) if D.ITEMS.has(a) else 0
	var rb: int = D.RARITY_ORDER.find(D.ITEMS[b]["rarity"]) if D.ITEMS.has(b) else 0
	return ra > rb


func _item_row(iid: String) -> Control:
	var it: Dictionary = D.ITEMS[iid]
	var rarity: String = it["rarity"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var sw := ColorRect.new()
	sw.color = it["color"]
	sw.custom_minimum_size = Vector2(36, 36)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(sw)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(vb)
	vb.add_child(UI.label(String(it["name"]), 20, D.RARITY_COLORS[rarity]))
	var kind: String = D.TYPE_NAMES[it["type"]]
	var info: String = "%s • %s" % [D.RARITY_NAMES[rarity], kind]
	if it["type"] == "gun":
		var st: Dictionary = it["stats"]
		info += " • урон %d, выстрелов/сек %.1f, дальность %d" % [int(float(st["damage"]) * int(st["pellets"])), 1.0 / float(st["rate"]), int(st["range"])]
	elif it["type"] == "armor":
		info += " • +%d здоровья, защита %d%%" % [int(it["hp"]), int(float(it["defense"]) * 100.0)]
	var info_label := UI.label(info, 15, Color(0.65, 0.67, 0.7))
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(info_label)
	var equipped: bool = Game.is_equipped(iid)
	var btn := UI.button("Снять" if equipped else "Надеть", 20, Vector2(140, 52), Color(0.35, 0.35, 0.38) if equipped else Color(0.22, 0.4, 0.62))
	btn.pressed.connect(_on_equip.bind(iid))
	row.add_child(btn)
	return row


func _on_equip(iid: String) -> void:
	if busy:
		return
	Game.toggle_equip(iid)
	_refresh()


func _set_buttons_disabled(v: bool) -> void:
	for b in buttons:
		b.disabled = v


func _show_item(iid: String, sub: String) -> void:
	var it: Dictionary = D.ITEMS[iid]
	result_label.text = String(it["name"])
	result_label.add_theme_color_override("font_color", D.RARITY_COLORS[it["rarity"]])
	result_sub.text = sub


func _open(cid: String) -> void:
	if busy:
		return
	var c: Dictionary = D.CASES[cid]
	if not Game.can_afford(cid):
		result_label.text = "Не хватает " + ("монет" if c["currency"] == "coins" else "кристаллов")
		result_label.add_theme_color_override("font_color", Color(1.0, 0.4, 0.3))
		result_sub.text = "Проходи миссии, чтобы заработать ещё."
		return
	var res: Dictionary = Game.open_case(cid)
	if res.is_empty():
		return
	busy = true
	_set_buttons_disabled(true)
	currency_label.text = "Монеты: %d    Кристаллы: %d" % [Game.coins(), Game.crystals()]
	var ids: Array = D.ITEMS.keys()
	for i in 24:
		_show_item(String(ids.pick_random()), "Открываем...")
		await get_tree().create_timer(0.04 + i * 0.009).timeout
	var item_id: String = res["item"]
	var sub := "Новый предмет! Надень его в списке справа."
	if res["duplicate"]:
		sub = "Повтор — превращён в %d монет." % int(res["refund"])
	_show_item(item_id, "%s • %s" % [D.RARITY_NAMES[D.ITEMS[item_id]["rarity"]], sub])
	busy = false
	_set_buttons_disabled(false)
	_refresh()


func _show_odds(cid: String) -> void:
	if overlay != null or busy:
		return
	var c: Dictionary = D.CASES[cid]
	var odds: Dictionary = c["odds"]
	var lines := PackedStringArray()
	for r in D.RARITY_ORDER:
		var ch: float = float(odds.get(r, 0.0))
		if ch <= 0.0:
			continue
		var pool: Array = D.items_of_rarity(String(r))
		lines.append("%s — %.1f%%" % [D.RARITY_NAMES[r], ch * 100.0])
		for iid in pool:
			lines.append("      %s — %.2f%%" % [D.ITEMS[iid]["name"], ch * 100.0 / pool.size()])
	var parts: Array = UI.modal(self, 640)
	overlay = parts[0]
	var vb: VBoxContainer = parts[1]
	vb.add_child(UI.label("Шансы: " + String(c["name"]), 28, Color(1.0, 0.8, 0.25)))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(600, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	scroll.add_child(UI.label("\n".join(lines), 18))
	var close := UI.button("Закрыть", 24)
	close.pressed.connect(_close_odds)
	vb.add_child(close)


func _close_odds() -> void:
	if overlay != null:
		overlay.queue_free()
		overlay = null


func _on_back() -> void:
	if busy:
		return
	main.show_menu()
