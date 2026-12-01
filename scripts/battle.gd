extends Node2D
## Бой: карта локации Измаила, волны террористов, награды.

const D := preload("res://scripts/data.gd")
const PlayerScript := preload("res://scripts/player.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const BulletScript := preload("res://scripts/bullet.gd")
const PickupScript := preload("res://scripts/pickup.gd")
const GrenadeScript := preload("res://scripts/grenade.gd")
const HudScript := preload("res://scripts/hud.gd")
const FxScript := preload("res://scripts/fx.gd")

const MAP_SIZE := Vector2(2400, 1600)
const PLAYER_SPAWN := Vector2(250, 800)

# Слои столкновений
const LAYER_WALL := 1
const LAYER_PLAYER := 2
const LAYER_ENEMY := 4
const LAYER_WATER := 8

var main
var autofire := false
var overview := false  # для скриншотов: показать всю карту
var super_at := -1.0  # для скриншотов: включить суперспособность через N секунд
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
	if overview:
		var cam := Camera2D.new()
		cam.position = MAP_SIZE / 2.0
		cam.zoom = Vector2(0.45, 0.45)
		add_child(cam)
		cam.make_current()
	if super_at > 0.0:
		get_tree().create_timer(super_at, false).timeout.connect(_demo_super)


func _demo_super() -> void:
	player.super_charge = 1.0
	player.use_super()


func _process(delta: float) -> void:
	if slow_timer > 0.0:
		slow_timer -= delta
		if slow_timer <= 0.0:
			enemy_time_scale = 1.0


# ---------- Карта ----------

var reserved: Array = []  # места, где не ставим случайные препятствия (площадь и т.п.)
var plaza := Rect2()
var shore := 0.0
var decor: Array = []  # только картинка, без столкновений


func _build_map() -> void:
	var w := MAP_SIZE.x
	var h := MAP_SIZE.y
	match theme:
		"embankment":
			ground_color = Color(0.56, 0.54, 0.48)
			water.append(Rect2(0, 0, w, 280))
			var tx := 520.0
			while tx < w - 100:
				_try_add(Rect2(tx, 370, 70, 70), Color(0.25, 0.45, 0.22), "tree")
				tx += rng.randf_range(240, 330)
			var kiosk_colors := [Color(0.8, 0.35, 0.25), Color(0.25, 0.5, 0.75), Color(0.85, 0.7, 0.25)]
			for i in 7:
				_try_add(Rect2(rng.randf_range(450, w - 200), rng.randf_range(560, h - 160), 120, 80), kiosk_colors[i % 3], "kiosk")
			for i in 12:
				_try_add(Rect2(rng.randf_range(450, w - 200), rng.randf_range(560, h - 160), 70, 70), Color(0.25, 0.45, 0.22), "tree")
			for i in 4:
				decor.append({"kind": "boat", "pos": Vector2(rng.randf_range(250, w - 250), rng.randf_range(80, 200))})
		"market":
			ground_color = Color(0.52, 0.49, 0.44)
			var awnings := [Color(0.8, 0.25, 0.22), Color(0.22, 0.45, 0.8), Color(0.9, 0.7, 0.15), Color(0.25, 0.6, 0.35)]
			var x := 480.0
			while x < w - 200:
				var y := 160.0
				while y < h - 160:
					if rng.randf() < 0.75:
						_try_add(Rect2(x, y, 170, 70), awnings[rng.randi() % awnings.size()], "stall")
					y += 230.0
				x += 270.0
			for i in 8:
				_try_add(Rect2(rng.randf_range(450, w - 150), rng.randf_range(150, h - 150), 50, 50), Color(0.55, 0.4, 0.22), "crate")
		"street":
			ground_color = Color(0.55, 0.55, 0.53)
			var house_colors := [Color(0.62, 0.48, 0.4), Color(0.55, 0.5, 0.58), Color(0.7, 0.62, 0.45), Color(0.5, 0.56, 0.5)]
			var bx := 0.0
			while bx < w:
				var bw := rng.randf_range(220, 320)
				var top_h := rng.randf_range(200, 300)
				var bot_h := rng.randf_range(200, 300)
				_add_obstacle(Rect2(bx, 0, bw - 30, top_h), house_colors[rng.randi() % house_colors.size()], "building")
				_add_obstacle(Rect2(bx, h - bot_h, bw - 30, bot_h), house_colors[rng.randi() % house_colors.size()], "building")
				bx += bw
			var car_colors := [Color(0.8, 0.2, 0.2), Color(0.92, 0.92, 0.92), Color(0.2, 0.3, 0.65), Color(0.15, 0.15, 0.15), Color(0.85, 0.75, 0.2)]
			for i in 12:
				var r := Rect2(rng.randf_range(450, w - 200), rng.randf_range(480, h - 560), 110, 52)
				_try_add(r, car_colors[rng.randi() % car_colors.size()], "car")
		"port":
			ground_color = Color(0.46, 0.46, 0.44)
			shore = h - 260.0
			water.append(Rect2(0, shore, w, h - shore))
			# Корабль у причала
			_add_ship(900.0, shore + 25.0, 1150.0, 190.0, Color(0.6, 0.16, 0.14), "ИЗМАИЛ")
			reserved.append(Rect2(840, shore - 80, 1270, 80))
			var cont_colors := [Color(0.7, 0.25, 0.2), Color(0.2, 0.4, 0.7), Color(0.25, 0.55, 0.35), Color(0.8, 0.55, 0.15)]
			var cx := 480.0
			while cx < w - 220:
				var cy := 120.0
				while cy < shore - 160:
					if rng.randf() < 0.6:
						_try_add(Rect2(cx, cy, 190, 72), cont_colors[rng.randi() % cont_colors.size()], "container")
					cy += 175.0
				cx += 270.0
			decor.append({"kind": "crane", "pos": Vector2(420, shore)})
			decor.append({"kind": "crane", "pos": Vector2(2200, shore)})
		"fortress":
			ground_color = Color(0.42, 0.5, 0.33)
			var wall := Color(0.66, 0.6, 0.5)
			var l := 650.0
			var t := 230.0
			var r_edge := 2250.0
			var b := 1370.0
			var th := 50.0
			_add_obstacle(Rect2(l, t, 600, th), wall, "wall")
			_add_obstacle(Rect2(l + 800, t, r_edge - l - 800, th), wall, "wall")
			_add_obstacle(Rect2(l, b, 900, th), wall, "wall")
			_add_obstacle(Rect2(l + 1100, b, r_edge - l - 1100, th), wall, "wall")
			_add_obstacle(Rect2(l, t, th, 450), wall, "wall")
			_add_obstacle(Rect2(l, t + 700, th, b - t - 700 + th), wall, "wall")
			_add_obstacle(Rect2(r_edge - th, t, th, b - t + th), wall, "wall")
			for corner in [Vector2(l, t), Vector2(r_edge, t), Vector2(l, b), Vector2(r_edge, b)]:
				var cv: Vector2 = corner
				_add_obstacle(Rect2(cv - Vector2(60, 60), Vector2(130, 130)), wall.darkened(0.08), "tower")
			# Площадь в центре крепости: памятник и мешки с песком
			plaza = Rect2(1130, 560, 640, 480)
			reserved.append(plaza.grow(50))
			var pc := plaza.get_center()
			_add_obstacle(Rect2(pc - Vector2(36, 36), Vector2(72, 72)), Color(0.58, 0.58, 0.6), "monument")
			var bag := Color(0.68, 0.6, 0.42)
			_add_obstacle(Rect2(plaza.position + Vector2(80, 80), Vector2(130, 34)), bag, "sandbags")
			_add_obstacle(Rect2(Vector2(plaza.end.x - 210, plaza.position.y + 80), Vector2(130, 34)), bag, "sandbags")
			_add_obstacle(Rect2(Vector2(plaza.position.x + 80, plaza.end.y - 114), Vector2(130, 34)), bag, "sandbags")
			_add_obstacle(Rect2(plaza.end - Vector2(210, 114), Vector2(130, 34)), bag, "sandbags")
			for i in 14:
				var r := Rect2(rng.randf_range(l + 140, r_edge - 260), rng.randf_range(t + 140, b - 160), rng.randf_range(60, 130), rng.randf_range(50, 110))
				_try_add(r, Color(0.55, 0.5, 0.43), "ruin")
		"maidan":
			ground_color = Color(0.63, 0.62, 0.59)
			var hc := [Color(0.84, 0.77, 0.62), Color(0.76, 0.7, 0.58), Color(0.86, 0.82, 0.72)]
			var bx := 0.0
			while bx < w:
				var bw := rng.randf_range(260, 360)
				_add_obstacle(Rect2(bx, 0, bw - 30, 120), hc[rng.randi() % hc.size()], "building")
				bx += bw
			var cars := [Color(0.8, 0.2, 0.2), Color(0.92, 0.92, 0.92), Color(0.2, 0.3, 0.65), Color(0.15, 0.15, 0.15), Color(0.85, 0.75, 0.2)]
			for i in 9:
				_try_add(Rect2(rng.randf_range(450, w - 200), rng.randf_range(200, 300), 110, 52), cars[rng.randi() % cars.size()], "car")
			plaza = Rect2(1050, 640, 500, 500)
			var pc := plaza.get_center()
			_add_obstacle(Rect2(pc - Vector2(45, 45), Vector2(90, 90)), Color(0.92, 0.92, 0.9), "column")
			_add_obstacle(Rect2(800, 560, 170, 170), Color(0.75, 0.75, 0.72), "fountain")
			_add_obstacle(Rect2(1630, 560, 170, 170), Color(0.75, 0.75, 0.72), "fountain")
			_add_obstacle(Rect2(860, 1180, 130, 130), Color(0.6, 0.8, 0.9), "dome")
			_add_obstacle(Rect2(1610, 1180, 130, 130), Color(0.6, 0.8, 0.9), "dome")
			reserved.append(plaza)
			for i in 12:
				_try_add(Rect2(rng.randf_range(450, w - 150), rng.randf_range(450, h - 150), 70, 70), Color(0.25, 0.45, 0.22), "tree")
			for i in 4:
				_try_add(Rect2(rng.randf_range(450, w - 200), rng.randf_range(450, h - 150), 120, 80), Color(0.25, 0.5, 0.75), "kiosk")
		"lviv":
			ground_color = Color(0.6, 0.55, 0.48)
			var facades := [Color(0.86, 0.7, 0.45), Color(0.72, 0.45, 0.4), Color(0.55, 0.66, 0.55), Color(0.82, 0.6, 0.55), Color(0.6, 0.6, 0.76)]
			var x := 450.0
			while x < w - 200:
				var bw := rng.randf_range(150, 220)
				if rng.randf() < 0.85:
					_add_obstacle(Rect2(x, 0, bw - 14, 180), facades[rng.randi() % facades.size()], "building")
				if rng.randf() < 0.85:
					_add_obstacle(Rect2(x, h - 180, bw - 14, 180), facades[rng.randi() % facades.size()], "building")
				x += bw
			var y := 0.0
			while y < h:
				var bh := rng.randf_range(160, 230)
				if rng.randf() < 0.8:
					_add_obstacle(Rect2(w - 190, y, 190, bh - 14), facades[rng.randi() % facades.size()], "building")
				y += bh
			plaza = Rect2(1050, 560, 480, 460)
			_add_obstacle(plaza, Color(0.9, 0.86, 0.74), "townhall")
			reserved.append(plaza.grow(120))
			var fpos := [Vector2(780, 320), Vector2(1680, 320), Vector2(780, 1160), Vector2(1680, 1160)]
			for fp in fpos:
				var fv: Vector2 = fp
				_add_obstacle(Rect2(fv, Vector2(120, 120)), Color(0.72, 0.7, 0.66), "fountain")
			var umbrellas := [Color(0.85, 0.2, 0.2), Color(0.95, 0.95, 0.9), Color(0.2, 0.5, 0.3), Color(0.9, 0.7, 0.2)]
			for i in 16:
				_try_add(Rect2(rng.randf_range(450, w - 260), rng.randf_range(230, h - 240), 46, 46), umbrellas[rng.randi() % umbrellas.size()], "cafe")
		"odesa":
			ground_color = Color(0.58, 0.6, 0.52)
			shore = h - 230.0
			water.append(Rect2(0, shore, w, h - shore))
			_add_ship(1480, shore + 22, 860, 170, Color(0.92, 0.92, 0.94), "ОДЕССА")
			plaza = Rect2(1000, 300, 400, 800)
			reserved.append(plaza.grow(30))
			_add_obstacle(Rect2(1160, 150, 80, 80), Color(0.55, 0.55, 0.58), "monument")
			var stone := Color(0.78, 0.75, 0.68)
			for seg in [[300.0, 520.0], [600.0, 820.0], [900.0, 1100.0]]:
				var s0: float = seg[0]
				var s1: float = seg[1]
				_add_obstacle(Rect2(978, s0, 22, s1 - s0), stone, "wall")
				_add_obstacle(Rect2(1400, s0, 22, s1 - s0), stone, "wall")
			_add_obstacle(Rect2(480, shore - 240, 380, 150), Color(0.88, 0.88, 0.9), "building")
			var tx := 80.0
			while tx < w - 60:
				if absf(tx - 1200.0) > 160.0:
					_try_add(Rect2(tx, 40, 60, 60), Color(0.25, 0.45, 0.22), "tree")
				tx += 210.0
			for i in 26:
				_try_add(Rect2(rng.randf_range(450, w - 150), rng.randf_range(280, shore - 330), 66, 66), Color(0.25, 0.45, 0.22), "tree")
		"kharkiv":
			ground_color = Color(0.6, 0.6, 0.6)
			var gx := 480.0
			for bwv in [380.0, 460.0, 380.0, 300.0]:
				var bw2: float = bwv
				_add_obstacle(Rect2(gx, 0, bw2, rng.randf_range(260, 330)), Color(0.8, 0.8, 0.78), "gosprom")
				if gx + bw2 + 120.0 < w:
					decor.append({"kind": "skybridge", "rect": Rect2(gx + bw2, 110, 120, 40)})
				gx += bw2 + 120.0
			plaza = Rect2(650, 470, 1500, 760)
			var cars := [Color(0.8, 0.2, 0.2), Color(0.92, 0.92, 0.92), Color(0.2, 0.3, 0.65), Color(0.15, 0.15, 0.15)]
			for i in 8:
				_try_add(Rect2(rng.randf_range(450, w - 200), rng.randf_range(1390, h - 90), 110, 52), cars[rng.randi() % cars.size()], "car")
			var tx := 700.0
			while tx < w - 200:
				_try_add(Rect2(tx, 400, 66, 66), Color(0.25, 0.45, 0.22), "tree")
				_try_add(Rect2(tx, 1250, 66, 66), Color(0.25, 0.45, 0.22), "tree")
				tx += 200.0
			for i in 6:
				_try_add(Rect2(rng.randf_range(700, w - 250), rng.randf_range(560, 1100), 120, 80), Color(0.25, 0.5, 0.75), "kiosk")
		"kamianets":
			ground_color = Color(0.4, 0.52, 0.32)
			water.append(Rect2(620, 0, 160, 760))
			water.append(Rect2(620, 880, 160, h - 880))
			decor.append({"kind": "bridge", "rect": Rect2(600, 760, 200, 120)})
			reserved.append(Rect2(380, 720, 760, 200))
			for i in 16:
				var left_bank := rng.randf() < 0.5
				var rx := rng.randf_range(440, 505) if left_bank else rng.randf_range(825, 880)
				_try_add(Rect2(rx, rng.randf_range(40, h - 120), rng.randf_range(50, 70), rng.randf_range(50, 90)), Color(0.56, 0.54, 0.5), "rock")
			var wall := Color(0.7, 0.62, 0.5)
			var l := 1150.0
			var t := 300.0
			var r_edge := 2250.0
			var b := 1300.0
			var th := 50.0
			_add_obstacle(Rect2(l, t, r_edge - l, th), wall, "wall")
			_add_obstacle(Rect2(l, b, r_edge - l, th), wall, "wall")
			_add_obstacle(Rect2(l, t, th, 440), wall, "wall")
			_add_obstacle(Rect2(l, 900, th, b - 900 + th), wall, "wall")
			_add_obstacle(Rect2(r_edge - th, t, th, b - t + th), wall, "wall")
			var mid := (l + r_edge) / 2.0
			for tp in [Vector2(l, t), Vector2(r_edge, t), Vector2(l, b), Vector2(r_edge, b), Vector2(mid, t), Vector2(mid, b + th)]:
				var tv: Vector2 = tp
				_add_obstacle(Rect2(tv - Vector2(70, 70), Vector2(140, 140)), wall, "round_tower")
			plaza = Rect2(l + th, t + th, r_edge - l - 2 * th, b - t - th)
			_add_obstacle(Rect2(1750, 520, 240, 150), Color(0.85, 0.8, 0.7), "building")
			for i in 8:
				_try_add(Rect2(rng.randf_range(l + 150, r_edge - 250), rng.randf_range(t + 150, b - 160), rng.randf_range(60, 120), rng.randf_range(50, 100)), Color(0.6, 0.55, 0.46), "ruin")
		"bukovel":
			ground_color = Color(0.9, 0.93, 0.97)
			water.append(Rect2(1750, 120, 480, 300))
			for k in 7:
				var pv := Vector2(560, 1350) + Vector2(200, -130) * k
				_try_add(Rect2(pv - Vector2(16, 16), Vector2(32, 32)), Color(0.4, 0.4, 0.42), "pole")
			decor.append({"kind": "lift", "a": Vector2(560, 1350), "b": Vector2(560, 1350) + Vector2(200, -130) * 6})
			for i in 7:
				_try_add(Rect2(rng.randf_range(500, w - 300), rng.randf_range(1100, h - 170), 160, 120), Color(0.52, 0.34, 0.2), "chalet")
			for i in 34:
				_try_add(Rect2(rng.randf_range(450, w - 120), rng.randf_range(80, h - 120), 64, 64), Color(0.12, 0.32, 0.2), "pine")

	for o in obstacles:
		if o.has("poly"):
			_add_static_poly(o["poly"], LAYER_WALL)
		else:
			_add_static(o["rect"], LAYER_WALL)
	for wr in water:
		_add_static(wr, LAYER_WATER)
	_add_static(Rect2(-100, -100, w + 200, 100), LAYER_WALL)
	_add_static(Rect2(-100, h, w + 200, 100), LAYER_WALL)
	_add_static(Rect2(-100, 0, 100, h), LAYER_WALL)
	_add_static(Rect2(w, 0, 100, h), LAYER_WALL)
	queue_redraw()


func _add_ship(sx: float, sy: float, sw: float, sh: float, color: Color, ship_name: String) -> void:
	var hull := PackedVector2Array([
		Vector2(sx, sy), Vector2(sx + sw - 170, sy), Vector2(sx + sw, sy + sh / 2.0),
		Vector2(sx + sw - 170, sy + sh), Vector2(sx, sy + sh)])
	obstacles.append({"rect": Rect2(sx, sy, sw, sh), "color": color, "kind": "ship", "poly": hull, "name": ship_name})


func _add_obstacle(r: Rect2, color: Color, kind: String = "block") -> void:
	obstacles.append({"rect": r, "color": color, "kind": kind})


## Добавляет препятствие, только если оно не мешает проходам, площади и точке старта.
func _try_add(r: Rect2, color: Color, kind: String = "block") -> void:
	var safe := Rect2(PLAYER_SPAWN - Vector2(180, 180), Vector2(360, 360))
	if r.intersects(safe):
		return
	for rr in reserved:
		var res_rect: Rect2 = rr
		if res_rect.intersects(r):
			return
	for o in obstacles:
		var orect: Rect2 = o["rect"]
		if orect.grow(70).intersects(r):
			return
	for wr in water:
		var wrect: Rect2 = wr
		if wrect.grow(40).intersects(r):
			return
	_add_obstacle(r, color, kind)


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


func _add_static_poly(poly: PackedVector2Array, layer: int) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var cp := CollisionPolygon2D.new()
	cp.polygon = poly
	body.add_child(cp)
	add_child(body)


## Свободна ли точка (нет стен, воды) с запасом margin
func is_point_free(p: Vector2, margin: float) -> bool:
	if p.x < margin or p.y < margin or p.x > MAP_SIZE.x - margin or p.y > MAP_SIZE.y - margin:
		return false
	for o in obstacles:
		var orect: Rect2 = o["rect"]
		if orect.grow(margin).has_point(p):
			return false
	for wr in water:
		var wrect: Rect2 = wr
		if wrect.grow(margin).has_point(p):
			return false
	return true


func _free_point(min_dist_from_player: float) -> Vector2:
	for attempt in 80:
		var p := Vector2(rng.randf_range(80, MAP_SIZE.x - 80), rng.randf_range(80, MAP_SIZE.y - 80))
		if player != null:
			var pp: Vector2 = player.global_position
			if p.distance_to(pp) < min_dist_from_player:
				continue
		if is_point_free(p, 40.0):
			return p
	return Vector2(MAP_SIZE.x - 200, MAP_SIZE.y / 2.0)


# ---------- Рисование карты ----------

func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, MAP_SIZE), ground_color)
	var line_col := ground_color.darkened(0.07)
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
			draw_rect(Rect2(0, 430, MAP_SIZE.x, 740), Color(0.28, 0.28, 0.3))
			draw_rect(Rect2(0, 424, MAP_SIZE.x, 8), Color(0.75, 0.75, 0.72))
			draw_rect(Rect2(0, 1168, MAP_SIZE.x, 8), Color(0.75, 0.75, 0.72))
			var dx := 0.0
			while dx < MAP_SIZE.x:
				draw_rect(Rect2(dx, 795, 60, 10), Color(0.92, 0.92, 0.85))
				dx += 120.0
			for zx in [700.0, 1500.0, 2150.0]:
				var zxf: float = zx
				var zy := 450.0
				while zy < 1150.0:
					draw_rect(Rect2(zxf, zy, 110, 22), Color(0.92, 0.92, 0.88))
					zy += 44.0
			draw_string(font, Vector2(MAP_SIZE.x / 2.0 - 260, 478), "ПРОСПЕКТ СУВОРОВА", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(1, 1, 1, 0.22))
		"embankment":
			var px := 0.0
			while px < MAP_SIZE.x:
				draw_rect(Rect2(px, 316, 46, 200), Color(0.62, 0.58, 0.5) if int(px / 50.0) % 2 == 0 else Color(0.58, 0.55, 0.48))
				px += 50.0
			draw_rect(Rect2(0, 280, MAP_SIZE.x, 36), Color(0.75, 0.72, 0.64))
			var bp := 40.0
			while bp < MAP_SIZE.x:
				draw_circle(Vector2(bp, 298), 7.0, Color(0.3, 0.3, 0.3))
				bp += 160.0
		"market":
			draw_string(font, Vector2(60, 120), "ЦЕНТРАЛЬНЫЙ РЫНОК", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 1, 1, 0.22))
		"port":
			var ly := 220.0
			while ly < shore - 60:
				draw_line(Vector2(440, ly), Vector2(MAP_SIZE.x, ly), Color(0.85, 0.7, 0.2, 0.5), 3.0)
				ly += 175.0
			draw_rect(Rect2(0, shore - 26, MAP_SIZE.x, 26), Color(0.62, 0.62, 0.6))
			draw_line(Vector2(0, shore - 120), Vector2(MAP_SIZE.x, shore - 120), Color(0.35, 0.33, 0.3), 4.0)
			draw_line(Vector2(0, shore - 50), Vector2(MAP_SIZE.x, shore - 50), Color(0.35, 0.33, 0.3), 4.0)
		"fortress":
			draw_rect(Rect2(380, 762, 760, 86), Color(0.55, 0.48, 0.36))
			draw_rect(plaza, Color(0.64, 0.62, 0.57))
			var tx := plaza.position.x
			while tx < plaza.end.x:
				draw_line(Vector2(tx, plaza.position.y), Vector2(tx, plaza.end.y), Color(0.55, 0.53, 0.48), 2.0)
				tx += 40.0
			var ty := plaza.position.y
			while ty < plaza.end.y:
				draw_line(Vector2(plaza.position.x, ty), Vector2(plaza.end.x, ty), Color(0.55, 0.53, 0.48), 2.0)
				ty += 40.0
			draw_arc(plaza.get_center(), 120.0, 0.0, TAU, 48, Color(0.5, 0.48, 0.44), 10.0)
			draw_rect(plaza, Color(0.45, 0.42, 0.36), false, 8.0)
			draw_string(font, plaza.position + Vector2(140, -18), "ПЛОЩАДЬ КРЕПОСТИ", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 1, 1, 0.3))
		"maidan":
			draw_rect(Rect2(0, 150, MAP_SIZE.x, 200), Color(0.28, 0.28, 0.3))
			draw_rect(Rect2(0, 144, MAP_SIZE.x, 8), Color(0.78, 0.78, 0.75))
			draw_rect(Rect2(0, 348, MAP_SIZE.x, 8), Color(0.78, 0.78, 0.75))
			var dx := 0.0
			while dx < MAP_SIZE.x:
				draw_rect(Rect2(dx, 245, 60, 10), Color(0.92, 0.92, 0.85))
				dx += 120.0
			var pc := plaza.get_center()
			draw_circle(pc, 250.0, Color(0.7, 0.68, 0.64))
			for rr in [90.0, 150.0, 210.0, 250.0]:
				draw_arc(pc, rr, 0.0, TAU, 64, Color(0.55, 0.53, 0.5), 4.0)
			draw_string(font, Vector2(60, 330), "КРЕЩАТИК", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 1, 1, 0.25))
			draw_string(font, Vector2(MAP_SIZE.x / 2.0 - 330, MAP_SIZE.y - 50), "МАЙДАН НЕЗАВИСИМОСТИ", HORIZONTAL_ALIGNMENT_LEFT, -1, 48, Color(1, 1, 1, 0.3))
		"lviv":
			var cx := 0.0
			while cx < MAP_SIZE.x:
				draw_line(Vector2(cx, 0), Vector2(cx, MAP_SIZE.y), ground_color.darkened(0.1), 1.0)
				cx += 33.0
			var cy := 0.0
			while cy < MAP_SIZE.y:
				draw_line(Vector2(0, cy), Vector2(MAP_SIZE.x, cy), ground_color.darkened(0.1), 1.0)
				cy += 33.0
			for ry in [212.0, 234.0, 1366.0, 1388.0]:
				draw_line(Vector2(0, ry), Vector2(MAP_SIZE.x - 190, ry), Color(0.35, 0.33, 0.32), 4.0)
			draw_string(font, Vector2(470, 300), "ПЛОЩАДЬ РЫНОК", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 1, 1, 0.3))
		"odesa":
			draw_rect(Rect2(0, 0, MAP_SIZE.x, 280), Color(0.7, 0.68, 0.62))
			draw_rect(plaza, Color(0.8, 0.77, 0.7))
			var sy := plaza.position.y
			while sy < plaza.end.y:
				draw_line(Vector2(plaza.position.x, sy), Vector2(plaza.end.x, sy), Color(0.6, 0.57, 0.5), 2.0)
				sy += 14.0
			for ly in [520.0, 820.0]:
				draw_rect(Rect2(plaza.position.x, ly, plaza.size.x, 80), Color(0.84, 0.82, 0.76))
			draw_rect(Rect2(0, shore - 80, MAP_SIZE.x, 80), Color(0.32, 0.32, 0.34))
			draw_string(font, Vector2(1440, 700), "ПОТЁМКИНСКАЯ", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(1, 1, 1, 0.35))
			draw_string(font, Vector2(1440, 742), "ЛЕСТНИЦА", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(1, 1, 1, 0.35))
			draw_string(font, Vector2(500, 200), "ПРИМОРСКИЙ БУЛЬВАР", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(0, 0, 0, 0.25))
		"kharkiv":
			var pts := PackedVector2Array()
			var pcen := plaza.get_center()
			for i in 48:
				var a := TAU * i / 48.0
				pts.append(pcen + Vector2(cos(a) * plaza.size.x / 2.0, sin(a) * plaza.size.y / 2.0))
			draw_colored_polygon(pts, Color(0.68, 0.67, 0.64))
			for lawn in [Rect2(800, 620, 500, 200), Rect2(1500, 620, 500, 200), Rect2(800, 880, 500, 200), Rect2(1500, 880, 500, 200)]:
				var lr: Rect2 = lawn
				draw_rect(lr, Color(0.35, 0.55, 0.3))
				draw_rect(lr, Color(0.28, 0.45, 0.25), false, 3.0)
			draw_rect(Rect2(0, 1360, MAP_SIZE.x, 240), Color(0.28, 0.28, 0.3))
			draw_rect(Rect2(0, 1354, MAP_SIZE.x, 8), Color(0.78, 0.78, 0.75))
			draw_string(font, Vector2(MAP_SIZE.x / 2.0 - 230, 860), "ПЛОЩАДЬ СВОБОДЫ", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(1, 1, 1, 0.35))
			draw_string(font, Vector2(500, 380), "ГОСПРОМ", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(0, 0, 0, 0.3))
		"kamianets":
			draw_rect(Rect2(585, 0, 40, MAP_SIZE.y), Color(0.45, 0.42, 0.38))
			draw_rect(Rect2(775, 0, 40, MAP_SIZE.y), Color(0.45, 0.42, 0.38))
			draw_rect(Rect2(800, 775, 360, 90), Color(0.58, 0.5, 0.38))
			draw_rect(Rect2(380, 775, 240, 90), Color(0.58, 0.5, 0.38))
			draw_rect(plaza, Color(0.5, 0.56, 0.38))
			draw_string(font, Vector2(1250, 1500), "КАМЕНЕЦ-ПОДОЛЬСКИЙ", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(1, 1, 1, 0.3))
			draw_string(font, Vector2(640, 60), "СМОТРИЧ", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.5))
		"bukovel":
			var piste := PackedVector2Array([Vector2(300, 1600), Vector2(700, 1600), Vector2(2000, 300), Vector2(1700, 300)])
			draw_colored_polygon(piste, Color(0.97, 0.98, 1.0))
			var sx2 := 0.0
			while sx2 < MAP_SIZE.x - 160.0:
				draw_line(Vector2(sx2, 0), Vector2(sx2 + 160, MAP_SIZE.y), Color(0.85, 0.88, 0.93), 2.0)
				sx2 += 140.0
			draw_string(font, Vector2(150, 160), "БУКОВЕЛЬ", HORIZONTAL_ALIGNMENT_LEFT, -1, 56, Color(0.3, 0.4, 0.55, 0.45))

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
		draw_string(font, Vector2(200, MAP_SIZE.y - 60), "ПОРТ ИЗМАИЛ", HORIZONTAL_ALIGNMENT_LEFT, -1, 52, Color(1, 1, 1, 0.3))
		var bl := 60.0
		while bl < MAP_SIZE.x:
			draw_circle(Vector2(bl, shore - 12), 8.0, Color(0.2, 0.2, 0.22))
			bl += 220.0

	for d in decor:
		if d["kind"] == "boat":
			_draw_boat(d["pos"])
		elif d["kind"] == "bridge":
			_draw_bridge(d["rect"])

	for o in obstacles:
		_draw_obstacle(o)

	for d in decor:
		if d["kind"] == "crane":
			_draw_crane(d["pos"])
		elif d["kind"] == "skybridge":
			var sbr: Rect2 = d["rect"]
			draw_rect(sbr, Color(0.72, 0.72, 0.7))
			draw_rect(sbr, Color(0.45, 0.45, 0.45), false, 3.0)
		elif d["kind"] == "lift":
			_draw_lift(d["a"], d["b"])


