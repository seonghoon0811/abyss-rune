extends TestCase
## 깊은 던전 넷(광산·공방·속삭이는 균열·결정 균열, 두 층씩). g1.3.402부터 시드로 짜지 않고 정해진 도면이다(tools/maps/deep_maps.py).
## 모든 방·표식에 닿는지, 층마다 기록이 있는지, 작은 심연의 어둠과 빛 결정을 본다.

const FLOORS := ["dungeon_02", "dungeon_02_f2", "dungeon_03", "dungeon_03_f2", "rift_01", "rift_01_f3", "rift_01_f4", "rift_01_f2", "rift_02", "rift_02_f3", "rift_02_f4", "rift_02_f2"]


func _map(id: String) -> MapDef:
	return MapDef.parse(JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/%s.json" % id)))


## 길 격자는 들어가는 자리에서 이어진 땅만 남긴다(NavGrid._keep_reachable) → 곁에 걷는 칸이 있으면 닿는 것이다.
func test_every_room_is_reachable() -> void:
	var data := default_data()
	for id: String in FLOORS:
		var m := _map(id)
		var nav := NavGrid.for_map(m, data.num("world.nav_cell"), data.num("world.clearance"))
		for mk in m.markers:
			check(nav.nearest_walkable(MapDef.marker_pos(mk), 3.0) != Vector2.INF, "%s: %s에 걸어서 닿는다" % [id, mk["id"]])
		for z: Dictionary in m.zones:
			for a: String in z["areas"]:
				check(nav.nearest_walkable(m.area(a).bbox.get_center(), 8.0) != Vector2.INF, "%s: %s에 걸어서 닿는다" % [id, z["name"]])


## 이야기 따라 놓이는 단단한 소품은 놓인 뒤에만 막는다(g1.3.704, 야영지 시작점 옆의 안 보이는 책상이 화살을 막았다).
func test_story_props_block_only_when_shown() -> void:
	var w := World.new(default_data(), 1, "ash_01")
	var n := 0
	for pr in w.map.tied:
		if str(pr["m"]) != "ab_desk":
			continue
		var at := MapDef.marker_pos(pr)
		n += 1
		check(w.nav.walkable(at), "책상이 놓이기 전에는 지나간다")
		w.set_flag("q_m18")
		check(w.shown(pr) and not w.nav.walkable(at), "놓이면 막는다")
		w.set_flag("later:q_m19")
		check(not w.shown(pr) and w.nav.walkable(at), "치우면 다시 지나간다")
	eq(n, 1, "야영지의 책상")


## 무리·상자 표식은 모든 지도에서 걷는 땅 곁에 있다. 벽 속이면 무리가 말없이 안 나온다(g1.3.700, 부탁의 균열 짐승이 그랬다).
func test_packs_stand_on_ground() -> void:
	var data := default_data()
	for f in DirAccess.get_files_at(GameData.MAP_DIR):
		var id := f.trim_suffix(".json")
		if id == f or not data.map(id).markers.any(func(mk: Dictionary) -> bool: return str(mk["type"]) == "reward"):
			continue
		var nav := NavGrid.for_map(data.map(id), data.num("world.nav_cell"), data.num("world.clearance"))
		for mk in data.map(id).markers_of("reward"):
			var p := MapDef.marker_pos(mk)
			check(Spawner._near_free(nav, p, 4.0) != Vector2.INF, "%s: %s가 벽 속에 있다" % [id, mk.get("id", "")])


## g1.3.74 지하 기록 조각: 층마다 기록이 걷는 곳·등불과 떨어진 자리에 있고, 다가가면 한 번 읽힌다.
func test_records_placed_and_read_once() -> void:
	var data := default_data()
	var missing := PackedStringArray()
	# g1.3.181 두 층: 기록은 층마다 1~2개(던전 하나에 둘 이상)
	for id: String in FLOORS:
		var m := _map(id)
		var nav := NavGrid.for_map(m, data.num("world.nav_cell"), data.num("world.clearance"))
		var recs := m.markers_of("record")
		if recs.is_empty() and id != "rift_01_f2":   # 그 층의 이야기는 만질 것 넷이 한다
			missing.append("%s: 기록이 없다" % id)
		for mk in recs:
			var p := MapDef.marker_pos(mk)
			if nav.nearest_walkable(p, 2.0) == Vector2.INF:
				missing.append("%s: %s 걷는 곳 밖" % [id, mk["id"]])
			for lp in m.markers_of("lamp"):
				if p.distance_to(MapDef.marker_pos(lp)) < 6.0:
					missing.append("%s: %s 등불과 가까움" % [id, mk["id"]])
	eq(missing.size(), 0, "기록 · 걷는 곳 · 등불과 6m+ " + "; ".join(missing))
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
		var rift := id.begins_with("rift")
		var m := _map(id)
		if m.dark != rift:
			bad.append("%s: dark %s" % [id, m.dark])
		var lights := m.markers_of("light")
		if rift and lights.size() < 3:
			bad.append("%s: 빛 결정 %d개" % [id, lights.size()])
		if not rift and not lights.is_empty():
			bad.append("%s: 지하에 빛 결정" % id)
		var nav := NavGrid.for_map(m, data.num("world.nav_cell"), data.num("world.clearance"))
		for mk in lights:
			if nav.nearest_walkable(MapDef.marker_pos(mk), 2.0) == Vector2.INF:
				bad.append("%s: %s 걷는 곳 밖" % [id, mk["id"]])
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
	for id: String in ["rift_01_f2", "rift_02_f2"]:
		var m := _map(id)
		var room := {}
		for lm: Dictionary in m.landmarks:
			if str(lm["id"]) == "boss_altar":
				room = m.zone_at(Vector2(float(lm["at"][0]), float(lm["at"][1])))
		var at: Array[Vector2] = []
		for mk in m.markers_of("light"):
			var p := MapDef.marker_pos(mk)
			if str(m.zone_at(p).get("id", "")) == str(room["id"]):
				for q in at:
					check(p.distance_to(q) >= 10.0, "%s: 빛끼리 %.1fm" % [id, p.distance_to(q)])
				at.append(p)
		check(at.size() >= 2, "%s 보스 방(%s) 빛 %d개" % [id, room["name"], at.size()])
