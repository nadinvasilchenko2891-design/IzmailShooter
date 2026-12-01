extends Node2D
## Бой: карта локации Измаила, волны террористов, награды.

const D := preload("res://scripts/data.gd")
const PlayerScript := preload("res://scripts/player.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const BulletScript := preload("res://scripts/bullet.gd")
const PickupScript := preload("res://scripts/pickup.gd")
const GrenadeScript := preload("res://scripts/grenade.gd")
const HudScript := preload("res://scripts/hud.gd")

const MAP_SIZE := Vector2(2400, 1600)
const PLAYER_SPAWN := Vector2(250, 800)

# Слои столкновений
const LAYER_WALL := 1
const LAYER_PLAYER := 2
const LAYER_ENEMY := 4
const LAYER_WATER := 8

var main
var autofire := false
var mission_index := 0
var mission: Dictionary = {}
var theme := ""

var rng := RandomNumberGenerator.new()
var ground_color := Color(0.4, 0.42, 0.38)
var obstacles: Array = []  # [{"rect": Rect2, "color": Color}]
var water: Array = []  # [Rect2]

var world: Node2D
var player
var hud
var wave := 0
var enemies_alive := 0
var earned_coins := 0
var kills := 0
var enemy_time_scale := 1.0
var slow_timer := 0.0
var finished := false


func _ready() -> void:
	mission = D.MISSIONS[mission_index]
	theme = String(mission["theme"])
	rng.seed = hash(String(mission["id"]))
	_build_map()
	world = Node2D.new()
	add_child(world)
	_spawn_player()
	var layer := CanvasLayer.new()
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	hud = HudScript.new()
	hud.battle = self
	layer.add_child(hud)
	hud.show_message(String(mission["name"]), 2.5)
	get_tree().create_timer(2.0, false).timeout.connect(_start_next_wave)


func _process(delta: float) -> void:
	if slow_timer > 0.0:
		slow_timer -= delta
		if slow_timer <= 0.0:
			enemy_time_scale = 1.0


# ---------- Карта ----------

func _build_map() -> void:
	var w := MAP_SIZE.x
	var h := MAP_SIZE.y
	match theme:
		"embankment":
			ground_color = Color(0.55, 0.53, 0.47)
			water.append(Rect2(0, 0, w, 280))
			for i in 18:
				var r := Rect2(rng.randf_range(450, w - 200), rng.randf_range(380, h - 160), rng.randf_range(70, 150), rng.randf_range(40, 90))
				_try_add(r, Color(0.33, 0.5, 0.3))
		"market":
			ground_color = Color(0.5, 0.47, 0.42)
			var stall_colors := [Color(0.75, 0.3, 0.25), Color(0.25, 0.5, 0.75), Color(0.8, 0.65, 0.2), Color(0.3, 0.6, 0.35)]
			var x := 480.0
			while x < w - 200:
				var y := 160.0
				while y < h - 160:
					if rng.randf() < 0.75:
						_try_add(Rect2(x, y, 170, 70), stall_colors[rng.randi() % stall_colors.size()])
					y += 230.0
				x += 270.0
		"street":
			ground_color = Color(0.42, 0.43, 0.45)
			var bx := 0.0
			while bx < w:
				var bw := rng.randf_range(220, 320)
				var top_h := rng.randf_range(200, 300)
				var bot_h := rng.randf_range(200, 300)
				_add_obstacle(Rect2(bx, 0, bw - 30, top_h), Color(0.58, 0.47, 0.4))
				_add_obstacle(Rect2(bx, h - bot_h, bw - 30, bot_h), Color(0.5, 0.45, 0.5))
				bx += bw
			var car_colors := [Color(0.8, 0.2, 0.2), Color(0.9, 0.9, 0.9), Color(0.2, 0.3, 0.6), Color(0.15, 0.15, 0.15)]
			for i in 12:
				var r := Rect2(rng.randf_range(450, w - 200), rng.randf_range(480, h - 560), 110, 52)
				_try_add(r, car_colors[rng.randi() % car_colors.size()])
		"port":
			ground_color = Color(0.45, 0.45, 0.43)
			water.append(Rect2(0, h - 250, w, 250))
			var cont_colors := [Color(0.7, 0.25, 0.2), Color(0.2, 0.4, 0.7), Color(0.25, 0.55, 0.35), Color(0.8, 0.55, 0.15)]
			var cx := 480.0
			while cx < w - 220:
				var cy := 120.0
				while cy < h - 420:
					if rng.randf() < 0.6:
						_try_add(Rect2(cx, cy, 190, 72), cont_colors[rng.randi() % cont_colors.size()])
					cy += 175.0
				cx += 270.0
		"fortress":
			ground_color = Color(0.42, 0.5, 0.33)
			var wall := Color(0.62, 0.56, 0.46)
			var l := 650.0
			var t := 230.0
			var r_edge := 2250.0
			var b := 1370.0
			var th := 50.0
			_add_obstacle(Rect2(l, t, 600, th), wall)
			_add_obstacle(Rect2(l + 800, t, r_edge - l - 800, th), wall)
			_add_obstacle(Rect2(l, b, 900, th), wall)
			_add_obstacle(Rect2(l + 1100, b, r_edge - l - 1100, th), wall)
			_add_obstacle(Rect2(l, t, th, 450), wall)
			_add_obstacle(Rect2(l, t + 700, th, b - t - 700 + th), wall)
			_add_obstacle(Rect2(r_edge - th, t, th, b - t + th), wall)
			for corner in [Vector2(l, t), Vector2(r_edge, t), Vector2(l, b), Vector2(r_edge, b)]:
				var cv: Vector2 = corner
				_add_obstacle(Rect2(cv - Vector2(60, 60), Vector2(130, 130)), wall.darkened(0.1))
			for i in 10:
				var r := Rect2(rng.randf_range(l + 140, r_edge - 260), rng.randf_range(t + 140, b - 160), rng.randf_range(60, 130), rng.randf_range(50, 110))
				_try_add(r, Color(0.5, 0.46, 0.4))

	for o in obstacles:
		_add_static(o["rect"], LAYER_WALL)
	for wr in water:
		_add_static(wr, LAYER_WATER)
	_add_static(Rect2(-100, -100, w + 200, 100), LAYER_WALL)
	_add_static(Rect2(-100, h, w + 200, 100), LAYER_WALL)
	_add_static(Rect2(-100, 0, 100, h), LAYER_WALL)
	_add_static(Rect2(w, 0, 100, h), LAYER_WALL)
	queue_redraw()


func _add_obstacle(r: Rect2, color: Color) -> void:
	obstacles.append({"rect": r, "color": color})


## Добавляет препятствие, только если оно не мешает проходам и точке старта.
func _try_add(r: Rect2, color: Color) -> void:
	var safe := Rect2(PLAYER_SPAWN - Vector2(180, 180), Vector2(360, 360))
	if r.intersects(safe):
		return
	for o in obstacles:
		var orect: Rect2 = o["rect"]
		if orect.grow(70).intersects(r):
			return
	for wr in water:
		var wrect: Rect2 = wr
		if wrect.grow(40).intersects(r):
			return
	_add_obstacle(r, color)


func _add_static(r: Rect2, layer: int) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = r.get_center()
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


func _free_point(min_dist_from_player: float) -> Vector2:
	for attempt in 80:
		var p := Vector2(rng.randf_range(80, MAP_SIZE.x - 80), rng.randf_range(80, MAP_SIZE.y - 80))
		if player != null:
			var pp: Vector2 = player.global_position
			if p.distance_to(pp) < min_dist_from_player:
				continue
		var ok := true
		for o in obstacles:
			var orect: Rect2 = o["rect"]
			if orect.grow(40).has_point(p):
				ok = false
				break
		if ok:
			for wr in water:
				var wrect: Rect2 = wr
				if wrect.grow(40).has_point(p):
					ok = false
					break
		if ok:
			return p
	return Vector2(MAP_SIZE.x - 200, MAP_SIZE.y / 2.0)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, MAP_SIZE), ground_color)
	var line_col := ground_color.darkened(0.08)
	var gx := 0.0
	while gx <= MAP_SIZE.x:
		draw_line(Vector2(gx, 0), Vector2(gx, MAP_SIZE.y), line_col, 2.0)
		gx += 100.0
	var gy := 0.0
	while gy <= MAP_SIZE.y:
		draw_line(Vector2(0, gy), Vector2(MAP_SIZE.x, gy), line_col, 2.0)
		gy += 100.0

	match theme:
		"street":
			draw_rect(Rect2(0, 430, MAP_SIZE.x, 740), Color(0.3, 0.3, 0.32))
			var dx := 0.0
			while dx < MAP_SIZE.x:
				draw_rect(Rect2(dx, 795, 60, 10), Color(0.9, 0.9, 0.85))
				dx += 120.0
			draw_string(font, Vector2(MAP_SIZE.x / 2.0 - 260, 470), "ПРОСПЕКТ СУВОРОВА", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(1, 1, 1, 0.2))
		"embankment":
			draw_rect(Rect2(0, 280, MAP_SIZE.x, 36), Color(0.72, 0.7, 0.62))
		"fortress":
			draw_string(font, Vector2(1200, 820), "КРЕПОСТЬ", HORIZONTAL_ALIGNMENT_LEFT, -1, 56, Color(1, 1, 1, 0.15))
		"market":
			draw_string(font, Vector2(60, 120), "ЦЕНТРАЛЬНЫЙ РЫНОК", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 1, 1, 0.2))

	for wr in water:
		var r: Rect2 = wr
		draw_rect(r, Color(0.2, 0.4, 0.6))
		var wy := r.position.y + 30.0
		while wy < r.end.y:
			var wx := r.position.x + fmod(wy * 3.0, 160.0)
			while wx < r.end.x:
				draw_line(Vector2(wx, wy), Vector2(wx + 40, wy), Color(0.45, 0.65, 0.85, 0.6), 3.0)
				wx += 160.0
			wy += 45.0
	if theme == "embankment":
		draw_string(font, Vector2(MAP_SIZE.x / 2.0 - 90, 160), "ДУНАЙ", HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Color(1, 1, 1, 0.3))
	elif theme == "port":
		draw_string(font, Vector2(MAP_SIZE.x / 2.0 - 200, MAP_SIZE.y - 110), "ПОРТ ИЗМАИЛ", HORIZONTAL_ALIGNMENT_LEFT, -1, 56, Color(1, 1, 1, 0.3))

	for o in obstacles:
		var r: Rect2 = o["rect"]
		var c: Color = o["color"]
		draw_rect(Rect2(r.position + Vector2(6, 8), r.size), Color(0, 0, 0, 0.25))
		draw_rect(r, c)
		draw_rect(r.grow(-6), c.lightened(0.12))
		draw_rect(r, c.darkened(0.35), false, 3.0)


