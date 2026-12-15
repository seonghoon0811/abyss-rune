class_name DungeonAudit
extends RefCounted
## 만든 던전 한 장 점검(지도 기준서 3-2·3-5). 단위 시험(시드 몇 개)과 dungeon_check.gd(시드 1000개)가 같이 쓴다.


## 결과: {ok, problems, rooms, loops, branches, walk_s, area}
static func audit(data: GameData, map_id: String, seed_value: int) -> Dictionary:
	data.set_map_seed(seed_value)
	var m := data.map(map_id)
	var problems: PackedStringArray = []
	problems.append_array(m.errors)
	var raw := _raw_gen(data, map_id, seed_value)
	var gen: Dictionary = raw.get("_gen", {})
	var nav := NavGrid.for_map(m, data.num("world.nav_cell"), data.num("world.clearance"))
	var spawn := nav.nearest_walkable(m.spawn, 6.0)
	if spawn == Vector2.INF:
		problems.append("시작점 근처에 걸을 곳 없음")
		return {"ok": false, "problems": problems}
	# 1) 모든 표식까지 길이 이어짐
	var walk_s := 0.0
	for mk in m.markers:
		var goal := nav.resolve_target(MapDef.marker_pos(mk), spawn, 4.0)
		var p := nav.find_path(spawn, goal) if goal != Vector2.INF else PackedVector2Array()
		if p.is_empty() or p[p.size() - 1].distance_to(goal) > 0.8:
			problems.append("표식 %s까지 길 없음" % mk["id"])
		elif str(mk["id"]) == "boss":
			walk_s = _len(spawn, p) / data.num("player.speed")
	if m.markers_of("lamp").is_empty():
		problems.append("2구역 끝 등불 없음")
	# 2) 고리·곁방·빈 막다른 곳
	if int(gen.get("loops", 0)) < 1:
		problems.append("고리 없음")
	if int(gen.get("branches", 0)) < 2:
		problems.append("곁방 2개 미만")
	if int(gen.get("dead_empty", 0)) > 0:
		problems.append("보상 없는 막다른 방 %d" % int(gen["dead_empty"]))
	# 3) 안 이은 방끼리 붙었는가(지름길 사고): 방 모양만 칸에 칠해 이어진 덩어리마다 방이 하나여야 한다.
	#    통로로 이어진 두 방이 맞닿는 것은 지름길이 아니다(통로가 짧아졌을 뿐) → 빼고 센다(g1.3.15: 예전엔 이것도 문제로 셈)
	var graph: Array = gen.get("graph", [])
	for pair: String in _merged_rooms(m, nav):
		if not _linked_pair(graph, pair):
			problems.append("안 이은 방이 붙어 버림 " + pair)
	# 4) 통로가 다른 방을 뚫고 지나가는가
	for s in m.areas:
		if not s.id.begins_with("c") or s.kind != MapShape.Kind.PATH:
			continue
		var a_i := _room_at(graph, s.pts[0])
		var b_i := _room_at(graph, s.pts[s.pts.size() - 1])
		for k in graph.size():
			if k == a_i or k == b_i:
				continue
			var rk: Dictionary = graph[k]
			var c := Vector2(float(rk["at"][0]), float(rk["at"][1]))
			var dmin := INF
			for q in s.pts.size() - 1:
				dmin = minf(dmin, c.distance_to(Geometry2D.get_closest_point_to_segment(c, s.pts[q], s.pts[q + 1])))
			if dmin < float(rk["r"]) + s.half_w:
				problems.append("통로 %s가 방 %s를 지나감" % [s.id, rk["id"]])
	var area := 0
	for v in nav.walk:
		area += int(v)
	return {"ok": problems.is_empty(), "problems": problems, "rooms": int(gen.get("rooms", 0)),
		"loops": int(gen.get("loops", 0)), "branches": int(gen.get("branches", 0)), "walk_s": walk_s,
		"area": float(area) * nav.cell * nav.cell, "attempt": int(gen.get("attempt", 0)), "map": m, "nav": nav}


