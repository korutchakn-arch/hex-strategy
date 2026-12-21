extends GutTest
## Тесты экипировки (state/equipment.gd) и стартовых наборов бойцов.

const SWORDSMAN := preload("res://data/units/test_swordsman.tres")
const SKELETON := preload("res://data/units/test_skeleton.tres")
const SWORD := preload("res://data/items/arming_sword.tres")
const AXE := preload("res://data/items/rusty_axe.tres")


func test_swordsman_starts_with_sword_helm_and_shield() -> void:
	var unit := Unit.new(SWORDSMAN)
	assert_eq(unit.equipment.item_in(ItemDef.Slot.MAIN_HAND).id, "arming_sword")
	assert_eq(unit.equipment.item_in(ItemDef.Slot.HEAD).id, "nasal_helm")
	assert_eq(unit.equipment.item_in(ItemDef.Slot.OFF_HAND).id, "round_shield")
	assert_eq(unit.equipment.main_weapon_type(), "sword")


func test_skeleton_has_own_set() -> void:
	var unit := Unit.new(SKELETON)
	assert_eq(unit.def.body, "skeleton")
	assert_eq(unit.equipment.main_weapon_type(), "axe")
	assert_eq(unit.equipment.all_items().size(), 4)


func test_starting_items_fill_different_slots() -> void:
	for def: UnitDef in [SWORDSMAN, SKELETON]:
		var slots := {}
		for item in def.starting_equipment:
			assert_false(slots.has(item.slot), "%s: два предмета в одном слоте" % def.id)
			slots[item.slot] = true


func test_equip_replaces_and_returns_previous() -> void:
	var unit := Unit.new(SWORDSMAN)
	var old := unit.equipment.equip(AXE)
	assert_eq(old, SWORD)
	assert_eq(unit.equipment.main_weapon_type(), "axe")


func test_class_is_not_tied_to_weapon() -> void:
	# Мечник остаётся мечником с любым оружием или вовсе без него.
	var unit := Unit.new(SWORDSMAN)
	unit.equipment.unequip(ItemDef.Slot.MAIN_HAND)
	assert_null(unit.equipment.item_in(ItemDef.Slot.MAIN_HAND))
	assert_eq(unit.equipment.main_weapon_type(), "")
	assert_eq(unit.def.display_name, "Мечник")


func test_units_do_not_share_equipment() -> void:
	var a := Unit.new(SWORDSMAN)
	var b := Unit.new(SWORDSMAN)
	a.equipment.equip(AXE)
	assert_eq(b.equipment.item_in(ItemDef.Slot.MAIN_HAND), SWORD)
