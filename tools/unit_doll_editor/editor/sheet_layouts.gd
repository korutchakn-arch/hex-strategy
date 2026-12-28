class_name SheetLayouts
extends RefCounted
## Готовые раскладки листов тела: сетка, порядок направлений, кадры анимаций.

const PVGAMES_DIRS := ["S", "W", "E", "N", "SW", "NW", "SE", "NE"]

const LIST := [
	{
		"name": "PVGames: полный лист (Sprite_1.png)",
		"sheet": Vector2i(3840, 4000), "hframes": 24, "vframes": 25,
		"anchor": Vector2(80, 122), "dirs": PVGAMES_DIRS,
		"animations": {
			"idle": {"blocks": [[152, 3]], "stride": 0, "fps": 3.0, "loop": true, "pingpong": true},
			"walk": {"blocks": [[0, 8]], "stride": 0, "fps": 14.0, "loop": true, "pingpong": false},
			"attack": {"blocks": [[536, 3], [512, 3]], "stride": 0, "fps": 14.0, "loop": false, "pingpong": false},
			"hit": {"blocks": [[296, 3]], "stride": 0, "fps": 10.0, "loop": false, "pingpong": false},
			"death": {"blocks": [[272, 3], [320, 3]], "stride": 0, "fps": 9.0, "loop": false, "pingpong": false},
		},
	},
	{
		"name": "PVGames: атлас из игры (battle_atlas.png)",
		"sheet": Vector2i(4160, 1280), "hframes": 26, "vframes": 8,
		"anchor": Vector2(80, 122), "dirs": PVGAMES_DIRS,
		"animations": {
			"idle": {"blocks": [[0, 3]], "stride": 26, "fps": 3.0, "loop": true, "pingpong": true},
			"walk": {"blocks": [[3, 8]], "stride": 26, "fps": 14.0, "loop": true, "pingpong": false},
			"attack": {"blocks": [[11, 6]], "stride": 26, "fps": 14.0, "loop": false, "pingpong": false},
			"hit": {"blocks": [[17, 3]], "stride": 26, "fps": 10.0, "loop": false, "pingpong": false},
			"death": {"blocks": [[20, 6]], "stride": 26, "fps": 9.0, "loop": false, "pingpong": false},
		},
	},
]


## Номер раскладки, которой подходит размер листа, или -1.
static func detect(sheet: Vector2i) -> int:
	for i in LIST.size():
		if LIST[i]["sheet"] == sheet:
			return i
	return -1


static func apply(index: int, preset: UnitPreset) -> void:
	var layout: Dictionary = LIST[index]
	preset.hframes = layout["hframes"]
	preset.vframes = layout["vframes"]
	preset.anchor = layout["anchor"]
	preset.dir_order = PackedStringArray(layout["dirs"])
	preset.animations = (layout["animations"] as Dictionary).duplicate(true)


## «536+3, 512+3» -> [[536, 3], [512, 3]]. Пустой массив, если запись неверна.
static func parse_blocks(text: String) -> Array:
	var blocks := []
	for part in text.split(",", false):
		var pair := part.strip_edges().split("+")
		if pair.size() != 2 or not pair[0].strip_edges().is_valid_int() or not pair[1].strip_edges().is_valid_int():
			return []
		var block := [pair[0].to_int(), pair[1].to_int()]
		if block[0] < 0 or block[1] < 1 or block[1] > 200:
			return []
		blocks.append(block)
	return blocks


static func blocks_text(blocks: Array) -> String:
	return ", ".join(blocks.map(func(b: Array) -> String: return "%d+%d" % [b[0], b[1]]))