func _shadow(r: Rect2) -> void:
	draw_rect(Rect2(r.position + Vector2(7, 9), r.size), Color(0, 0, 0, 0.25))


func _draw_obstacle(o: Dictionary) -> void:
	var r: Rect2 = o["rect"]
	var c: Color = o["color"]
	var kind: String = o.get("kind", "block")
	var font := ThemeDB.fallback_font
	match kind:
		"tree":
			var ctr := r.get_center()
			var rad := r.size.x * 0.62
			draw_circle(ctr + Vector2(9, 11), rad, Color(0, 0, 0, 0.25))
			draw_circle(ctr, rad, c.darkened(0.3))
			draw_circle(ctr + Vector2(-7, -6), rad * 0.72, c)
			draw_circle(ctr + Vector2(11, 7), rad * 0.5, c.lightened(0.08))
			draw_circle(ctr + Vector2(-13, -13), rad * 0.3, c.lightened(0.25))
		"car":
			_shadow(r)
			draw_rect(r, c.darkened(0.25))
			draw_rect(r.grow(-3), c)
			var x0 := r.position.x
			var y0 := r.position.y
			var cw := r.size.x
			var ch := r.size.y
			draw_rect(Rect2(x0 + cw * 0.28, y0 + 6, cw * 0.36, ch - 12), c.lightened(0.12))
			draw_rect(Rect2(x0 + cw * 0.62, y0 + 6, cw * 0.12, ch - 12), Color(0.2, 0.28, 0.38))
			draw_rect(Rect2(x0 + cw * 0.17, y0 + 7, cw * 0.1, ch - 14), Color(0.2, 0.28, 0.38))
			draw_rect(Rect2(x0 + cw - 6, y0 + 5, 5, 9), Color(1.0, 0.95, 0.6))
			draw_rect(Rect2(x0 + cw - 6, y0 + ch - 14, 5, 9), Color(1.0, 0.95, 0.6))
			draw_rect(Rect2(x0 + 1, y0 + 5, 4, 9), Color(0.85, 0.1, 0.1))
			draw_rect(Rect2(x0 + 1, y0 + ch - 14, 4, 9), Color(0.85, 0.1, 0.1))
		"container":
			_shadow(r)
			draw_rect(r, c)
			var rx := r.position.x + 10.0
			while rx < r.end.x - 6:
				draw_line(Vector2(rx, r.position.y + 3), Vector2(rx, r.end.y - 3), c.darkened(0.25), 2.0)
				rx += 12.0
			draw_rect(Rect2(r.end.x - 16, r.position.y, 16, r.size.y), c.darkened(0.15))
			draw_rect(r, c.darkened(0.45), false, 3.0)
		"stall":
			_shadow(r)
			draw_rect(r, Color(0.45, 0.33, 0.22))
			var sx := r.position.x
			var i := 0
			while sx < r.end.x:
				var sw := minf(17.0, r.end.x - sx)
				draw_rect(Rect2(sx, r.position.y, sw, r.size.y * 0.75), c if i % 2 == 0 else Color(0.95, 0.93, 0.88))
				sx += 17.0
				i += 1
			draw_rect(r, c.darkened(0.45), false, 3.0)
		"kiosk":
			_shadow(r)
			draw_rect(r, c)
			draw_rect(r.grow(-8), c.lightened(0.15))
			draw_rect(Rect2(r.position.x + 10, r.end.y - 14, r.size.x - 20, 10), Color(0.95, 0.95, 0.9))
			draw_rect(r, c.darkened(0.45), false, 3.0)
		"building":
			_shadow(r)
			draw_rect(r, c)
			draw_rect(r.grow(-10), c.lightened(0.1))
			draw_rect(Rect2(r.position + Vector2(24, 24), Vector2(34, 24)), Color(0.6, 0.62, 0.65))
			draw_rect(Rect2(r.end - Vector2(60, 50), Vector2(26, 26)), Color(0.35, 0.35, 0.38))
			draw_rect(r, c.darkened(0.45), false, 4.0)
		"wall":
			_shadow(r)
			draw_rect(r, c)
			var by := r.position.y
			var row := 0
			while by < r.end.y:
				draw_line(Vector2(r.position.x, by), Vector2(r.end.x, by), c.darkened(0.2), 1.5)
				var bxx := r.position.x + (12.0 if row % 2 == 0 else 0.0)
				while bxx < r.end.x:
					draw_line(Vector2(bxx, by), Vector2(bxx, minf(by + 12.0, r.end.y)), c.darkened(0.2), 1.5)
					bxx += 24.0
				by += 12.0
				row += 1
			draw_rect(r, c.darkened(0.4), false, 3.0)
		"tower":
			_shadow(r)
			draw_rect(r, c)
			draw_rect(r.grow(-18), c.darkened(0.2))
			var step := 26.0
			var px := r.position.x
			while px < r.end.x - 10:
				draw_rect(Rect2(px, r.position.y, 13, 13), c.lightened(0.15))
				draw_rect(Rect2(px, r.end.y - 13, 13, 13), c.lightened(0.15))
				px += step
			var py := r.position.y
			while py < r.end.y - 10:
				draw_rect(Rect2(r.position.x, py, 13, 13), c.lightened(0.15))
				draw_rect(Rect2(r.end.x - 13, py, 13, 13), c.lightened(0.15))
				py += step
			draw_rect(r, c.darkened(0.45), false, 3.0)
		"ruin":
			_shadow(r)
			draw_rect(r, c)
			draw_rect(Rect2(r.position, r.size * 0.35), ground_color)
			draw_rect(Rect2(r.position + r.size * Vector2(0.5, 0.15), r.size * 0.3), c.lightened(0.12))
			draw_rect(Rect2(r.position + r.size * Vector2(0.15, 0.6), r.size * 0.25), c.darkened(0.15))
			draw_rect(r, c.darkened(0.4), false, 2.5)
		"sandbags":
			_shadow(r)
			var n := int(r.size.x / 26.0)
			for k in n:
				var cc := Vector2(r.position.x + 13.0 + k * 26.0, r.get_center().y)
				draw_circle(cc, 15.0, c.darkened(0.3))
				draw_circle(cc, 13.0, c)
		"monument":
			_shadow(r)
			draw_rect(r, c)
			draw_rect(r.grow(-10), c.lightened(0.12))
			draw_circle(r.get_center(), r.size.x * 0.26, Color(0.45, 0.35, 0.18))
			draw_circle(r.get_center() + Vector2(-4, -4), r.size.x * 0.12, Color(0.65, 0.52, 0.28))
			draw_rect(r, c.darkened(0.45), false, 3.0)
			draw_string(font, r.position + Vector2(-30, r.size.y + 26), "ПАМЯТНИК", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.6))
		"crate":
			_shadow(r)
			draw_rect(r, c)
			draw_line(r.position, r.end, c.darkened(0.35), 3.0)
			draw_line(Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), c.darkened(0.35), 3.0)
			draw_rect(r, c.darkened(0.45), false, 3.0)
		"column":
			var ctr := r.get_center()
			draw_line(ctr, ctr + Vector2(170, 120), Color(0, 0, 0, 0.2), 26.0)
			draw_rect(r, c.darkened(0.15))
			draw_rect(r.grow(-8), c)
			draw_circle(ctr, r.size.x * 0.32, Color(0.97, 0.97, 0.95))
			draw_arc(ctr, r.size.x * 0.32, 0.0, TAU, 32, Color(0.6, 0.6, 0.6), 2.0)
			draw_line(ctr + Vector2(-26, 0), ctr + Vector2(26, 0), Color(0.95, 0.78, 0.2), 6.0)
			draw_circle(ctr, 11.0, Color(1.0, 0.82, 0.2))
			draw_circle(ctr + Vector2(-3, -3), 4.0, Color(1.0, 0.95, 0.6))
			draw_string(font, r.position + Vector2(-40, r.size.y + 26), "МОНУМЕНТ", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.6))
		"fountain":
			var ctr := r.get_center()
			var rad := r.size.x / 2.0
			draw_circle(ctr + Vector2(6, 8), rad, Color(0, 0, 0, 0.2))
			draw_circle(ctr, rad, c.darkened(0.15))
			draw_circle(ctr, rad - 9.0, Color(0.3, 0.55, 0.75))
			draw_arc(ctr, rad * 0.55, 0.0, TAU, 32, Color(0.6, 0.8, 0.95, 0.8), 3.0)
			draw_circle(ctr, rad * 0.22, c)
			draw_circle(ctr, rad * 0.1, Color(0.85, 0.93, 1.0))
		"dome":
			var ctr := r.get_center()
			var rad := r.size.x / 2.0
			draw_circle(ctr + Vector2(8, 10), rad, Color(0, 0, 0, 0.22))
			draw_circle(ctr, rad, c)
			for k in 8:
				var a := TAU * k / 8.0
				draw_line(ctr, ctr + Vector2.from_angle(a) * rad, c.darkened(0.3), 2.0)
			draw_arc(ctr, rad * 0.6, 0.0, TAU, 32, c.darkened(0.3), 2.0)
			draw_arc(ctr, rad, 0.0, TAU, 40, c.darkened(0.45), 3.0)
			draw_circle(ctr + Vector2(-rad * 0.35, -rad * 0.35), rad * 0.18, Color(1, 1, 1, 0.6))
		"townhall":
			_shadow(r)
			draw_rect(r, c)
			draw_rect(r.grow(-22), Color(0.62, 0.28, 0.2))
			var ctr := r.get_center()
			draw_rect(Rect2(ctr - Vector2(70, 70), Vector2(140, 140)), Color(0.88, 0.84, 0.72))
			draw_rect(Rect2(ctr - Vector2(70, 70), Vector2(140, 140)), Color(0.5, 0.45, 0.38), false, 3.0)
			draw_circle(ctr, 48.0, Color(0.3, 0.55, 0.45))
			draw_circle(ctr, 30.0, Color(0.38, 0.65, 0.52))
			draw_circle(ctr, 10.0, Color(0.95, 0.8, 0.3))
			draw_rect(r, c.darkened(0.4), false, 4.0)
			draw_string(font, r.position + Vector2(r.size.x / 2.0 - 60, r.size.y + 34), "РАТУША", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 1, 1, 0.7))
		"cafe":
			var ctr := r.get_center()
			var rad := r.size.x * 0.6
			draw_circle(ctr + Vector2(5, 7), rad, Color(0, 0, 0, 0.22))
			draw_circle(ctr, rad, c)
			for k in 6:
				draw_line(ctr, ctr + Vector2.from_angle(TAU * k / 6.0) * rad, c.darkened(0.25), 2.0)
			draw_circle(ctr, 4.0, c.darkened(0.4))
		"gosprom":
			_shadow(r)
			draw_rect(r, c)
			var wy := r.position.y + 14.0
			while wy < r.end.y - 14.0:
				var wx := r.position.x + 14.0
				while wx < r.end.x - 20.0:
					draw_rect(Rect2(wx, wy, 14, 8), Color(0.35, 0.42, 0.5))
					wx += 24.0
				wy += 20.0
			draw_rect(r, c.darkened(0.4), false, 4.0)
		"rock":
			var ctr := r.get_center()
			var s := minf(r.size.x, r.size.y)
			draw_circle(ctr + Vector2(6, 8), s * 0.55, Color(0, 0, 0, 0.25))
			draw_circle(ctr, s * 0.55, c.darkened(0.2))
			draw_circle(ctr + Vector2(-s * 0.15, -s * 0.12), s * 0.4, c)
			draw_circle(ctr + Vector2(s * 0.2, s * 0.1), s * 0.3, c.lightened(0.1))
		"round_tower":
			var ctr := r.get_center()
			var rad := r.size.x / 2.0
			draw_circle(ctr + Vector2(8, 10), rad, Color(0, 0, 0, 0.25))
			draw_circle(ctr, rad, c.darkened(0.2))
			draw_circle(ctr, rad - 10.0, Color(0.62, 0.25, 0.18))
			for k in 12:
				draw_line(ctr, ctr + Vector2.from_angle(TAU * k / 12.0) * (rad - 10.0), Color(0.48, 0.18, 0.13), 2.0)
			draw_circle(ctr, 8.0, Color(0.3, 0.12, 0.1))
		"pine":
			var ctr := r.get_center()
			var rad := r.size.x * 0.6
			draw_circle(ctr + Vector2(9, 11), rad, Color(0.3, 0.35, 0.45, 0.25))
			for k in 8:
				var a := TAU * k / 8.0
				draw_circle(ctr + Vector2.from_angle(a) * rad * 0.55, rad * 0.45, c)
			draw_circle(ctr, rad * 0.6, c.lightened(0.08))
			draw_circle(ctr + Vector2(-rad * 0.3, -rad * 0.3), rad * 0.22, Color(0.95, 0.97, 1.0))
			draw_circle(ctr + Vector2(rad * 0.35, rad * 0.1), rad * 0.15, Color(0.95, 0.97, 1.0))
		"chalet":
			_shadow(r)
			var half := r.size.y / 2.0
			draw_rect(Rect2(r.position, Vector2(r.size.x, half)), c)
			draw_rect(Rect2(r.position + Vector2(0, half), Vector2(r.size.x, half)), c.darkened(0.2))
			draw_rect(Rect2(r.position + Vector2(8, 4), Vector2(r.size.x * 0.5, half * 0.6)), Color(0.96, 0.97, 1.0))
			draw_line(Vector2(r.position.x, r.position.y + half), Vector2(r.end.x, r.position.y + half), c.darkened(0.45), 4.0)
			draw_rect(Rect2(r.end.x - 34, r.position.y + 10, 16, 16), Color(0.4, 0.38, 0.36))
			draw_rect(r, c.darkened(0.5), false, 3.0)
		"pole":
			draw_circle(r.get_center() + Vector2(4, 6), r.size.x * 0.5, Color(0, 0, 0, 0.25))
			draw_rect(r, c)
			draw_circle(r.get_center(), r.size.x * 0.3, c.lightened(0.3))
		"ship":
			_draw_ship(o)
		_:
			_shadow(r)
			draw_rect(r, c)
			draw_rect(r.grow(-6), c.lightened(0.12))
			draw_rect(r, c.darkened(0.35), false, 3.0)


