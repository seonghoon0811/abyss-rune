extends TestCase
## 지도·걷기 격자·길 찾기(Q3 3장 기준).


func _world(map_id: String) -> World:
	World.release_made()   # 앞 지도의 세계를 놓는다(지도마다 100MB 안팎)
	return World.new(default_data(), 1, map_id)


func _path_len(from: Vector2, p: PackedVector2Array) -> float:
	var total := 0.0
	var a := from
	for q in p:
		total += a.distance_to(q)
		a = q
	return total


func test_maps_load_clean() -> void:
	var d := default_data()
	check(d.ok(), "지도 파일 오류 없음\n" + d.describe_problems())
	var f := d.map("ash_01")
	var dn := d.map("dungeon_01")
	check(f.markers_of("reward").size() >= 4, "필드 샛길 보상 4곳 이상(Q3 3-3)")
	check(f.landmarks.size() >= 4, "필드 랜드마크 4개 이상(Q3 3-6)")
	var exits: Array[Dictionary] = []
	for sheet: String in GameData.field():
		if not sheet.begins_with("ash_"):   # 숲·황무지·무너진 나라·대공동의 입구는 test_exits와 test_world_map_data가 본다
			for mk in d.map(sheet).markers_of("exit"):
				check(d.map(str(mk["to"])) != null, "%s 입구 %s → 지도 %s 있음" % [sheet, mk["id"], mk["to"]])
			continue
		exits.append_array(d.map(sheet).markers_of("exit"))
	eq(exits.size(), 7, "큰 들판 아홉 장 → 잔광 도시로 내려가는 마른 우물 + 수도원(g1.3.178) + 외성 보루(g1.3.336) + 지하 입구 4개(던전 묘소 + 지하 필드로 셋 — 꺼진 구멍·광산 갱구·발굴 갱, g1.3.163 6단계 v2 4-0)")
	var sinks := 0
	for mk in exits:
		if str(mk["to"]) == "under_01":
			sinks += 1
	eq(sinks, 3, "지하 필드로 가는 입구 셋 → 꺼진 들판 밑")
	var u := d.map("under_01")
	for mk in u.markers_of("exit"):
		check(d.map(str(mk["to"])) != null, "지하 필드 출구 %s → %s 있음" % [mk["id"], mk["to"]])
		var arr: Array = mk.get("arrive", [])
		if arr.size() == 2:
			check(d.map(str(mk["to"])).inside_areas(Vector2(arr[0], arr[1])), "지하 필드 출구 %s 도착 자리가 걷는 곳" % mk["id"])
	for mk in exits:
		var arr2: Array = mk.get("arrive", [])
		if str(mk["to"]) == "under_01":
			check(u.inside_areas(Vector2(arr2[0], arr2[1])), "꺼진 구멍 %s 도착 자리가 지하 필드 걷는 곳" % mk["id"])
		check(d.map(GameData.sheet_of(str(mk["id"]))).inside_areas(MapDef.marker_pos(mk)), "들판 출구 %s가 걷는 곳 안" % mk["id"])
	for mk in exits:
		check(d.map(str(mk["to"])) != null, "입구 %s → 지도 %s 있음" % [mk["id"], mk["to"]])
	check(dn.markers_of("lamp").size() == 1, "던전 윗층: 중간 귀환 등불")   # g1.3.336 묘소는 정해진 도면(엘다의 비문 앞)
	# g1.3.181 두 층: 윗층 끝 = 아래층 계단 문, 보스방 문·보스는 아래층에
	var has_next := false
	for mk in dn.markers_of("exit"):
		if str(mk.get("id", "")) == "next_floor":
			has_next = d.map(str(mk["to"])) != null
	check(has_next, "던전 윗층: 아래층 계단 문 → 아래층 지도 있음")
	var dn2 := d.map("dungeon_01_f2")
	check(dn2 != null and not dn2.markers_of("lamp").is_empty() and dn2.markers_of("gate").size() == 1, "던전 아래층: 보스방 앞 귀환 등불·문")
	check(f.bounds.size.x >= 150.0 and f.bounds.size.y >= 100.0, "필드 크기(Q3 3-1, 약 175 x 112m)")