# ---------- Игрок и враги ----------

func _spawn_player() -> void:
	player = PlayerScript.new()
	player.battle = self
	player.hero_id = Game.selected_hero()
	player.position = PLAYER_SPAWN
	player.fire_held = autofire
	world.add_child(player)
	var cam := Camera2D.new()
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(MAP_SIZE.x)
	cam.limit_bottom = int(MAP_SIZE.y)
	cam.zoom = Vector2(1.15, 1.15)
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 8.0
	player.add_child(cam)
	cam.make_current()


func _spawn_enemy(kind: String) -> void:
	var e = EnemyScript.new()
	e.battle = self
	e.kind = kind
	e.hp_mult = 1.0 + 0.12 * mission_index
	e.position = _free_point(650.0)
	world.add_child(e)
	enemies_alive += 1


func _start_next_wave() -> void:
	if finished or player.dead:
		return
	var waves: Array = mission["waves"]
	wave += 1
	if wave > waves.size():
		_victory()
		return
	var w: Array = waves[wave - 1]
	hud.show_message("Волна %d из %d" % [wave, waves.size()], 1.8)
	for i in int(w[0]):
		_spawn_enemy("normal")
	if w.size() > 1:
		for i in int(w[1]):
			_spawn_enemy("heavy")
	if w.size() > 2 and int(w[2]) > 0:
		for i in int(w[2]):
			_spawn_enemy("boss")
		hud.show_message("Главарь террористов!", 2.5)