func _draw_ship(o: Dictionary) -> void:
	var r: Rect2 = o["rect"]
	var hull: PackedVector2Array = o["poly"]
	var c: Color = o["color"]
	var sx := r.position.x
	var sy := r.position.y
	var sw := r.size.x
	var sh := r.size.y
	var shadow := PackedVector2Array()
	for p in hull:
		shadow.append(p + Vector2(10, 12))
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.3))
	draw_colored_polygon(hull, c)
	var deck := PackedVector2Array([
		Vector2(sx + 14, sy + 14), Vector2(sx + sw - 178, sy + 14), Vector2(sx + sw - 24, sy + sh / 2.0),
		Vector2(sx + sw - 178, sy + sh - 14), Vector2(sx + 14, sy + sh - 14)])
	draw_colored_polygon(deck, Color(0.42, 0.47, 0.5))
	# Надстройка с мостиком на корме
	var bridge := Rect2(sx + 40, sy + 32, 170, sh - 64)
	draw_rect(Rect2(bridge.position + Vector2(8, 10), bridge.size), Color(0, 0, 0, 0.3))
	draw_rect(bridge, Color(0.93, 0.93, 0.9))
	draw_rect(Rect2(bridge.end.x - 24, bridge.position.y + 8, 14, bridge.size.y - 16), Color(0.2, 0.3, 0.42))
	draw_rect(Rect2(bridge.position + Vector2(40, 30), Vector2(46, 46)), Color(0.15, 0.15, 0.15))
	draw_rect(Rect2(bridge.position + Vector2(40, 30), Vector2(46, 14)), Color(0.8, 0.15, 0.12))
	draw_rect(bridge, Color(0.55, 0.55, 0.55), false, 3.0)
	# Контейнеры на палубе
	var cols := [Color(0.2, 0.4, 0.7), Color(0.8, 0.55, 0.15), Color(0.25, 0.55, 0.35), Color(0.7, 0.25, 0.2)]
	var k := 0
	var cx := sx + 250.0
	while cx < sx + sw - 300:
		for row in 3:
			var cr := Rect2(cx, sy + 26 + row * 48, 120, 40)
			var col: Color = cols[(k + row) % cols.size()]
			draw_rect(cr, col)
			draw_rect(cr, col.darkened(0.4), false, 2.0)
		cx += 130.0
		k += 1
	# Мачта на носу
	draw_circle(Vector2(sx + sw - 110, sy + sh / 2.0), 10.0, Color(0.85, 0.85, 0.85))
	var outline := hull.duplicate()
	outline.append(hull[0])
	draw_polyline(outline, c.darkened(0.45), 4.0)
	draw_string(ThemeDB.fallback_font, Vector2(sx + sw - 330, sy + sh - 2), String(o.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.9) if c.get_luminance() < 0.6 else Color(0.1, 0.15, 0.3))


