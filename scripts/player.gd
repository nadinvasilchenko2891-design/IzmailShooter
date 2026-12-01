extends CharacterBody2D
## Герой под управлением игрока.

const D := preload("res://scripts/data.gd")
const Soldier := preload("res://scripts/soldier.gd")
const SCALE := 1.45
const JUMP_TIME := 0.7
const JUMP_DIST := 520.0

var battle
var hero_id := "sasha"
var hero: Dictionary = {}
var weapon: Dictionary = {}
var max_hp := 100.0
var hp := 100.0
var speed := 250.0
var radius := 22.0
var defense := 0.0  # доля урона, которую гасит броня
var body_color := Color.WHITE
var gun_color := Color.GRAY

var move_input := Vector2.ZERO  # левый джойстик
var aim_input := Vector2.ZERO  # правый джойстик
var fire_held := false  # палец на правой половине экрана
var aim_dir := Vector2.RIGHT

var fire_cd := 0.0
var ability_cd := 0.0
var invuln := 0.0
var dash_time := 0.0
var dash_dir := Vector2.RIGHT
var hurt_flash := 0.0
var since_hit := 10.0
var dead := false
var walk := 0.0
var style: Dictionary = {}

var super_charge := 0.0  # 0..1, копится за убитых врагов
var jump_t := 0.0  # > 0, пока Артём в суперпрыжке
var rage_t := 0.0  # > 0, пока у Олега «Ярость»
var storm_t := 0.0  # > 0, пока у Олега «Шквал огня»
var storm_acc := 0.0
var storm_angle := 0.0
var heal_fx := 0.0
var vehicle = null  # танк, в котором сидит Андрей
var demo_drive := false  # для скриншотов: танк сам едет
var jump_from := Vector2.ZERO
var jump_to := Vector2.ZERO


func _ready() -> void:
	hero = D.HEROES[hero_id]
	weapon = Game.hero_weapon(hero_id)
	var armor: Dictionary = Game.hero_armor(hero_id)
	defense = float(armor["defense"])
	max_hp = float(hero["hp"]) + float(armor["hp"])
	hp = max_hp
	speed = float(hero["speed"])
	body_color = Game.hero_color(hero_id)
	gun_color = Game.weapon_color(hero_id)
	style = Game.hero_style(hero_id)
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 1 | 4 | 8
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = radius
	cs.shape = c
	add_child(cs)


