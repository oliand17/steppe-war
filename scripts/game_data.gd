class_name GameData
extends RefCounted
## Усі дані гри: фракції, юніти, будівлі, стартові ресурси.
## Фракції вигадані для гри, без посилань на реальних людей.

const FACTION_ORDER := ["ukraine", "orcs", "russia"]

const FACTIONS := {
	"ukraine": {
		"name": "Україна",
		"color": Color(0.12, 0.38, 0.85),
		"accent": Color(0.98, 0.84, 0.10),
		"units": {"worker": "Селянин", "melee": "Списоносець", "ranged": "Стрілець", "cavalry": "Козак"},
	},
	"orcs": {
		"name": "Орки",
		"color": Color(0.22, 0.50, 0.18),
		"accent": Color(0.55, 0.30, 0.10),
		"units": {"worker": "Раб", "melee": "Воїн", "ranged": "Метальник", "cavalry": "Вовкар"},
	},
	"russia": {
		"name": "Росія",
		"color": Color(0.50, 0.12, 0.12),
		"accent": Color(0.82, 0.82, 0.82),
		"units": {"worker": "Кріпак", "melee": "Піхотинець", "ranged": "Мушкетер", "cavalry": "Драгун"},
	},
}

## speed у пікселях/с, range і sight у клітинках, time у секундах.
const UNITS := {
	"worker": {"hp": 40, "speed": 70.0, "damage": 3, "range": 1.0, "cooldown": 1.2, "sight": 2.5, "time": 8.0, "cost": {"food": 50}},
	"melee": {"hp": 90, "speed": 75.0, "damage": 9, "range": 1.0, "cooldown": 1.0, "sight": 5.0, "time": 10.0, "cost": {"food": 60, "gold": 10}},
	"ranged": {"hp": 60, "speed": 70.0, "damage": 8, "range": 5.0, "cooldown": 1.4, "sight": 7.0, "time": 10.0, "cost": {"food": 60, "wood": 30}},
	"cavalry": {"hp": 120, "speed": 120.0, "damage": 12, "range": 1.0, "cooldown": 1.1, "sight": 6.0, "time": 14.0, "cost": {"food": 90, "gold": 40}},
}

const BUILDINGS := {
	"townhall": {"name": "Ратуша", "size": 3, "hp": 800, "build_time": 0.0, "cost": {}, "trains": ["worker"]},
	"farm": {"name": "Ферма", "size": 2, "hp": 250, "build_time": 15.0, "cost": {"wood": 60}, "trains": []},
	"barracks": {"name": "Казарма", "size": 3, "hp": 500, "build_time": 25.0, "cost": {"wood": 150}, "trains": ["melee", "ranged", "cavalry"]},
}

## Початкові позиції баз: верхній лівий кут 3x3 ратуші (team 0 — гравець).
const BASE_ORIGINS := [Vector2i(4, 36), Vector2i(38, 4), Vector2i(38, 36)]

const RES_NAMES := {"wood": "дер.", "food": "їжа", "gold": "злт."}


static func color_of(team: int) -> Color:
	return FACTIONS[FACTION_ORDER[team]]["color"]


static func accent_of(team: int) -> Color:
	return FACTIONS[FACTION_ORDER[team]]["accent"]


static func name_of(team: int) -> String:
	return FACTIONS[FACTION_ORDER[team]]["name"]


static func unit_name(team: int, kind: String) -> String:
	return FACTIONS[FACTION_ORDER[team]]["units"][kind]


static func cost_text(cost: Dictionary) -> String:
	var s := ""
	for k in cost.keys():
		if s != "":
			s += ", "
		s += "%d %s" % [cost[k], RES_NAMES[k]]
	return s
