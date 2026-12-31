class_name FightStats
extends RefCounted
## Что дают атрибуты, вес и снаряжение. Вся связь «атрибут → число» только здесь.

const BALANCE: FightBalance = preload("res://fighting_system/data/balance.tres")


# --- Телосложение: здоровье и выносливость ---

static func max_hp(d: FighterDef) -> int:
	return d.constitution * BALANCE.hp_per_constitution


static func max_stamina(d: FighterDef) -> int:
	return maxi(1, roundi(d.constitution * BALANCE.stamina_per_constitution) - weight_penalty(d))


static func regen(d: FighterDef) -> int:
	return maxi(1, roundi(d.constitution * BALANCE.regen_per_constitution))


# --- Оружие: тяжёлое от могучести, лёгкое от прудкости ---

static func damage(d: FighterDef, w: FightGear = weapon(d)) -> int:
	if w == null:
		return maxi(1, d.strength - BALANCE.attribute_base + 1)
	return maxi(1, w.damage + (d.strength if w.heavy else d.agility) - BALANCE.attribute_base)


## Прибавка сокрушения к урону по броне и щиту от могучести. Здоровью она не вредит.
static func armor_break(d: FighterDef) -> int:
	return maxi(0, d.strength - BALANCE.attribute_base) * BALANCE.break_per_strength


static func reach(d: FighterDef) -> int:
	var w := weapon(d)
	return w.reach if w != null else 1


## Оружие в руках: первое не метательное в снаряжении.
static func weapon(d: FighterDef) -> FightGear:
	for g in d.gear:
		if g.damage > 0 and g.throws == 0:
			return g
	return null


## Запасное оружие на поясе.
static func spare_weapon(d: FighterDef) -> FightGear:
	var held := false
	for g in d.gear:
		if g.damage > 0 and g.throws == 0:
			if held:
				return g
			held = true
	return null


static func thrown(d: FighterDef) -> FightGear:
	for g in d.gear:
		if g.throws > 0:
			return g
	return null


## Тот же боец с другим оружием в руках: прежнее уходит на пояс.
static func swapped(d: FighterDef) -> FighterDef:
	var changed: FighterDef = d.duplicate()
	var held := weapon(d)
	var at := d.gear.find(held)
	var gear: Array[FightGear] = d.gear.slice(0, at)
	gear.append_array(d.gear.slice(at + 1))
	gear.append(held)
	changed.gear = gear
	return changed


## Чем боец бьёт в этом приёме.
static func gear_for(d: FighterDef, technique: int) -> FightGear:
	return thrown(d) if technique == FightMoves.Technique.THROW else weapon(d)


# --- Прудкость: инициатива и увороты ---

static func initiative(d: FighterDef) -> int:
	return d.agility


## Тяжёлому и медлительному бойцу уворот закрыт.
static func can_dodge(d: FighterDef) -> bool:
	return is_light(d) and d.agility >= BALANCE.dodge_agility


## Сколько ударов за раунд боец может отбить. Прудкость добавляет только увороты.
static func defense_charges(d: FighterDef) -> int:
	if not can_dodge(d):
		return BALANCE.defense_charges
	@warning_ignore("integer_division")
	return BALANCE.defense_charges + (d.agility - BALANCE.dodge_agility) / BALANCE.agility_per_dodge


static func dodge_cost(already_used: int) -> int:
	return BALANCE.dodge_costs[mini(already_used, BALANCE.dodge_costs.size() - 1)]


# --- Вес: порог подвижности и штраф выносливости ---

static func weight(d: FighterDef) -> float:
	var sum := 0.0
	for g in d.gear:
		sum += g.weight
	return sum


static func is_light(d: FighterDef) -> bool:
	return weight(d) <= BALANCE.light_limit_kg


## На сколько вес уменьшает запас выносливости. Могучесть смягчает штраф.
static func weight_penalty(d: FighterDef) -> int:
	var forgiven := maxi(0, d.strength - BALANCE.attribute_base) * BALANCE.kg_forgiven_per_strength
	return maxi(0, ceili((weight(d) - BALANCE.light_limit_kg - forgiven) / BALANCE.kg_per_stamina))


static func move(d: FighterDef) -> int:
	if is_light(d):
		return BALANCE.light_move + int(d.agility >= BALANCE.fast_agility)
	return BALANCE.heavy_move - int(weight(d) > BALANCE.slow_weight_kg)


# --- Броня и щит ---

static func max_armor(d: FighterDef) -> int:
	var sum := 0
	for g in d.gear:
		sum += g.armor
	return sum


static func max_shield(d: FighterDef) -> int:
	var sum := 0
	for g in d.gear:
		sum += g.shield
	return sum
