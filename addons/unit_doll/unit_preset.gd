class_name UnitPreset
extends Resource
## Пресет «куклы бойца»: какие листы рисовать, как в них разложены кадры,
## где на каждом кадре кисть с оружием и щитом и что из них за спиной.
## Делает его программа tools/unit_doll_editor, показывает UnitDoll.
##
## Этот файл должен лежать по одному пути и в редакторе, и в игре
## (res://addons/unit_doll/): на него ссылаются сохранённые .tres.

const VERSION := 1
const DIRS: Array[String] = ["S", "SW", "W", "NW", "N", "NE", "E", "SE"]
const ANIMS: Array[String] = ["idle", "walk", "attack", "hit", "death"]
## Слои, у которых кадры разложены как у тела.
const BODY_LAYERS: Array[String] = ["body", "armor", "hair", "helmet"]
## Предметы в руках: крепятся к точке хвата.
const ITEM_LAYERS: Array[String] = ["weapon", "shield"]

@export var id := "new_unit"
@export var display_name := "Новый боец"
## Размер одного кадра тела в пикселях и точка, где стоят ноги.
@export var frame_size := Vector2i(160, 160)
@export var anchor := Vector2(80, 122)
@export var hframes := 24
@export var vframes := 25
## Порядок направлений в листе тела.
@export var dir_order := PackedStringArray(["S", "W", "E", "N", "SW", "NW", "SE", "NE"])
## имя -> {blocks: [[первый кадр, кадров], ...], stride, fps, loop, pingpong}.
## Номер кадра = первый + номер направления * stride + k.
## stride 0: направления идут подряд, без промежутков.
@export var animations := {}
## тело, броня, волосы, шлем: {paths: [...]}.
## weapon, shield: {paths: [один файл], hframes, vframes, pivot: [x, y], scale,
## as_body: лист разложен как тело и точка хвата не нужна}.
@export var layers := {}
@export var helmet_hides_hair := true
## предмет -> анимация -> направление -> [{x, y, rot, front, set}, ...] по кадрам.
## x, y: пиксель в кадре тела; rot: поворот в градусах; set: точку поставил человек
## (иначе она взята с соседнего кадра).
@export var sockets := {}
## Глубина слоёв. *_front и *_back выбираются по полю front кадра.
@export var z_order := {
	"body": 0, "armor": 1, "hair": 2, "helmet": 3,
	"shield_front": 4, "weapon_front": 5, "weapon_back": -1, "shield_back": -2,
}


func _init() -> void:
	for layer in BODY_LAYERS:
		layers[layer] = {"paths": []}
	for item in ITEM_LAYERS:
		layers[item] = {"paths": [], "hframes": 8, "vframes": 1, "pivot": [0, 0], "scale": 1.0, "as_body": false}


## Загружает пресет из .tres или .json. null, если файл не читается.
static func load_from(path: String) -> UnitPreset:
	if path.get_extension().to_lower() == "json":
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary and (data as Dictionary).get("format") == "unit_preset":
			return from_dict(data)
		push_error("Это не пресет бойца: %s" % path)
		return null
	return ResourceLoader.load(path) as UnitPreset


## Сохраняет в .tres или .json по расширению.
func save_to(path: String) -> Error:
	if path.get_extension().to_lower() == "json":
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			return FileAccess.get_open_error()
		file.store_string(JSON.stringify(to_dict(), "\t", false))
		return OK
	return ResourceSaver.save(self, path)


func to_dict() -> Dictionary:
	return {
		"format": "unit_preset", "version": VERSION,
		"id": id, "display_name": display_name,
		"frame_size": [frame_size.x, frame_size.y], "anchor": [anchor.x, anchor.y],
		"hframes": hframes, "vframes": vframes, "dir_order": Array(dir_order),
		"animations": animations, "layers": layers,
		"helmet_hides_hair": helmet_hides_hair, "z_index": z_order, "sockets": sockets,
	}


static func from_dict(d: Dictionary) -> UnitPreset:
	d = _whole_numbers(d)
	var p := UnitPreset.new()
	p.id = d["id"]
	p.display_name = d["display_name"]
	p.apply_sheet(d)
	for layer: String in d["layers"]:
		(p.layers.get_or_add(layer, {}) as Dictionary).merge(d["layers"][layer], true)
	p.helmet_hides_hair = d["helmet_hides_hair"]
	p.z_order.merge(d["z_index"], true)
	p.sockets = d["sockets"]
	return p


