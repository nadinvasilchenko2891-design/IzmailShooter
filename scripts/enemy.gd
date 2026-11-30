extends CharacterBody2D
## Террорист. Подходит к игроку, держит дистанцию, стреляет, когда видит цель.

const KINDS := {
	"normal": {"hp": 45.0, "speed": 150.0, "damage": 7.0, "rate": 1.1, "bullet_speed": 520.0, "range": 500.0, "pellets": 1, "spread": 0.08, "radius": 18.0, "color": Color(0.48, 0.4, 0.3), "reward": 5},
	"heavy": {"hp": 140.0, "speed": 100.0, "damage": 6.0, "rate": 1.6, "bullet_speed": 480.0, "range": 340.0, "pellets": 4, "spread": 0.3, "radius": 24.0, "color": Color(0.3, 0.33, 0.3), "reward": 12},
	"boss": {"hp": 1200.0, "speed": 85.0, "damage": 9.0, "rate": 0.55, "bullet_speed": 560.0, "range": 620.0, "pellets": 3, "spread": 0.22, "radius": 34.0, "color": Color(0.15, 0.15, 0.15), "reward": 100},
}

var battle
var kind := "normal"
var hp_mult := 1.0

var max_hp := 45.0
var hp := 45.0
var speed := 150.0
var damage := 7.0
var fire_rate := 1.1
var bullet_speed := 520.0
var attack_range := 500.0
var pellets := 1
var spread := 0.08
var radius := 18.0
var color := Color(0.5, 0.4, 0.3)
var reward := 5

var fire_cd := 1.0
var hurt_flash := 0.0
var strafe := 1.0
var strafe_timer := 0.0
var facing := Vector2.LEFT
var dead := false


func _ready() -> void:
	var k: Dictionary = KINDS[kind]
	max_hp = float(k["hp"]) * hp_mult
	hp = max_hp
	speed = float(k["speed"])
	damage = float(k["damage"])
	fire_rate = float(k["rate"])
	bullet_speed = float(k["bullet_speed"])
	attack_range = float(k["range"])
	pellets = int(k["pellets"])
	spread = float(k["spread"])
	radius = float(k["radius"])
	color = k["color"]
	reward = int(k["reward"])
	fire_cd = randf_range(0.8, 1.8)
	add_to_group("enemies")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 1 | 2 | 4 | 8
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = radius
	cs.shape = c
	add_child(cs)


func _physics_process(delta: float) -> void:
	if dead:
		return
	var ts: float = battle.enemy_time_scale
	var d := delta * ts
	fire_cd -= d
	hurt_flash -= delta
	strafe_timer -= d
	var p = battle.player
	if p == null or p.dead:
		velocity = Vector2.ZERO
		queue_redraw()
		return
	var pp: Vector2 = p.global_position
	var to := pp - global_position
	var dist := to.length()
	var dir := to / maxf(dist, 0.001)
	facing = dir
	var sees: bool = battle.has_line_of_sight(global_position, pp)

	var mv := Vector2.ZERO
	if not sees or dist > attack_range * 0.8:
		mv = dir
	elif dist < attack_range * 0.4:
		mv = -dir * 0.6
	else:
		if strafe_timer <= 0.0:
			strafe = -1.0 if randf() < 0.5 else 1.0
			strafe_timer = randf_range(1.0, 2.5)
		mv = dir.orthogonal() * strafe * 0.6
	velocity = mv * speed * ts
	move_and_slide()
	if not sees and get_slide_collision_count() > 0:
		# Упёрся в стену — обходим сбоку
		velocity = dir.orthogonal() * strafe * speed * ts
		move_and_slide()

	if sees and dist <= attack_range and fire_cd <= 0.0:
		fire_cd = fire_rate * randf_range(0.8, 1.2)
		_shoot(dir)
	queue_redraw()


func _shoot(dir: Vector2) -> void:
	for i in pellets:
		var shot_dir := dir.rotated(randf_range(-spread, spread))
		battle.spawn_bullet(global_position + shot_dir * (radius + 10.0), shot_dir * bullet_speed, damage, false, attack_range * 1.3, Color(1.0, 0.5, 0.3))


func take_damage(amount: float) -> void:
	if dead:
		return
	hp -= amount
	hurt_flash = 0.1
	if hp <= 0.0:
		dead = true
		battle.on_enemy_killed(global_position, reward)
		queue_free()


func _draw() -> void:
	draw_circle(Vector2(4, 6), radius + 2.0, Color(0, 0, 0, 0.3))
	var col := color if hurt_flash <= 0.0 else Color(1, 1, 1)
	draw_line(facing * 6.0, facing * (radius + 22.0), Color(0.12, 0.12, 0.12), 8.0 if kind != "boss" else 12.0)
	draw_circle(Vector2.ZERO, radius, col)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(0.75, 0.1, 0.1), 3.0)
	# балаклава
	draw_circle(facing * (radius * 0.3), radius * 0.45, Color(0.08, 0.08, 0.08))
	if hp < max_hp:
		var w := radius * 2.2
		draw_rect(Rect2(-w / 2.0, -radius - 14.0, w, 6), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-w / 2.0, -radius - 14.0, w * clampf(hp / max_hp, 0.0, 1.0), 6), Color(0.9, 0.2, 0.2))
	if kind == "boss":
		draw_string(ThemeDB.fallback_font, Vector2(-80, -radius - 22.0), "ГЛАВАРЬ", HORIZONTAL_ALIGNMENT_CENTER, 160, 20, Color(1.0, 0.4, 0.3))
