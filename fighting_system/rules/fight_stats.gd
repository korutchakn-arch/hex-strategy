class_name FightStats
extends RefCounted
## Что даёт каждый атрибут. Вся связь «атрибут → число» только здесь.

const BALANCE: FightBalance = preload("res://fighting_system/data/balance.tres")
const LOAD_NAMES := ["без нагрузки", "лёгкая", "средняя", "тяжёлая"]


# --- Телосложение ---

static func max_hp(d: FighterDef) -> int:
	return d.constitution * BALANCE.hp_per_constitution


static func max_stamina(d: FighterDef) -> int:
	@warning_ignore("integer_division")
	return d.constitution / BALANCE.constitution_per_stamina


# --- Сила: урон и вес ---

static func damage(d: FighterDef) -> int:
	var w := weapon(d)
	if w == null:
		return maxi(1, d.strength - BALANCE.attribute_base + 1)
	var attribute := d.agility if w.finesse else d.strength
	return maxi(1, w.damage + attribute - BALANCE.attribute_base)


static func weight(d: FighterDef) -> float:
	var sum := 0.0
	for g in d.gear:
		sum += g.weight
	return sum


## Сколько кг боец несёт, не замечая веса.
static func free_weight(d: FighterDef) -> float:
	return d.strength * BALANCE.load_step_per_strength


## Ступень нагрузки 0..3.
static func load_level(d: FighterDef) -> int:
	return clampi(ceili(weight(d) / free_weight(d)) - 1, 0, 3)


# --- Ловкость: атака, защита и очередь хода. Нагрузка мешает всем трём ---

## Атака: насколько искусно боец владеет оружием. Решает, выйдет ли финт.
static func attack(d: FighterDef) -> int:
	return maxi(0, d.agility + d.weapon_skill - load_level(d) * BALANCE.attack_per_load)


static func guard(d: FighterDef) -> int:
	return maxi(0, d.agility - BALANCE.guard_offset - load_level(d) * BALANCE.guard_per_load)


static func initiative(d: FighterDef) -> int:
	return d.agility - load_level(d) * BALANCE.initiative_per_load


static func move(d: FighterDef) -> int:
	return maxi(1, BALANCE.base_move - load_level(d))


# --- Снаряжение и стиль ---

static func weapon(d: FighterDef) -> FightGear:
	for g in d.gear:
		if g.damage > 0:
			return g
	return null


static func armor(d: FighterDef) -> int:
	var sum := 0
	for g in d.gear:
		sum += g.armor
	return sum


static func block(d: FighterDef) -> int:
	var sum := 0
	for g in d.gear:
		sum += g.block
	return sum


static func armor_weight(d: FighterDef) -> float:
	var sum := 0.0
	for g in d.gear:
		if g.is_armor():
			sum += g.weight
	return sum


## Выполнено ли условие стиля. Если нет, перк не работает.
static func style_active(d: FighterDef) -> bool:
	match d.style:
		FighterDef.Style.DODGER:
			return armor_weight(d) <= BALANCE.armor_limit_kg
		FighterDef.Style.BRUTE:
			return weapon(d) != null and weapon(d).two_handed
		FighterDef.Style.STALWART:
			return armor_weight(d) > BALANCE.armor_limit_kg
		_:
			return false


static func has_style(d: FighterDef, style: FighterDef.Style) -> bool:
	return d.style == style and style_active(d)


static func style_text(d: FighterDef) -> String:
	match d.style:
		FighterDef.Style.DODGER:
			return "Раз в раунд полностью уходит от удара (не со спины). Броня до %d кг." % int(BALANCE.armor_limit_kg)
		FighterDef.Style.BRUTE:
			return "Мощный удар пробивает щит. Нужно двуручное оружие."
		FighterDef.Style.STALWART:
			return "Первый пропущенный удар за раунд слабее на %d. Броня тяжелее %d кг." % [
				BALANCE.stalwart_reduction, int(BALANCE.armor_limit_kg)]
		_:
			return ""