## Берёт из словаря только раскладку листа тела: сетку, ноги, направления, кадры.
## Анимации, которых в словаре нет, показывают первый кадр ходьбы.
func apply_sheet(d: Dictionary) -> void:
	d = _whole_numbers(d)
	frame_size = Vector2i(d["frame_size"][0], d["frame_size"][1])
	anchor = Vector2(d["anchor"][0], d["anchor"][1])
	hframes = d["hframes"]
	vframes = d["vframes"]
	dir_order = PackedStringArray(d["dir_order"])
	animations = d["animations"]
	var walk: Dictionary = animations.get("walk", {})
	var first: int = walk["blocks"][0][0] if walk.has("blocks") else 0
	for anim in ANIMS:
		(animations.get_or_add(anim, {}) as Dictionary).merge({
			"blocks": [[first, 1]], "stride": hframes, "fps": 10, "loop": false, "pingpong": false})


## JSON хранит все числа дробными: возвращаем целым их тип.
static func _whole_numbers(value: Variant) -> Variant:
	if value is Dictionary:
		var result := {}
		for key: Variant in value:
			result[key] = _whole_numbers(value[key])
		return result
	if value is Array:
		return (value as Array).map(_whole_numbers)
	if value is float and value == floorf(value):
		return int(value)
	return value


# --- Кадры ----------------------------------------------------------------------

func frame_count(anim: String) -> int:
	var total := 0
	for block: Array in animations.get(anim, {}).get("blocks", []):
		total += int(block[1])
	return total


## Номер кадра k анимации в листе тела. -1, если такого кадра нет.
func sheet_frame(anim: String, dir: String, k: int) -> int:
	var row := dir_order.find(dir)
	if row < 0 or not animations.has(anim):
		return -1
	var info: Dictionary = animations[anim]
	for block: Array in info["blocks"]:
		var count := int(block[1])
		if k < count:
			var stride := int(info.get("stride", 0))
			var frame := int(block[0]) + row * (stride if stride > 0 else count) + k
			return frame if frame < hframes * vframes else -1
		k -= count
	return -1


## Прямоугольник кадра в листе тела. Пустой, если кадра нет.
func body_region(anim: String, dir: String, k: int) -> Rect2:
	var frame := sheet_frame(anim, dir, k)
	if frame < 0:
		return Rect2()
	@warning_ignore("integer_division")
	var cell := Vector2i(frame % hframes, frame / hframes)
	return Rect2(cell * frame_size, frame_size)


# --- Точки хвата ----------------------------------------------------------------

## Точка хвата кадра: {x, y, rot, front, set}.
func socket(item: String, anim: String, dir: String, k: int) -> Dictionary:
	var frames: Array = sockets.get(item, {}).get(anim, {}).get(dir, [])
	if frames.is_empty():
		return {"x": int(anchor.x), "y": int(anchor.y), "rot": 0, "front": true, "set": false}
	return frames[clampi(k, 0, frames.size() - 1)]


func z_of(item: String, front: bool) -> int:
	return int(z_order["%s_%s" % [item, "front" if front else "back"]])


## Предмет по умолчанию за телом: спиной к зрителю оба, а сбоку тот,
## что в дальней руке (оружие в правой, щит в левой).
static func default_front(item: String, dir: String) -> bool:
	if dir in ["N", "NW", "NE"]:
		return false
	return dir != "W" if item == "weapon" else dir not in ["E", "SE"]


## Подгоняет таблицу точек под число кадров и заполняет пустые кадры:
## ближайшая поставленная точка этой анимации, иначе стойка того же направления.
func fill_sockets() -> void:
	for item in ITEM_LAYERS:
		var by_anim: Dictionary = sockets.get_or_add(item, {})
		for dir in DIRS:
			var fallback := {"x": int(anchor.x), "y": int(anchor.y) - 40, "rot": 0}
			for anim in ANIMS:
				var frames: Array = by_anim.get_or_add(anim, {}).get_or_add(dir, [])
				var last_front: bool = frames[-1]["front"] if not frames.is_empty() else default_front(item, dir)
				frames.resize(frame_count(anim))
				for k in frames.size():
					if frames[k] == null:
						frames[k] = {"x": 0, "y": 0, "rot": 0, "front": last_front, "set": false}
				for k in frames.size():
					if not frames[k]["set"]:
						var source := _nearest_set(frames, k)
						for key: String in ["x", "y", "rot"]:
							frames[k][key] = (source if not source.is_empty() else fallback)[key]
				if anim == "idle" and not frames.is_empty():
					fallback = frames[0]


## Ближайший кадр с поставленной точкой; при равенстве более ранний.
static func _nearest_set(frames: Array, k: int) -> Dictionary:
	for distance in range(1, frames.size()):
		for i: int in [k - distance, k + distance]:
			if i >= 0 and i < frames.size() and frames[i]["set"]:
				return frames[i]
	return {}
