extends TestCase
## 장으로 나뉜 큰 들판(FieldWalk): 다른 장에 있는 할 일 쪽으로 이끄나 · 한 장짜리 옛 들판의 저장을 이어 할 수 있나.


func test_toward_other_sheets() -> void:
	var goal := Vector2(1262, -350)
	var a := FieldWalk.toward("ash_01", Vector2(10, -12), "ash_05", goal)
	check(a != Vector2.INF, "야영지에서 다섯째 장으로 가는 길 끝")
	var ends := (GameData.field()["ash_01"]["walks"] as Array).map(func(k: Dictionary) -> Vector2: return Vector2(float(k["at"][0]), float(k["at"][1])))
	check(ends.has(a) and a.x > 600.0, "동쪽 이음매로 나간다 %s" % a)
	check(FieldWalk.toward("ash_05", Vector2(1300, -400), "ash_05", goal) == goal, "같은 장이면 그 자리")
	check(FieldWalk.toward("under_01", Vector2.ZERO, "ash_05", goal) == Vector2.INF, "걸어서 이어지지 않으면 없음")
	for s: String in GameData.field():
		if s.begins_with("glim_") or s.begins_with("cog_"):   # 땅속의 두 대공동은 걸어서 이어지지 않는다 → 제 첫 장까지
			var first := s.left(s.find("_")) + "_01"
			var at: Array = GameData.field()[first]["spawn"]
			check(s == first or FieldWalk.toward(s, Vector2(float(GameData.field()[s]["spawn"][0]), float(GameData.field()[s]["spawn"][1])), first, Vector2(float(at[0]), float(at[1]))) != Vector2.INF, "%s에서 %s로 가는 길" % [s, first])
			continue
		check(s == "ash_01" or FieldWalk.toward(s, Vector2(float(GameData.field()[s]["spawn"][0]), float(GameData.field()[s]["spawn"][1])), "ash_01", Vector2(-9.6, -9.8)) != Vector2.INF, "%s에서 야영지로 가는 길" % s)


func test_every_index_matches_maps() -> void:
	for s: String in GameData.field():
		var m := default_data().map(s)
		var f: Dictionary = GameData.field()[s]
		eq(int(f["lamps"]), m.markers_of("lamp").size(), "%s 등불 수" % s)
		eq((f["walks"] as Array).size(), m.markers_of("walk").size(), "%s 이음매 수" % s)
		check(m.bounds.grow(1.0).encloses(Rect2(float(f["bounds"][0]), float(f["bounds"][1]), float(f["bounds"][2]) - float(f["bounds"][0]), float(f["bounds"][3]) - float(f["bounds"][1])).grow(-40.0)), "%s 크기 %s %s" % [s, m.bounds, f["bounds"]])


func test_old_field_save_continues() -> void:
	var w := World.new(default_data(), 1, "ash_01")
	w.load_state({"map": "field_01", "pos": [150.0, -60.0], "visited": ["field_01", "under_01"], "lit": ["field_01/lamp_post", "field_01/lamp_rise", "field_01/lamp_abbey"],
		"freed": ["field_01/z8"], "records": ["dungeon_01/r1"], "flags": ["q_m01"], "places": {"marks": ["field_01/f_hid3", "field_01/f_hid1"], "home": "late_village", "outing": 3}})
	eq(w.map.id, "ash_01", "새 들판의 야영지에서 이어 함")
	check(w.player.pos.distance_to(w.map.spawn) < 4.0, "야영지 안 %s" % w.player.pos)
	check(w.is_lamp_lit("lamp_post") and w.lit_lamps.has("ash_06/lamp_abbey") and w.lit_lamps.size() == 3, "켠 등불은 새 자리에서도 켜져 있고 수가 줄지 않음 %s" % str(w.lit_lamps.keys()))
	check(w.freed.has("ash_07/s_stock") and w.happened("z8"), "되찾은 목책은 되찾은 채")
	check(w.places.marks.has("ash_07/f_hid3") and w.places.marks.size() == 1, "소문 자리 %s" % str(w.places.marks.keys()))
	check(w.places.home_point()["map"] == "ash_02", "귀환지로 고른 늦불 마을은 둘째 장")
	check(w.visited.has("ash_01") and not w.visited.has("field_01"), "다녀온 곳")
