class_name Equipment
extends RefCounted
## Слой 2, состояние. Что надето на конкретного бойца: по одному предмету
## (ItemDef) на слот. Внешний вид пешки собирается из этих предметов.
## Предметы общие (ресурсы), а набор слотов у каждого бойца свой.

var _items: Dictionary = {}  # ItemDef.Slot -> ItemDef


## Надевает предмет в его слот. Возвращает то, что было в слоте раньше (или null).
func equip(item: ItemDef) -> ItemDef:
	var previous: ItemDef = _items.get(item.slot)
	_items[item.slot] = item
	return previous


## Снимает предмет со слота. Возвращает снятое (или null, если слот был пуст).
func unequip(slot: ItemDef.Slot) -> ItemDef:
	var previous: ItemDef = _items.get(slot)
	_items.erase(slot)
	return previous


func item_in(slot: ItemDef.Slot) -> ItemDef:
	return _items.get(slot)


func all_items() -> Array[ItemDef]:
	var result: Array[ItemDef] = []
	for slot: int in ItemDef.Slot.values():
		if _items.has(slot):
			result.append(_items[slot])
	return result


## Тип оружия в правой руке ("sword", "axe"...) или "" без оружия.
func main_weapon_type() -> String:
	var weapon := item_in(ItemDef.Slot.MAIN_HAND)
	return weapon.weapon_type if weapon != null else ""
