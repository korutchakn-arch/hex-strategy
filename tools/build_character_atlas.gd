extends SceneTree
## Вырезает из больших листов PVGames (Sprite_1.png, 3840 x 4000) только кадры
## для боя и кладёт рядом маленький атлас battle_atlas.png (см. CharacterSheet).
##
## Запуск из папки проекта:
##   godot --headless -s res://tools/build_character_atlas.gd -- "res://assets/Characters Vol 1/Male_Footman"
## Можно указать папку персонажа (обработаются все части внутри) или одну часть.
## Без аргументов обрабатывается Male_Footman.

const DEFAULT_DIR := "res://assets/Characters Vol 1/Male_Footman"


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		args = PackedStringArray([DEFAULT_DIR])
	var count := 0
	for arg in args:
		for part in _part_dirs(arg):
			if _build_part(part):
				count += 1
	print("Готово, атласов: %d" % count)
	quit()


func _part_dirs(path: String) -> PackedStringArray:
	if FileAccess.file_exists(path.path_join("Sprite_1.png")):
		return PackedStringArray([path])
	var result := PackedStringArray()
	for sub in DirAccess.get_directories_at(path):
		if FileAccess.file_exists(path.path_join(sub).path_join("Sprite_1.png")):
			result.append(path.path_join(sub))
	return result


func _build_part(part: String) -> bool:
	var sheet := Image.load_from_file(ProjectSettings.globalize_path(part.path_join("Sprite_1.png")))
	if sheet == null:
		push_error("Не удалось прочитать %s" % part)
		return false
	sheet.convert(Image.FORMAT_RGBA8)
	var size := CharacterSheet.FRAME
	var atlas := Image.create_empty(CharacterSheet.atlas_columns() * size, 8 * size, false, Image.FORMAT_RGBA8)
	for anim: String in CharacterSheet.ANIM_ORDER:
		for dir in 8:
			for k in CharacterSheet.frame_count(anim):
				var f := CharacterSheet.sheet_frame(anim, dir, k)
				var src := Rect2i((f % CharacterSheet.SHEET_COLUMNS) * size, (f / CharacterSheet.SHEET_COLUMNS) * size, size, size)
				var dst := CharacterSheet.region(anim, dir, k).position
				atlas.blit_rect(sheet, src, Vector2i(dst))
	var out := part.path_join(CharacterSheet.ATLAS_FILE)
	atlas.save_png(ProjectSettings.globalize_path(out))
	print(out)
	return true
