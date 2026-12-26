extends TestCase
## 네 칸 차례·단계(g1.3.230)와 그 싸움에만 있는 규칙(BossRules): 드랄의 담·교대 나팔·무너지는 옥탑·세워 둔 문짝,
## 빚 받는 네드의 끝자리, 촛농 사제의 굳은 촛농. 성훈 님 12-22 「너무 짧은 타임이면 그것마저도 싱거울 수 있어」 → 단계는 건너뛰지 못한다.


func _world(map_id := "bulwark_top") -> World:
	World.spawn_default = false
	var w := World.new(default_data(), 7, map_id)
	w.player.hp_max = 1e7
	w.player.hp = 1e7
	return w


func _drall(w: World, at := Vector2.ZERO) -> Enemy:
	var e := w.add_enemy("gatebearer", at)
	e.apply_rank("boss", w.data.section("spawn"), "")
	w.give_moves(e)
	e.wake()
	return e


func _named(w: World, nid: String, at: Vector2) -> Enemy:
	var nd := w.data.section("named")
	var foe: Dictionary = nd["foes"][nid]
	var e := w.add_enemy(str(foe["kind"]), at)
	e.apply_named(nid, foe, nd["tiers"][str(foe["tier"])])
	w.give_moves(e)
	e.wake()
	return e


func _run(w: World, sec: float, each := Callable()) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in roundi(sec / w.dt):
		if each.is_valid():
			each.call()
		w.step(PlayerCmd.new())
		out.append_array(w.events.drain())
	return out


func _of(evs: Array[Dictionary], kind: StringName) -> Array[Dictionary]:
	return evs.filter(func(ev: Dictionary) -> bool: return ev["kind"] == kind)


## 차례표가 쓰는 기술이 다 그 몸의 기술 묶음에 있고, 단계 문턱은 내려가기만 한다. 큰 것 뒤의 틈이 보통 틈보다 길다.
const BOSS_MAP := {"gatekeeper": "dungeon_01", "morc": "dungeon_02", "colossus": "dungeon_03", "rift_mother": "rift_01", "crystal_predator": "rift_02", "lampkeeper": "monastery_01",
	"kinan_rope": "seal_01", "gate_warden": "seal_01", "swarm_mother": "rift_04", "ember_eater": "rift_03", "root_mother": "spring_01", "cathedral_guardian": "cathedral_04", "fort_lord": "fort_01", "aque_eater": "aqueduct_01", "shrine_priest": "shrine_02", "lamp_eater": "glim_02", "colossus_41": "foundry_01", "ice_lord": "cistern_01", "bargon": "tomb_01"}


func test_seq_data() -> void:
	var b := default_data().section("boss")
	var nd := default_data().section("named")
	var all := {}
	var defs: Dictionary = (b["moves"] as Dictionary).merged(nd["moves"])   # 네임드는 보스 기술도 쓴다(World.give_moves)
	for k: String in b["seqs"]:
		if not k.begins_with("_"):
			var kit: Variant = b["kits"].get(k, b["kits_by_map"].get(BOSS_MAP.get(k, "")))   # 지도 하나에만 사는 보스는 그 지도의 묶음
			all[k] = [b["seqs"][k], kit, b["moves"]]
	for k: String in nd["foes"]:
		if (nd["foes"][k] as Dictionary).has("seq"):
			all[k] = [nd["foes"][k]["seq"], nd["foes"][k]["moves"], defs]
	check(all.size() >= 4, "차례표 %d" % all.size())
	for k: String in all:
		var last := 2.0
		for ph: Dictionary in all[k][0]["phases"]:
			check(float(ph["at"]) < last, "%s: 문턱이 내려간다" % k)
			last = float(ph["at"])
			var gap: Array = ph.get("gap", all[k][0]["gap"])
			check(float(gap[1]) >= float(gap[0]) * 1.5, "%s: 큰 것 뒤가 더 길다" % k)
			var names: Array = [ph["open"]] if ph.has("open") else []
			for slot: Array in ph["bar"]:
				for c: Array in slot:
					names.append(c[0])
			for n: String in names:
				check((all[k][1] as Array).has(n) and (all[k][2] as Dictionary).has(n), "%s: 차례의 %s가 있다" % [k, n])


