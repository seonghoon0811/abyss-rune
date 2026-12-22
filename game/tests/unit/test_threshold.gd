extends TestCase
## 레벨 문턱(g1.3.240, Threshold): 4 이하 통과 · 5~9 경고 뒤 입장 · 10 이상 닫힘, 닫힌 구역은 밀려날 뿐 다치지 않는다.


func _world(map_id: String) -> World:
	return World.new(default_data(), 1, map_id)


func _stand_exit(w: World, id: String) -> Dictionary:
	for mk in w.map.markers_of("exit"):
		if str(mk["id"]) == id:
			w.player.place(MapDef.marker_pos(mk))
			w.set("_exit_cool", 0.0)
			return mk
	return {}


func _run(w: World, sec: float) -> Array[StringName]:
	var out: Array[StringName] = []
	for i in int(sec / w.dt):
		w.step(PlayerCmd.new())
		for e in w.events.drain():
			out.append(e["kind"])
	return out


## 문을 쓴다(G) — 출구는 밟기만 해서는 안 넘어간다.
func _use(w: World) -> Array[StringName]:
	var out: Array[StringName] = []
	var c := PlayerCmd.new()
	c.presses[&"interact"] = true
	w.step(c)
	for e in w.events.drain():
		out.append(e["kind"])
	out.append_array(_run(w, 1.0))
	return out


func test_states() -> void:
	var w := _world("ash_01")
	w.player.growth.level = 10
	var want := {10: 0, 14: 0, 15: 1, 19: 1, 20: 2, 60: 2, 1: 0}
	for lo: int in want:
		check(w.thr.state_of(lo) == want[lo], "레벨 10이 %d 앞에서 = %d" % [lo, want[lo]])
	check(w.thr.open_lv(20) == 11, "20은 레벨 11부터 경고 뒤 입장")


func test_closed_exit_stays_shut() -> void:
	var w := _world("ash_05")
	_stand_exit(w, "entrance")   # 묘소 13~17, 레벨 1
	var ev := _use(w)
	_use(w)
	check(w.map.id == "ash_05", "닫힌 문은 거듭 눌러도 안 열린다")
	check(ev.has(&"threshold_exit"), "까닭을 알린다")


func test_warned_exit_opens_after_wait() -> void:
	var w := _world("ash_05")
	w.player.growth.level = 5   # 묘소 13: 차이 8
	_stand_exit(w, "entrance")
	var ev := _use(w)
	check(w.map.id == "ash_05" and ev.has(&"threshold_exit"), "처음 누르면 경고만")
	_use(w)
	check(w.map.id == "dungeon_01", "한 번 더 누르면 들어간다")


func test_way_out_never_blocked() -> void:
	var w := _world("under_01")
	for mk in w.map.markers_of("exit"):
		if str(mk["id"]).begins_with("up_"):
			check(w.thr.exit_state(mk) == Threshold.PASS, "레벨 1도 위로 나갈 수 있다: " + str(mk["id"]))
	w = _world("dungeon_01_f2")
	var gated := 0
	for mk in w.map.markers_of("exit"):
		if str(mk["to"]).begins_with("rift"):
			check(w.thr.exit_state(mk) == Threshold.CLOSED, "묘소 바닥에서 50레벨 균열로 떨어지지 않는다")
			gated += 1
		else:
			check(w.thr.exit_state(mk) == Threshold.PASS, "층 사이·바깥은 열림: " + str(mk["to"]))
	check(gated > 0, "묘소 아래층에 균열 틈이 있다")


func test_closed_zone_pushes_back_without_harm() -> void:
	var w := _world("ash_07")
	w.enemies.clear()
	# 외성 보루 앞(15~18) 안쪽으로 계속 걸어 들어간다
	var z: Dictionary = {}
	for q in w.map.zones:
		if str(q["id"]) == "s_fort":
			z = q
	check(not z.is_empty(), "외성 보루 앞 있음")
	var goal := Vector2.INF
	for s in w.map.areas:
		if (z["areas"] as PackedStringArray).has(s.id):
			goal = w.nav.nearest_walkable(s.bbox.get_center(), 8.0)
			break
	var path := w.nav.find_path(w.map.spawn, goal)
	var at := w.map.spawn
	var enter := Vector2.INF
	for p in path:   # 문턱을 처음 밟는 자리
		var n := int(at.distance_to(p)) + 1
		for i in n:
			var q := at.lerp(p, float(i) / n)
			if enter == Vector2.INF and w.thr.place_lv("ash_07", q).x - 1 >= 10 and str(w.map.zone_at(q).get("id", "")) in ["s_cliff", "s_fort"]:
				enter = q
		at = p
	check(enter != Vector2.INF, "가는 길에 닫힌 구역이 있다")
	w.player.place(enter)
	w.thr.on_map()
	var hp := w.player.hp
	var far := 0.0
	var told := false
	for i in int(12.0 / w.dt):
		var c := PlayerCmd.new()
		c.cursor = goal
		c.move_held = true
		c.move_pressed = i == 0
		w.step(c)
		w.enemies.clear()
		for e in w.events.drain():
			told = told or e["kind"] == &"threshold_zone"
		far = maxf(far, w.player.pos.distance_to(enter))
	check(told, "밀려나기 전에 알린다")
	check(far > 3.0 and far < 11.0, "들어온 자리에서 8 m쯤까지만 (%.1f)" % far)
	check(w.player.hp >= hp, "다치지 않는다")
	check(w.thr.weight > 0.9, "등불이 눕는다")


func test_zone_levels_match_maps() -> void:
	var data := default_data()
	for m: String in GameData.zone_levels():
		var ids := {}
		for z in data.map(m).zones:
			ids[str(z["id"])] = true
		for z: String in GameData.zone_levels()[m]:
			check(ids.has(z), "%s에 구역 %s 있음" % [m, z])
		for z: String in ids:
			check(GameData.zone_levels()[m].has(z), "%s 구역 %s에 레벨 있음" % [m, z])


func test_enemy_level_follows_zone() -> void:
	World.spawn_default = true
	var w := _world("ash_01")
	World.spawn_default = false
	for e in w.enemies:
		var r := w.thr.place_lv("ash_01", e.home)
		check(e.level >= r.x and e.level <= r.y + 2, "%s 레벨 %d, 구역 %s" % [e.name, e.level, r])
		if e.home.distance_to(w.map.spawn) < 45.0:
			check(e.level <= 8, "야영지 둘레 45 m 안에 센 적 없음 (%d, %.0f m)" % [e.level, e.home.distance_to(w.map.spawn)])


func test_every_gated_place_says_why_and_how() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	var high := {}
	for n: Dictionary in d["nodes"]:
		if n.has("gate"):
			var g: Dictionary = n["gate"]
			check(str(g["why"]) != "" and str(g["how"]) != "" and (d["gate_kinds"] as Dictionary).has(str(g["kind"])), "막힌 까닭·여는 방법: " + str(n["id"]))
		elif str(n.get("band", "main")) != "main":
			check(false, "되돌아올 곳·고레벨 땅에는 막는 것이 있다: " + str(n["id"]))
		if str(n.get("band", "")) == "deep":
			high[str(n["layer"])] = true
	check(high.has("surface") and high.has("under"), "지상과 지하 모두 고레벨 땅이 있다")
