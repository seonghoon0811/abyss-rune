extends TestCase
## 꺼진 등불 수도원(g1.3.178): 반대쪽에서 여는 문 · 조건 무리(불씨 → 보스) · 층 사이 적 상태 유지 · 큰 등불 · 저장.
## 스토리 약속: 메인 퀘스트의 필수 길에는 잠긴 문이 없다(문은 모두 지름길).

const FLOORS := ["monastery_01", "monastery_02", "monastery_03"]


func _world(id: String, mobs := false) -> World:
	World.spawn_default = mobs
	var w := World.new(default_data(), 3, id)
	World.spawn_default = false
	return w


func _run(w: World, sec: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in int(sec * 60.0):
		w.step(PlayerCmd.new())
		out.append_array(w.events.drain())
	return out


func _reaches(w: World, from: Vector2, to: Vector2, near: float) -> bool:
	var a := w.nav.nearest_walkable(from, 3.0)
	var b := w.nav.nearest_walkable(to, 4.0)
	if a == Vector2.INF or b == Vector2.INF:
		return false
	var path := w.nav.find_path(a, b)
	return not path.is_empty() and path[path.size() - 1].distance_to(to) < near


func _mark(w: World, id: String) -> Dictionary:
	for mk in w.map.markers:
		if str(mk["id"]) == id:
			return mk
	return {}


func test_all_reachable_with_doors_closed() -> void:
	for id: String in FLOORS:
		var w := _world(id)
		check(w.map.errors.is_empty(), "%s 지도 오류 없음 %s" % [id, w.map.errors])
		for mk in w.map.markers:
			check(_reaches(w, w.map.spawn, MapDef.marker_pos(mk), 4.2), "%s: 문이 다 닫혀도 %s에 닿음" % [id, mk["id"]])


func test_doors_open_only_from_bolt_side() -> void:
	var w := _world("monastery_01")
	check(w.map.doors.size() == 4, "지름길 문 넷(%d)" % w.map.doors.size())
	for dr in w.map.doors:
		var at := MapDef.marker_pos(dr)
		var side := Vector2(float(dr["from"][0]), float(dr["from"][1])) - at
		var n := side.normalized()
		var id := str(dr["id"])
		check(w.door_blocked_by(dr, at - n * 1.5) != "", id + ": 바깥쪽에선 빗장")
		check(w.door_blocked_by(dr, at + n * 1.5) == "", id + ": 빗장 쪽에선 열림")
		check(not w.nav.walkable(at), id + ": 닫힌 문은 못 지나감")
		var out := w.nav.nearest_walkable(at - n * 3.0, 2.0)
		var inn := w.nav.nearest_walkable(at + n * 3.0, 2.0)
		var before := _len(w, out, inn)
		w.open_door(id)
		var after := _len(w, out, inn)
		check(w.nav.walkable(at), id + ": 연 문은 지나감")
		check(after < 12.0 and before > after + 25.0, "%s: 지름길이 된다(%.0fm → %.0fm)" % [id, before, after])


func _len(w: World, a: Vector2, b: Vector2) -> float:
	var path := w.nav.find_path(a, b)
	var s := 0.0
	var q := a
	for p in path:
		s += q.distance_to(p)
		q = p
	return s


func test_door_state_survives_travel_and_save() -> void:
	var w := _world("monastery_01")
	var dr: Dictionary = w.map.doors[0]
	var at := MapDef.marker_pos(dr)
	w.open_door(str(dr["id"]))
	w.load_map("ash_01")
	w.load_map("monastery_01")
	check(w.nav.walkable(at), "들판에 다녀와도 연 문은 열려 있음")
	var st: Dictionary = JSON.parse_string(JSON.stringify(w.save_state()))
	var w2 := _world("monastery_01")   # 길 격자를 나눠 써도 새 세계에선 다시 닫힘
	check(not w2.nav.walkable(at), "새 캐릭터에게는 닫힌 문")
	w2.load_state(st)
	if w2.map.id != "monastery_01":
		w2.load_map("monastery_01")
	check(w2.door_open(dr) and w2.nav.walkable(at), "저장을 불러오면 열려 있음")


func test_ember_then_boss_then_tower() -> void:
	var w := _world("monastery_01", true)
	check(w.enemies.size() > 120, "1층 적 %d" % w.enemies.size())
	check(not w.enemies.any(func(e: Enemy) -> bool: return e.rank == "boss"), "불씨를 얻기 전엔 보스가 없음")
	var up := _mark(w, "up_tower")
	check(str(up["need"]) == "abbey_boss", "등탑은 보스를 넘어야")
	w.spawn_enabled = false
	w.player.hp_max = 1e6
	w.player.hp = 1e6
	for i in 2:   # 이름 있는 적도 절반에서 한 번 걸려 둘째 단계를 거친다(g1.3.771)
		for e: Enemy in w.enemies.duplicate():
			if e.rank == "named":
				w.hit_enemy(e, 99999.0, 0.0, Vector2.RIGHT, "test", &"")
		_run(w, 6.0 if i == 0 else 0.1)
	check(w.flags.has("abbey_ember"), "네임드를 쓰러뜨리면 불씨")
	var bosses := w.enemies.filter(func(e: Enemy) -> bool: return e.rank == "boss")
	check(bosses.size() == 1, "불씨를 얻으면 등불 뜰에 보스 하나(%d)" % bosses.size())
	if bosses.is_empty():
		return
	check((bosses[0] as Enemy).pos.length() < 19.7, "보스는 등불 뜰 안")
	w.player.hp_max = 1e6
	w.player.hp = 1e6
	w.player.place(w.nav.nearest_walkable((bosses[0] as Enemy).pos + Vector2(4, 0), 3.0))
	for i in 3:   # 아무리 세게 때려도 단계를 하나씩 거친다(g1.3.247)
		w.hit_enemy(bosses[0], 99999.0, 0.0, Vector2.RIGHT, "test", &"")
		_run(w, 6.0)
	check(w.flags.has("abbey_boss"), "보스를 쓰러뜨리면 등탑이 열림")


func test_floors_keep_enemies() -> void:
	var w := _world("monastery_01", true)
	w.player.growth.level = 12   # 수도원에 맞는 레벨(g1.3.240 문턱)
	var n := w.enemies.size()
	var plain := w.enemies.filter(func(e: Enemy) -> bool: return e.rank == "normal")
	for i in 5:
		w.hit_enemy(plain[i], 99999.0, 0.0, Vector2.RIGHT, "test", &"")
		_run(w, 0.05)
	var left := w.enemies.filter(func(e: Enemy) -> bool: return e.hp > 0.0).size()
	check(left <= n - 5, "다섯을 쓰러뜨림(%d → %d)" % [n, left])
	_go(w, "down_store")
	check(w.map.id == "monastery_03", "저장고로 내려감(%s)" % w.map.id)
	_go(w, "up_well")
	check(w.map.id == "monastery_01", "우물로 올라옴(%s)" % w.map.id)
	var again := w.enemies.filter(func(e: Enemy) -> bool: return e.hp > 0.0).size()
	check(again <= left, "다시 올라와도 쓰러뜨린 적은 그대로(%d → %d)" % [left, again])


func test_beacon_lights_and_leap_opens() -> void:
	var w := _world("monastery_02")
	_go(w, "leap")
	check(w.map.id == "monastery_02", "등불을 켜기 전엔 뛰어내릴 수 없음")
	w.set_flag("abbey_ember")
	w.inter.finish_for_test(w, "t_beacon")
	_run(w, 0.1)
	check(w.flags.has("abbey_beacon"), "큰 등불을 켬")
	w.player.place(w.map.spawn)
	_run(w, 0.2)
	_go(w, "leap")
	check(w.map.id == "monastery_01", "뜰로 뛰어내림(%s)" % w.map.id)


## 스토리·거점 스레드와 나눠 쓰는 이름(바꾸면 퀘스트가 끊긴다).
func test_shared_ids() -> void:
	var a := _world("monastery_01")
	check(not _mark(a, "m_pilgrim_cage").is_empty(), "갇힌 순례자 m_pilgrim_cage")
	check(str(_mark(a, "mb_named").get("flag", "")) == "abbey_ember", "불씨 abbey_ember")
	check(str(_mark(a, "mb_boss").get("flag", "")) == "abbey_boss", "보스 abbey_boss")
	check(str(_mark(_world("monastery_02"), "t_beacon").get("flag", "")) == "abbey_beacon", "큰 등불 abbey_beacon")
	check(str(_mark(_world("monastery_03"), "s_ledger_stele").get("flag", "")) == "abbey_register", "명부 abbey_register")


## 출구 위에 서서 G를 누른다(g1.3.194: 닿기만 해서는 넘어가지 않는다).
func _go(w: World, id: String) -> void:
	w.player.place(MapDef.marker_pos(_mark(w, id)))
	_run(w, 1.2)
	var g := PlayerCmd.new()
	g.cursor = w.player.pos
	g.presses[&"interact"] = true
	w.step(g)
	_run(w, 0.2)
