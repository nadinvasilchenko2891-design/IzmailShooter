extends RefCounted
## Все игровые данные: герои, миссии, скины, кейсы.
## Чтобы поменять баланс (урон, цены, шансы) — правьте этот файл.

const HERO_ORDER := ["sasha", "artem", "vitya"]

const HEROES := {
	"sasha": {
		"name": "Саша",
		"role": "Штурмовик",
		"desc": "Много здоровья, быстрый автомат. Умение «Рывок»: резкий бросок вперёд и щит на 1 секунду.",
		"hp": 160.0,
		"speed": 260.0,
		"color": Color(0.4, 0.45, 0.3),
		"vest": Color(0.25, 0.28, 0.2),
		"weapon": {"name": "Автомат", "kind": "rifle", "damage": 14.0, "rate": 0.11, "bullet_speed": 950.0, "spread": 0.07, "pellets": 1, "range": 650.0},
		"ability": "Рывок",
		"super": "Круговой удар",
		"super_desc": "Супер «Круговой удар»: волна бьёт всех врагов вокруг.",
		"cooldown": 6.0,
	},
	"artem": {
		"name": "Артём",
		"role": "Снайпер",
		"desc": "Мощная винтовка, бьёт далеко. Умение «Фокус»: враги и их пули замедляются на 4 секунды.",
		"hp": 100.0,
		"speed": 240.0,
		"color": Color(0.27, 0.36, 0.24),
		"vest": Color(0.2, 0.24, 0.18),
		"weapon": {"name": "Снайперская винтовка", "kind": "sniper", "damage": 75.0, "rate": 0.7, "bullet_speed": 1700.0, "spread": 0.0, "pellets": 1, "range": 1100.0},
		"ability": "Фокус",
		"super": "Суперпрыжок",
		"super_desc": "Супер «Суперпрыжок»: прыжок через препятствия, удар при приземлении.",
		"cooldown": 12.0,
	},
	"vitya": {
		"name": "Витя",
		"role": "Подрывник",
		"desc": "Дробовик для ближнего боя. Умение «Граната»: бросок гранаты, которая наносит урон всем рядом.",
		"hp": 130.0,
		"speed": 250.0,
		"color": Color(0.6, 0.54, 0.38),
		"vest": Color(0.36, 0.31, 0.22),
		"weapon": {"name": "Дробовик", "kind": "shotgun", "damage": 12.0, "rate": 0.6, "bullet_speed": 850.0, "spread": 0.32, "pellets": 6, "range": 420.0},
		"ability": "Граната",
		"super": "Град гранат",
		"super_desc": "Супер «Град гранат»: шесть гранат по ближайшим врагам.",
		"cooldown": 7.0,
	},
}

const DEFAULT_WEAPON_COLOR := Color(0.2, 0.2, 0.21)

## waves: каждая волна = [обычные, тяжёлые, главари]
const MISSIONS := [
	{
		"id": "embankment",
		"name": "Набережная Дуная",
		"desc": "Боевики заняли набережную. Очистите её от противника.",
		"theme": "embankment",
		"waves": [[4, 0], [5, 1], [6, 2]],
		"reward": 60,
		"crystals": 5,
	},
	{
		"id": "market",
		"name": "Центральный рынок",
		"desc": "Террористы прячутся среди торговых рядов. Будьте внимательны.",
		"theme": "market",
		"waves": [[5, 1], [6, 2], [7, 2]],
		"reward": 80,
		"crystals": 5,
	},
	{
		"id": "suvorov",
		"name": "Проспект Суворова",
		"desc": "Главная улица перекрыта. Прорвитесь через баррикады из машин.",
		"theme": "street",
		"waves": [[6, 2], [7, 3], [8, 3], [6, 4]],
		"reward": 100,
		"crystals": 5,
	},
	{
		"id": "port",
		"name": "Измаильский порт",
		"desc": "Враг укрылся между контейнерами. Не дайте им уйти по воде.",
		"theme": "port",
		"waves": [[6, 3], [8, 3], [8, 4], [9, 4]],
		"reward": 130,
		"crystals": 10,
	},
	{
		"id": "fortress",
		"name": "Измаильская крепость",
		"desc": "Финал. Главарь террористов засел в крепости. Возьмите её штурмом.",
		"theme": "fortress",
		"waves": [[8, 3], [9, 4], [10, 5], [6, 3, 1]],
		"reward": 200,
		"crystals": 15,
	},
]

const RARITY_ORDER := ["common", "rare", "epic", "legendary"]
const RARITY_NAMES := {"common": "Обычный", "rare": "Редкий", "epic": "Эпический", "legendary": "Легендарный"}
const RARITY_COLORS := {
	"common": Color(0.78, 0.78, 0.78),
	"rare": Color(0.35, 0.65, 1.0),
	"epic": Color(0.75, 0.4, 1.0),
	"legendary": Color(1.0, 0.72, 0.15),
}
## Сколько монет даёт повторный предмет
const DUPLICATE_REFUND := {"common": 20, "rare": 50, "epic": 120, "legendary": 300}