func _draw_bridge(r: Rect2) -> void:
	draw_rect(Rect2(r.position + Vector2(6, 10), r.size), Color(0, 0, 0, 0.3))
	draw_rect(r, Color(0.66, 0.6, 0.5))
	var x := r.position.x
	while x < r.end.x:
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(0.55, 0.5, 0.42), 2.0)
		x += 20.0
	draw_rect(Rect2(r.position, Vector2(r.size.x, 10)), Color(0.5, 0.45, 0.38))
	draw_rect(Rect2(r.position.x, r.end.y - 10, r.size.x, 10), Color(0.5, 0.45, 0.38))


func _draw_lift(a: Vector2, b: Vector2) -> void:
	draw_line(a + Vector2(-8, 0), b + Vector2(-8, 0), Color(0.2, 0.2, 0.22), 3.0)
	draw_line(a + Vector2(8, 0), b + Vector2(8, 0), Color(0.2, 0.2, 0.22), 3.0)
	for k in 14:
		var p := a.lerp(b, (k + 0.5) / 14.0) + Vector2(-8 if k % 2 == 0 else 8, 0)
		draw_rect(Rect2(p - Vector2(12, 8), Vector2(24, 16)), Color(0.85, 0.2, 0.2))


func _draw_boat(pos: Vector2) -> void:
	var pts := PackedVector2Array([pos + Vector2(-50, -16), pos + Vector2(30, -16), pos + Vector2(56, 0), pos + Vector2(30, 16), pos + Vector2(-50, 16)])
	draw_colored_polygon(pts, Color(0.92, 0.92, 0.9))
	draw_rect(Rect2(pos + Vector2(-30, -9), Vector2(34, 18)), Color(0.3, 0.5, 0.7))
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, Color(0.4, 0.4, 0.42), 2.0)


