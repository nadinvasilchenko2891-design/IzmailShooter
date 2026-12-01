extends Control
## Экран боя: здоровье, волна, два виртуальных джойстика, кнопки умения и паузы.
## Левая половина экрана — движение, правая — прицел и стрельба.
## Если просто держать палец справа — герой сам целится в ближайшего врага.

const UI := preload("res://scripts/ui.gd")
const D := preload("res://scripts/data.gd")
const STICK_R := 90.0

var battle
var left_idx := -1
var right_idx := -1
var left_origin := Vector2.ZERO
var left_pos := Vector2.ZERO
var right_origin := Vector2.ZERO
var right_pos := Vector2.ZERO

var ability_btn: Button
var super_btn: Button
var pause_btn: Button
var wave_label: Label
var coins_label: Label
var msg_label: Label
var msg_time := 0.0
var overlay: Control = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	wave_label = UI.label("", 24)
	wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(wave_label)
	coins_label = UI.label("", 24, Color(1.0, 0.85, 0.3))
	coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(coins_label)
	msg_label = UI.label("", 46, Color(1.0, 0.85, 0.3))
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_label.add_theme_color_override("font_outline_color", Color.BLACK)
	msg_label.add_theme_constant_override("outline_size", 8)
	add_child(msg_label)

	if battle.real_map:
		var attr := UI.label("Карта: © участники OpenStreetMap", 13, Color(1, 1, 1, 0.55))
		attr.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		attr.add_theme_constant_override("outline_size", 4)
		attr.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		attr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		attr.position.y -= 6
		add_child(attr)

	pause_btn = UI.button("II", 28, Vector2(84, 64))
	pause_btn.pressed.connect(_on_pause)
	add_child(pause_btn)

	var ab_name: String = D.HEROES[battle.player.hero_id]["ability"]
	ability_btn = UI.button(ab_name, 24, Vector2(160, 110), Color(0.6, 0.35, 0.15))
	ability_btn.pressed.connect(_on_ability)
	add_child(ability_btn)

	super_btn = UI.button("СУПЕР", 22, Vector2(160, 96), Color(0.75, 0.55, 0.1))
	super_btn.pressed.connect(_on_super)
	add_child(super_btn)

	resized.connect(_layout)
	_layout()


func _layout() -> void:
	var s := size
	if s.x < 10.0:
		s = get_viewport_rect().size
	wave_label.position = Vector2(s.x / 2.0 - 250.0, 16.0)
	wave_label.size = Vector2(500, 36)
	coins_label.position = Vector2(s.x - 420.0, 26.0)
	coins_label.size = Vector2(300, 36)
	msg_label.position = Vector2(0, s.y * 0.26)
	msg_label.size = Vector2(s.x, 70)
	pause_btn.position = Vector2(s.x - 104.0, 16.0)
	ability_btn.position = Vector2(s.x - 440.0, s.y - 180.0)
	super_btn.position = Vector2(s.x - 440.0, s.y - 300.0)


func _process(delta: float) -> void:
	if battle == null or battle.player == null:
		return
	var p = battle.player
	ability_btn.text = p.ability_label()
	ability_btn.disabled = not p.ability_ready()
	var sup_name: String = D.HEROES[p.hero_id]["super"]
	var charge: float = p.super_charge
	if p.super_ready():
		super_btn.text = "СУПЕР!\n" + sup_name
		super_btn.disabled = false
	else:
		super_btn.text = "%s\n%d%%" % [sup_name, int(charge * 100.0)]
		super_btn.disabled = true
	var waves_arr: Array = battle.mission["waves"]
	var total_waves: int = waves_arr.size()
	wave_label.text = "Волна %d/%d    Врагов: %d" % [maxi(int(battle.wave), 1), total_waves, maxi(int(battle.enemies_alive), 0)]
	coins_label.text = "Монеты: %d" % int(battle.earned_coins)
	if msg_time > 0.0:
		msg_time -= delta
		msg_label.modulate.a = clampf(msg_time, 0.0, 1.0)
	queue_redraw()


func show_message(text: String, duration: float) -> void:
	msg_label.text = text
	msg_time = duration
	msg_label.modulate.a = 1.0


# ---------- Джойстики ----------

func _over_button(pos: Vector2) -> bool:
	if overlay != null:
		return true
	for b in [ability_btn, super_btn, pause_btn]:
		var btn: Button = b
		if btn.visible and btn.get_global_rect().grow(10.0).has_point(pos):
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			if _over_button(e.position):
				return
			if e.position.x < size.x * 0.5:
				if left_idx == -1:
					left_idx = e.index
					left_origin = e.position
					left_pos = e.position
			elif right_idx == -1:
				right_idx = e.index
				right_origin = e.position
				right_pos = e.position
		else:
			if e.index == left_idx:
				left_idx = -1
			if e.index == right_idx:
				right_idx = -1
		_update_player()
	elif event is InputEventScreenDrag:
		var e := event as InputEventScreenDrag
		if e.index == left_idx:
			left_pos = e.position
		elif e.index == right_idx:
			right_pos = e.position
		_update_player()


