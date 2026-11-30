extends Node
## Корневой узел: переключает экраны (меню, магазин, бой).

const MenuScreen := preload("res://scripts/menu.gd")
const ShopScreen := preload("res://scripts/shop.gd")
const BattleScreen := preload("res://scripts/battle.gd")

var current: Node = null


func _ready() -> void:
	# Для автопроверки на GitHub: godot --headless -- --smoke-battle=N сразу запускает бой N
	for arg in OS.get_cmdline_user_args():
		if String(arg).begins_with("--smoke-battle="):
			show_battle(int(String(arg).get_slice("=", 1)))
			return
		if arg == "--smoke-shop":
			show_shop()
			return
	show_menu()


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
	_switch(s)


func show_battle(mission_index: int) -> void:
	var b = BattleScreen.new()
	b.main = self
	b.mission_index = mission_index
	_switch(b)
