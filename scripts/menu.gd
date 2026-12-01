extends Control
## Главное меню: выбор героя, список миссий, переход к кейсам.

const UI := preload("res://scripts/ui.gd")
const D := preload("res://scripts/data.gd")
const Preview := preload("res://scripts/preview.gd")

var main


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UI.background(self, Color(0.09, 0.1, 0.12))
	var m := UI.margin(self, 24)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	m.add_child(root)

	# Верхняя полоса: название и валюта
	var top := HBoxContainer.new()
	root.add_child(top)
	var title := UI.label("ИЗМАИЛ: ПОСЛЕДНИЙ РУБЕЖ", 32, Color(1.0, 0.8, 0.25))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(UI.label("Монеты: %d    Кристаллы: %d" % [Game.coins(), Game.crystals()], 21, Color(1.0, 0.9, 0.5)))

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 28)
	root.add_child(body)

	# Левая колонка: герои
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 12)
	body.add_child(left)
	left.add_child(UI.label("Выбери героя", 26))
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 9)
	left.add_child(cards)
	var selected: String = Game.selected_hero()
	for hid in D.HERO_ORDER:
		cards.add_child(_hero_card(String(hid), hid == selected))

	var h: Dictionary = D.HEROES[selected]
	var w: Dictionary = h["weapon"]
	var gw: Dictionary = Game.hero_weapon(selected)
	var ga: Dictionary = Game.hero_armor(selected)
	var armor_text: String = "нет"
	if String(ga["name"]) != "":
		armor_text = "%s (защита %d%%)" % [ga["name"], int(float(ga["defense"]) * 100.0)]
	var info_text: String = "%s — %s\n%s\n%s\nЗдоровье: %d    Оружие: %s\nБроня: %s" % [h["name"], h["role"], h["desc"], h["super_desc"], int(float(h["hp"]) + float(ga["hp"])), gw["name"], armor_text]
	var info := UI.label(info_text, 19, Color(0.85, 0.87, 0.9))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(636, 0)
	left.add_child(info)

	var shop_btn := UI.button("КЕЙСЫ: ОРУЖИЕ, БРОНЯ, СКИНЫ", 28, Vector2(0, 76), Color(0.5, 0.28, 0.72))
	shop_btn.pressed.connect(_on_shop)
	left.add_child(shop_btn)

	# Правая колонка: миссии
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 12)
	body.add_child(right)
	right.add_child(UI.label("Миссии", 26))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)

	for i in D.MISSIONS.size():
		var mis: Dictionary = D.MISSIONS[i]
		var unlocked: bool = Game.is_mission_unlocked(i)
		var done: bool = Game.is_mission_done(i)
		var txt: String = "%d. %s" % [i + 1, mis["name"]]
		if done:
			txt = "✓ " + txt
		elif not unlocked:
			txt += "  (закрыто)"
		var color := Color(0.22, 0.3, 0.42)
		if done:
			color = Color(0.2, 0.45, 0.3)
		var b := UI.button(txt, 24, Vector2(0, 68), color)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.custom_minimum_size = Vector2(200, 68)
		b.disabled = not unlocked
		b.pressed.connect(_on_mission.bind(i))
		list.add_child(b)
		var desc_text: String = "%s  Награда: %d монет, %d кристаллов (первый раз)" % [mis["desc"], int(mis["reward"]), int(mis["crystals"])]
		var d := UI.label(desc_text, 15, Color(0.65, 0.67, 0.7))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(200, 0)
		list.add_child(d)


func _hero_card(hid: String, is_selected: bool) -> Button:
	var h: Dictionary = D.HEROES[hid]
	var b := Button.new()
	b.custom_minimum_size = Vector2(120, 196)
	b.focus_mode = Control.FOCUS_NONE
	UI.style_button(b, Color(0.25, 0.35, 0.55) if is_selected else Color(0.16, 0.17, 0.2), is_selected)
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(vb)
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pv = Preview.new()
	pv.custom_minimum_size = Vector2(0, 100)
	pv.style = Game.hero_style(hid)
	vb.add_child(pv)
	var n := UI.label(String(h["name"]), 23)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(n)
	var r := UI.label(String(h["role"]), 13, Color(0.8, 0.8, 0.8))
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(r)
	b.pressed.connect(_on_hero.bind(hid))
	return b


func _on_hero(hid: String) -> void:
	Game.select_hero(hid)
	main.show_menu()


func _on_mission(index: int) -> void:
	main.show_battle(index)


func _on_shop() -> void:
	main.show_shop()
