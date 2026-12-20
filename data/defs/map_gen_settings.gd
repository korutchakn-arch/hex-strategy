class_name MapGenSettings
extends Resource
## Слой 1, определения. Параметры генератора карты мира.
## Можно сделать несколько .tres (маленькая/большая карта) для лобби.

## Размер карты в условных пикселях.
@export var map_size: Vector2 = Vector2(2400, 1600)
## Минимальное расстояние между центрами регионов (Poisson disc).
## Меньше значение = больше и мельче регионы.
@export var region_spacing: float = 64.0
## Доля воды среди регионов (0..1).
@export_range(0.0, 0.9) var water_ratio: float = 0.38
## Насколько сильно края карты уходят в море (0 = никак).
@export_range(0.0, 3.0) var edge_falloff: float = 1.2
## Масштаб шума: больше = мельче острова и пятна биомов.
@export var height_frequency: float = 0.0016
@export var moisture_frequency: float = 0.0022
@export var player_count: int = 2
## Радиус стартовой зоны игрока в шагах по регионам.
@export var start_zone_radius: int = 4
## Сколько объектов поставить в нейтральных зонах.
@export var neutral_object_count: int = 12
