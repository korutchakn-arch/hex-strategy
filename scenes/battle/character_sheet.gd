class_name CharacterSheet
extends RefCounted
## Слой 4, отображение. Персонажи из пака PVGames 2.5D Character Pieces.
##
## Персонаж в паке собран из частей (тело, штаны, доспех, шлем, щит, меч...),
## у каждой части свой лист Sprite_1.png 3840 x 4000: кадры 160 x 160, 24 в ряд.
## В листе подряд идут анимации, у каждой все 8 направлений по очереди:
## сначала ходьба и бег (по 8 кадров), дальше анимации по 3 кадра.
## Порядок направлений в паке: юг, запад, восток, север, ЮЗ, СЗ, ЮВ, СВ.
##
## Для боя нужны всего пять анимаций, поэтому tools/build_character_atlas.gd
## вырезает их из большого листа в маленький атлас battle_atlas.png рядом
## с листом: 8 рядов (направления в порядке пака) по 26 кадров.
## В игре атласы частей, надетых на бойца, склеиваются в одну текстуру
## (build), она кэшируется по набору частей.

const FRAME := 160
## Точка в кадре, где стоят ноги персонажа (центр клетки).
const ANCHOR := Vector2(80, 122)
const SHEET_COLUMNS := 24
const ATLAS_FILE := "battle_atlas.png"
const SHEET_FILE := "Sprite_1.png"

## Направления пака по порядку рядов атласа.
enum Dir { S, W, E, N, SW, NW, SE, NE }

## Анимации боя: из каких кусков листа собраны (начальный кадр блока, кадров
## на направление), скорость и зациклена ли. Колонки атласа идут в этом порядке.
const ANIMS := {
	"idle": {"blocks": [[152, 3]], "fps": 3.0, "loop": true},
	"walk": {"blocks": [[0, 8]], "fps": 14.0, "loop": true},
	"attack": {"blocks": [[536, 3], [512, 3]], "fps": 14.0, "loop": false},
	"hurt": {"blocks": [[296, 3]], "fps": 10.0, "loop": false},
	"death": {"blocks": [[272, 3], [320, 3]], "fps": 9.0, "loop": false},
}
const ANIM_ORDER := ["idle", "walk", "attack", "hurt", "death"]

static var _cache := {}  # ключ набора частей -> Texture2D


## Сколько кадров в анимации.
static func frame_count(anim: String) -> int:
	var total := 0
	for block: Array in ANIMS[anim]["blocks"]:
		total += int(block[1])
	return total


## Кадр стойки: туда-обратно 0 1 2 1, без рывка с последнего кадра на первый.
static func idle_frame(time: float) -> int:
	const CYCLE: Array[int] = [0, 1, 2, 1]
	return CYCLE[int(time * float(ANIMS["idle"]["fps"])) % CYCLE.size()]


## Первая колонка анимации в атласе.
static func first_column(anim: String) -> int:
	var column := 0
	for name: String in ANIM_ORDER:
		if name == anim:
			return column
		column += frame_count(name)
	return 0


static func atlas_columns() -> int:
	return first_column(ANIM_ORDER[-1]) + frame_count(ANIM_ORDER[-1])


## Номер кадра в исходном листе пака: направление dir, кадр k анимации.
static func sheet_frame(anim: String, dir: int, k: int) -> int:
	for block: Array in ANIMS[anim]["blocks"]:
		var start := int(block[0])
		var n := int(block[1])
		if k < n:
			return start + dir * n + k
		k -= n
	return 0


## Прямоугольник кадра в атласе.
static func region(anim: String, dir: int, k: int) -> Rect2:
	var column := first_column(anim) + clampi(k, 0, frame_count(anim) - 1)
	return Rect2(column * FRAME, dir * FRAME, FRAME, FRAME)


## Направление пака по вектору на экране (y вниз).
static func dir_from_vector(v: Vector2) -> int:
	if v.length_squared() < 0.0001:
		return Dir.S
	# Сектор по 45°, отсчёт от востока по часовой стрелке (y вниз).
	var sector := posmod(roundi(v.angle() / (PI / 4.0)), 8)
	return [Dir.E, Dir.SE, Dir.S, Dir.SW, Dir.W, Dir.NW, Dir.N, Dir.NE][sector]


## Части пака на бойце снизу вверх: то, что за спиной, тело, доспех, лицо,
## волосы (если шлем их не закрывает), шлем, щит, оружие.
## Пусто, если у бойца нет спрайта (UnitDef.sprite_body).
static func parts_for(unit: Unit) -> PackedStringArray:
	var parts := PackedStringArray()
	if unit.def.sprite_body.is_empty():
		return parts
	var eq := unit.equipment
	var head := eq.item_in(ItemDef.Slot.HEAD)
	for slot in [ItemDef.Slot.OFF_HAND, ItemDef.Slot.MAIN_HAND]:
		var item := eq.item_in(slot)
		if item != null and item.sprite_back != "":
			parts.append(item.sprite_back)
	parts.append_array(unit.def.sprite_body)
	var armor := eq.item_in(ItemDef.Slot.BODY)
	if armor != null and armor.sprite_front != "":
		parts.append(armor.sprite_front)
	parts.append_array(unit.def.sprite_face)
	if unit.def.sprite_hair != "" and (head == null or not head.hides_hair):
		parts.append(unit.def.sprite_hair)
	for slot in [ItemDef.Slot.HEAD, ItemDef.Slot.OFF_HAND, ItemDef.Slot.MAIN_HAND]:
		var item := eq.item_in(slot)
		if item != null and item.sprite_front != "":
			parts.append(item.sprite_front)
	return parts


## Маленький атлас боя из большого листа пака.
static func cut_atlas(sheet: Image) -> Image:
	var atlas := Image.create_empty(atlas_columns() * FRAME, 8 * FRAME, false, Image.FORMAT_RGBA8)
	for anim: String in ANIM_ORDER:
		for dir in 8:
			for k in frame_count(anim):
				var f := sheet_frame(anim, dir, k)
				@warning_ignore("integer_division")
				var src := Rect2i((f % SHEET_COLUMNS) * FRAME, (f / SHEET_COLUMNS) * FRAME, FRAME, FRAME)
				atlas.blit_rect(sheet, src, Vector2i(region(anim, dir, k).position))
	return atlas


## Склеивает атласы частей (папки частей пака, снизу вверх) в одну текстуру.
## Нет атласа у части — он вырезается из большого листа на ходу (дольше),
## нет и листа — часть пропускается с предупреждением.
static func build(part_dirs: PackedStringArray) -> Texture2D:
	var key := "|".join(part_dirs)
	if _cache.has(key):
		return _cache[key]
	var result: Image = null
	for dir_path in part_dirs:
		var path := dir_path.path_join(ATLAS_FILE)
		var whole := not ResourceLoader.exists(path)
		if whole:
			path = dir_path.path_join(SHEET_FILE)
		if not ResourceLoader.exists(path):
			push_warning("Нет атласа %s: запустите tools/build_character_atlas.gd" % path)
			continue
		var tex: Texture2D = load(path)
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		if whole:
			img = cut_atlas(img)
		if result == null:
			result = img
		else:
			result.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
	var texture: Texture2D = ImageTexture.create_from_image(result) if result != null else null
	_cache[key] = texture
	return texture
