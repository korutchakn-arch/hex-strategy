class_name EconomyRules
extends RefCounted
## Слой 3, правила. Доход с объектов карты (EconomySystem в «Архитектуре игры»).
## Раз в игровые сутки объект даёт владельцу MapObjectDef.income:
## золото зачисляется сразу, остальное (ResourceDef.by_caravan) уходит
## караваном в замок и попадает на склад, когда караван дошёл.


## Доход игрока за сутки со всех его объектов: id ресурса -> количество.
static func daily_income(map: WorldMap, player: int) -> Dictionary:
	var total := {}
	for o in map.objects:
		if o.owner == player:
			for id: String in o.def.income:
				total[id] = int(total.get(id, 0)) + o.def.income[id]
	return total


## Сколько ресурсов сейчас едет к игроку в караванах.
static func in_transit(map: WorldMap, player: int) -> Dictionary:
	var total := {}
	for c in map.caravans:
		if c.owner == player:
			for id: String in c.cargo:
				total[id] = int(total.get(id, 0)) + int(c.cargo[id])
	return total


## Начало новых суток: золото на склад, караваны в путь.
static func collect_income(map: WorldMap) -> void:
	for o in map.objects:
		if o.owner < 0 or o.owner >= map.treasuries.size():
			continue
		var cargo := {}
		for id: String in o.def.income:
			var def := ResourceDefs.by_id(id)
			if def != null and def.by_caravan:
				cargo[id] = o.def.income[id]
			else:
				map.treasuries[o.owner].add(id, o.def.income[id])
		if not cargo.is_empty():
			_send_caravan(map, o, cargo)


static func _send_caravan(map: WorldMap, from: MapObject, cargo: Dictionary) -> void:
	var caravan := Caravan.new(map.next_caravan_id, from.owner, map.region(from.region_id), from.id, cargo)
	map.next_caravan_id += 1
	var castle := map.region(map.start_regions[from.owner])
	if MovementRules.order_move(map, caravan, castle.center):
		map.caravans.append(caravan)
	else:
		_deliver(map, caravan)  # дороги нет: груз не должен пропасть


## Продвинуть караваны игрока на minutes игровых минут. Дошедшие сдают груз
## и исчезают с карты.
static func advance_caravans(map: WorldMap, player: int, minutes: float) -> void:
	for c: Caravan in map.caravans.duplicate():
		if c.owner != player:
			continue
		MovementRules.advance(map, c, minutes)
		if not c.is_moving():
			_deliver(map, c)
			map.caravans.erase(c)


static func _deliver(map: WorldMap, caravan: Caravan) -> void:
	for id: String in caravan.cargo:
		map.treasuries[caravan.owner].add(id, int(caravan.cargo[id]))
	caravan.arrived = true