## type: "hero" — скин героя (только для своего героя), "weapon" — скин оружия (на любого)
const ITEMS := {
	"sasha_urban": {"name": "Саша — Городской", "type": "hero", "hero": "sasha", "rarity": "common", "color": Color(0.45, 0.5, 0.55)},
	"sasha_night": {"name": "Саша — Ночной", "type": "hero", "hero": "sasha", "rarity": "rare", "color": Color(0.14, 0.18, 0.4)},
	"sasha_spec": {"name": "Саша — Спецназ", "type": "hero", "hero": "sasha", "rarity": "epic", "color": Color(0.12, 0.32, 0.22)},
	"sasha_gold": {"name": "Саша — Легенда Измаила", "type": "hero", "hero": "sasha", "rarity": "legendary", "color": Color(0.95, 0.75, 0.2)},
	"artem_forest": {"name": "Артём — Лесной", "type": "hero", "hero": "artem", "rarity": "common", "color": Color(0.32, 0.45, 0.25)},
	"artem_arctic": {"name": "Артём — Арктика", "type": "hero", "hero": "artem", "rarity": "rare", "color": Color(0.88, 0.92, 0.96)},
	"artem_ghost": {"name": "Артём — Призрак", "type": "hero", "hero": "artem", "rarity": "epic", "color": Color(0.45, 0.4, 0.62)},
	"artem_gold": {"name": "Артём — Легенда Измаила", "type": "hero", "hero": "artem", "rarity": "legendary", "color": Color(1.0, 0.55, 0.15)},
	"vitya_sand": {"name": "Витя — Песочный", "type": "hero", "hero": "vitya", "rarity": "common", "color": Color(0.76, 0.66, 0.46)},
	"vitya_beret": {"name": "Витя — Красный берет", "type": "hero", "hero": "vitya", "rarity": "rare", "color": Color(0.72, 0.15, 0.15)},
	"vitya_sapper": {"name": "Витя — Сапёр", "type": "hero", "hero": "vitya", "rarity": "epic", "color": Color(0.95, 0.5, 0.1)},
	"vitya_gold": {"name": "Витя — Легенда Измаила", "type": "hero", "hero": "vitya", "rarity": "legendary", "color": Color(0.92, 0.86, 0.3)},
	"w_black": {"name": "Оружие: Чёрный металл", "type": "weapon", "rarity": "common", "color": Color(0.1, 0.1, 0.11)},
	"w_desert": {"name": "Оружие: Пустыня", "type": "weapon", "rarity": "common", "color": Color(0.72, 0.62, 0.42)},
	"w_danube": {"name": "Оружие: Дунайский камуфляж", "type": "weapon", "rarity": "rare", "color": Color(0.2, 0.47, 0.58)},
	"w_cherry": {"name": "Оружие: Вишня", "type": "weapon", "rarity": "rare", "color": Color(0.62, 0.1, 0.22)},
	"w_neon": {"name": "Оружие: Неон", "type": "weapon", "rarity": "epic", "color": Color(0.2, 1.0, 0.8)},
	"w_fortress": {"name": "Оружие: Крепость", "type": "weapon", "rarity": "epic", "color": Color(0.68, 0.56, 0.4)},
	"w_gold": {"name": "Оружие: Золото Измаила", "type": "weapon", "rarity": "legendary", "color": Color(1.0, 0.82, 0.1)},
}

const CASE_ORDER := ["basic", "elite", "legend"]
## odds — шанс выпадения редкости. Внутри редкости все предметы равновероятны.
const CASES := {
	"basic": {
		"name": "Обычный кейс",
		"price": 300,
		"currency": "coins",
		"color": Color(0.45, 0.35, 0.22),
		"odds": {"common": 0.70, "rare": 0.24, "epic": 0.05, "legendary": 0.01},
	},
	"elite": {
		"name": "Элитный кейс",
		"price": 30,
		"currency": "crystals",
		"color": Color(0.45, 0.25, 0.7),
		"odds": {"common": 0.0, "rare": 0.60, "epic": 0.30, "legendary": 0.10},
	},
	"legend": {
		"name": "Легендарный кейс",
		"price": 500,
		"currency": "crystals",
		"color": Color(0.8, 0.6, 0.1),
		"odds": {"common": 0.0, "rare": 0.0, "epic": 0.55, "legendary": 0.45},
	},
}


static func items_of_rarity(rarity: String) -> Array:
	var result: Array = []
	for id in ITEMS:
		if ITEMS[id]["rarity"] == rarity:
			result.append(id)
	return result


static func currency_name(currency: String, amount: int) -> String:
	if currency == "coins":
		return "%d монет" % amount
	return "%d кристаллов" % amount
