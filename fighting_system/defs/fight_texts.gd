class_name FightTexts
extends Resource
## Все названия и подсказки боевой системы. Правятся в одном файле без кода:
## fighting_system/data/texts.tres (открыть в редакторе двойным щелчком).
## Числа в фигурных скобках ({bonus}, {limit}) подставляет игра, их не трогать.

const PATH := "res://fighting_system/data/texts.tres"

@export_group("Характеристики")
@export var strength: String = ""
@export var agility: String = ""
@export var constitution: String = ""
@export var attack: String = ""
@export var defense: String = ""
@export var health: String = ""
@export var stamina: String = ""
@export var damage: String = ""
@export var armor: String = ""
@export var shield: String = ""
@export var initiative: String = ""
@export var move: String = ""
@export var toughness: String = ""

@export_group("Нагрузка")
@export var load_0: String = ""
@export var load_1: String = ""
@export var load_2: String = ""
@export var load_3: String = ""

@export_group("Манёвры")
@export var maneuver_attack: String = ""
@export_multiline var maneuver_attack_hint: String = ""
@export var maneuver_on_the_move: String = ""
@export_multiline var maneuver_on_the_move_hint: String = ""
@export var maneuver_all_out_attack: String = ""
@export_multiline var maneuver_all_out_attack_hint: String = ""
@export var maneuver_all_out_defense: String = ""
@export_multiline var maneuver_all_out_defense_hint: String = ""
@export var maneuver_feint: String = ""
@export_multiline var maneuver_feint_hint: String = ""
@export var maneuver_counter: String = ""
@export_multiline var maneuver_counter_hint: String = ""
@export var maneuver_rest: String = ""
@export_multiline var maneuver_rest_hint: String = ""

@export_group("Приёмы за выносливость")
@export var technique_rush: String = ""
@export_multiline var technique_rush_hint: String = ""
@export var technique_power: String = ""
@export_multiline var technique_power_hint: String = ""
@export var technique_flurry: String = ""
@export_multiline var technique_flurry_hint: String = ""
@export var technique_dodge: String = ""
@export_multiline var technique_dodge_hint: String = ""
@export var technique_desperate: String = ""
@export_multiline var technique_desperate_hint: String = ""

@export_group("Бойцы и стили")
@export var fighter_dodger: String = ""
@export_multiline var style_dodger_hint: String = ""
@export var fighter_brute: String = ""
@export_multiline var style_brute_hint: String = ""
@export var fighter_stalwart: String = ""
@export_multiline var style_stalwart_hint: String = ""

@export_group("Снаряжение")
@export var gear_light_sword: String = ""
@export var gear_heavy_sword: String = ""
@export var gear_great_axe: String = ""
@export var gear_leather: String = ""
@export var gear_gambeson: String = ""
@export var gear_mail: String = ""
@export var gear_helm: String = ""
@export var gear_shield: String = ""


## Текст по имени поля, например of("maneuver_feint").
static func of(key: String, values: Dictionary = {}) -> String:
	return str(load(PATH).get(key)).format(values)


## То же со строчной буквы, для середины фразы.
static func word(key: String) -> String:
	return of(key).to_lower()