## 첫 단계는 밀어치기 → 내려찍기 → (신호·밀어치기) → 달리기 차례로 돈다. 바짝 붙어 서도 멈추지 않는다.
func test_order_and_hugging() -> void:
	var w := _world()
	var e := _drall(w)
	var seen: Array[String] = []
	var n := [e.move_n]
	_run(w, 34.0, func() -> void:
		w.player.place(e.pos + Vector2(e.radius + w.player.radius - 0.02, 0))
		if e.move_n != n[0]:
			n[0] = e.move_n
			seen.append(str(e.move["id"])))
	check(seen.size() >= 6, "붙어 서도 기술을 쓴다 %s" % [seen])
	var bar: Array = e._bar()
	for i in mini(seen.size(), 8):
		var may: Array = (bar[i % bar.size()] as Array).map(func(m: Array) -> String: return str(m[0]))
		check(seen[i] in may, "%d째 = %s(차례 %s)" % [i + 1, seen[i], may])


## 아무리 세게 때려도 단계를 하나씩 거친다.
func test_phases_not_skipped() -> void:
	var w := _world()
	var e := _drall(w)
	w.player.place(Vector2(0, 5))
	var ph: Array[int] = []
	var n := [0]
	var evs := _run(w, 40.0, func() -> void:
		n[0] += 1
		if n[0] % 240 == 0:   # 4초마다 체력 절반짜리를 등 뒤에서
			e.take_hit(e.hp_max * 0.5, Vector2.from_angle(e.facing), 0.0)
		if ph.is_empty() or ph[ph.size() - 1] != e.phase:
			ph.append(e.phase))
	check(ph == [1, 2, 3], "단계 %s" % [ph])
	check(_of(evs, &"boss_phase").size() == 2, "단계 알림 둘")
	check(e.state == Enemy.State.DEAD, "끝까지 가면 쓰러진다")


## 담 뒤에 서면 문짝이 박히고(열림), 두 번 받으면 담이 무너져 길이 트인다.
func test_wedge_in_cover() -> void:
	var w := _world()
	var c: Dictionary = w.rules.covers[0]
	var p: Vector2 = c["pos"]
	var out := (p - w.rules.center).normalized()
	check(not w.nav.walkable(p), "담은 막는다")
	var e := _drall(w, p - out * 5.0)
	w.player.place(p + out * 1.6)
	var hits := 0
	for k in 2:
		e.pos = p - out * 5.0
		e.facing = out.angle()
		e.state = Enemy.State.CHASE
		e._start_move(e._move_def("gate_rush"), w)
		var evs := _run(w, 2.2)
		hits += _of(evs, &"cover_hit").size()
		var g := _of(evs, &"boss_groggy")
		check(g.size() == 1 and str(g[0]["why"]) == "wedge" if not g.is_empty() else false, "%d번째: 박혀서 열린다" % (k + 1))
	check(hits == 2, "담이 두 번 받는다 %d" % hits)
	check(w.nav.walkable(p), "무너진 담은 지나간다")


## 교대 나팔: 3초 전에 룬이 켜지고, 울릴 때 서 있으면 문짝을 내린다. 안 서 있으면 싸움은 그대로 간다.
func test_relay_horn() -> void:
	for there: bool in [true, false]:
		var w := _world()
		var e := _drall(w)
		var evs := _run(w, 41.0, func() -> void:
			w.player.place(w.rules.relay if there else Vector2(-4, 5)))
		var lit := _of(evs, &"relay_lit")
		var bell := _of(evs, &"relay_bell")
		check(lit.size() == 1 and absf(float(lit[0]["in"]) - 3.0) < 0.1, "3초 전에 켜진다")
		check(bell.size() == 1 and bool(bell[0]["took"]) == there and str(bell[0]["text"]) != "", "나팔 한 번 · 교대 %s" % there)
		var open := _of(evs, &"boss_groggy").filter(func(ev: Dictionary) -> bool: return str(ev["why"]) == "relay")
		check(open.size() == (1 if there else 0), "문짝을 내린다 = %s" % there)
		check(e.alive, "살아 있다")


