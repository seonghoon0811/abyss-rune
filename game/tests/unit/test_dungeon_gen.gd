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
	# g1.3.181 두 층: 기록은 층마다 1~2개(던전 하나에 둘 이상)
	for id: String in ["dungeon_01", "dungeon_01_f2", "dungeon_02", "dungeon_02_f2", "dungeon_03", "dungeon_03_f2",
			"rift_01", "rift_01_f2", "rift_02", "rift_02_f2"]:
		var f := FileAccess.open("res://data/maps/%s.json" % id, FileAccess.READ)
		var raw: Dictionary = JSON.parse_string(f.get_as_text())
		var want := ((raw["generate"] as Dictionary).get("records", []) as Array).size()
		for s in 8:
			var m := MapDef.parse(DungeonGen.generate(raw, 2000 + s * 613))
			var nav := NavGrid.for_map(m, data.num("world.nav_cell"), data.num("world.clearance"))
			var recs := m.markers_of("record")
			if want < 1 or recs.size() != want:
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


## g1.3.76 작은 심연의 어둠: 작은 심연만 dark, 빛 결정이 방마다(쉼터·보스방 포함 3개 이상, 걷는 곳 곁),
## 빛 밖에 서 있으면 잠식이 차서 체력이 깎이되 바닥(floor_frac) 밑으로는 안 깎이고, 빛 결정 곁에 서면 다 빠진다.
func test_rift_dark_and_lights() -> void:
	var data := default_data()
	var bad := PackedStringArray()
	for id: String in ["dungeon_01", "dungeon_02", "dungeon_03", "rift_01", "rift_02"]:
		var f := FileAccess.open("res://data/maps/%s.json" % id, FileAccess.READ)
		var raw: Dictionary = JSON.parse_string(f.get_as_text())
		var rift := id.begins_with("rift")
		for s in 8:
			var m := MapDef.parse(DungeonGen.generate(raw, 2000 + s * 613))
			if m.dark != rift:
				bad.append("%s 시드 %d: dark %s" % [id, 2000 + s * 613, m.dark])
			var lights := m.markers_of("light")
			if rift and lights.size() < 3:
				bad.append("%s 시드 %d: 빛 결정 %d개" % [id, 2000 + s * 613, lights.size()])
			if not rift and not lights.is_empty():
				bad.append("%s: 지하에 빛 결정" % id)
			var nav := NavGrid.for_map(m, data.num("world.nav_cell"), data.num("world.clearance"))
			for mk in lights:
				if nav.nearest_walkable(MapDef.marker_pos(mk), 2.0) == Vector2.INF:
					bad.append("%s 시드 %d: %s 걷는 곳 밖" % [id, 2000 + s * 613, mk["id"]])
	eq(bad.size(), 0, "작은 심연만 어둠 · 빛 결정 3개+ · 걷는 곳 곁 " + "; ".join(bad))
	# 잠식: 빛 밖 자리를 찾아 서 있기
	var w := World.new(data, 5, "rift_01")
	w.auto_on = false
	var dark_at := Vector2.INF
	var b := w.map.bounds
	var y := b.position.y
	while y < b.end.y and dark_at == Vector2.INF:
		var x := b.position.x
		while x < b.end.x:
			var p := Vector2(x, y)
			if w.nav.walkable(p) and not w.in_light(p):
				var far := true
				for e: Enemy in w.enemies:
					if e.pos.distance_to(p) < 30.0:
						far = false
				if far:
					dark_at = p
					break
			x += 2.0
		y += 2.0
	check(dark_at != Vector2.INF, "빛도 적도 먼 어두운 자리가 있다")
	if dark_at == Vector2.INF:
		return
	w.player.place(dark_at)
	var idle := PlayerCmd.new()
	var full := 0
	var hurt := 0
	var steps := int((data.num("dark.fill_s") + data.num("dark.hurt_every") * 40.0) / w.dt)
	for i in steps:
		w.player.place(dark_at)
		w.step(idle)
		for e in w.events.drain():
			if e["kind"] == &"taint_full":
				full += 1
			elif e["kind"] == &"taint_hurt":
				hurt += 1
	eq(full, 1, "잠식 가득 소식 한 번")
	check(hurt >= 3, "가득 찬 뒤 몇 번 깎임: %d" % hurt)
	var floor_hp := w.player.hp_max * data.num("dark.floor_frac")
	check(w.player.hp >= floor_hp - 0.01 and w.player.hp < floor_hp + w.player.hp_max * data.num("dark.hurt_frac"),
		"잠식으로 바닥 체력 언저리까지 깎이되 그 밑으로는 안 깎임: %.1f" % w.player.hp)
	check(w.player.act != Player.Act.DOWN, "잠식만으로는 안 쓰러짐")
	# 빛 결정 곁: 다 빠짐
	var lp := w.nav.nearest_walkable(MapDef.marker_pos(w.map.markers_of("light")[0]), 2.0)
	w.player.place(lp)
	var clear := 0
	for i in int((data.num("dark.drain_s") + 1.0) / w.dt):
		w.step(idle)
		for e in w.events.drain():
			if e["kind"] == &"taint_clear":
				clear += 1
	check(w.taint <= 0.0, "빛 곁에서 잠식이 다 빠짐: %.2f" % w.taint)
	eq(clear, 1, "잠식 걷힘 소식 한 번")
	# 지하(묘소)는 잠식 없음
	var w2 := World.new(data, 5, "dungeon_01")
	for i in 60:
		w2.step(idle)
	eq(w2.taint, 0.0, "지하는 잠식 없음")

## 작은 심연의 보스 방에는 빛이 둘 넘게 있고 서로 떨어져 있다(g1.3.306) — 빛 사이를 옮겨 다니며 싸운다.
func test_rift_boss_room_lights() -> void:
	var bad := PackedStringArray()
	var three := 0
	for id: String in ["rift_01_f2", "rift_02_f2"]:
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/%s.json" % id))
		for s in 12:
			var gen := DungeonGen.generate(raw, 2000 + s * 613)
			var room := {}
			for r: Dictionary in gen["_gen"]["graph"]:
				if r["role"] == "boss":
					room = r
			var c := Vector2(float(room["at"][0]), float(room["at"][1]))
			var at: Array[Vector2] = []
			for mk in MapDef.parse(gen).markers_of("light"):
				var p := MapDef.marker_pos(mk)
				if p.distance_to(c) < float(room["r"]):
					for q in at:
						if p.distance_to(q) < 10.0:
							bad.append("%s 시드 %d: 빛이 %.1fm로 붙음" % [id, 2000 + s * 613, p.distance_to(q)])
					at.append(p)
			if at.size() < 2:
				bad.append("%s 시드 %d: 보스 방 빛 %d개" % [id, 2000 + s * 613, at.size()])
			three += 1 if at.size() >= 3 else 0
	print("  보스 방 빛 셋인 판 %d / 24" % three)
	eq(bad.size(), 0, "작은 심연 보스 방 빛 둘+ · 서로 10m+ " + "; ".join(bad))
