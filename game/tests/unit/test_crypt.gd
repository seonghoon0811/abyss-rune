extends TestCase
## 잊힌 지하 묘소(g1.3.318): 45초마다 큰 종 → 한 줄씩, 작은 종 → 남은 관이 한꺼번에, 울린 순간 서 있던 망자는 고개를 숙인다.

const FLOORS := ["dungeon_01", "dungeon_01_f2"]


func _world(id := "dungeon_01") -> World:
	World.spawn_default = true
	var w := World.new(default_data(), 3, id)
	World.spawn_default = false
	w.auto_on = false
	return w


func _run(w: World, sec: float, safe := true) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in int(sec * 60.0):
		if safe:
			w.player.hp = w.player.hp_max
		w.step(PlayerCmd.new())
		out.append_array(w.events.drain())
	return out


func _count(evs: Array[Dictionary], k: StringName) -> int:
	return evs.filter(func(e: Dictionary) -> bool: return e["kind"] == k).size()


func _room(w: World, id: String) -> Dictionary:
	for r in w.bells.rooms:
		if str(r["def"]["id"]) == id:
			return r
	return {}


func _go(w: World, id: String) -> Dictionary:
	var r := _room(w, id)
	var a := w.map.area(str(r["def"]["areas"][0]))
	w.player.place(w.nav.nearest_walkable(a.bbox.get_center(), 6.0))
	return r


func _fell(w: World, r: Dictionary) -> void:
	for i: Variant in r["foes"]:
		for e: Enemy in r["foes"][i]:
			if e.alive and e.state != Enemy.State.DEAD:
				w.hit_enemy(e, 99999.0, 0.0, Vector2.RIGHT, "combo", &"")


## 모든 방·종·만질 것에 걸어서 닿는다(빗장 문 뒤의 문지기는 빗장이 빠진 뒤).
func test_everything_is_reachable() -> void:
	for id: String in FLOORS:
		var w := _world(id)
		var start := w.player.pos
		for shut: bool in [true, false]:
			if not shut:
				w.open_door("bolt")
			for mk in w.map.markers:
				var at := MapDef.marker_pos(mk)
				if shut and id == "dungeon_01_f2" and w.map.zone_at(at).get("id", "") == "d13":
					continue
				if str(mk.get("type", "")) in ["gate", "door"]:
					continue
				var to := w.nav.nearest_walkable(at, 3.0)
				var path := w.nav.find_path(start, to) if to != Vector2.INF else PackedVector2Array()
				check(not path.is_empty() and path[path.size() - 1].distance_to(at) < 3.0 or start.distance_to(at) < 3.0, "%s %s에 닿음" % [id, mk.get("id", "")])


## 들머리에는 아무도 없고, 큰 종은 45초마다 울리며, 여섯 초 전에 열릴 관의 새김이 켜진다.
func test_big_bell_opens_one_row() -> void:
	var w := _world()
	eq(w.enemies.filter(func(e: Enemy) -> bool: return e.pos.distance_to(w.player.pos) < 22.0).size(), 0, "들머리는 비어 있다")
	var r := _go(w, "c2")
	var evs := _run(w, 38.5)
	eq(_count(evs, &"bell_warn"), 0, "아직 안 켜짐")
	evs = _run(w, 1.0)
	eq(_count(evs, &"bell_warn"), 1, "여섯 초 전에 켜짐")
	eq((r["lit"] as Array).size(), 4, "이번에 열릴 관 넷만 켜진다")
	eq(w.bells.standing(r), 0, "종이 울리기 전에는 안 일어난다")
	evs = _run(w, 8.0)
	eq(_count(evs, &"bell_big"), 1, "45초에 한 번")
	eq(_count(evs, &"coffin_open"), 8, "첫 줄 넷과 남은 관 한 줄 넷")
	evs = _run(w, 43.0)
	eq(w.bells.tolls, 2, "90초에 두 번째")


