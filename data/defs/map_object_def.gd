class_name MapObjectDef
extends Resource
## Слой 1, определения. Тип объекта на карте мира (город, рудник, логово).
## Новый объект = новый .tres в data/map_objects/, без кода.

enum Category {
	KEY,        ## Ключевой: основной город, лесопилка, рудник игрока.
	CLEARABLE,  ## Зачищаемый: логово с охраной и патрулями.
	USABLE,     ## Используемый: башня, лагерь, университет.
	CITY_STATE, ## Город-государство своей фракции.
}

@export var id: String = ""
@export var display_name: String = ""
@export var category: Category = Category.USABLE
## Иконка на карте мира.
@export var icon: Texture2D
## Большая картинка постройки вместо иконки (путь строкой: файл может
## лежать в платном паке и отсутствовать в репозитории, тогда берётся icon).
@export_file("*.png") var map_art_path: String = ""
## Огни постройки отдельным слоем (окна, факелы): кладётся поверх
## map_art_path ночью и плавно гаснет к утру. Пусто = огней нет.
@export_file("*.png") var map_art_lights_path: String = ""
## Ширина картинки на экране в пикселях (при приближении ×1).
@export var map_art_width: float = 236.0
## На какой доле высоты картинки (сверху) находится точка на земле.
@export_range(0.0, 1.0) var map_art_anchor: float = 0.74
## В каких биомах может стоять (id биомов). Пусто = на любой суше.
@export var allowed_biomes: PackedStringArray = []
## Подсказка в интерфейсе.
@export_multiline var description: String = ""

@export_group("Захват и доход")
## Можно ли захватить объект (компонент Ownable).
@export var capturable: bool = false
## Нейтральная охрана (компонент Garrison): с ней бой при захвате.
## Пусто = охраны нет, объект берётся без боя.
@export var guards: Array[UnitDef] = []
## Доход владельца за сутки (компонент Income): id ресурса -> количество.
@export var income: Dictionary[String, int] = {}
@export_group("")
