extends RefCounted
## Все игровые данные: герои, миссии, скины, кейсы.
## Чтобы поменять баланс (урон, цены, шансы) — правьте этот файл.

const HERO_ORDER := ["sasha", "artem", "vitya", "oleg", "vadim", "andrey"]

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
	"oleg": {
		"name": "Олег",
		"role": "Пулемётчик",
		"desc": "Самый крепкий, с пулемётом. Умение «Ярость»: в 2 раза быстрее стреляет 4 секунды.",
		"hp": 210.0,
		"speed": 215.0,
		"color": Color(0.36, 0.38, 0.3),
		"vest": Color(0.22, 0.24, 0.2),
		"weapon": {"name": "Пулемёт", "kind": "mg", "damage": 15.0, "rate": 0.08, "bullet_speed": 950.0, "spread": 0.12, "pellets": 1, "range": 620.0},
		"ability": "Ярость",
		"super": "Шквал огня",
		"super_desc": "Супер «Шквал огня»: крутится и поливает огнём всё вокруг 2 секунды.",
		"cooldown": 10.0,
	},
	"vadim": {
		"name": "Вадим",
		"role": "Разведчик-медик",
		"desc": "Самый быстрый, с пистолетом-пулемётом. Умение «Аптечка»: лечит почти половину здоровья.",
		"hp": 115.0,
		"speed": 295.0,
		"color": Color(0.46, 0.43, 0.33),
		"vest": Color(0.3, 0.28, 0.22),
		"weapon": {"name": "Пистолет-пулемёт", "kind": "smg", "damage": 10.0, "rate": 0.06, "bullet_speed": 900.0, "spread": 0.1, "pellets": 1, "range": 520.0},
		"ability": "Аптечка",
		"super": "Удар дрона",
		"super_desc": "Супер «Удар дрона»: дрон сбрасывает 5 бомб по линии прицела.",
		"cooldown": 12.0,
	},
	"andrey": {
		"name": "Андрей",
		"role": "Танкист",
		"desc": "Умение «Танк»: вызывает танк, садится в него и выходит. Танк: пушка с фугасами, пулемёт, броня, давит врагов. Подбитый танк можно вызвать снова через 30 секунд.",
		"hp": 140.0,
		"speed": 250.0,
		"color": Color(0.38, 0.4, 0.3),
		"vest": Color(0.24, 0.26, 0.2),
		"weapon": {"name": "АКС-74У", "kind": "smg", "damage": 13.0, "rate": 0.09, "bullet_speed": 950.0, "spread": 0.08, "pellets": 1, "range": 560.0},
		"ability": "Танк",
		"super": "Залп",
		"super_desc": "Супер «Залп»: из танка — 5 снарядов веером, пешком — выстрел из РПГ.",
		"cooldown": 1.0,
	},
}

const DEFAULT_WEAPON_COLOR := Color(0.2, 0.2, 0.21)

