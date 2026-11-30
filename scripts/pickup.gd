extends Area2D
## Монета, выпадающая из врага. Притягивается к игроку.

var battle
var value := 5
var t := 0.0
var taken := false


func _ready() -> void:
	add_to_group("pickups")
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 22.0
	cs.shape = c
	add_child(cs)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	t += delta
	var p = battle.player
	if p != null and not p.dead:
		var pp: Vector2 = p.global_position
		var d := pp - global_position
		if d.length() < 220.0:
			position += d.normalized() * 520.0 * delta
	queue_redraw()


func _on_body_entered(body: Node) -> void:
	if taken or body != battle.player:
		return
	taken = true
	battle.collect_coin(value)
	queue_free()


func _draw() -> void:
	var bob := sin(t * 5.0) * 3.0
	var c := Vector2(0, bob)
	draw_circle(c, 11.0, Color(1.0, 0.8, 0.15))
	draw_arc(c, 11.0, 0.0, TAU, 24, Color(0.7, 0.5, 0.05), 2.5)
	draw_circle(c + Vector2(-3, -3), 3.0, Color(1.0, 0.95, 0.6))
