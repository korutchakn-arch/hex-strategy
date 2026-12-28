class_name ResourceDef
extends Resource
## Слой 1, определения. Вид ресурса: золото, дерево, железо, эссенция.
## Новый ресурс = новый .tres в data/resources/ + строка в resource_defs.gd.

@export var id: String = ""
@export var display_name: String = ""
## Для подписей «+10 дерева».
@export var genitive: String = ""
## Цвет значка и цифр в интерфейсе.
@export var color: Color = Color.WHITE
## true: ресурс везёт в замок караван, и на склад он попадает по прибытии.
## false: зачисляется сразу в начале суток (золото).
@export var by_caravan: bool = true