func spawn_bullet(pos: Vector2, vel: Vector2, dmg: float, from_player: bool, max_dist: float, color: Color) -> void:
	var b = BulletScript.new()
	b.battle = self
	b.position = pos
	b.velocity = vel
	b.damage = dmg
	b.from_player = from_player
	b.max_dist = max_dist
	b.color = color
	world.add_child.call_deferred(b)


func has_line_of_sight(a: Vector2, b: Vector2) -> bool:
	var q := PhysicsRayQueryParameters2D.create(a, b, LAYER_WALL)
	var res := get_world_2d().direct_space_state.intersect_ray(q)
	return res.is_empty()


func nearest_enemy(from: Vector2, max_dist: float):
	var best = null
	var best_d := max_dist
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.dead:
			continue
		var ep: Vector2 = e.global_position
		var d := from.distance_to(ep)
		if d < best_d and has_line_of_sight(from, ep):
			best_d = d
			best = e
	return best


func on_enemy_killed(pos: Vector2, reward: int) -> void:
	enemies_alive -= 1
	kills += 1
	var p = PickupScript.new()
	p.battle = self
	p.value = reward
	p.position = pos
	world.add_child.call_deferred(p)
	if enemies_alive <= 0 and not finished:
		get_tree().create_timer(1.5, false).timeout.connect(_start_next_wave)