## 옥탑: 가장자리가 무너지면 바깥에 선 사람은 안쪽으로 옮겨진다(떨어져 죽지 않는다). 나가는 계단 쪽은 남는다.
func test_edge_falls() -> void:
	var w := _world()
	var e := _drall(w)
	w.player.place(Vector2(-12.5, 0))
	check(w.nav.walkable(w.player.pos), "처음엔 넓다")
	e.hp = e.hp_max * 0.65
	var evs := _run(w, 3.0)
	check(_of(evs, &"edge_fall").size() == 1, "한 번 무너진다")
	check(w.player.pos.length() <= w.rules.edge_r + 0.6 and w.nav.walkable(w.player.pos), "안쪽 바닥에 선다 %.1f" % w.player.pos.length())
	check(not w.nav.walkable(Vector2(-12.5, 0)), "무너진 곳은 못 간다")
	check(w.nav.walkable(w.map.spawn), "계단 앞은 남는다")
	check(w.nav.find_path(w.player.pos, w.map.spawn).size() > 0, "나가는 길이 있다")


## 세워 둔 문짝: 마지막 단계에 꼭 서고, 큰 휘두르기는 문짝 쪽을 치지 않는다.
func test_planted_door_is_safe_side() -> void:
	var w := _world()
	var e := _drall(w)
	w.player.place(Vector2(0, 4))
	e.phase = 2
	e.hp = e.hp_max * 0.38
	_run(w, 4.0)
	check(w.rules.leaf != Vector2.INF and e.guard.is_empty(), "문짝을 세우고 앞이 열린다")
	check(not w.nav.walkable(w.rules.leaf), "문짝은 막는다")
	var toward := (w.rules.leaf - e.pos).normalized()
	for safe: bool in [true, false]:
		e.state = Enemy.State.CHASE
		e.moves = e.moves.duplicate()
		e._start_move(e._move_def("bar_whirl"), w)
		var spot := e.pos + toward * (e.pos.distance_to(w.rules.leaf) + 1.5) if safe else e.pos - toward * 3.0
		var evs := _run(w, 4.6, func() -> void: w.player.place(spot))
		var hit := _of(evs, &"boss_strike").filter(func(ev: Dictionary) -> bool: return bool(ev["landed"]))
		check((hit.size() == 0) == safe, "문짝 쪽 %s: 맞은 수 %d" % [safe, hit.size()])


## 문짝을 세우다 무릎을 꿇어도 문짝은 남는다.
func test_door_left_when_interrupted() -> void:
	var w := _world()
	var e := _drall(w)
	w.player.place(Vector2(0, 4))
	e.phase = 2
	e.hp = e.hp_max * 0.38
	_run(w, 0.3)
	e.daze("", 3.0)
	_run(w, 0.5)
	check(w.rules.leaf != Vector2.INF, "그 자리에 놓친다")


## 지고 돌아오면 담·바닥·문짝이 처음으로 돌아간다.
func test_reset() -> void:
	var w := _world()
	var e := _drall(w)
	w.player.place(Vector2(0, 4))
	e.phase = 2
	e.hp = e.hp_max * 0.38
	_run(w, 3.0)
	e.pos = e.home
	e.go_home()
	w.player.place(w.map.spawn + (w.map.spawn).normalized() * 3.0)
	_run(w, 1.0, func() -> void: w.player.place(Vector2(200, 200)))
	check(e.hp >= e.hp_max and e.phase == 1 and not e.guard.is_empty(), "보스가 처음으로 %d단계" % e.phase)
	check(w.rules.leaf == Vector2.INF and w.nav.walkable(Vector2(-12.5, 0)) and not w.nav.walkable(w.rules.covers[0]["pos"]), "싸움터가 처음으로")


## 네드: 부른 끝자리만큼만 살이 온다.
func test_ned_counts() -> void:
	var w := _world("test_open")
	var e := _named(w, "xbow_ned", w.player.pos + Vector2(6, 0))
	var asked := {}
	for k in 12:
		e.state = Enemy.State.CHASE
		e._start_move(e._move_def("ned_step"), w)
		var n := e.call_n
		asked[n] = true
		var evs := _run(w, 5.0, func() -> void:
			if e.state != Enemy.State.MOVE:
				e.state = Enemy.State.HURT
				e.hurt_t = 9.0)
		check(_of(evs, &"boss_strike").size() == n, "부른 끝자리 %d = 살 %d" % [n, _of(evs, &"boss_strike").size()])
	check(asked.size() >= 2, "끝자리가 바뀐다 %s" % [asked.keys()])


