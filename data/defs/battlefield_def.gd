class_name BattlefieldDef
extends Resource
## Слой 1, определения. Как выглядит поле боя на определённом ландшафте мировой
## карты: какие объекты и как часто на нём встречаются, какого цвета земля.
## Новый ландшафт = новый .tres в data/battlefields/ + строка в BattlefieldDefs.

@export var id: String = ""
@export var display_name: String = ""

@export_group("Непроходимые объекты")
## Деревья, валуны: растут рощицами вокруг случайных центров.
@export var blockers: Array[TerrainObjectDef] = []
## Вес каждого объекта из blockers (чем больше, тем чаще).
@export var blocker_weights: PackedFloat32Array = []
## Сколько рощиц на поле 32 x 32 (масштабируется по площади поля).
@export var grove_count: int = 9
## Радиус рощицы в клетках.
@export var grove_radius: int = 3
## Вероятность объекта в клетке внутри рощицы (в центре; к краю падает).
@export_range(0.0, 1.0) var grove_density: float = 0.55
## Вероятность одиночного дерева/камня вне рощиц.
@export_range(0.0, 1.0) var scatter_density: float = 0.03

@export_group("Проходимые объекты")
## Ветки, мелкие камни, бурьян: просто лежат на клетках.
@export var clutter: Array[TerrainObjectDef] = []
@export var clutter_weights: PackedFloat32Array = []
## Доля свободных клеток с мелочью.
@export_range(0.0, 1.0) var clutter_density: float = 0.14

@export_group("Земля")
## Текстуры земли (плитки из пака): генератор раскладывает их пятнами,
## от первой к последней по шуму, поэтому соседние в списке лучше делать похожими.
## Если список пуст, земля красится цветами ground_colors.
@export var ground_textures: Array[Texture2D] = []
## Множитель цвета текстур (затемнение под мрачный стиль).
@export var ground_tint: Color = Color(0.6, 0.6, 0.55)
## Насыщенность текстур: 1 — как в паке, 0 — серая.
@export_range(0.0, 1.0) var ground_saturation: float = 0.5
## Сколько пикселей поля занимает одна плитка текстуры.
@export var ground_tile_size: float = 240.0
## Палитра травы без текстур: генератор раскладывает оттенки пятнами.
@export var ground_colors: PackedColorArray = []
## Цвет боков клеток (почва).
@export var earth_color: Color = Color(0.2, 0.16, 0.12)
## Цвет фона за полем.
@export var backdrop_color: Color = Color(0.07, 0.08, 0.07)
