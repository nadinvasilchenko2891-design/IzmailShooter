extends RefCounted
## Рисует солдата в военной форме (вид сверху): ноги в берцах, камуфляж,
## рюкзак, бронежилет с подсумками, повязка на плече, руки, оружие, голова.
## Фигура смотрит вправо (+X), поворот задаётся углом.

const SKIN := Color(0.87, 0.7, 0.56)
const BOOT := Color(0.16, 0.13, 0.1)

## style:
##   uniform  — основной цвет камуфляжа
##   vest     — цвет бронежилета / разгрузки
##   gun      — цвет оружия
##   weapon   — "rifle", "sniper", "shotgun", "mg", "smg"
##   head     — "helmet", "balaclava", "beret", "helmet_balaclava"
##   helmet   — цвет каски
##   camo     — рисовать камуфляжные пятна
##   band     — цвет повязки на плече (жёлтая у героев, красная у террористов)
##   backpack — рисовать рюкзак


static func draw(ci: CanvasItem, pos: Vector2, angle: float, scale: float, walk: float, style: Dictionary, flash: bool = false) -> void:
	var uniform: Color = style.get("uniform", Color(0.4, 0.45, 0.3))
	var vest: Color = style.get("vest", Color(0.25, 0.28, 0.2))
	var gun: Color = style.get("gun", Color(0.15, 0.15, 0.16))
	var weapon: String = style.get("weapon", "rifle")
	var head: String = style.get("head", "helmet")
	var camo: bool = style.get("camo", true)
	var band: Color = style.get("band", Color(0, 0, 0, 0))
	var backpack: bool = style.get("backpack", false)
	if flash:
		uniform = uniform.lerp(Color.WHITE, 0.7)
		vest = vest.lerp(Color.WHITE, 0.7)
	# Камуфляж: тёмные, светлые и коричневые пятна
	var c_dark := uniform.darkened(0.38)
	var c_light := uniform.lightened(0.2)
	var c_brown := uniform.lerp(Color(0.36, 0.27, 0.17), 0.55)

	# Тень
	ci.draw_set_transform(pos + Vector2(4, 6) * scale, angle, Vector2(scale, scale))
	_ellipse(ci, Vector2(0, 0), 14, 19, Color(0, 0, 0, 0.28))

	ci.draw_set_transform(pos, angle, Vector2(scale, scale))

	# Ноги в камуфляжных штанах и берцах (шагают)
	var step := sin(walk) * 6.0
	for side in [-1.0, 1.0]:
		var sd: float = side
		var off := step * (-sd)
		var ly := -10.0 if sd < 0.0 else 3.0
		ci.draw_rect(Rect2(-3 + off, ly, 9, 7), uniform.darkened(0.12))
		if camo:
			ci.draw_rect(Rect2(-1 + off, ly + 1, 3, 3), c_dark)
			ci.draw_rect(Rect2(2 + off, ly + 3, 3, 3), c_brown)
		ci.draw_rect(Rect2(5 + off, ly, 5, 7), BOOT)

	# Рюкзак на спине
	if backpack:
		ci.draw_rect(Rect2(-16, -9, 9, 18), vest.darkened(0.25))
		ci.draw_rect(Rect2(-16, -9, 9, 18), vest.darkened(0.55), false, 1.5)
		ci.draw_rect(Rect2(-15, -6, 3, 12), vest.darkened(0.1))

	# Плечи и туловище в форме
	_ellipse(ci, Vector2(0, 0), 10, 18, uniform.darkened(0.55))
	_ellipse(ci, Vector2(0, 0), 9, 17, uniform)
	if camo:
		ci.draw_circle(Vector2(-3, -13), 3.2, c_dark)
		ci.draw_circle(Vector2(2, 13), 3.0, c_light)
		ci.draw_circle(Vector2(-4, 11), 2.8, c_brown)
		ci.draw_circle(Vector2(3, -15), 2.2, c_light)
		ci.draw_circle(Vector2(-1, 15), 2.0, c_dark)
		ci.draw_circle(Vector2(1, -10), 2.0, c_brown)

	# Бронежилет / разгрузка с подсумками для магазинов
	ci.draw_rect(Rect2(-8, -10, 15, 20), vest)
	ci.draw_rect(Rect2(-8, -10, 15, 20), vest.darkened(0.45), false, 1.5)
	for y in [-8.5, -4.0, 0.5, 5.0]:
		var yy: float = y
		ci.draw_rect(Rect2(4, yy, 5, 3.8), vest.lightened(0.18))
		ci.draw_rect(Rect2(4, yy, 5, 3.8), vest.darkened(0.45), false, 1.0)
	ci.draw_line(Vector2(-6, -10), Vector2(-6, 10), vest.darkened(0.3), 2.0)
	ci.draw_line(Vector2(-3, -10), Vector2(-3, 10), vest.darkened(0.2), 1.0)
	# Рация с антенной
	ci.draw_rect(Rect2(-7, -13, 4, 4), Color(0.12, 0.12, 0.12))
	ci.draw_line(Vector2(-6, -13), Vector2(-12, -17), Color(0.1, 0.1, 0.1), 1.2)

	# Оружие
	_draw_weapon(ci, weapon, gun)

	# Руки в рукавах формы: правая держит рукоять, левая — цевьё
	var fore_x := 22.0
	if weapon == "shotgun":
		fore_x = 19.0
	elif weapon == "sniper":
		fore_x = 24.0
	elif weapon == "smg":
		fore_x = 17.0
	var r_sh := Vector2(0, 13)
	var r_hand := Vector2(11, 7)
	var l_sh := Vector2(0, -13)
	var l_hand := Vector2(fore_x - 4, 2)
	ci.draw_line(r_sh, r_hand, uniform.darkened(0.12), 6.0)
	ci.draw_line(l_sh, l_hand, uniform.darkened(0.12), 6.0)
	if camo:
		ci.draw_circle(r_sh.lerp(r_hand, 0.55), 2.0, c_dark)
		ci.draw_circle(l_sh.lerp(l_hand, 0.6), 2.0, c_brown)
	# Повязка на плече: своих и чужих видно сразу
	if band.a > 0.0:
		ci.draw_line(l_sh.lerp(l_hand, 0.12), l_sh.lerp(l_hand, 0.3), band, 7.0)
		ci.draw_line(r_sh.lerp(r_hand, 0.1), r_sh.lerp(r_hand, 0.3), band, 7.0)
	# Тактические перчатки
	var glove := Color(0.2, 0.2, 0.18)
	ci.draw_circle(Vector2(12, 6.5), 3.3, glove)
	ci.draw_circle(Vector2(fore_x - 2, 4.5), 3.3, glove)

	# Голова
	match head:
		"helmet", "helmet_balaclava":
			var hc: Color = style.get("helmet", uniform.darkened(0.15))
			if flash:
				hc = hc.lerp(Color.WHITE, 0.7)
			if head == "helmet_balaclava":
				ci.draw_rect(Rect2(6, -4, 3, 8), Color(0.08, 0.08, 0.09))
			else:
				ci.draw_rect(Rect2(6, -4, 3, 8), SKIN)
			ci.draw_circle(Vector2(1, 0), 9.2, hc.darkened(0.5))
			ci.draw_circle(Vector2(1, 0), 8.2, hc)
			if camo:
				ci.draw_circle(Vector2(-2, 3), 2.4, hc.darkened(0.3))
				ci.draw_circle(Vector2(3, -4), 2.0, hc.lerp(Color(0.36, 0.27, 0.17), 0.5))
			ci.draw_circle(Vector2(-1, -2.5), 2.6, hc.lightened(0.25))
			# ремешок очков
			ci.draw_line(Vector2(7, -6), Vector2(7, 6), Color(0.1, 0.1, 0.1), 1.8)
		"balaclava":
			ci.draw_circle(Vector2(1, 0), 8.0, Color(0.08, 0.08, 0.09))
			ci.draw_rect(Rect2(6, -4, 3, 8), SKIN)
			ci.draw_rect(Rect2(7.5, -3, 1.5, 2), Color(0.1, 0.1, 0.1))
			ci.draw_rect(Rect2(7.5, 1, 1.5, 2), Color(0.1, 0.1, 0.1))
		"beret":
			ci.draw_circle(Vector2(1, 0), 8.0, Color(0.08, 0.08, 0.09))
			ci.draw_circle(Vector2(-1, -1), 7.0, Color(0.65, 0.1, 0.1))
			ci.draw_rect(Rect2(6, -4, 3, 8), SKIN)

	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _draw_weapon(ci: CanvasItem, weapon: String, gun: Color) -> void:
	var y := 5.0
	var dark := gun.darkened(0.45)
	match weapon:
		"sniper":
			ci.draw_rect(Rect2(-2, y - 2.5, 10, 5), gun.darkened(0.1))
			ci.draw_rect(Rect2(8, y - 2, 20, 4), gun)
			ci.draw_line(Vector2(28, y), Vector2(50, y), dark, 2.2)
			ci.draw_rect(Rect2(12, y - 4, 12, 3), Color(0.08, 0.08, 0.08))
			ci.draw_circle(Vector2(24, y - 2.5), 2.0, Color(0.3, 0.6, 0.9))
		"shotgun":
			ci.draw_rect(Rect2(-2, y - 2.5, 9, 5), gun.darkened(0.1))
			ci.draw_rect(Rect2(7, y - 2.5, 15, 5), gun)
			ci.draw_rect(Rect2(17, y - 3, 6, 6), dark)
			ci.draw_line(Vector2(22, y), Vector2(34, y), dark, 4.0)
		"mg":
			ci.draw_rect(Rect2(-2, y - 3, 10, 6), gun.darkened(0.1))
			ci.draw_rect(Rect2(8, y - 3.5, 22, 7), gun)
			ci.draw_rect(Rect2(10, y + 3, 10, 7), Color(0.3, 0.32, 0.22))
			ci.draw_line(Vector2(30, y), Vector2(48, y), dark, 3.4)
			ci.draw_line(Vector2(40, y - 4), Vector2(40, y + 4), dark, 1.5)
		"smg":
			ci.draw_rect(Rect2(1, y - 1.8, 6, 3.6), gun.darkened(0.1))
			ci.draw_rect(Rect2(7, y - 2.5, 13, 5), gun)
			ci.draw_rect(Rect2(10, y + 2.5, 3, 6), dark)
			ci.draw_line(Vector2(20, y), Vector2(28, y), dark, 3.0)
		_:
			ci.draw_rect(Rect2(-2, y - 2, 9, 4), gun.darkened(0.1))
			ci.draw_rect(Rect2(7, y - 2.5, 18, 5), gun)
			ci.draw_rect(Rect2(13, y + 2.5, 4, 5), dark)
			ci.draw_line(Vector2(25, y), Vector2(38, y), dark, 2.5)


static func _ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, color)