## 작은 종은 그 방에 남은 관을 다 연다. 한 번에 서 있는 수는 cap까지, 그 뒤 18초는 다시 못 친다.
func test_small_bell_opens_the_rest() -> void:
	var w := _world()
	var r := _go(w, "c3")
	w.bells.strike(w, "bell_c3")
	var cap := int(w.data.section("spawn")["bells"]["cap"])
	var most := 0
	var born := 0
	for k in 90:
		born += _count(_run(w, 0.5), &"coffin_open")
		most = maxi(most, w.bells.standing(r))
		check(not w.inter.is_open_to_use(w.inter.items[w.inter.index_of("bell_c3")]) if k * 0.5 < 17.0 else true, "18초 동안 다시 못 친다")
		if k % 2 == 1:
			_fell(w, r)
		if int(r["rest"]) == 0 and (r["queue"] as Array).is_empty():
			break
	check(most <= cap and most >= cap - 4, "한 번에 %d(끝 %d)" % [most, cap])
	check(born >= 45, "이 방의 관 %d개가 열렸다" % born)


## 울린 순간 서 있던 망자는 2.5초 고개를 숙이고 1.5배 아프다. 정예는 숙이지 않는다.
func test_the_standing_dead_bow() -> void:
	var w := _world()
	var r := _go(w, "c5b")
	w.bells.strike(w, "bell_c5b")
	_run(w, 4.0)
	var plain: Enemy = null
	var elite: Enemy = null
	for i: Variant in r["foes"]:
		for e: Enemy in r["foes"][i]:
			if e.rank == "elite":
				elite = e
			elif e.alive:
				plain = e
	var k0 := w.out_k(plain, "combo", &"")
	w.bells._bow(w, r)
	check(plain.bowed(), "보통 망자는 숙인다")
	check(elite != null and not elite.bowed(), "정예는 숙이지 않는다")
	near(w.out_k(plain, "combo", &""), k0 * 1.5, 0.001, "숙인 동안 1.5배")
	_run(w, 2.0)
	check(plain.bowed(), "2초 뒤에도 숙이고 있다")
	_run(w, 0.7)
	check(not plain.bowed(), "2.5초가 지나면 고개를 든다")


## 앉아 있는 이는 때리기 전에는 덤비지 않는다. 문 앞에 매달린 이들을 눕히면 빗장이 빠진다.
func test_quarters_and_bolt() -> void:
	var w := _world("dungeon_01_f2")
	var r := _go(w, "d11")
	_run(w, 3.0)
	eq(w.bells.standing(r), 1, "한 사람만 앉아 있다")
	r = _go(w, "d12")
	check(not w.door_open(w.door_by_id("bolt")), "처음엔 잠겨 있다")
	for k in 12:
		_run(w, 1.0)
		_fell(w, r)
	check(w.door_open(w.door_by_id("bolt")), "다 눕히면 빗장이 빠진다")
	check(w.flags.has("crypt_bolt"), "저장에 남는다")


## 층을 오가도 비운 관은 비어 있고, 선 망자가 두 배로 늘지 않는다.
func test_state_survives_the_stairs() -> void:
	var w := _world("dungeon_01_f2")
	var n0 := w.enemies.size()
	_go(w, "d10")
	w.bells.strike(w, "bell_d10b")
	_run(w, 3.0)
	var r := _room(w, "d10")
	var open := (r["open"] as Dictionary).size()
	check(open > 0, "관이 열렸다")
	var n1 := w.enemies.filter(func(e: Enemy) -> bool: return e.alive).size()
	check(n1 > n0, "일어난 망자")
	w._stash_map()
	w._pending_restore = true
	w.load_map("dungeon_01_f2")
	eq((_room(w, "d10")["open"] as Dictionary).size(), open, "열린 관은 열린 채")
	eq(w.enemies.filter(func(e: Enemy) -> bool: return e.alive).size(), n1, "망자 수가 그대로")
	w.load_map("dungeon_01_f2")
	eq((_room(w, "d10")["open"] as Dictionary).size(), 0, "새로 들어오면 관이 다시 닫혀 있다")


## 문지기의 방에는 관에서 나온 망자가 없다.
func test_boss_room_is_his_alone() -> void:
	var w := _world("dungeon_01_f2")
	var at := Vector2.ZERO
	for e in w.enemies:
		if e.rank == "boss":
			at = e.pos
	check(at != Vector2.ZERO, "문지기가 있다")
	eq(w.enemies.filter(func(e: Enemy) -> bool: return e.rank != "boss" and e.pos.distance_to(at) < 22.0).size(), 0, "곁에 망자가 없다")
	check(_room(w, "d13").is_empty(), "벽의 관은 열리지 않는다")