## 촛농 사제: 촛농이 굳은 자리는 밟아도 되고, 적의 탄을 막는다.
func test_wax_blocks_shots() -> void:
	var w := _world("test_open")
	var e := _named(w, "wax_priest", w.player.pos + Vector2(6, 0))
	var evs := _run(w, 30.0)
	check(_of(evs, &"wax_hard").size() > 0, "굳은 촛농이 남는다")
	check(w.rules.wax.size() > 0, "자리를 안다")
	if w.rules.wax.is_empty():
		return
	var x: Dictionary = w.rules.wax[0]
	check(w.rules.stops_shot(x["pos"]) and not w.rules.stops_shot((x["pos"] as Vector2) + Vector2(30, 0)), "그 위의 탄만 막는다")
	check(e.alive, "살아 있다")


## 이야기를 마친 뒤에야 서는 보스(g1.3.705): 그때 가서 서도 제 이름으로, 싸움 자리의 물건을 다 놓고, 그릇에 가리지 않고 선다.
func test_story_bosses_bring_their_own_things() -> void:
	var things := {"glim_02": "altar", "fort_01": "loads", "aqueduct_01": "pipes", "shrine_02": "altar", "tomb_01": "coffins", "rift_03_f3": "homes"}   # 군체의 어미(rift_04_f3)는 놓는 것 대신 봉인을 쓴다
	World.spawn_default = true
	for id: String in things:
		var w := World.new(default_data(), 3, id)
		check(not w.enemies.any(func(e: Enemy) -> bool: return e.rank == "boss"), id + ": 이야기 전에는 없다")
		preload("res://tests/open_lair.gd").ready(w)
		var b: Enemy = null
		for e in w.enemies:
			if e.rank == "boss":
				b = e
		check(b != null, id + ": 조건을 마치면 선다")
		if b == null:
			continue
		check(b.name == str(w.data.section("enemies")[b.kind]["name"]), "%s: 이름 %s" % [id, b.name])
		check(not (w.rules.get(things[id]) as Array).is_empty(), "%s: %s을 놓는다" % [id, things[id]])
		for it: Dictionary in w.inter.items:
			if str(it["grade"]) == "boss":
				check(bool(it["away"]), id + ": 그릇은 쓰러뜨린 뒤에")
		w.enemies.clear()
		for mk: Dictionary in w.map.markers:
			if str(mk.get("reward", "")) == "boss":
				w.set_flag(str(mk["flag"]))
		w.step(PlayerCmd.new())
		check(w.inter.items.any(func(it: Dictionary) -> bool: return str(it["grade"]) == "boss" and not bool(it.get("away", false))), id + ": 쓰러뜨리면 그릇이 보인다")
	World.spawn_default = false


## 작은 심연의 보스와 싸우는 동안 그 싸움터에는 어둠이 스미지 않는다: 피할 길 없는 피해가 싸움에 얹히면 안 된다(g1.3.763).
func test_no_dark_damage_in_a_boss_fight() -> void:
	for lair: Array in [["ember_eater", "rift_03_f3"], ["swarm_mother", "rift_04_f3"]]:
		var w := _world(str(lair[1]))
		var at := Vector2.INF
		for mk in w.map.markers_of("reward"):
			if str(mk.get("reward", "")) == "boss":
				at = MapDef.marker_pos(mk)
		check(at != Vector2.INF and w.map.dark, "%s: 어두운 싸움터" % lair[1])
		var p := at + Vector2(9.0, 0.0)
		check(not w.in_light(p), "%s: 보스가 없으면 어둠 속" % lair[1])
		var e := w.add_enemy(str(lair[0]), at)
		e.apply_rank("boss", w.data.section("spawn"), "")
		check(not w.in_light(p), "%s: 깨기 전에도 어둠 속" % lair[1])
		e.wake()
		w.step(PlayerCmd.new())
		check(w.in_light(p), "%s: 싸우는 동안 스미지 않는다" % lair[1])
		check(not w.in_light(at + Vector2(45.0, 0.0)) or w.map.markers_of("light").any(func(l: Dictionary) -> bool:
			return MapDef.marker_pos(l).distance_to(at + Vector2(45.0, 0.0)) < 9.0), "%s: 싸움터 밖은 그대로" % lair[1])