func test_spawn_and_markers_reachable() -> void:
	for map_id: String in ["ash_01", "ash_05", "ash_06", "ash_07", "under_01", "dungeon_01", "dungeon_02", "dungeon_03", "rift_01", "rift_02", "monastery_01", "monastery_02", "monastery_03", "bulwark_01", "bulwark_02", "bulwark_03", "bulwark_top", "hanui_hold"]:
		var w := _world(map_id)
		for gt in w.map.gates:
			w.set_flag(str(gt["open"]))   # 부탁을 풀면 치워지는 잔해 너머까지(막혀 있을 때는 test_settlements가 봄)
		for dr in w.map.doors:   # 빗장·교대 문은 열린 뒤로 본다 — 여는 차례는 test_crypt·test_abbey·test_watch
			w.open_door(str(dr["id"]))
		check(w.nav.walkable(w.player.pos), "%s 시작점 걸을 수 있음" % map_id)
		var targets: Array[Dictionary] = []
		targets.append_array(w.map.markers)
		for mk in targets:
			var goal := w.nav.resolve_target(MapDef.marker_pos(mk), w.player.pos, 4.0)
			check(goal != Vector2.INF, "%s.%s 근처에 걸을 곳 있음" % [map_id, mk["id"]])
			if goal == Vector2.INF:
				continue
			var p := w.nav.find_path(w.player.pos, goal)
			check(not p.is_empty() and p[p.size() - 1].distance_to(goal) < 0.8,
				"%s.%s 까지 길이 이어짐" % [map_id, mk["id"]])


func test_path_segments_are_clear() -> void:
	var w := _world("ash_01")
	var goal := Vector2(393, -42)   # 왕의 다리 등불
	goal = w.nav.resolve_target(goal, w.player.pos, 4.0)
	var p := w.nav.find_path(w.player.pos, goal)
	var a := w.player.pos
	var ok := true
	for q in p:
		if not w.nav.line_clear(a, q):
			ok = false
		a = q
	check(ok, "당겨 편 길의 모든 구간이 시야 통과(벽을 뚫지 않음)")
	var length := _path_len(w.player.pos, p)
	var secs := length / w.player.speed
	between(secs, 55.0, 85.0, "야영지 → 왕의 다리 걷기 시간(%.0f초)" % secs)


func test_wall_and_gate() -> void:
	var w := _world("ash_01")
	check(not w.nav.line_clear(Vector2(410, 40), Vector2(480, 40)), "강은 막힘")
	var over := w.nav.path_length(w.nav.nearest_walkable(Vector2(405, -36), 6.0), w.nav.nearest_walkable(Vector2(475, -36), 6.0))
	check(over > 0.0 and over < 85.0, "왕의 다리는 지나감(%.0fm)" % over)


func test_open_map_detour() -> void:
	var w := _world("test_open")
	var a := Vector2(0, -5)
	var b := Vector2(0, -20)
	check(not w.nav.line_clear(a, b), "가운데 기둥이 직선을 막음")
	var p := w.nav.find_path(a, b)
	check(p.size() >= 2, "돌아가는 길(꺾임 1번 이상)")
	between(_path_len(a, p), 15.0, 20.0, "돌아가는 길이 너무 길지 않음(직선 15m)")


func test_resolve_target() -> void:
	var w := _world("test_open")
	var inside_block := Vector2(0, -12)
	var g := w.nav.resolve_target(inside_block, Vector2(0, 5), 3.0)
	check(g != Vector2.INF and w.nav.walkable(g), "기둥을 누르면 가까운 걸을 곳")
	check(g.distance_to(inside_block) < 3.0, "붙이는 거리 안")
	var far := w.nav.resolve_target(Vector2(0, 80), Vector2(0, 0), 3.0)
	check(far != Vector2.INF and far.y < 30.0 and far.y > 27.0, "허공 깊은 곳 → 커서 쪽 가장자리")


func test_player_walks_detour() -> void:
	var w := _world("test_open")
	w.player.place(Vector2(0, -5))
	var c := PlayerCmd.new()
	c.cursor = Vector2(0, -20)
	c.move_pressed = true
	w.step(c)
	var idle := PlayerCmd.new()
	var n := 0
	var bad := 0
	while w.player.has_target and n < 600:
		w.step(idle)
		n += 1
		if not w.nav.walkable(w.player.pos):
			bad += 1
	eq(bad, 0, "걷는 내내 걸을 수 있는 칸")
	check(w.player.pos.distance_to(Vector2(0, -20)) < 0.2, "기둥을 돌아 도착")


