extends GutTest
## Пресет куклы бойца: раскладка кадров, точки хвата, JSON.

func _preset() -> UnitPreset:
	var p := UnitPreset.new()
	for anim: String in CharacterSheet.ANIMS:
		var info: Dictionary = CharacterSheet.ANIMS[anim]
		p.animations["hit" if anim == "hurt" else anim] = {
			"blocks": info["blocks"], "stride": 0, "fps": info["fps"], "loop": info["loop"]}
	p.fill_sockets()
	return p


func test_frames_match_character_sheet() -> void:
	var p := _preset()
	for anim: String in CharacterSheet.ANIMS:
		for dir: String in CharacterSheet.Dir:
			for k in CharacterSheet.frame_count(anim):
				assert_eq(p.sheet_frame("hit" if anim == "hurt" else anim, dir, k),
					CharacterSheet.sheet_frame(anim, CharacterSheet.Dir[dir], k))


func test_empty_frames_take_nearest_point() -> void:
	var p := _preset()
	p.sockets["weapon"]["walk"]["S"][2].merge({"x": 50, "y": 60, "set": true}, true)
	p.fill_sockets()
	assert_eq(p.socket("weapon", "walk", "S", 7)["x"], 50)
	assert_false(p.socket("weapon", "walk", "S", 7)["set"])
	assert_ne(p.socket("weapon", "walk", "N", 7)["x"], 50, "другое направление не меняется")


func test_items_go_behind_when_facing_away() -> void:
	var p := _preset()
	for dir: String in ["N", "NW", "NE"]:
		for item in UnitPreset.ITEM_LAYERS:
			assert_lt(p.z_of(item, p.socket(item, "idle", dir, 0)["front"]), int(p.z_order["body"]))


func test_json_round_trip() -> void:
	var p := _preset()
	p.sockets["shield"]["attack"]["NW"][1].merge({"x": 71, "y": 88, "rot": -15, "front": true, "set": true}, true)
	var data: Dictionary = JSON.parse_string(JSON.stringify(p.to_dict()))
	var back := UnitPreset.from_dict(data)
	assert_eq(back.socket("shield", "attack", "NW", 1), p.socket("shield", "attack", "NW", 1))
	assert_eq(back.dir_order, p.dir_order)
	assert_eq(back.frame_count("attack"), 6)
