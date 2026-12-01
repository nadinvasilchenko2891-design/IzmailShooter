extends CharacterBody2D
## Танк Андрея. Корпус на гусеницах поворачивается плавно, башня — отдельно, к прицелу.
## Пушка (фугасный снаряд с уроном по площади, перезарядка) и спаренный пулемёт.
## Пустой танк — укрытие. Танк с экипажем принимает вражеские пули на броню.

const HULL_L := 108.0
const HULL_W := 62.0
const MAX_SPEED := 230.0
const REVERSE_SPEED := 120.0
const ACCEL := 260.0
const TURN_RATE := 1.5
const TURRET_RATE := 2.3
const RELOAD := 2.4
const MG_RATE := 0.09
const MAX_HP := 1600.0

var battle
var driver = null  # герой внутри
var hp := MAX_HP
var max_hp := MAX_HP
var dead := false
var hull_angle := 0.0
var turret_angle := 0.0
var speed := 0.0
var track_l := 0.0
var track_r := 0.0
var reload_t := 0.0
var mg_t := 0.0
var recoil := 0.0
var flash := 0.0
var hurt_flash := 0.0
var burn_t := 0.0

var move_input := Vector2.ZERO
var aim_input := Vector2.ZERO
var fire_held := false

const BODY := Color(0.34, 0.39, 0.25)


func _ready() -> void:
	add_to_group("vehicles")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(HULL_L, HULL_W)
	cs.shape = shape
	add_child(cs)
	rotation = hull_angle
	turret_angle = hull_angle
	_update_layers()


func _update_layers() -> void:
	if dead:
		collision_layer = 1
		collision_mask = 0
	elif driver != null:
		collision_layer = 2  # с экипажем — по нему стреляют враги
		collision_mask = 1 | 4 | 8
	else:
		collision_layer = 1  # пустой — укрытие
		collision_mask = 1 | 8


func set_driver(d) -> void:
	driver = d
	_update_layers()
	move_input = Vector2.ZERO
	aim_input = Vector2.ZERO
	fire_held = false


func _physics_process(delta: float) -> void:
	reload_t = maxf(0.0, reload_t - delta)
	mg_t -= delta
	recoil = maxf(0.0, recoil - delta * 3.0)
	flash -= delta
	hurt_flash -= delta
	if dead:
		burn_t += delta
		queue_redraw()
		return

	# --- Движение корпуса ---
	var target_speed := 0.0
	if driver != null and move_input.length() > 0.15:
		var want := move_input.angle()
		var diff := wrapf(want - hull_angle, -PI, PI)
		var reverse := absf(diff) > PI * 0.62
		if reverse:
			diff = wrapf(want + PI - hull_angle, -PI, PI)
		hull_angle += clampf(diff, -TURN_RATE * delta, TURN_RATE * delta)
		var align := cos(diff)
		if align > 0.3:
			target_speed = (-REVERSE_SPEED if reverse else MAX_SPEED) * move_input.length() * align
	speed = move_toward(speed, target_speed, ACCEL * delta)
	rotation = hull_angle
	velocity = Vector2.from_angle(hull_angle) * speed
	var turn_track := 0.0
	move_and_slide()
	# давим врагов гусеницами
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var other = col.get_collider()
		if other != null and absf(speed) > 80.0 and other.is_in_group("enemies") and other.has_method("take_damage"):
			other.take_damage(999.0)
	var moved := velocity.length() * delta
	track_l += moved + turn_track
	track_r += moved - turn_track

	# --- Башня и огонь ---
	if driver != null:
		var aim_dir := Vector2.ZERO
		if aim_input.length() > 0.25:
			aim_dir = aim_input.normalized()
		elif fire_held:
			var t = battle.nearest_enemy(global_position, 1000.0)
			if t != null:
				var tp: Vector2 = t.global_position
				aim_dir = (tp - global_position).normalized()
		if aim_dir != Vector2.ZERO:
			var d := wrapf(aim_dir.angle() - turret_angle, -PI, PI)
			turret_angle += clampf(d, -TURRET_RATE * delta, TURRET_RATE * delta)
			if absf(d) < 0.12:
				if reload_t <= 0.0:
					fire_cannon(turret_angle)
				if mg_t <= 0.0:
					_fire_mg()
	queue_redraw()


func fire_cannon(ang: float) -> void:
	reload_t = RELOAD
	recoil = 1.0
	flash = 0.12
	var dir := Vector2.from_angle(ang)
	battle.spawn_shell(global_position, global_position + dir * 95.0, dir, 1400.0, 170.0, 120.0, 1000.0)
	speed -= 30.0


func _fire_mg() -> void:
	mg_t = MG_RATE
	var ang := turret_angle + randf_range(-0.05, 0.05)
	var dir := Vector2.from_angle(ang)
	var side := Vector2.from_angle(turret_angle + PI / 2.0) * 12.0
	battle.spawn_bullet(global_position, global_position + side + dir * 60.0, dir * 1000.0, 12.0, true, 650.0, Color(1.0, 0.9, 0.35))


## Суперспособность «Залп»: 5 снарядов веером
func salvo() -> void:
	for k in 5:
		var ang := turret_angle + (k - 2) * 0.16
		var dir := Vector2.from_angle(ang)
		battle.spawn_shell(global_position, global_position + dir * 95.0, dir, 1300.0, 150.0, 110.0, 1000.0)
	recoil = 1.0
	flash = 0.2
	reload_t = RELOAD


func take_damage(amount: float) -> void:
	if dead:
		return
	hp -= amount * 0.5  # броня гасит половину
	hurt_flash = 0.08
	if hp <= 0.0:
		hp = 0.0
		_destroy()


