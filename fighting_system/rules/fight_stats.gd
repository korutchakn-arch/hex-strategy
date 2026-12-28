class_name FightStats
extends RefCounted
## Что даёт каждый атрибут. Вся связь «атрибут → число» только здесь.

const BALANCE: FightBalance = preload("res://fighting_system/data/balance.tres")


# --- Телосложение ---

static func max_hp(d: FighterDef) -> int:
	return d.constitution * BALANCE.hp_per_constitution


static func max_stamina(d: FighterDef) -> int:
	@warning_ignore("integer_division")
	return d.constitution / BALANCE.constitution_per_stamina


# --- Сила: урон в ближнем бою и вес ---

static func damage(d: FighterDef) -> int:
	var w := weapon(d)
	if w == null:
		return maxi(1, d.strength - BALANCE.attribute_base + 1)
	return maxi(1, w.damage + d.strength - BALANCE.attribute_base)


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


# --- Атака и защита: отдельный слой, от атрибутов не зависит. Нагрузка мешает ---

static func attack(d: FighterDef) -> int:
	return maxi(0, d.attack - load_level(d) * BALANCE.attack_per_load)


## Защита без щита.
static func defense(d: FighterDef) -> int:
	return maxi(0, d.defense - load_level(d) * BALANCE.defense_per_load)


# --- Ловкость: инициатива. Урон в дальнем бою добавится вместе с луком ---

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


static func shield(d: FighterDef) -> int:
	var sum := 0
	for g in d.gear:
		sum += g.shield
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


static func load_text(d: FighterDef) -> String:
	return FightTexts.of("load_%d" % load_level(d))


static func style_text(d: FighterDef) -> String:
	var key: String = {
		FighterDef.Style.DODGER: "style_dodger_hint",
		FighterDef.Style.BRUTE: "style_brute_hint",
		FighterDef.Style.STALWART: "style_stalwart_hint",
	}.get(d.style, "")
	if key == "":
		return ""
	return FightTexts.of(key, {"limit": int(BALANCE.armor_limit_kg), "bonus": BALANCE.stalwart_reduction})