func collect_coin(value: int) -> void:
	earned_coins += value


# ---------- Умения ----------

func start_slow(duration: float) -> void:
	slow_timer = duration
	enemy_time_scale = 0.3
	hud.show_message("Фокус!", 1.0)


func throw_grenade(from: Vector2, dir: Vector2) -> void:
	var g = GrenadeScript.new()
	g.battle = self
	g.position = from
	g.target = from + dir * 380.0
	world.add_child(g)


func damage_area(center: Vector2, radius: float, dmg: float) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.dead:
			continue
		var ep: Vector2 = e.global_position
		var er: float = e.radius
		if ep.distance_to(center) <= radius + er:
			e.take_damage(dmg)


# ---------- Конец боя ----------

func _collect_remaining() -> void:
	for p in get_tree().get_nodes_in_group("pickups"):
		if not p.taken:
			earned_coins += int(p.value)
			p.taken = true
			p.queue_free()


func _victory() -> void:
	finished = true
	_collect_remaining()
	var reward := int(mission["reward"])
	var total := earned_coins + reward
	var crystals: int = Game.complete_mission(mission_index, total)
	var text: String = "Уничтожено террористов: %d\nМонеты с поля боя: %d\nНаграда за миссию: %d\nВсего: +%d монет" % [kills, earned_coins, reward, total]
	if crystals > 0:
		text += "\nЗа первое прохождение: +%d кристаллов" % crystals
	hud.show_result(true, "ПОБЕДА!", text, mission_index + 1 < D.MISSIONS.size())
	get_tree().paused = true


func on_player_dead() -> void:
	if finished:
		return
	finished = true
	var got := int(earned_coins / 2.0)
	Game.add_coins(got)
	var text: String = "Герой ранен и выведен из боя.\nВолна: %d    Уничтожено: %d\nСохранено монет: +%d (половина)" % [wave, kills, got]
	hud.show_result(false, "ПОРАЖЕНИЕ", text, false)
	get_tree().paused = true


func exit_to_menu() -> void:
	get_tree().paused = false
	main.show_menu()


func restart() -> void:
	get_tree().paused = false
	main.show_battle(mission_index)


func next_mission() -> void:
	get_tree().paused = false
	main.show_battle(mini(mission_index + 1, D.MISSIONS.size() - 1))