func test_exit_changes_map() -> void:
	var w := _world("ash_05")
	w.player.growth.level = 13   # 묘소에 맞는 레벨(g1.3.240 문턱)
	var ex := MapDef.marker_pos(w.map.markers_of("exit")[0])
	w.player.place(w.nav.nearest_walkable(ex + Vector2(-4, 2), 3.0))
	w.events.drain()
	var c := PlayerCmd.new()
	c.cursor = ex
	c.move_held = true
	var n := 0
	while w.map.id == "ash_05" and n < 300:
		w.step(c)
		n += 1
	eq(w.map.id, "ash_05", "입구에 몸이 닿기만 해서는 안 넘어감(g1.3.193)")
	var g := PlayerCmd.new()
	g.presses[&"interact"] = true
	w.step(g)
	n = 0
	while w.map.id == "ash_05" and n < 10:
		w.step(PlayerCmd.new())
		n += 1
	eq(w.map.id, "dungeon_01", "입구 앞에서 G를 누르면 던전으로")
	check(w.nav.walkable(w.player.pos), "던전 시작점에 섬")
	var kinds: Array = []
	for e in w.events.drain():
		kinds.append(e["kind"])
	check(kinds.has(&"map_loaded"), "화면에 지도 바뀜을 알림")


func test_nav_speed() -> void:
	# 플레이 중 길 찾기는 화면 안(약 40m)이라 그 거리를 잰다. 들판 끝까지(약 200m)는 드물어 멈칫하지 않을 만큼만 본다(g1.3.273 건너뛰기 끔).
	var w := _world("ash_01")
	var goal := w.nav.resolve_target(Vector2(738, -200), w.player.pos, 4.0)   # 첫 장의 반대쪽 끝
	var full := w.nav.find_path(w.player.pos, goal)
	var near := w.nav.nearest_walkable(Quests.cut_path(w.player.pos, full, 40.0)[-1], 2.0)
	var ms := _path_ms(w, near)
	var t0 := Time.get_ticks_usec()
	w.nav.find_path(w.player.pos, goal, 44.0)   # 먼 부탁 쪽으로 흐르는 빛길이 쓰는 앞부분
	var lead_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var far_ms := _path_ms(w, goal)
	print("  길 찾기 %.0fm 평균 %.2f ms · 장 끝까지 앞부분만 %.0f ms, 모두 %.0f ms · 격자 %d x %d · 굽기 %d ms" % [near.distance_to(w.player.pos), ms, lead_ms, far_ms, w.nav.w, w.nav.h, w.nav.build_ms])
	check(ms < 8.0, "화면 안 길 찾기 8ms 미만(%.2f)" % ms)
	check(lead_ms < 120.0, "장 끝까지 가는 길의 앞부분은 120ms 미만(%.0f)" % lead_ms)
	check(far_ms < 900.0, "장 끝까지도 멈춘 듯 보이지 않게(%.0f)" % far_ms)


func _path_ms(w: World, goal: Vector2) -> float:
	var t0 := Time.get_ticks_usec()
	for i in 10:
		w.nav.find_path(w.player.pos, goal)
	return float(Time.get_ticks_usec() - t0) / 10000.0


## 닫힌 문 뒤와 앞에서 같은 목표를 찾아도 서로의 끝자리를 물려받지 않는다(g1.3.273).
func test_closed_gate_keeps_sides_apart() -> void:
	var w := _world("under_01")
	var gt: Dictionary = w.map.gates[0]
	var at := MapDef.marker_pos(gt)
	var inside := Vector2.INF
	var outside := Vector2.INF
	for i in 400:
		var q := at + Vector2.from_angle(float(i) * 0.7) * (3.5 + float(i) * 0.02)
		if not w.nav.walkable(q):
			continue
		var ok := w.nav.path_length(w.map.spawn, q) > 0.0
		if ok and outside == Vector2.INF:
			outside = q
		elif not ok and inside == Vector2.INF:
			inside = q
	check(inside != Vector2.INF and outside != Vector2.INF, "문 앞과 뒤 자리를 찾음")
	if inside == Vector2.INF or outside == Vector2.INF:
		return
	w.nav.find_path(outside, inside)
	w.nav.find_path(inside, outside)
	var mate := w.nav.nearest_walkable(inside + (inside - at).normalized() * 2.0, 2.0)
	check(w.nav.path_length(mate, inside) >= 0.0, "문 뒤끼리는 그대로 닿는다")
	eq(w.nav.path_length(outside, inside), -1.0, "문 앞에서 뒤로는 못 간다")
	check(w.nav.path_length(w.map.spawn, outside) > 0.0, "문 앞끼리는 그대로 닿는다")