func _draw_crane(base: Vector2) -> void:
	var yellow := Color(0.95, 0.75, 0.1)
	draw_rect(Rect2(base + Vector2(-70, -140), Vector2(140, 110)), Color(0, 0, 0, 0.2))
	draw_rect(Rect2(base + Vector2(-70, -150), Vector2(140, 110)), yellow, false, 10.0)
	draw_line(base + Vector2(-70, -150), base + Vector2(70, -40), yellow, 6.0)
	draw_rect(Rect2(base + Vector2(-12, -150), Vector2(24, 300)), yellow)
	var y := -150.0
	while y < 150.0:
		draw_line(base + Vector2(-12, y), base + Vector2(12, y + 20), yellow.darkened(0.35), 2.0)
		y += 20.0
	draw_rect(Rect2(base + Vector2(-30, -110), Vector2(60, 40)), Color(0.3, 0.3, 0.32))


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
	e.hp_mult = 1.0 + 0.09 * mission_index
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


func spawn_bullet(origin: Vector2, pos: Vector2, vel: Vector2, dmg: float, from_player: bool, max_dist: float, color: Color) -> void:
	var b = BulletScript.new()
	b.battle = self
	b.origin = origin  # центр стрелка: первый шаг пули проверяется от него, чтобы ствол не «пролезал» через стену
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
	if player != null and not player.dead:
		player.add_super(0.5 if reward >= 100 else (0.25 if reward >= 12 else 0.15))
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
	throw_grenade_at(from, from + dir * 380.0, 0.55)


