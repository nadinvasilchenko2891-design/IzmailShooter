extends CharacterBody2D
## Герой под управлением игрока.

const D := preload("res://scripts/data.gd")
const Soldier := preload("res://scripts/soldier.gd")
const SCALE := 1.45

var battle
var hero_id := "sasha"
var hero: Dictionary = {}
var weapon: Dictionary = {}
var max_hp := 100.0
var hp := 100.0
var speed := 250.0
var radius := 22.0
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


func _ready() -> void:
	hero = D.HEROES[hero_id]
	weapon = hero["weapon"]
	max_hp = float(hero["hp"])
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
	queue_redraw()


func _shoot() -> void:
	fire_cd = float(weapon["rate"])
	var spread := float(weapon["spread"])
	for i in int(weapon["pellets"]):
		var ang := aim_dir.angle() + randf_range(-spread, spread)
		var dir := Vector2.from_angle(ang)
		battle.spawn_bullet(global_position + dir * 55.0, dir * float(weapon["bullet_speed"]), float(weapon["damage"]), true, float(weapon["range"]), Color(1.0, 0.9, 0.35))


func use_ability() -> void:
	if ability_cd > 0.0 or dead:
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


func take_damage(amount: float) -> void:
	if dead or invuln > 0.0:
		return
	hp -= amount
	hurt_flash = 0.12
	since_hit = 0.0
	if hp <= 0.0:
		hp = 0.0
		dead = true
		queue_redraw()
		battle.on_player_dead()


func _draw() -> void:
	if dead:
		var dead_style := style.duplicate()
		dead_style["uniform"] = body_color.darkened(0.5)
		Soldier.draw(self, Vector2.ZERO, aim_dir.angle(), SCALE, 0.0, dead_style)
		return
	if invuln > 0.0:
		draw_circle(Vector2.ZERO, radius + 14.0, Color(0.5, 0.85, 1.0, 0.18))
		draw_arc(Vector2.ZERO, radius + 14.0, 0.0, TAU, 40, Color(0.5, 0.85, 1.0, 0.9), 4.0)
	Soldier.draw(self, Vector2.ZERO, aim_dir.angle(), SCALE, walk, style, hurt_flash > 0.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(-60, -radius - 18), String(hero["name"]), HORIZONTAL_ALIGNMENT_CENTER, 120, 18, Color.WHITE)
