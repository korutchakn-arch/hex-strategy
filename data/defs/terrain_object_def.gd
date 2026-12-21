class_name TerrainObjectDef
extends Resource
## Слой 1, определения. Объект на поле боя: дерево, камень, ветки, бурьян.
## Только данные. Как объект выглядит, решает отображение по полю look,
## а куда его ставить — генератор арены (rules/arena_generator.gd).

@export var id: String = ""
@export var display_name: String = ""
## true — клетку нельзя занять и через неё нельзя пройти (деревья, валуны).
## false — объект просто лежит на клетке, на неё можно встать (ветки, трава).
@export var blocks_movement: bool = false
## true — сквозь объект не видно (туман войны): деревья, валуны.
@export var blocks_sight: bool = false
## Каким рисунком показывать объект (см. scenes/battle/terrain_object_view.gd).
@export var look: String = ""
@export_multiline var description: String = ""

@export_group("Спрайты")
## Картинки объекта (варианты). Если пусто — рисуется процедурно по look.
## Вариант для клетки выбирается по её координатам, поэтому лес не «мигает».
@export var sprites: Array[Texture2D] = []
## Масштаб картинки на поле (подогнать под размер гекса).
@export var sprite_scale: float = 1.0
## Если больше 0 — все варианты приводятся к этой высоте (в пикселях поля),
## а sprite_scale не используется. Удобно, когда картинки разного размера.
@export var sprite_height: float = 0.0
## Какая точка картинки стоит в центре клетки, в долях размера:
## (0.5, 1.0) — середина нижнего края (основание ствола).
@export var sprite_anchor: Vector2 = Vector2(0.5, 1.0)
## Тонировка картинки: так яркий арт приглушается под мрачный стиль.
@export var sprite_tint: Color = Color(0.78, 0.8, 0.74)
## Насыщенность цвета: 1 — как нарисовано, 0 — серый. Меньше 1 = мрачнее.
@export_range(0.0, 1.0) var sprite_saturation: float = 0.6
## Сжатие картинки по вертикали: 1 — как есть. Для плоских пятен на земле
## (грязь, лужи), нарисованных видом сверху, ставим наклон поля, около 0.58.
@export_range(0.1, 1.0) var sprite_squash: float = 1.0
