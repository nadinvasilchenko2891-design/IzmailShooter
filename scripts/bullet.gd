extends Node2D
## Пуля. На каждом шаге проверяет лучом путь от прошлой точки до новой,
## поэтому не пролетает сквозь стены, машины, контейнеры и корабль.
## Пули игрока бьют врагов, пули врагов — игрока.

var battle
var velocity := Vector2.ZERO
var damage := 10.0
var from_player := true
var max_dist := 600.0
var color := Color.YELLOW
var origin := Vector2.INF  # центр стрелка (первый шаг луча идёт от него)
var travelled := 0.0
var mask := 0


func _ready() -> void:
	mask = (1 | 4) if from_player else (1 | 2)


func _physics_process(delta: float) -> void:
	var d := delta
	if not from_player:
		var ts: float = battle.enemy_time_scale
		d *= ts
	var from := global_position
	if origin != Vector2.INF:
		from = origin
		origin = Vector2.INF
	var to := global_position + velocity * d
	var q := PhysicsRayQueryParameters2D.create(from, to, mask)
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var col = hit.get("collider")
		if col != null and col.has_method("take_damage") and not (from_player and col.is_in_group("vehicles")):
			col.take_damage(damage)
		queue_free()
		return
	travelled += global_position.distance_to(to)
	global_position = to
	if travelled > max_dist:
		queue_free()


func _draw() -> void:
	var back := -velocity.normalized() * 16.0
	draw_line(back * 1.6, Vector2.ZERO, Color(color, 0.5), 5.0)
	draw_line(back, Vector2.ZERO, Color(1, 1, 1, 0.8), 2.0)
	draw_circle(Vector2.ZERO, 3.5, color)
