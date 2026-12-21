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
## В каких биомах может стоять (id биомов). Пусто = на любой суше.
@export var allowed_biomes: PackedStringArray = []
## Подсказка в интерфейсе.
@export_multiline var description: String = ""
