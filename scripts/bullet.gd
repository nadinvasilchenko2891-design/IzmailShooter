extends Area2D
## Пуля. Пули игрока бьют врагов, пули врагов — игрока. Стены останавливают все пули.

var battle
var velocity := Vector2.ZERO
var damage := 10.0
var from_player := true
var max_dist := 600.0
var color := Color.YELLOW
var travelled := 0.0
var hit := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = (1 | 4) if from_player else (1 | 2)
	monitorable = false
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 5.0
	cs.shape = c
	add_child(cs)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	var d := delta
	if not from_player:
		var ts: float = battle.enemy_time_scale
		d *= ts
	var step := velocity * d
	position += step
	travelled += step.length()
	if travelled > max_dist:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if hit:
		return
	hit = true
	if body.has_method("take_damage"):
		body.take_damage(damage)
	queue_free()


func _draw() -> void:
	var back := -velocity.normalized() * 16.0
	draw_line(back * 1.6, Vector2.ZERO, Color(color, 0.5), 5.0)
	draw_line(back, Vector2.ZERO, Color(1, 1, 1, 0.8), 2.0)
	draw_circle(Vector2.ZERO, 3.5, color)
