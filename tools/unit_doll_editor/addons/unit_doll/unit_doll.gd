class_name UnitDoll
extends Node2D
## Показывает бойца по пресету UnitPreset: слои тела, оружие и щит в руках.
## (0, 0) узла: точка, где стоят ноги.
##
##   var doll := UnitDoll.create("res://data/unit_presets/swordsman.tres")
##   add_child(doll)
##   doll.play("attack", "NW")
##
## Слои рисуются одним узлом по возрастанию z_index из пресета. Настоящий
## z_index узлов нарочно не трогаем: в Godot он общий на всю сцену, и оружие
## «за спиной» ушло бы под землю, а меч дальнего бойца лёг бы поверх ближнего.

signal animation_finished(anim: String)

var preset: UnitPreset
var anim := "idle"
var dir := "S"
var frame := 0
var playing := false
## Скрытые слои: например, {"helmet": true}, если шлем снят.
var hidden_layers := {}
## Прозрачность оружия и щита (нужна редактору, чтобы видеть кисть).
var item_alpha := 1.0
## Папка игры на диске. Нужна только редактору: он читает res:// чужого проекта.
var game_root := ""

var _time := 0.0
var _textures := {}  # слой -> Array[Texture2D]


static func create(preset_path: String) -> UnitDoll:
	var doll := UnitDoll.new()
	doll.setup(UnitPreset.load_from(preset_path))
	return doll


func setup(new_preset: UnitPreset) -> void:
	preset = new_preset
	_textures.clear()
	if preset != null:
		for layer: String in preset.layers:
			reload_layer(layer)
		playing = true
	queue_redraw()


## Запускает анимацию с начала. Имена: idle, walk, attack, hit (или hurt), death.
func play(new_anim: String, new_dir := "") -> void:
	new_anim = new_anim.to_lower()
	anim = "hit" if new_anim == "hurt" else new_anim
	if new_dir != "":
		dir = new_dir.to_upper()
	_time = 0.0
	frame = 0
	playing = true
	queue_redraw()


func set_direction(new_dir: String) -> void:
	dir = new_dir.to_upper()
	queue_redraw()


## Меняет предмет, не трогая точки хвата: doll.equip("weapon", "res://.../axe.png").
## Настройки листа (опора, масштаб) берутся из options, иначе опора в центре кадра.
func equip(item: String, path: String, options := {}) -> void:
	preset = preset.duplicate(true)  # чтобы не менять пресет другим бойцам
	preset.layers[item] = {"paths": [path] if path != "" else [], "hframes": 8,
		"vframes": 1, "scale": 1.0, "as_body": false}
	reload_layer(item)
	if not _textures[item].is_empty():
		var size: Vector2 = _textures[item][0].get_size()
		preset.layers[item]["pivot"] = [size.x / 16.0, size.y / 2.0]
	preset.layers[item].merge(options, true)
	queue_redraw()


## Точка хвата относительно ног (для искр, стрел, эффектов).
func hand_position(item := "weapon") -> Vector2:
	var s := preset.socket(item, anim, dir, frame)
	return Vector2(s["x"], s["y"]) - preset.anchor


func reload_layer(layer: String) -> void:
	var list: Array[Texture2D] = []
	for path: String in preset.layers[layer]["paths"]:
		var tex := _load_texture(path)
		if tex != null:
			list.append(tex)
		else:
			push_warning("Нет картинки слоя «%s»: %s" % [layer, path])
	_textures[layer] = list


func layer_textures(layer: String) -> Array:
	return _textures.get(layer, [])


func _load_texture(path: String) -> Texture2D:
	if game_root != "" and path.begins_with("res://"):
		path = game_root.path_join(path.trim_prefix("res://"))
	elif path.begins_with("res://") and ResourceLoader.exists(path):
		return load(path)
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	return ImageTexture.create_from_image(img) if img != null and not img.is_empty() else null


func _process(delta: float) -> void:
	if not playing or preset == null:
		return
	var count := preset.frame_count(anim)
	if count == 0:
		return
	var info: Dictionary = preset.animations[anim]
	_time += delta
	var step := int(_time * float(info["fps"]))
	var next := mini(step, count - 1)
	if info["loop"]:
		if info.get("pingpong", false) and count > 2:
			var k := step % (count * 2 - 2)  # 0 1 2 1 0 1 2 1
			next = k if k < count else count * 2 - 2 - k
		else:
			next = step % count
	elif step >= count:
		playing = false
		animation_finished.emit(anim)
	if next != frame:
		frame = next
		queue_redraw()


func _draw() -> void:
	if preset == null:
		return
	var order: Array[Array] = []  # [z, слой]
	for layer in UnitPreset.BODY_LAYERS:
		if _is_shown(layer):
			order.append([int(preset.z_order[layer]), layer])
	for item in UnitPreset.ITEM_LAYERS:
		if _is_shown(item):
			var front: bool = preset.socket(item, anim, dir, frame)["front"]
			order.append([preset.z_of(item, front), item])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for entry in order:
		_draw_layer(entry[1])


func _is_shown(layer: String) -> bool:
	if hidden_layers.get(layer, false) or layer_textures(layer).is_empty():
		return false
	if layer == "hair" and preset.helmet_hides_hair:
		return hidden_layers.get("helmet", false) or layer_textures("helmet").is_empty()
	return true


func _draw_layer(layer: String) -> void:
	var info: Dictionary = preset.layers[layer]
	var is_item := layer in UnitPreset.ITEM_LAYERS
	var tint := Color(1, 1, 1, item_alpha if is_item else 1.0)
	if not is_item or info["as_body"]:
		var region := preset.body_region(anim, dir, frame)
		if region.has_area():
			for tex: Texture2D in layer_textures(layer):
				draw_texture_rect_region(tex, Rect2(-preset.anchor, preset.frame_size), region, tint)
		return
	var tex: Texture2D = layer_textures(layer)[0]
	var size := (tex.get_size() / Vector2(info["hframes"], info["vframes"])).floor()
	var n := UnitPreset.DIRS.find(dir) % (int(info["hframes"]) * int(info["vframes"]))
	@warning_ignore("integer_division")
	var cell := Vector2(n % int(info["hframes"]), n / int(info["hframes"]))
	var s := preset.socket(layer, anim, dir, frame)
	draw_set_transform(Vector2(s["x"], s["y"]) - preset.anchor, deg_to_rad(s["rot"]), Vector2.ONE * float(info["scale"]))
	draw_texture_rect_region(tex, Rect2(-Vector2(info["pivot"][0], info["pivot"][1]), size), Rect2(cell * size, size), tint)
	draw_set_transform(Vector2.ZERO)
