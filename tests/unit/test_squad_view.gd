extends GutTest
## Анимации отряда на карте мира (scenes/world_map/squad_view.gd).

const SquadView := preload("res://scenes/world_map/squad_view.gd")

var squad: Squad
var view: SquadView


func before_each() -> void:
	squad = WorldMapGenerator.generate(42).squads[0]
	view = SquadView.new()
	view.squad = squad
	add_child_autofree(view)
	view.set_process(false)


func _step(delta: float, move: float) -> void:
	squad.position += Vector2(move, 0)
	view._process(delta)


func test_stands_then_walks_then_stands() -> void:
	_step(0.02, 0.0)
	assert_eq(view._anim, "idle")
	_step(0.02, 2.0)
	assert_eq(view._anim, "walk")
	for i in 10:
		_step(0.02, 0.0)
	assert_eq(view._anim, "idle")


func test_does_not_walk_in_place_when_day_ends_on_the_road() -> void:
	squad.waypoints = PackedVector2Array([squad.position + Vector2(100, 0)])
	for i in 10:
		_step(0.02, 0.0)
	assert_true(squad.is_moving())
	assert_eq(view._anim, "idle")


func test_steps_follow_distance_not_time() -> void:
	_step(0.02, 0.0)
	_step(0.02, 20.0)
	var fast := view.current_frame()
	view._walk_frames = 0.0
	for i in 20:
		_step(0.02, 1.0)
	assert_eq(view.current_frame(), fast)
	assert_gt(fast, 0)


func test_idle_goes_back_and_forth() -> void:
	var frames := []
	for i in 5:
		frames.append(CharacterSheet.idle_frame((i + 0.5) / 3.0))
	assert_eq(frames, [0, 1, 2, 1, 0])
