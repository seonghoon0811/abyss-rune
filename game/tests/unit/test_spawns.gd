extends TestCase
## 시작 자리(12-24, 이야기 봇이 숲에서 찾음): 어느 지도로 곧바로 옮겨져도(불러오기·귀환·이야기) 설 수 있는 땅이어야 한다.
## 걸어 들어갈 땐 이웃 지도와 이어진 자리로 가서 드러나지 않았다.


func test_every_spawn_stands_on_open_ground() -> void:
	var d := default_data()
	for f in DirAccess.get_files_at("res://data/maps"):
		if not f.ends_with(".json"):
			continue
		var m := d.map(f.get_basename())
		if m == null or m.spawn == Vector2.INF:
			continue
		var nav := NavGrid.for_map(m, d.num("world.nav_cell"), d.num("world.clearance"))
		var p := nav.nearest_walkable(m.spawn, 30.0)
		check(p != Vector2.INF and p.distance_to(m.spawn) < 1.0, "%s: 시작 자리 %s에 설 수 있다(가장 가까운 빈 땅 %s, %.1fm)" % [m.id, m.spawn, p, p.distance_to(m.spawn)])


## 적이 서는 지도는 모두 제 레벨이 있어야 한다. 세계 지도에 안 적힌 장은 말없이 레벨 1이 된다.
func test_every_map_with_foes_has_a_level() -> void:
	var d := default_data()
	var w := World.new(d, 1, "test_open")
	for f in DirAccess.get_files_at("res://data/maps"):
		var id := f.get_basename()
		if not f.ends_with(".json") or id.begins_with("test_") or id in ["field_01", "hanui_hold", "seal_01"]:   # 옛 들판 · 사람 사는 성채 · 싸움 없는 문 앞
			continue
		var r := w.map_lv_range(id)
		check(r.y > 1 and r.x >= 1 and r.y >= r.x, "%s: 레벨 범위 %s" % [id, r])


## 지면 보스 앞에서 다시(기획서 01, 12-24): 보스가 서는 자리와 새 던전의 싸움터는 걸어서 20초 안에 귀환 등불이나 입구가 있어야 한다.
## 새 던전의 쉼터에 화로만 있고 등불이 없어, 쓰러지면 늘 던전 입구에서 다시 섰다(가장 먼 곳 110초).
func test_a_lamp_waits_before_every_boss() -> void:
	var d := default_data()
	for f in DirAccess.get_files_at("res://data/maps"):
		if not f.ends_with(".json"):
			continue
		var m := d.map(f.get_basename())
		if m == null or m.kind != "dungeon":
			continue
		check(m.markers_of("rest").size() <= m.markers_of("lamp").size(), "%s: 쉼터마다 귀환 등불" % m.id)
		var at: Array[Vector2] = []
		for mk in m.markers_of("spot"):
			if str(mk["id"]).ends_with("_arena"):
				at.append(MapDef.marker_pos(mk))
		var nav := NavGrid.for_map(m, d.num("world.nav_cell"), d.num("world.clearance"))
		if m.boss_name != "":
			for pk: Dictionary in Spawner.packs_for(m, nav, d, Rng.new(7), 60):
				for q: Dictionary in pk["mobs"]:
					if str(q.get("rank", "")) == "boss":
						at.append(q["at"])
		var stand: Array[Vector2] = [m.spawn]
		for mk in m.markers_of("lamp"):
			stand.append(MapDef.marker_pos(mk))
		for boss in at:
			var best := INF
			for s in stand:
				if s.distance_to(boss) < best:
					best = minf(best, nav.path_length(nav.nearest_walkable(boss, 12.0), nav.nearest_walkable(s, 6.0)))
			check(best / d.num("player.speed") <= 20.0, "%s: 보스 자리 %s에서 등불까지 %.0f초" % [m.id, boss, best / d.num("player.speed")])
