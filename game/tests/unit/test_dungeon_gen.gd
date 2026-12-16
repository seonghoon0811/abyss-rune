extends TestCase
## 던전 생성기(DungeonGen): 같은 시드 = 같은 지도, 시드 여러 개 점검(지도 기준서 3-2·3-5).
## 시드 1000개 전체 점검은 tests/dungeon_check.gd(시간이 길어 단위 시험에서는 12개만).


func _recipe() -> Dictionary:
	var f := FileAccess.open("res://data/maps/dungeon_01.json", FileAccess.READ)
	return JSON.parse_string(f.get_as_text())


func test_same_seed_same_map() -> void:
	var raw := _recipe()
	var a := JSON.stringify(DungeonGen.generate(raw, 77))
	var b := JSON.stringify(DungeonGen.generate(raw, 77))
	eq(a, b, "같은 시드 77 → 글자 하나까지 같은 지도")
	var c := JSON.stringify(DungeonGen.generate(raw, 78))
	check(a != c, "다른 시드 → 다른 지도")


func test_seeds_pass_audit() -> void:
	var data := default_data()
	var bad := 0
	var notes := PackedStringArray()
	# g1.3.61: 지하 셋 + 작은 심연 둘 — 조리법마다 시드 12개
	for id: String in ["dungeon_01", "dungeon_02", "dungeon_03", "rift_01", "rift_02"]:
		for s in 12:
			var r := DungeonAudit.audit(data, id, 1000 + s * 7919)
			if not bool(r.get("ok", false)):
				bad += 1
				notes.append("%s 시드 %d: %s" % [id, 1000 + s * 7919, ", ".join(r.get("problems", PackedStringArray()))])
	eq(bad, 0, "지하 다섯 × 시드 12개 모두 점검 통과 " + "; ".join(notes))


## g1.3.74 지하 기록 조각: 지하 다섯 × 시드 8개 모두 기록 둘이 걷는 곳·등불과 떨어진 자리에 있고, 다가가면 한 번 읽힌다.
func test_records_placed_and_read_once() -> void:
	var data := default_data()
	var missing := PackedStringArray()
	for id: String in ["dungeon_01", "dungeon_02", "dungeon_03", "rift_01", "rift_02"]:
		var f := FileAccess.open("res://data/maps/%s.json" % id, FileAccess.READ)
		var raw: Dictionary = JSON.parse_string(f.get_as_text())
		for s in 8:
			var m := MapDef.parse(DungeonGen.generate(raw, 2000 + s * 613))
			var nav := NavGrid.for_map(m, data.num("world.nav_cell"), data.num("world.clearance"))
			var recs := m.markers_of("record")
			if recs.size() != 2:
				missing.append("%s 시드 %d: 기록 %d개" % [id, 2000 + s * 613, recs.size()])
				continue
			for mk in recs:
				var p := MapDef.marker_pos(mk)
				if nav.nearest_walkable(p, 2.0) == Vector2.INF:
					missing.append("%s 시드 %d: %s 걷는 곳 밖" % [id, 2000 + s * 613, mk["id"]])
				for lp in m.markers_of("lamp"):
					if p.distance_to(MapDef.marker_pos(lp)) < 6.0:
						missing.append("%s 시드 %d: %s 등불과 가까움" % [id, 2000 + s * 613, mk["id"]])
	eq(missing.size(), 0, "기록 둘 · 걷는 곳 · 등불과 6m+ " + "; ".join(missing))
	# 읽기: 기록 곁에 서면 record_read 한 번, 다시 서도 또 뜨지 않음
	var w := World.new(data, 5, "dungeon_02")
	var mk0: Dictionary = w.map.markers_of("record")[0]
	w.player.place(w.nav.nearest_walkable(MapDef.marker_pos(mk0), 2.0))
	var idle := PlayerCmd.new()
	var n := 0
	for i in 20:
		w.step(idle)
		for e in w.events.drain():
			if e["kind"] == &"record_read":
				n += 1
				check(str(e["title"]) != "" and str(e["text"]) != "", "제목·글이 있다")
	eq(n, 1, "한 번만 읽힘")