func _physics_process(delta: float) -> void:
	if dead:
		return
	fire_cd -= delta
	ability_cd = maxf(0.0, ability_cd - delta)
	invuln -= delta
	hurt_flash -= delta
	since_hit += delta
	if since_hit > 3.0 and hp < max_hp:
		hp = minf(max_hp, hp + 6.0 * delta)

	if jump_t > 0.0:
		_process_jump(delta)
		queue_redraw()
		return
	rage_t -= delta
	heal_fx -= delta
	if storm_t > 0.0:
		storm_t -= delta
		storm_acc += delta
		while storm_acc >= 0.025:
			storm_acc -= 0.025
			storm_angle += 0.45
			aim_dir = Vector2.from_angle(storm_angle)
			battle.spawn_bullet(global_position, global_position + aim_dir * 50.0, aim_dir * 1000.0, 18.0, true, 600.0, Color(1.0, 0.6, 0.2))

	if vehicle != null:
		_drive_vehicle()
		queue_redraw()
		return

	var mv := move_input
	var kb := Vector2(
		float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	if kb.length() > 0.1:
		mv = kb.limit_length(1.0)

	if dash_time > 0.0:
		dash_time -= delta
		velocity = dash_dir * 900.0
	else:
		velocity = mv * speed
	move_and_slide()
	walk += velocity.length() * delta * 0.06

	var aiming := false
	if aim_input.length() > 0.25:
		aim_dir = aim_input.normalized()
		aiming = true
	elif fire_held:
		# Просто держишь палец справа — автоприцел по ближайшему врагу
		var target = battle.nearest_enemy(global_position, float(weapon["range"]))
		if target != null:
			var tp: Vector2 = target.global_position
			aim_dir = (tp - global_position).normalized()
			aiming = true
	elif mv.length() > 0.1:
		aim_dir = mv.normalized()
	if Input.is_key_pressed(KEY_SPACE):
		aiming = true
	if aiming and fire_cd <= 0.0:
		_shoot()
	if Input.is_key_pressed(KEY_E):
		use_ability()
	if Input.is_key_pressed(KEY_Q):
		use_super()
	queue_redraw()


func _shoot() -> void:
	fire_cd = float(weapon["rate"]) * (0.5 if rage_t > 0.0 else 1.0)
	var spread := float(weapon["spread"])
	for i in int(weapon["pellets"]):
		var ang := aim_dir.angle() + randf_range(-spread, spread)
		var dir := Vector2.from_angle(ang)
		battle.spawn_bullet(global_position, global_position + dir * 55.0, dir * float(weapon["bullet_speed"]), float(weapon["damage"]), true, float(weapon["range"]), Color(1.0, 0.9, 0.35))


func use_ability() -> void:
	if dead:
		return
	if hero_id == "andrey":
		var t = battle.tank
		if vehicle != null:
			exit_vehicle()
		elif t != null and is_instance_valid(t) and not t.dead:
			var tp: Vector2 = t.global_position
			if global_position.distance_to(tp) < 130.0:
				enter_vehicle(t)
			else:
				battle.hud.show_message("Танк далеко — подойди к нему", 1.2)
		else:
			battle.spawn_tank(global_position, aim_dir)
		return
	if ability_cd > 0.0:
		return
	ability_cd = float(hero["cooldown"])
	match hero_id:
		"sasha":
			dash_dir = move_input.normalized() if move_input.length() > 0.1 else aim_dir
			dash_time = 0.22
			invuln = 1.2
		"artem":
			battle.start_slow(4.0)
		"vitya":
			battle.throw_grenade(global_position, aim_dir)
		"oleg":
			rage_t = 4.0
			battle.hud.show_message("ЯРОСТЬ!", 1.0)
		"vadim":
			hp = minf(max_hp, hp + max_hp * 0.45)
			heal_fx = 0.8
			battle.hud.show_message("Аптечка", 1.0)

func _drive_vehicle() -> void:
	var mv := move_input
	var kb := Vector2(
		float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	if kb.length() > 0.1:
		mv = kb.limit_length(1.0)
	if demo_drive:
		mv = Vector2(0.7, -0.15)
	vehicle.move_input = mv
	vehicle.aim_input = aim_input
	vehicle.fire_held = fire_held or Input.is_key_pressed(KEY_SPACE)
	global_position = vehicle.global_position
	aim_dir = Vector2.from_angle(vehicle.turret_angle)
	if Input.is_key_pressed(KEY_Q):
		use_super()


## Надпись и доступность кнопки умения (у Андрея она меняется: Танк / В танк / Выйти)
func ability_label() -> String:
	if hero_id == "andrey":
		var t = battle.tank
		if vehicle != null:
			return "Выйти"
		if t != null and is_instance_valid(t) and not t.dead:
			var tp: Vector2 = t.global_position
			return "В танк" if global_position.distance_to(tp) < 130.0 else "Танк\nдалеко"
		if battle.tank_cooldown > 0.0:
			return "Танк\n%.0f" % battle.tank_cooldown
		return "Танк"
	var ab: String = hero["ability"]
	if ability_cd > 0.0:
		return "%s\n%.1f" % [ab, ability_cd]
	return ab


func ability_ready() -> bool:
	if hero_id == "andrey":
		var t = battle.tank
		if vehicle != null:
			return true
		if t != null and is_instance_valid(t) and not t.dead:
			var tp: Vector2 = t.global_position
			return global_position.distance_to(tp) < 130.0
		return battle.tank_cooldown <= 0.0
	return ability_cd <= 0.0


func enter_vehicle(t) -> void:
	vehicle = t
	t.set_driver(self)
	collision_layer = 0
	collision_mask = 0
	dash_time = 0.0
	battle.hud.show_message("Андрей в танке", 1.0)


func exit_vehicle() -> void:
	var t = vehicle
	if t == null:
		return
	var tp: Vector2 = t.global_position
	var hull := Vector2.from_angle(float(t.hull_angle))
	var spot := tp
	for off in [hull.orthogonal() * 62.0, -hull.orthogonal() * 62.0, -hull * 80.0, hull * 80.0, hull.orthogonal() * 90.0, -hull.orthogonal() * 90.0]:
		var o: Vector2 = off
		if battle.is_point_free(tp + o, 18.0):
			spot = tp + o
			break
	if spot == tp:
		battle.hud.show_message("Тут не выйти — некуда", 1.2)
		return
	vehicle = null
	t.set_driver(null)
	global_position = spot
	collision_layer = 2
	collision_mask = 1 | 4 | 8
	invuln = maxf(invuln, 0.6)


## Танк подбит: Андрей выпрыгивает
func eject_from_vehicle() -> void:
	var t = vehicle
	if t == null:
		return
	var tp: Vector2 = t.global_position
	vehicle = null
	var spot := tp + Vector2(0, 70)
	for k in 8:
		var o := Vector2.from_angle(TAU * k / 8.0) * 80.0
		if battle.is_point_free(tp + o, 18.0):
			spot = tp + o
			break
	global_position = spot
	collision_layer = 2
	collision_mask = 1 | 4 | 8
	invuln = 1.5


func add_super(amount: float) -> void:
	super_charge = minf(1.0, super_charge + amount)


func super_ready() -> bool:
	return super_charge >= 1.0 and not dead and jump_t <= 0.0 and storm_t <= 0.0


## Суперспособность: Саша — круговой удар, Артём — суперпрыжок, Витя — град гранат
func use_super() -> void:
	if not super_ready():
		return
	super_charge = 0.0
	match hero_id:
		"sasha":
			invuln = maxf(invuln, 0.8)
			battle.circle_strike(global_position)
		"artem":
			_start_jump()
		"vitya":
			battle.grenade_barrage(global_position, aim_dir)
		"oleg":
			storm_t = 2.0
			storm_angle = aim_dir.angle()
			invuln = maxf(invuln, 0.6)
			battle.hud.show_message("ШКВАЛ ОГНЯ!", 1.5)
		"vadim":
			battle.drone_strike(global_position, aim_dir)
		"andrey":
			if vehicle != null:
				vehicle.salvo()
				battle.hud.show_message("ЗАЛП!", 1.2)
			else:
				battle.spawn_shell(global_position, global_position + aim_dir * 40.0, aim_dir, 1100.0, 180.0, 120.0, 900.0)
				battle.hud.show_message("ВЫСТРЕЛ ИЗ РПГ!", 1.2)


func _start_jump() -> void:
	var dir := aim_input.normalized() if aim_input.length() > 0.25 else aim_dir
	if move_input.length() > 0.25 and aim_input.length() <= 0.25:
		dir = move_input.normalized()
	jump_from = global_position
	# Ищем место приземления: от дальней точки назад, пока не найдём свободное
	var target := jump_from
	var dist := JUMP_DIST
	while dist > 40.0:
		var p := jump_from + dir * dist
		if battle.is_point_free(p, radius + 6.0):
			target = p
			break
		dist -= 30.0
	jump_to = target
	jump_t = JUMP_TIME
	invuln = JUMP_TIME + 0.3
	collision_layer = 0
	collision_mask = 0
	battle.hud.show_message("СУПЕРПРЫЖОК!", 1.2)


func _process_jump(delta: float) -> void:
	jump_t -= delta
	var k := clampf(1.0 - jump_t / JUMP_TIME, 0.0, 1.0)
	global_position = jump_from.lerp(jump_to, k)
	if jump_t <= 0.0:
		jump_t = 0.0
		global_position = jump_to
		collision_layer = 2
		collision_mask = 1 | 4 | 8
		battle.jump_landing(global_position)


func take_damage(amount: float) -> void:
	if dead or invuln > 0.0 or vehicle != null:
		return
	hp -= amount * (1.0 - defense)
	hurt_flash = 0.12
	since_hit = 0.0
	if hp <= 0.0:
		hp = 0.0
		dead = true
		queue_redraw()
		battle.on_player_dead()


func _draw() -> void:
	if vehicle != null:
		return
	if dead:
		var dead_style := style.duplicate()
		dead_style["uniform"] = body_color.darkened(0.5)
		Soldier.draw(self, Vector2.ZERO, aim_dir.angle(), SCALE, 0.0, dead_style)
		return
	if invuln > 0.0:
		draw_circle(Vector2.ZERO, radius + 14.0, Color(0.5, 0.85, 1.0, 0.18))
		draw_arc(Vector2.ZERO, radius + 14.0, 0.0, TAU, 40, Color(0.5, 0.85, 1.0, 0.9), 4.0)
	var sc := SCALE
	if jump_t > 0.0:
		var k := clampf(1.0 - jump_t / JUMP_TIME, 0.0, 1.0)
		sc = SCALE * (1.0 + 0.7 * sin(k * PI))
		draw_circle(to_local(jump_to), 34.0, Color(1.0, 0.85, 0.3, 0.25))
		draw_arc(to_local(jump_to), 34.0, 0.0, TAU, 32, Color(1.0, 0.85, 0.3, 0.8), 3.0)
	if super_ready():
		draw_arc(Vector2.ZERO, radius + 22.0, 0.0, TAU, 40, Color(1.0, 0.8, 0.2, 0.7), 3.0)
	if rage_t > 0.0:
		draw_arc(Vector2.ZERO, radius + 16.0, 0.0, TAU, 40, Color(1.0, 0.3, 0.1, 0.8), 4.0)
	if heal_fx > 0.0:
		draw_circle(Vector2.ZERO, radius + 18.0, Color(0.3, 1.0, 0.4, 0.3 * heal_fx))
		draw_line(Vector2(-10, -radius - 30), Vector2(10, -radius - 30), Color(0.2, 0.9, 0.3), 5.0)
		draw_line(Vector2(0, -radius - 40), Vector2(0, -radius - 20), Color(0.2, 0.9, 0.3), 5.0)
	Soldier.draw(self, Vector2.ZERO, aim_dir.angle(), sc, walk, style, hurt_flash > 0.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(-60, -radius - 18), String(hero["name"]), HORIZONTAL_ALIGNMENT_CENTER, 120, 18, Color.WHITE)
