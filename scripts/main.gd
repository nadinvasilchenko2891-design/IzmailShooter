extends Node
## Корневой узел: переключает экраны (меню, магазин, бой).
##
## Служебные параметры запуска (для автопроверки и скриншотов на GitHub):
##   -- --smoke-battle=N   сразу открыть бой N
##   -- --smoke-shop       сразу открыть кейсы
##   -- --open-case=ID     в кейсах сразу открыть кейс ID
##   -- --autofire         герой сам стреляет по врагам
##   -- --overview         показать всю карту
##   -- --super-at=SEC     включить суперспособность через SEC секунд
##   -- --hero=ID          выбрать героя
##   -- --give-all         выдать все предметы (для показа)
##   -- --equip=A,B        надеть предметы на выбранного героя
##   -- --demo             дать монеты и кристаллы для показа
##   -- --shot=PATH --delay=SEC   сделать скриншот через SEC секунд и выйти

const D := preload("res://scripts/data.gd")
const MenuScreen := preload("res://scripts/menu.gd")
const ShopScreen := preload("res://scripts/shop.gd")
const BattleScreen := preload("res://scripts/battle.gd")

var current: Node = null
var autofire := false
var auto_open_case := ""
var overview := false
var super_at := -1.0
var tank_demo := false


func _ready() -> void:
	var battle_index := -1
	var open_shop := false
	var shot_path := ""
	var delay := 3.0
	for a in OS.get_cmdline_user_args():
		var arg := String(a)
		if arg.begins_with("--smoke-battle="):
			battle_index = int(arg.get_slice("=", 1))
		elif arg == "--smoke-shop":
			open_shop = true
		elif arg.begins_with("--open-case="):
			auto_open_case = arg.get_slice("=", 1)
		elif arg == "--autofire":
			autofire = true
		elif arg == "--overview":
			overview = true
		elif arg == "--tank-demo":
			tank_demo = true
		elif arg.begins_with("--super-at="):
			super_at = float(arg.get_slice("=", 1))
		elif arg.begins_with("--hero="):
			Game.select_hero(arg.get_slice("=", 1))
		elif arg == "--give-all":
			for id in D.ITEMS:
				if not (id in Game.owned()):
					Game.owned().append(id)
			Game.save_game()
		elif arg.begins_with("--equip="):
			for id in arg.get_slice("=", 1).split(","):
				if not Game.is_equipped(id):
					Game.toggle_equip(id)
		elif arg == "--demo":
			Game.add_coins(400)
			Game.add_crystals(600)
		elif arg.begins_with("--shot="):
			shot_path = arg.get_slice("=", 1)
		elif arg.begins_with("--delay="):
			delay = float(arg.get_slice("=", 1))

	if battle_index >= 0:
		show_battle(battle_index)
	elif open_shop:
		show_shop()
	else:
		show_menu()

	if shot_path != "":
		_take_shot(shot_path, delay)


func _take_shot(path: String, delay: float) -> void:
	await get_tree().create_timer(delay, true).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("Скриншот сохранён: ", path)
	get_tree().quit()


func _switch(node: Node) -> void:
	get_tree().paused = false
	if current != null:
		current.queue_free()
	current = node
	add_child(node)


func show_menu() -> void:
	var m = MenuScreen.new()
	m.main = self
	_switch(m)


func show_shop() -> void:
	var s = ShopScreen.new()
	s.main = self
	s.auto_open = auto_open_case
	_switch(s)


func show_battle(mission_index: int) -> void:
	var b = BattleScreen.new()
	b.main = self
	b.mission_index = mission_index
	b.autofire = autofire
	b.overview = overview
	b.super_at = super_at
	b.tank_demo = tank_demo
	_switch(b)