## 못 걷는 곳을 눌러도 멈추지 않는다(12-22 큰 들판에서 둔덕을 목표로 하면 22초 멈추던 것).
func test_path_to_blocked_spot_is_quick() -> void:
	var w := _world("ash_01")
	var bad := Vector2.INF
	for k in range(4, 60):
		var q := w.player.pos + Vector2(float(k), float(k) * 0.7)
		if w.nav.in_grid(w.nav.cell_of(q)) and not w.nav.walkable(q):
			bad = q
			break
	check(bad != Vector2.INF, "못 걷는 자리를 찾음")
	var t0 := Time.get_ticks_usec()
	var path := w.nav.find_path(w.player.pos, bad)
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0
	check(ms < 60.0, "못 걷는 곳으로 길 찾기 %.1f ms" % ms)
	check(not path.is_empty() and w.nav.walkable(path[path.size() - 1]), "길 끝은 걷는 곳")


## 꺼진 등불(표식 type "lamp"): 반지름 안에 들어서면 한 번만 켜지고, 귀환 지점이 되며, 지도를 바꿔도 유지.
func test_lamp_lights_on_approach() -> void:
	var w := _world("ash_01")
	var lamps := w.map.markers_of("lamp")
	check(lamps.size() >= 2, "꺼진 등불 2개 이상(%d)" % lamps.size())
	var lamp: Dictionary = lamps[0]
	var id := str(lamp["id"])
	var at := MapDef.marker_pos(lamp)
	var r := float(lamp.get("r", 2.6))
	check(not w.is_lamp_lit(id), "처음엔 꺼짐")
	eq(w.return_points().size(), 1, "귀환 지점 = 시작점 하나")
	var cmd := PlayerCmd.new()
	var outside := w.nav.nearest_walkable(at + Vector2(r + 1.5, 0), 3.0)
	check(outside != Vector2.INF and outside.distance_to(at) > r, "반지름 밖 걸을 곳")
	w.player.place(outside)
	w.events.drain()
	w.step(cmd)
	check(not w.is_lamp_lit(id), "반지름 밖에선 안 켜짐")
	var inside := w.nav.nearest_walkable(at + Vector2(r * 0.5, 0), r * 0.4)
	check(inside != Vector2.INF, "반지름 안 걸을 곳")
	w.player.place(inside)
	w.step(cmd)
	w.step(cmd)
	var lit_events := 0
	for e in w.events.drain():
		if e["kind"] == &"lamp_lit":
			lit_events += 1
			eq(str(e["id"]), id, "소식의 등불 id")
	eq(lit_events, 1, "켜짐 소식은 한 번만")
	check(w.is_lamp_lit(id), "다가가면 켜짐")
	var rp := w.return_points()
	eq(rp.size(), 2, "귀환 지점 = 시작점 + 밝힌 등불")
	check(rp.has(at), "밝힌 등불 자리가 귀환 지점")
	w.load_map("dungeon_01")
	w.load_map("ash_01")
	check(w.is_lamp_lit(id), "던전에 다녀와도 켜져 있음")


## 칸 채우기 빠른 길(MapShape.spans)이 칸마다 contains()로 잰 것과 같은 칸을 고르나(g1.1.10).
## 모양 경계에 딱 걸친 칸은 계산 순서 차이로 갈릴 수 있어 0.3%까지 허용한다.
func test_shape_spans_match_contains() -> void:
	var errs := PackedStringArray()
	var shapes: Array[MapShape] = [
		MapShape.parse({"id": "원", "shape": "circle", "c": [3.3, -2.1], "r": 7.4}, "원", errs),
		MapShape.parse({"id": "사각형", "shape": "rect", "min": [-6.2, -4.0], "max": [5.5, 9.1]}, "사각형", errs),
		MapShape.parse({"id": "오목", "shape": "poly", "pts": [[-9, -8], [8, -9], [2, -1], [9, 8], [-7, 6], [-2, 0]]}, "오목 다각형", errs),
		MapShape.parse({"id": "길", "shape": "path", "pts": [[-12, -10], [-3, 2], [6, -4], [11, 9]], "w": 3.6}, "길", errs),
	]
	eq(errs.size(), 0, "시험 모양 읽기: " + ", ".join(errs))
	var origin := Vector2(-15.0, -14.0)
	for cell: float in [0.5, 1.0]:
		for off: float in [0.0, 0.5]:
			var w := int(30.0 / cell)
			var h := int(30.0 / cell)
			for s in shapes:
				var fast := PackedByteArray()
				fast.resize(w * h)
				var sp := s.spans(origin, cell, off, w, h)
				for k in range(0, sp.size(), 3):
					for x in range(sp[k + 1], sp[k + 2] + 1):
						fast[sp[k] * w + x] = 1
				var diff := 0
				var inside := 0
				for y in h:
					for x in w:
						var slow := 1 if s.contains(origin + (Vector2(x, y) + Vector2(off, off)) * cell) else 0
						inside += slow
						if slow != fast[y * w + x]:
							diff += 1
				check(inside > 20, "%s: 안쪽 칸이 있음" % s.id)
				check(diff <= ceili(w * h * 0.003), "%s 칸 %.1f·견본 %.1f: 다른 칸 %d개" % [s.id, cell, off, diff])