func _destroy() -> void:
	dead = true
	battle.tank_destroyed(self)
	_update_layers()
	battle.spawn_ring(global_position, 160.0, Color(1.0, 0.55, 0.15), 0.6)


func repair() -> void:
	hp = MAX_HP


func _draw() -> void:
	var L := HULL_L
	var W := HULL_W
	var body := BODY
	if dead:
		body = Color(0.16, 0.15, 0.14)
	elif hurt_flash > 0.0:
		body = body.lerp(Color.WHITE, 0.4)
	# тень
	draw_rect(Rect2(-L / 2 + 8, -W / 2 + 10, L, W), Color(0, 0, 0, 0.3))
	# гусеницы
	for side in [-1.0, 1.0]:
		var sd: float = side
		var ty := (W / 2 - 9) * sd
		var tr := Rect2(-L / 2 - 2, ty - 9, L + 4, 18)
		draw_rect(tr, Color(0.13, 0.13, 0.12))
		var off := fmod(track_l if sd < 0 else track_r, 10.0)
		var x := -L / 2 - 2 + off
		while x < L / 2 + 2:
			draw_line(Vector2(x, ty - 9), Vector2(x, ty + 9), Color(0.28, 0.28, 0.26), 2.5)
			x += 10.0
	# корпус
	var hull := PackedVector2Array([Vector2(-L / 2 + 4, -W / 2 + 14), Vector2(L / 2 - 14, -W / 2 + 14), Vector2(L / 2, -W / 2 + 22),
		Vector2(L / 2, W / 2 - 22), Vector2(L / 2 - 14, W / 2 - 14), Vector2(-L / 2 + 4, W / 2 - 14)])
	draw_colored_polygon(hull, body)
	var ol := hull.duplicate()
	ol.append(hull[0])
	draw_polyline(ol, body.darkened(0.45), 2.0)
	# надгусеничные полки с ящиками
	draw_rect(Rect2(-L / 2 + 6, -W / 2 + 6, L - 20, 8), body.darkened(0.15))
	draw_rect(Rect2(-L / 2 + 6, W / 2 - 14, L - 20, 8), body.darkened(0.15))
	# моторное отделение (решётки сзади)
	for i in 5:
		draw_line(Vector2(-L / 2 + 10, -14 + i * 7), Vector2(-L / 2 + 34, -14 + i * 7), body.darkened(0.35), 2.0)
	draw_circle(Vector2(-L / 2 + 14, -W / 2 + 22), 5.0, body.darkened(0.25))  # бочки
	draw_circle(Vector2(-L / 2 + 14, W / 2 - 22), 5.0, body.darkened(0.25))
	# мехвод
	draw_rect(Rect2(L / 2 - 22, -6, 10, 12), body.darkened(0.3))

	if dead:
		var t := burn_t
		for k in 4:
			var p := Vector2(sin(t * 2.0 + k) * 8.0 - k * 6.0, cos(t * 1.7 + k * 2.0) * 6.0)
			draw_circle(p, 14.0 - k * 2.0, Color(0.15, 0.15, 0.15, 0.55))
		draw_circle(Vector2(4, 0), 9.0 + sin(t * 9.0) * 2.0, Color(1.0, 0.5, 0.1, 0.8))
		draw_circle(Vector2(4, 0), 5.0, Color(1.0, 0.9, 0.4, 0.9))
		return

	# башня (поворачивается отдельно)
	var rel := turret_angle - hull_angle
	draw_set_transform(Vector2(-4, 0), rel, Vector2.ONE)
	var rk := recoil * 8.0
	# ствол
	draw_rect(Rect2(14 - rk, -3.5, 78, 7), body.darkened(0.25))
	draw_rect(Rect2(40 - rk, -4.5, 12, 9), body.darkened(0.35))  # эжектор
	draw_rect(Rect2(88 - rk, -4.5, 6, 9), body.darkened(0.45))
	if flash > 0.0:
		draw_circle(Vector2(100 - rk, 0), 14.0, Color(1.0, 0.85, 0.3, 0.9))
		draw_circle(Vector2(100 - rk, 0), 8.0, Color(1.0, 1.0, 0.8, 1.0))
	# корпус башни
	var tur := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		var rx := 27.0 if cos(a) > 0 else 22.0
		tur.append(Vector2(cos(a) * rx, sin(a) * 21.0))
	draw_colored_polygon(tur, body.lightened(0.06))
	var tol := tur.duplicate()
	tol.append(tur[0])
	draw_polyline(tol, body.darkened(0.45), 2.0)
	# блоки динамической защиты спереди
	for i in 5:
		var a := -0.9 + i * 0.45
		var p := Vector2(cos(a) * 23.0, sin(a) * 18.0)
		draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), body.darkened(0.12))
	# люки, прицел, пулемёт, жёлтая полоса своих
	draw_circle(Vector2(-6, -8), 7.0, body.darkened(0.2))
	draw_circle(Vector2(-6, 9), 6.0, body.darkened(0.2))
	draw_rect(Rect2(6, -12, 8, 6), Color(0.1, 0.1, 0.12))
	draw_line(Vector2(-6, -8), Vector2(14, -8), Color(0.12, 0.12, 0.12), 2.5)
	draw_line(Vector2(-18, -16), Vector2(-18, 16), Color(1.0, 0.85, 0.1), 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# дым при сильных повреждениях
	if hp < MAX_HP * 0.4:
		var tt := Time.get_ticks_msec() / 1000.0
		for k in 3:
			draw_circle(Vector2(-L / 2 + 10 - k * 9, sin(tt * 3.0 + k) * 5.0), 9.0 + k * 3.0, Color(0.2, 0.2, 0.2, 0.35 - k * 0.08))
