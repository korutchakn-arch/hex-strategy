# Временный контент (ИИ и генерация кодом)

Здесь перечислено всё, что сделано не художником и не взято из купленных паков:
картинки и звук, которые нарисовал или синтезировал скрипт, написанный ИИ, и то,
что рисуется прямо в коде. Перед релизом всё из списка нужно заменить настоящими
ассетами. Купленные паки PVGames (`assets/Characters Vol 1/`,
`assets/Nature Pack Vol 1/`) сюда не входят: это лицензированный контент.

Если добавляете новый временный ассет, допишите его сюда.

## Файлы ассетов

| Что | Где лежит | Чем сделано | Где используется | Как заменить |
|---|---|---|---|---|
| Музыка главного меню | `assets/music/main_menu_theme.ogg` | `tools/make_menu_music.py` (синтез) | `scenes/main_menu/main_menu.gd` | Положить трек с тем же именем или поменять путь в `main_menu.gd` |
| Значки объектов карты мира (замок, город, шахты, лесопилка, башня, лагерь, руины, кладбище, алтарь) | `assets/dark_fantasy/icon_*.png` | `tools/make_dark_fantasy_art.py` | `data/map_objects/*.tres` | Поменять текстуру в `.tres` объекта |
| Прототипы бойцов охраны: упырь, костяной страж, культист, склепный рыцарь | `assets/prototype/ghoul/`, `bone_guard/`, `cultist/`, `crypt_knight/` (`battle_atlas.png`) | `tools/make_prototype_units.py` | `data/units/guard_ghoul.tres`, `guard_bone_guard.tres`, `guard_cultist.tres`, `guard_crypt_knight.tres`: бой и карта мира | В `.tres` бойца указать в `sprite_body` папки частей настоящего персонажа и снять `placeholder_art` (подробно в README, «Прототипы охраны: как заменить») |
| Прототип каравана (повозка с лошадью) | `assets/prototype/caravan/caravan.png` | `tools/make_prototype_units.py` | `scenes/world_map/caravan_view.gd` (`SHEET`) | Положить лист с тем же именем и раскладкой: 4 кадра x 8 направлений, кадр 160 x 160 |
| Запасная фишка отряда на карте мира (всадник). С паком персонажей отряд показан мечником PVGames | `assets/dark_fantasy/squad.png` | `tools/make_dark_fantasy_art.py` | `scenes/world_map/squad_view.gd` (`FALLBACK_TEX`) | С паком не показывается |
| Тростник, надгробия и кости на карте мира | `assets/dark_fantasy/reeds_*.png`, `tombstone_*.png`, `bones.png` | `tools/make_dark_fantasy_art.py` | `scenes/world_map/things_view.gd` (имена с `df:` в `DECOR`) | Заменить имена `df:...` в `DECOR` на картинки пака |
| Запасной декор карты мира (ели, деревья, камни, горы, скалы, трава): включается, только если нет Nature Pack | остальные `assets/dark_fantasy/*.png` | `tools/make_dark_fantasy_art.py` | `scenes/world_map/things_view.gd` | С паком не показывается; можно удалить вместе с запасной веткой кода |

Значок проекта `icon.svg` тоже временный.

## Правки купленных ассетов

Это не сгенерированные картинки, а попиксельная правка нарисованного людьми
пака скриптом (без генеративных моделей). Перед релизом стоит показать
художнику: возможно, он захочет нарисовать дневную версию и огни вручную.

| Что | Где лежит | Чем сделано | Где используется | Как заменить |
|---|---|---|---|---|
| Дневной замок (огни в окнах и факелы погашены) и слой огней для ночи | `assets/Castle/Castle_Human_day.png`, `assets/Castle/Castle_Human_lights.png` (не в репозитории, как и исходник) | `tools/make_castle_day.py` из `Castle_Human.png` | `data/map_objects/main_castle.tres` (`map_art_path`, `map_art_lights_path`) | Положить нарисованные художником файлы с теми же именами |

## Тексты

| Что | Где лежит | Чем сделано | Где используется | Как заменить |
|---|---|---|---|---|
| Список имён бойцов-людей (кроме Ганса, Отто и Бертольда: их придумал автор) | `data/names/human_names.gd` | Написан ИИ | `rules/squad_setup.gd` | Вписать свои имена в `HumanNames.ALL` |
| Названия и описания приёмов, характеристик и снаряжения | `fighting_system/data/texts.tres` (все в одном файле), фразы журнала в `fighting_system/trial/trial.gd` | Написаны ИИ | Проба боевой системы | Открыть `texts.tres` в редакторе и вписать свои |

## Рисуется кодом (без файлов)

| Что | Где код | Как заменить |
|---|---|---|
| Скелеты в бою (тело, голова, руки) | `scenes/battle/pawn_looks.gd` (`draw_body`, `draw_head`, `draw_main_arm`) | Задать `sprite_body` в `data/units/test_skeleton.tres`, как у мечника |
| Предметы без спрайта: треснувший щит, ржавый топор, ржавая шапель, рваная накидка | `scenes/battle/pawn_looks.gd` (`draw_item`), данные в `data/items/cracked_shield.tres`, `rusty_axe.tres`, `rusty_kettle_hat.tres`, `tattered_tabard.tres` | Заполнить `sprite_front` / `sprite_back` в `.tres` |
| Проба боевой системы: поле, стрелки взгляда, стрела. Бойцы собраны из пака PVGames, а нарисованные кодом фигурки (сапоги, рубаха, рапира, молот, копьё, алебарда, лук) видны, только если пака нет | `fighting_system/trial/trial_board.gd`, части пака в `fighting_system/data/gear/*.tres` (поля `sprite_front`, `sprite_back`) | Экран тестовый: до релиза убрать вместе с кнопкой в меню |
| Подставка под бойцом | `scenes/battle/pawn_looks.gd` (`draw_stand`) | Спрайт или оставить как элемент интерфейса |
| Валежник и трухлявый пень на арене | `scenes/battle/terrain_object_view.gd` (`_draw_branches`, `_draw_stump`), данные в `data/terrain_objects/fallen_branches.tres`, `rotten_stump.tres` | Заполнить `sprites` в `.tres` |
| Запасная отрисовка деревьев, валунов, камней, травы и поганок, если у объекта нет спрайтов | `scenes/battle/terrain_object_view.gd` (`_draw_tree`, `_draw_boulder` и др.) | Сейчас все эти объекты уже со спрайтами из пака, код срабатывает только как запасной |
| Флаг владельца у захваченного объекта | `scenes/world_map/object_marker.gd` (`_draw_flag`) | Спрайт флага |
| Значки ресурсов (цветные ромбы) | `scenes/world_map/resource_bar.gd` (`Gem`) | Картинки ресурсов |
| Кочки травы на клетках арены | `scenes/battle/board_view.gd` (`_draw_tufts`) | Декали из пака |
| Смена суток на карте мира: цвет света по часам, тёплый свет вокруг отряда и замка ночью | `scenes/world_map/day_cycle.gd`, `night.gdshader`, `night_view.gd` | Это эффект освещения, а не ассет: заменять не обязательно, можно подстроить цвета в `DayCycle.KEYS` |
| Земля карты мира (цвета биомов, шум) | `scenes/world_map/ground.gdshader`, `ground_view.gd` | Включить `use_textures` и подставить текстуры биомов |

Скрипты `tools/make_dark_fantasy_art.py`, `tools/make_prototype_units.py` и `tools/make_menu_music.py` после
замены ассетов можно удалить.