## "a ↔ b" 둘이 서로 이어진 방인가(graph의 links는 방 번호).
static func _linked_pair(graph: Array, pair: String) -> bool:
	var names := pair.split(" ↔ ")
	if names.size() != 2:
		return false
	var ia := -1
	var ib := -1
	for k in graph.size():
		var rid := str((graph[k] as Dictionary)["id"])
		if rid == names[0]:
			ia = k
		elif rid == names[1]:
			ib = k
	if ia < 0 or ib < 0:
		return false
	var links: Array = (graph[ia] as Dictionary).get("links", [])
	return links.has(ib) or links.has(float(ib))


static func _room_at(graph: Array, p: Vector2) -> int:
	for k in graph.size():
		var rk: Dictionary = graph[k]
		if p.distance_to(Vector2(float(rk["at"][0]), float(rk["at"][1]))) < 0.5:
			return k
	return -1


## 방 모양(통로 빼고)만 칸에 칠해 4방향으로 이어진 덩어리를 찾는다. 한 덩어리에 방이 둘 이상이면 붙은 것.
static func _merged_rooms(m: MapDef, nav: NavGrid) -> PackedStringArray:
	var owner := PackedInt32Array()
	owner.resize(nav.w * nav.h)
	owner.fill(-1)
	var room_names: Array[String] = []
	for s in m.areas:
		if s.id.begins_with("c"):
			continue
		var room := s.id.get_slice("_", 0) + "_" + s.id.get_slice("_", 1)
		var ri := room_names.find(room)
		if ri < 0:
			room_names.append(room)
			ri = room_names.size() - 1
		var c0 := nav.cell_of(s.bbox.position)
		var c1 := nav.cell_of(s.bbox.end)
		for y in range(maxi(c0.y, 0), mini(c1.y + 1, nav.h)):
			for x in range(maxi(c0.x, 0), mini(c1.x + 1, nav.w)):
				if s.contains(nav.center_of(Vector2i(x, y))):
					owner[y * nav.w + x] = ri
	var seen := PackedByteArray()
	seen.resize(nav.w * nav.h)
	var out := PackedStringArray()
	for start in owner.size():
		if owner[start] < 0 or seen[start] == 1:
			continue
		var found := {owner[start]: true}
		var q: Array[int] = [start]
		seen[start] = 1
		while not q.is_empty():
			var i: int = q.pop_back()
			found[owner[i]] = true
			for n: int in [i - 1, i + 1, i - nav.w, i + nav.w]:
				if n >= 0 and n < owner.size() and seen[n] == 0 and owner[n] >= 0:
					seen[n] = 1
					q.append(n)
		if found.size() > 1:
			var names := PackedStringArray()
			for k: int in found:
				names.append(room_names[k])
			out.append(" ↔ ".join(names))
	return out


static func _raw_gen(data: GameData, map_id: String, seed_value: int) -> Dictionary:
	var f := FileAccess.open(GameData.MAP_DIR.path_join(map_id + ".json"), FileAccess.READ)
	var raw: Dictionary = JSON.parse_string(f.get_as_text())
	return DungeonGen.generate(raw, seed_value)


static func _len(from: Vector2, p: PackedVector2Array) -> float:
	var total := 0.0
	var a := from
	for q in p:
		total += a.distance_to(q)
		a = q
	return total


## 위에서 본 그림(1px = 0.5m): 걷는 곳·막힌 것·표식.
static func preview(m: MapDef, nav: NavGrid) -> Image:
	var img := Image.create(nav.w, nav.h, false, Image.FORMAT_RGB8)
	img.fill(Color(0.05, 0.05, 0.06))
	for y in nav.h:
		for x in nav.w:
			var c := Vector2i(x, y)
			var p := nav.center_of(c)
			if nav.raw[y * nav.w + x] == 1:
				img.set_pixel(x, y, Color(0.42, 0.42, 0.47))
			elif m.inside_areas(p):
				img.set_pixel(x, y, Color(0.16, 0.15, 0.14))
	for mk in m.markers:
		var col := Color(1.0, 0.45, 0.3)
		match str(mk["type"]):
			"rest":
				col = Color(0.4, 1.0, 0.5)
			"gate":
				col = Color(1, 1, 1)
		var q := nav.cell_of(MapDef.marker_pos(mk))
		img.fill_rect(Rect2i(q - Vector2i(3, 3), Vector2i(7, 7)), col)
	var s := nav.cell_of(m.spawn)
	img.fill_rect(Rect2i(s - Vector2i(3, 3), Vector2i(7, 7)), Color(0.4, 0.7, 1.0))
	return img
