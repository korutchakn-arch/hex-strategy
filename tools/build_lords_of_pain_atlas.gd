extends SceneTree
## Собирает из пака Lords Of Pain (Pupkin Assets) атлас скелета battle_atlas.png
## в раскладке CharacterSheet: 8 направлений по 26 кадров 160 x 160.
## Тогда скелет показывается тем же кодом, что и бойцы PVGames.
##
## Распакуйте архив в "assets/Lords Of Pain/" и запустите из папки проекта:
##   godot --headless -s res://tools/build_lords_of_pain_atlas.gd
## Необязательные параметры после "--": папка скелета и яркость, например
##   ... -- "res://assets/Lords Of Pain/enemy/skeleton" 1.0
##
## В демо у скелета есть только ходьба и смерть. Стойка, удар и ранение
## составлены из кадров ходьбы (см. FRAMES); в полной версии пака есть
## skeleton_default_idle и skeleton_default_attack, их нужно вписать туда же.

const DEFAULT_DIR := "res://assets/Lords Of Pain/enemy/skeleton"
## Направления пака в порядке CharacterSheet.Dir.
const DIRS := ["S", "W", "E", "N", "SW", "NW", "SE", "NE"]
const WALK := "skeleton_default_walk"
const DEATH := "skeleton_special_death"
## Анимация боя -> папка анимации пака и номера кадров в ней.
const FRAMES := {
	"idle": [WALK, [2, 2, 2]],
	"walk": [WALK, [0, 1, 2, 3, 4, 5, 6, 7]],
	"attack": [WALK, [2, 3, 4, 4, 3, 2]],
	"hurt": [WALK, [2, 1, 2]],
	"death": [DEATH, [0, 1, 2, 3, 5, 7]],
}
## Скелет в кадре пака ростом около 36 пикселей, мечник PVGames — около 84.
const UPSCALE := 2.3
## Точка между ступнями в кадре пака 256 x 256.
const FEET := Vector2(128, 129)
## Спрайты пака очень тёмные: на лесной арене без осветления их почти не видно.
const BRIGHTNESS := 2.2
## В кадрах пака есть почти прозрачный шум по всему фону. Всё слабее — убираем.
const NOISE_ALPHA := 10.0 / 255.0
## Ширина плавного затухания у правого края клетки, в пикселях.
const EDGE_FADE := 28


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var dir := args[0] if args.size() > 0 else DEFAULT_DIR
	var brightness := float(args[1]) if args.size() > 1 else BRIGHTNESS
	quit(0 if _build(dir, brightness) else 1)


func _build(dir: String, brightness: float) -> bool:
	var size := CharacterSheet.FRAME
	var atlas := Image.create_empty(CharacterSheet.atlas_columns() * size, DIRS.size() * size, false, Image.FORMAT_RGBA8)
	for anim: String in CharacterSheet.ANIM_ORDER:
		var frames: Array = FRAMES[anim][1]
		assert(frames.size() == CharacterSheet.frame_count(anim))
		for d in DIRS.size():
			for k in frames.size():
				var frame := _load_frame(dir, FRAMES[anim][0], DIRS[d], frames[k])
				if frame == null:
					return false
				var cell := _to_cell(frame, brightness)
				atlas.blit_rect(cell, Rect2i(0, 0, size, size), Vector2i(CharacterSheet.region(anim, d, k).position))
	var out := dir.path_join(CharacterSheet.ATLAS_FILE)
	var err := atlas.save_png(ProjectSettings.globalize_path(out))
	if err != OK:
		push_error("Не удалось записать %s (код %d)" % [out, err])
		return false
	print("Готово: ", out)
	return true


## Файлы пака: <анимация>/<сторона>/<анимация>_<сторона>_<угол>_<кадр>.png
func _load_frame(dir: String, anim: String, side: String, k: int) -> Image:
	var folder := dir.path_join(anim).path_join(side)
	for file in DirAccess.get_files_at(folder):
		if file.ends_with("_%d.png" % k):
			var img := Image.load_from_file(ProjectSettings.globalize_path(folder.path_join(file)))
			if img != null:
				img.convert(Image.FORMAT_RGBA8)
			return img
	push_error("Нет кадра %d в %s" % [k, folder])
	return null


## Кадр пака -> клетка атласа: ступни в CharacterSheet.ANCHOR, рост как у мечника.
func _to_cell(frame: Image, brightness: float) -> Image:
	for y in frame.get_height():
		for x in frame.get_width():
			var c := frame.get_pixel(x, y)
			if c.a < NOISE_ALPHA:
				frame.set_pixel(x, y, Color(0, 0, 0, 0))
			else:
				frame.set_pixel(x, y, Color(minf(c.r * brightness, 1.0), minf(c.g * brightness, 1.0), minf(c.b * brightness, 1.0), c.a))
	# Цвет прозрачных соседей берём с края фигуры, иначе при увеличении будет тёмная кайма.
	frame.fix_alpha_edges()
	frame.resize(roundi(frame.get_width() * UPSCALE), roundi(frame.get_height() * UPSCALE), Image.INTERPOLATE_CUBIC)
	var corner := Vector2i((FEET * UPSCALE - CharacterSheet.ANCHOR).round())
	var cell := frame.get_region(Rect2i(corner, Vector2i.ONE * CharacterSheet.FRAME))
	_fade_right_edge(cell)
	return cell


## Длинная тень не помещается в клетку атласа: гасим её к краю, чтобы не было среза.
func _fade_right_edge(cell: Image) -> void:
	var width := cell.get_width()
	for x in range(width - EDGE_FADE, width):
		var k := float(width - 1 - x) / EDGE_FADE
		for y in cell.get_height():
			var c := cell.get_pixel(x, y)
			cell.set_pixel(x, y, Color(c.r, c.g, c.b, c.a * k))