func _update_player() -> void:
	var p = battle.player
	if p == null:
		return
	if left_idx != -1:
		p.move_input = ((left_pos - left_origin) / STICK_R).limit_length(1.0)
	else:
		p.move_input = Vector2.ZERO
	if right_idx != -1:
		p.aim_input = ((right_pos - right_origin) / STICK_R).limit_length(1.0)
		p.fire_held = true
	else:
		p.aim_input = Vector2.ZERO
		p.fire_held = false


func _release_sticks() -> void:
	left_idx = -1
	right_idx = -1
	_update_player()


# ---------- Рисование ----------

func _draw() -> void:
	if battle == null or battle.player == null:
		return
	var p = battle.player
	var font := ThemeDB.fallback_font
	var hp: float = p.hp
	var max_hp: float = p.max_hp
	var ratio := clampf(hp / max_hp, 0.0, 1.0)
	draw_rect(Rect2(20, 20, 340, 32), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(23, 23, 334.0 * ratio, 26), Color(0.2, 0.8, 0.3) if ratio > 0.35 else Color(0.9, 0.25, 0.2))
	var hero_name: String = D.HEROES[p.hero_id]["name"]
	draw_string(font, Vector2(32, 44), "%s   %d / %d" % [hero_name, int(hp), int(max_hp)], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color.WHITE)
	var t = battle.tank
	if t != null and is_instance_valid(t) and p.vehicle != null:
		var tr: float = clampf(float(t.hp) / float(t.max_hp), 0.0, 1.0)
		draw_rect(Rect2(20, 58, 340, 26), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(23, 61, 334.0 * tr, 20), Color(0.55, 0.62, 0.35))
		var rl: float = float(t.reload_t)
		var rtext: String = "заряжено" if rl <= 0.0 else "перезарядка %.1f" % rl
		draw_string(font, Vector2(32, 78), "Танк  %d / %d   пушка: %s" % [int(t.hp), int(t.max_hp), rtext], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)

	if float(battle.slow_timer) > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.3, 0.5, 1.0, 0.12))

	if overlay == null:
		_draw_stick(left_idx != -1, left_origin, left_pos, Vector2(190, size.y - 170), "Движение")
		_draw_stick(right_idx != -1, right_origin, right_pos, Vector2(size.x - 190, size.y - 170), "Прицел / огонь")


func _draw_stick(active: bool, origin: Vector2, pos: Vector2, idle_center: Vector2, caption: String) -> void:
	var c := origin if active else idle_center
	var k := pos if active else idle_center
	draw_circle(c, STICK_R, Color(1, 1, 1, 0.1))
	draw_arc(c, STICK_R, 0.0, TAU, 48, Color(1, 1, 1, 0.35), 3.0)
	var off := (k - c).limit_length(STICK_R)
	draw_circle(c + off, 38.0, Color(1, 1, 1, 0.4 if active else 0.2))
	if not active:
		draw_string(ThemeDB.fallback_font, c + Vector2(-100, STICK_R + 26.0), caption, HORIZONTAL_ALIGNMENT_CENTER, 200, 18, Color(1, 1, 1, 0.5))


# ---------- Кнопки и окна ----------

func _on_ability() -> void:
	battle.player.use_ability()


func _on_super() -> void:
	battle.player.use_super()


func _on_pause() -> void:
	if overlay != null:
		return
	_release_sticks()
	get_tree().paused = true
	var parts: Array = UI.modal(self, 460)
	overlay = parts[0]
	var vb: VBoxContainer = parts[1]
	var t := UI.label("ПАУЗА", 44, Color(1.0, 0.8, 0.25))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var cont := UI.button("Продолжить", 26, Vector2(0, 68), Color(0.22, 0.55, 0.32))
	cont.pressed.connect(_on_resume)
	vb.add_child(cont)
	var again := UI.button("Начать заново", 26)
	again.pressed.connect(_on_restart)
	vb.add_child(again)
	var menu := UI.button("Выйти в меню", 26)
	menu.pressed.connect(_on_menu)
	vb.add_child(menu)


func _on_resume() -> void:
	if overlay != null:
		overlay.queue_free()
		overlay = null
	get_tree().paused = false


func _on_restart() -> void:
	battle.restart()


func _on_menu() -> void:
	battle.exit_to_menu()


func _on_next() -> void:
	battle.next_mission()


func show_result(win: bool, title: String, body: String, has_next: bool) -> void:
	_release_sticks()
	if overlay != null:
		overlay.queue_free()
	ability_btn.visible = false
	super_btn.visible = false
	pause_btn.visible = false
	var parts: Array = UI.modal(self, 560)
	overlay = parts[0]
	var vb: VBoxContainer = parts[1]
	var t := UI.label(title, 48, Color(1.0, 0.8, 0.2) if win else Color(1.0, 0.35, 0.3))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	vb.add_child(UI.label(body, 22))
	if win and has_next:
		var nxt := UI.button("Следующая миссия", 26, Vector2(0, 68), Color(0.22, 0.55, 0.32))
		nxt.pressed.connect(_on_next)
		vb.add_child(nxt)
	var again := UI.button("Ещё раз", 26)
	again.pressed.connect(_on_restart)
	vb.add_child(again)
	var menu := UI.button("В меню", 26)
	menu.pressed.connect(_on_menu)
	vb.add_child(menu)