func throw_grenade_at(from: Vector2, target: Vector2, fly_time: float) -> void:
	var g = GrenadeScript.new()
	g.battle = self
	g.position = from
	g.target = target
	g.fly_time = fly_time
	world.add_child(g)


## Суперспособность Вити: град гранат по ближайшим врагам
func grenade_barrage(from: Vector2, dir: Vector2) -> void:
	hud.show_message("ГРАД ГРАНАТ!", 1.5)
	var targets: Array = []
	var list: Array = []
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.dead:
			continue
		var ep: Vector2 = e.global_position
		var d := from.distance_to(ep)
		if d < 750.0:
			list.append([d, ep])
	list.sort_custom(func(x, y): return x[0] < y[0])
	for item in list:
		if targets.size() >= 6:
			break
		targets.append(item[1])
	var i := 0
	while targets.size() < 6:
		var ang := dir.angle() + (i - 2.5) * 0.28
		targets.append(from + Vector2.from_angle(ang) * (300.0 + 60.0 * (i % 2)))
		i += 1
	for k in targets.size():
		throw_grenade_at(from, targets[k], 0.45 + 0.08 * k)


## Суперспособность Саши: круговой удар по всем вокруг
func circle_strike(center: Vector2) -> void:
	hud.show_message("КРУГОВОЙ УДАР!", 1.5)
	spawn_ring(center, 290.0, Color(0.5, 0.85, 1.0), 0.5)
	damage_area(center, 290.0, 130.0)
	for k in 24:
		var dir := Vector2.from_angle(TAU * k / 24.0)
		spawn_bullet(center, center + dir * 30.0, dir * 900.0, 20.0, true, 500.0, Color(0.6, 0.9, 1.0))