func test_houses_enterable() -> void:
	# g1.3.44: 야영지 숙소·기록실은 문으로 들어가 안을 걸을 수 있다(벽만 막히고 문 자리는 열림)
	var w := _world("ash_01")
	for spot: Array in [["숙소 안 가운데", Vector2(-13.5, -23.2)], ["숙소 안 탁자 앞", Vector2(-10.5, -22.3)],
			["기록실 안 문 옆", Vector2(-26.0, -11.3)]]:
		var goal: Vector2 = spot[1]
		check(w.nav.walkable(goal), "%s 걸을 수 있음" % spot[0])
		var p := w.nav.find_path(w.player.pos, goal)
		check(not p.is_empty() and p[p.size() - 1].distance_to(goal) < 0.8, "%s까지 문으로 들어가는 길이 있음" % spot[0])
	check(not w.nav.walkable(Vector2(-13.5, -25.7)), "숙소 뒷벽은 막힘")
	check(not w.nav.walkable(Vector2(-16.0, -21.1)), "숙소 앞벽(문 옆)은 막힘")


## g1.3.75 야영지 사람들이 지나가며 하는 말: 이름 있는 사람은 모두 말이 있고, 머리 위 한 줄로 읽힐 길이,
## 거점을 되찾은 뒤에 하는 말(more)은 실제 거점(hold 있는 구역) id에 붙는다.
func test_camp_people_have_lines() -> void:
	var f := default_data().map("ash_01")
	var solved: Dictionary = default_data().settlements["solved"]
	var holds := {}
	for sheet: String in GameData.field():
		for z: Dictionary in default_data().map(sheet).zones:
			if z.has("hold"):
				holds[str(z["hold"].get("flag", z["id"]))] = true
	var people := 0
	var talking := 0
	for pr: Dictionary in f.props:
		if str(pr.get("m", "")) != "npc":
			continue
		if str(pr.get("anim", "")).begins_with("death"):   # 숨진 사람은 말이 없다
			continue
		people += 1
		var lines: Array = pr.get("lines", [])
		if not lines.is_empty():
			talking += 1
		if pr.has("name"):
			check(not lines.is_empty(), "이름 있는 사람 %s은 할 말이 있다" % pr["name"])
		for l: Variant in lines:
			check(str(l).length() <= 30, "한 줄 30자 이하: %s" % l)
		var more: Dictionary = pr.get("more", {})
		for zid: Variant in more:
			check(holds.has(str(zid)) or solved.has(str(zid)), "되찾은 뒤 말은 거점 구역이나 풀리는 부탁에: %s" % zid)
	check(people >= 13, "야영지 사람 13명 이상(풀려난 넷 포함): %d" % people)
	eq(talking, people, "야영지 사람 모두 말이 있다")


## 지적 2·19번: 의자에 앉는 동작은 앉는 물건(통나무·고리 돌) 위에서, 「이야기」 바탕 동작은 마주한 사람이 있을 때만.
func test_npc_poses_have_their_object() -> void:
	for id: String in ["ash_01", "under_01", "monastery_01", "hanui_hold"]:
		var m := default_data().map(id)
		var benches: Array[Vector2] = []
		var people: Array[Dictionary] = []
		for pr: Dictionary in m.props:
			if str(pr["m"]) in ["log_bench", "st_ringseat"]:
				benches.append(Vector2(float(pr["at"][0]), float(pr["at"][1])))
			elif str(pr["m"]) == "npc":
				people.append(pr)
		for pr in people:
			var at := Vector2(float(pr["at"][0]), float(pr["at"][1]))
			var anim := str(pr["anim"])
			if anim == "sit_idle" or anim == "sit_talk":
				var near := 99.0
				for b in benches:
					near = minf(near, b.distance_to(at))
				check(near <= 0.7, "%s %s: 앉은 자리 밑에 의자(가장 가까운 의자 %.1fm)" % [id, pr.get("name", anim), near])
			if anim == "talk":
				var f := deg_to_rad(float(pr["face"]))
				var partner := false
				for o in people:
					var d := Vector2(float(o["at"][0]), float(o["at"][1])) - at
					if o != pr and d.length() > 0.3 and d.length() < 4.0 and d.normalized().dot(Vector2.from_angle(f)) > 0.55:
						partner = true
				check(partner, "%s %s: 이야기하는 상대가 앞에 있다" % [id, pr.get("name", anim)])
