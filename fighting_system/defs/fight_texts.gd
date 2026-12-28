class_name FightTexts
extends Resource
## Все названия и подсказки боевой системы. Правятся в одном файле без кода:
## fighting_system/data/texts.tres (открыть в редакторе двойным щелчком).
## Числа в фигурных скобках ({run}, {weak}) подставляет игра, их не трогать.

const PATH := "res://fighting_system/data/texts.tres"

@export_group("Характеристики")
@export var strength: String = ""
@export var agility: String = ""
@export var constitution: String = ""
@export var health: String = ""
@export var stamina: String = ""
@export var damage: String = ""
@export var armor: String = ""
@export var shield: String = ""
@export var initiative: String = ""
@export var move: String = ""
@export var charges: String = ""
@export var light: String = ""
@export var heavy: String = ""
@export var exposed: String = ""
@export var feinted: String = ""
@export var behind: String = ""
@export var follow_up: String = ""
@export var surrounded: String = ""

@export_group("Активная защита и расчёт удара")
@export var defense: String = ""
@export_multiline var defense_hint: String = ""
@export var dodge: String = ""
@export var block: String = ""
@export var parry: String = ""
@export var glance: String = ""
@export var disadvantage: String = ""

@export_group("Приёмы")
@export var technique_strike: String = ""
@export_multiline var technique_strike_hint: String = ""
@export var technique_gap: String = ""
@export_multiline var technique_gap_hint: String = ""
@export var technique_crush: String = ""
@export_multiline var technique_crush_hint: String = ""
@export var technique_wall: String = ""
@export_multiline var technique_wall_hint: String = ""
@export var technique_pull: String = ""
@export_multiline var technique_pull_hint: String = ""
@export var technique_push: String = ""
@export_multiline var technique_push_hint: String = ""
@export var technique_aim: String = ""
@export_multiline var technique_aim_hint: String = ""
@export var technique_throw: String = ""
@export_multiline var technique_throw_hint: String = ""
@export var technique_swap: String = ""
@export_multiline var technique_swap_hint: String = ""
@export var technique_charge: String = ""
@export_multiline var technique_charge_hint: String = ""
@export var technique_feint: String = ""
@export_multiline var technique_feint_hint: String = ""
@export var technique_flurry: String = ""
@export_multiline var technique_flurry_hint: String = ""
@export var technique_all_out: String = ""
@export_multiline var technique_all_out_hint: String = ""
@export var technique_total_defense: String = ""
@export_multiline var technique_total_defense_hint: String = ""
@export var technique_counter: String = ""
@export_multiline var technique_counter_hint: String = ""
@export var technique_rest: String = ""
@export_multiline var technique_rest_hint: String = ""
@export var technique_retreat: String = ""
@export_multiline var technique_retreat_hint: String = ""

@export_group("Бойцы")
@export var fighter_dodger: String = ""
@export var fighter_brute: String = ""
@export var fighter_stalwart: String = ""
@export var fighter_archer: String = ""

@export_group("Снаряжение")
@export var gear_light_sword: String = ""
@export var gear_heavy_sword: String = ""
@export var gear_great_axe: String = ""
@export var gear_rapier: String = ""
@export var gear_hammer: String = ""
@export var gear_spear: String = ""
@export var gear_halberd: String = ""
@export var gear_bow: String = ""
@export var gear_throwing_knife: String = ""
@export var gear_throwing_axe: String = ""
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