## waves: каждая волна = [обычные, тяжёлые, главари]
const MISSIONS := [
	{
		"id": "embankment",
		"name": "Набережная Дуная",
		"desc": "Набережная Дуная у Морского вокзала. Боевики заняли причалы и улицы.",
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
		"name": "Проспект Независимости",
		"desc": "Главный проспект Измаила (бывший проспект Суворова) у Покровского собора. Бой среди домов и машин.",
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
		"desc": "Главарь террористов засел в крепости. Возьмите её штурмом.",
		"theme": "fortress",
		"waves": [[8, 3], [9, 4], [10, 5], [6, 3, 1]],
		"reward": 200,
		"crystals": 15,
	},
	{
		"id": "kyiv",
		"name": "Киев: Майдан Независимости",
		"desc": "Террористы захватили главную площадь страны. Освободите Майдан и Крещатик.",
		"theme": "maidan",
		"waves": [[8, 3], [9, 4], [10, 4], [10, 5]],
		"reward": 220,
		"crystals": 10,
	},
	{
		"id": "lviv",
		"name": "Львов: площадь Рынок",
		"desc": "Враг окружил ратушу. Бой среди фонтанов, кафе и старинных домов.",
		"theme": "lviv",
		"waves": [[9, 3], [10, 4], [10, 5], [11, 5]],
		"reward": 240,
		"crystals": 10,
	},
	{
		"id": "odesa",
		"name": "Одесса: Потёмкинская лестница",
		"desc": "От памятника Дюку вниз по лестнице к морскому вокзалу. Не дайте врагу уйти морем.",
		"theme": "odesa",
		"waves": [[9, 4], [10, 5], [11, 5], [12, 5]],
		"reward": 260,
		"crystals": 10,
	},
	{
		"id": "kharkiv",
		"name": "Харьков: площадь Свободы",
		"desc": "Огромная площадь у Госпрома. Укрытий мало — двигайтесь быстро.",
		"theme": "kharkiv",
		"waves": [[10, 4], [11, 5], [12, 6], [12, 6]],
		"reward": 280,
		"crystals": 10,
	},
	{
		"id": "kamianets",
		"name": "Каменец-Подольская крепость",
		"desc": "Перейдите мост через каньон и возьмите старинную крепость с круглыми башнями.",
		"theme": "kamianets",
		"waves": [[10, 5], [12, 5], [12, 6], [13, 6]],
		"reward": 300,
		"crystals": 15,
	},
	{
		"id": "bukovel",
		"name": "Карпаты: Буковель",
		"desc": "Финал. Главари террористов прячутся в горах среди елей и шале.",
		"theme": "bukovel",
		"waves": [[10, 5], [12, 6], [13, 6], [8, 4, 2]],
		"reward": 400,
		"crystals": 20,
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
	"oleg_urban": {"name": "Олег — Городской", "type": "hero", "hero": "oleg", "rarity": "common", "color": Color(0.47, 0.5, 0.53)},
	"oleg_night": {"name": "Олег — Ночной", "type": "hero", "hero": "oleg", "rarity": "rare", "color": Color(0.15, 0.17, 0.3)},
	"oleg_spec": {"name": "Олег — Штурмовик", "type": "hero", "hero": "oleg", "rarity": "epic", "color": Color(0.5, 0.2, 0.18)},
	"oleg_gold": {"name": "Олег — Легенда Измаила", "type": "hero", "hero": "oleg", "rarity": "legendary", "color": Color(0.9, 0.68, 0.18)},
	"vadim_forest": {"name": "Вадим — Лесной", "type": "hero", "hero": "vadim", "rarity": "common", "color": Color(0.3, 0.42, 0.25)},
	"vadim_winter": {"name": "Вадим — Зимний", "type": "hero", "hero": "vadim", "rarity": "rare", "color": Color(0.85, 0.88, 0.9)},
	"vadim_medic": {"name": "Вадим — Медик", "type": "hero", "hero": "vadim", "rarity": "epic", "color": Color(0.25, 0.45, 0.55)},
	"vadim_gold": {"name": "Вадим — Легенда Измаила", "type": "hero", "hero": "vadim", "rarity": "legendary", "color": Color(0.95, 0.6, 0.25)},
	"andrey_urban": {"name": "Андрей — Городской", "type": "hero", "hero": "andrey", "rarity": "common", "color": Color(0.46, 0.48, 0.5)},
	"andrey_tanker": {"name": "Андрей — Танкист", "type": "hero", "hero": "andrey", "rarity": "rare", "color": Color(0.22, 0.24, 0.2)},
	"andrey_desert": {"name": "Андрей — Пустынный", "type": "hero", "hero": "andrey", "rarity": "epic", "color": Color(0.72, 0.6, 0.38)},
	"andrey_gold": {"name": "Андрей — Легенда Измаила", "type": "hero", "hero": "andrey", "rarity": "legendary", "color": Color(0.9, 0.72, 0.22)},
	"w_black": {"name": "Оружие: Чёрный металл", "type": "weapon", "rarity": "common", "color": Color(0.1, 0.1, 0.11)},
	"w_desert": {"name": "Оружие: Пустыня", "type": "weapon", "rarity": "common", "color": Color(0.72, 0.62, 0.42)},
	"w_danube": {"name": "Оружие: Дунайский камуфляж", "type": "weapon", "rarity": "rare", "color": Color(0.2, 0.47, 0.58)},
	"w_cherry": {"name": "Оружие: Вишня", "type": "weapon", "rarity": "rare", "color": Color(0.62, 0.1, 0.22)},
	"w_neon": {"name": "Оружие: Неон", "type": "weapon", "rarity": "epic", "color": Color(0.2, 1.0, 0.8)},
	"w_fortress": {"name": "Оружие: Крепость", "type": "weapon", "rarity": "epic", "color": Color(0.68, 0.56, 0.4)},
	"w_gold": {"name": "Оружие: Золото Измаила", "type": "weapon", "rarity": "legendary", "color": Color(1.0, 0.82, 0.1)},
	# Оружие (меняет урон, скорострельность и дальность героя)
	"g_akm": {"name": "АКМ", "type": "gun", "rarity": "common", "color": Color(0.38, 0.24, 0.12),
		"stats": {"name": "АКМ", "kind": "rifle", "damage": 17.0, "rate": 0.13, "bullet_speed": 950.0, "spread": 0.08, "pellets": 1, "range": 650.0}},
	"g_saiga": {"name": "Сайга-12", "type": "gun", "rarity": "common", "color": Color(0.15, 0.15, 0.16),
		"stats": {"name": "Сайга-12", "kind": "shotgun", "damage": 13.0, "rate": 0.5, "bullet_speed": 850.0, "spread": 0.3, "pellets": 7, "range": 430.0}},
	"g_ak74": {"name": "АК-74М", "type": "gun", "rarity": "rare", "color": Color(0.13, 0.13, 0.14),
		"stats": {"name": "АК-74М", "kind": "rifle", "damage": 18.0, "rate": 0.1, "bullet_speed": 1000.0, "spread": 0.06, "pellets": 1, "range": 680.0}},
	"g_svd": {"name": "СВД", "type": "gun", "rarity": "rare", "color": Color(0.36, 0.22, 0.12),
		"stats": {"name": "СВД", "kind": "sniper", "damage": 90.0, "rate": 0.75, "bullet_speed": 1800.0, "spread": 0.0, "pellets": 1, "range": 1150.0}},
	"g_m4": {"name": "M4A1", "type": "gun", "rarity": "epic", "color": Color(0.2, 0.2, 0.18),
		"stats": {"name": "M4A1", "kind": "rifle", "damage": 21.0, "rate": 0.085, "bullet_speed": 1050.0, "spread": 0.045, "pellets": 1, "range": 720.0}},
	"g_rpk": {"name": "РПК", "type": "gun", "rarity": "epic", "color": Color(0.3, 0.2, 0.12),
		"stats": {"name": "РПК", "kind": "mg", "damage": 17.0, "rate": 0.07, "bullet_speed": 950.0, "spread": 0.1, "pellets": 1, "range": 650.0}},
	"g_barrett": {"name": "Barrett M82", "type": "gun", "rarity": "legendary", "color": Color(0.25, 0.25, 0.22),
		"stats": {"name": "Barrett M82", "kind": "sniper", "damage": 190.0, "rate": 1.0, "bullet_speed": 2200.0, "spread": 0.0, "pellets": 1, "range": 1400.0}},
	"g_pkm": {"name": "ПКМ", "type": "gun", "rarity": "legendary", "color": Color(0.12, 0.12, 0.12),
		"stats": {"name": "ПКМ", "kind": "mg", "damage": 24.0, "rate": 0.065, "bullet_speed": 1000.0, "spread": 0.07, "pellets": 1, "range": 700.0}},
	# Броня (добавляет здоровье и уменьшает урон)
	"a_class1": {"name": "Бронежилет 1 класса", "type": "armor", "rarity": "common", "color": Color(0.36, 0.38, 0.3), "hp": 20, "defense": 0.05},
	"a_class2": {"name": "Бронежилет 2 класса", "type": "armor", "rarity": "rare", "color": Color(0.25, 0.3, 0.38), "hp": 40, "defense": 0.1},
	"a_class4": {"name": "Бронежилет 4 класса + каска", "type": "armor", "rarity": "epic", "color": Color(0.15, 0.18, 0.15), "hp": 60, "defense": 0.18},
	"a_assault": {"name": "Тяжёлый штурмовой комплект", "type": "armor", "rarity": "legendary", "color": Color(0.1, 0.1, 0.1), "hp": 100, "defense": 0.28},
}

const TYPE_NAMES := {"hero": "скин героя", "weapon": "скин оружия", "gun": "оружие", "armor": "броня"}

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