## Суперспособность Вадима: дрон сбрасывает 5 бомб по линии прицела
func drone_strike(from: Vector2, dir: Vector2) -> void:
	hud.show_message("УДАР ДРОНА!", 1.5)
	for k in 5:
		var target := from + dir * (180.0 + 140.0 * k)
		target = Vector2(clampf(target.x, 40.0, MAP_SIZE.x - 40.0), clampf(target.y, 40.0, MAP_SIZE.y - 40.0))
		throw_grenade_at(target + Vector2(0, -1), target, 0.35 + 0.18 * k)


## Приземление Артёма после суперпрыжка
func jump_landing(center: Vector2) -> void:
	spawn_ring(center, 210.0, Color(1.0, 0.85, 0.3), 0.45)
	damage_area(center, 210.0, 110.0)


func spawn_ring(center: Vector2, radius: float, color: Color, duration: float) -> void:
	var fx = FxScript.new()
	fx.position = center
	fx.max_radius = radius
	fx.color = color
	fx.duration = duration
	world.add_child(fx)


## Урон по площади. Считается в физическом кадре, стены закрывают от взрыва.
var pending_blasts: Array = []


func damage_area(center: Vector2, radius: float, dmg: float) -> void:
	pending_blasts.append([center, radius, dmg])


func _physics_process(_delta: float) -> void:
	if pending_blasts.is_empty():
		return
	var blasts := pending_blasts.duplicate()
	pending_blasts.clear()
	for bl in blasts:
		var center: Vector2 = bl[0]
		var radius: float = bl[1]
		var dmg: float = bl[2]
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.dead:
				continue
			var ep: Vector2 = e.global_position
			var er: float = e.radius
			if ep.distance_to(center) <= radius + er and has_line_of_sight(center, ep):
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
