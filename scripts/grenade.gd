extends Node2D
## Граната Вити: летит к цели и взрывается.

const FLY_TIME := 0.55
const BOOM_TIME := 0.4
const RADIUS := 150.0
const DAMAGE := 90.0

var battle
var target := Vector2.ZERO
var start := Vector2.ZERO
var t := 0.0
var exploded := false
var boom_t := 0.0


func _ready() -> void:
	start = position


func _process(delta: float) -> void:
	if not exploded:
		t += delta
		var k := minf(t / FLY_TIME, 1.0)
		position = start.lerp(target, k)
		if k >= 1.0:
			exploded = true
			battle.damage_area(global_position, RADIUS, DAMAGE)
	else:
		boom_t += delta
		if boom_t > BOOM_TIME:
			queue_free()
	queue_redraw()


func _draw() -> void:
	if not exploded:
		var h := sin(minf(t / FLY_TIME, 1.0) * PI) * 40.0
		draw_circle(Vector2.ZERO, 8.0, Color(0, 0, 0, 0.3))
		draw_circle(Vector2(0, -h), 9.0, Color(0.25, 0.35, 0.2))
	else:
		var k := boom_t / BOOM_TIME
		draw_circle(Vector2.ZERO, RADIUS * (0.5 + k * 0.5), Color(1.0, 0.6, 0.1, 0.6 * (1.0 - k)))
		draw_circle(Vector2.ZERO, RADIUS * 0.4 * (1.0 - k), Color(1.0, 0.95, 0.6, 0.8 * (1.0 - k)))
