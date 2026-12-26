extends TestCase
## 보스·네임드 기술 패턴(g1.3.110, 성훈 님 12-21 「멍때리다가 한 대 크게 휘두르는 것 말곤 없다」):
## 기술 여럿을 섞어 쓰고, 오래 멍하니 서 있지 않고, 예고가 판정보다 먼저 뜨고, 예고 밖은 안 맞고, 2단계·무력화가 된다.


func _world() -> World:
	return World.new(default_data(), 3, "test_open")


func _boss(w: World, kind := "brute", at := Vector2(7, 0)) -> Enemy:
	var e := w.add_enemy(kind, w.player.pos + at)
	e.apply_rank("boss", w.data.section("spawn"), "시험 보스")
	w.give_moves(e)
	e.wake()
	return e


func _run(w: World, cmd: PlayerCmd, seconds: float) -> Array[Dictionary]:
	var evs: Array[Dictionary] = []
	var n := int(seconds / w.dt)
	for i in n:
		w.step(cmd)
		cmd.clear_presses()
		for e in w.events.drain():
			evs.append(e)
	return evs


func test_moves_data_valid() -> void:
	var b := default_data().section("boss")
	var moves: Dictionary = b["moves"]
	for k: String in (b["kits"] as Dictionary):
		for n: Variant in b["kits"][k]:
			check(moves.has(str(n)), "보스 기술 %s(%s)가 정의돼 있다" % [n, k])
	for n: String in moves:
		var m: Dictionary = moves[n]
		var ok := true
		for st: Dictionary in m.get("strikes", []):
			ok = ok and float(st["t"]) - float(st.get("lead", 0.4)) >= 0.0 and float(st["t"]) <= float(m["time"])
			ok = ok and str(st.get("shape", "circle")) in ["circle", "ring", "cone", "line", "wall"]
		check(ok, "%s: 판정 시간·예고·모양이 기술 안에 맞다" % n)
		check((m.get("anim", []) as Array).size() > 0 and (m.get("anim_claw", []) as Array).size() > 0, "%s: 동작이 있다" % n)
		var mine: Array = m["anim"]
		var claw: Array = m["anim_claw"]
		if mine.size() == 1 and claw.size() == 1 and mine[0][1] == claw[0][1]:   # 결정 포식자는 판정만 늦추고 몸은 옛 빠르기로 남아, 물고 난 0.2초 뒤에 맞았다(g1.3.856)
			check(is_equal_approx(float(mine[0][2]), float(claw[0][2])), "%s: 같은 동작은 같은 빠르기" % n)


func test_boss_mixes_moves_and_never_idles_long() -> void:
	var w := _world()
	w.player.hp_max = 99999.0
	w.player.hp = 99999.0
	var e := _boss(w)
	var used := {}
	var idle := 0.0
	var worst := 0.0
	var c := PlayerCmd.new()
	for i in int(30.0 / w.dt):
		# 주인공은 보스 둘레를 천천히 돈다(가깝고 먼 거리 둘 다)
		var a := float(i) * w.dt * 0.4
		c.cursor = e.pos + Vector2.from_angle(a) * (2.0 if (i / 600) % 2 == 0 else 8.0)
		c.move_held = true
		w.step(c)
		for ev in w.events.drain():
			if ev["kind"] == &"boss_move":
				used[str(ev["move"])] = true
		var busy := e.state == Enemy.State.MOVE or e.speed_now > 0.1
		idle = 0.0 if busy else idle + w.dt
		worst = maxf(worst, idle)
	check(used.size() >= 4, "30초에 기술 4가지 이상 (%s)" % [used.keys()])
	check(worst < 1.2, "1.2초 넘게 멍하니 서 있지 않다 (가장 길게 %.2f초)" % worst)


func test_telegraph_before_strike_and_outside_safe() -> void:
	var w := _world()
	_boss(w, "brute", Vector2(2.5, 0))
	var c := PlayerCmd.new()
	c.cursor = w.player.pos
	var tele_t := -1.0
	var strike_t := -1.0
	for i in int(8.0 / w.dt):
		w.step(c)
		for ev in w.events.drain():
			if ev["kind"] == &"enemy_tele" and tele_t < 0.0:
				tele_t = w.time
			elif ev["kind"] == &"boss_strike" and strike_t < 0.0 and tele_t >= 0.0:
				strike_t = w.time
		if strike_t >= 0.0:
			break
	check(tele_t >= 0.0 and strike_t > tele_t, "예고가 먼저 뜨고 그 뒤에 판정")
	check(strike_t - tele_t >= 0.15, "예고 시간이 피할 만큼 있다 (%.2f초)" % (strike_t - tele_t))
	# 모양 안·밖 판정
	var circle := {"shape": "circle", "center": Vector2.ZERO, "r": 2.0}
	check(World.order_hits(circle, Vector2(1.5, 0), 0.4), "원 안은 맞는다")
	check(not World.order_hits(circle, Vector2(3.0, 0), 0.4), "원 밖은 안 맞는다")
	var ring := {"shape": "ring", "center": Vector2.ZERO, "r0": 3.0, "r": 5.0}
	check(not World.order_hits(ring, Vector2(1.0, 0), 0.4) and World.order_hits(ring, Vector2(4.0, 0), 0.4), "고리는 안쪽이 안전")
	var line := {"shape": "line", "center": Vector2.ZERO, "dir": Vector2.RIGHT, "length": 10.0, "width": 2.0}
	check(World.order_hits(line, Vector2(6, 0.5), 0.4) and not World.order_hits(line, Vector2(6, 2.5), 0.4), "돌진 띠 옆으로 비키면 안 맞는다")


func test_phase_two_roar_and_new_moves() -> void:
	var w := _world()
	w.player.hp_max = 99999.0
	w.player.hp = 99999.0
	var e := _boss(w)
	e.stagger_max = 0.0
	e.hp = e.hp_max * 0.45
	var c := PlayerCmd.new()
	c.cursor = w.player.pos
	var used := {}
	for i in int(25.0 / w.dt):
		var a := float(i) * w.dt * 0.5
		c.cursor = e.pos + Vector2.from_angle(a) * 4.5
		c.move_held = true
		w.step(c)
		for ev in w.events.drain():
			if ev["kind"] == &"boss_move":
				used[str(ev["move"])] = true
	check(e.phase == 2, "체력 절반 아래 = 2단계")
	check(used.has("roar"), "2단계로 넘어갈 때 포효")
	check(used.has("quake") or used.has("erupt"), "2단계 기술(충격파 고리·룬 분출)을 쓴다 (%s)" % [used.keys()])


func test_groggy_after_heavy_damage() -> void:
	var w := _world()
	var e := _boss(w, "brute", Vector2(1.5, 0))
	for k in 12:
		e.take_hit(e.hp_max * 0.03, Vector2.RIGHT, 0.0, 0.5)
		if e.state == Enemy.State.GROGGY:
			break
	check(e.state == Enemy.State.GROGGY, "큰 피해가 쌓이면 무력화")
	var c := PlayerCmd.new()
	c.cursor = w.player.pos
	_run(w, c, 1.0)
	check(e.state == Enemy.State.GROGGY, "무력화 동안은 움직이지 않는다")
	_run(w, c, 2.5)
	check(e.state != Enemy.State.GROGGY, "무력화가 풀린다")


func test_named_uses_small_kit() -> void:
	var w := _world()
	var e := w.add_enemy("brute", w.player.pos + Vector2(6, 0))
	e.apply_rank("named", w.data.section("spawn"), "시험 네임드")
	w.give_moves(e)
	check(e.moves.size() == 3, "네임드는 기술 셋")
	var n := w.add_enemy("husk", w.player.pos + Vector2(-6, 0))
	w.give_moves(n)
	check(n.moves.is_empty(), "일반 몹은 기술 패턴 없음(옛 공격 그대로)")


## g1.3.129(성훈 님 12-21 「보스 다 똑같고 패턴도 똑같다」): 지도마다 그 보스만의 기술 — 기본 묶음에 없는 기술이 둘 이상.
func test_boss_kits_by_map_are_unique() -> void:
	var b := default_data().section("boss")
	var moves: Dictionary = b["moves"]
	var base: Array = b["kits"]["default"]
	var by_map: Dictionary = b["kits_by_map"]
	var seen := {}
	for k: String in by_map:
		if k.begins_with("_"):
			continue
		var own := 0
		for n: Variant in by_map[k]:
			check(moves.has(str(n)), "%s: 기술 %s가 정의돼 있다" % [k, n])
			if not base.has(n) and not seen.has(n):
				own += 1
		for n: Variant in by_map[k]:
			if not base.has(n):
				seen[n] = true
		check(own >= 2, "%s: 이 보스만의 기술 %d개(2개 이상)" % [k, own])


func _kit_boss(w: World, map_id: String, kind := "brute") -> Enemy:
	var e := _boss(w, kind)
	var b := w.data.section("boss")
	e.set_moves(b["moves"], b["kits_by_map"][map_id], b["boss_cfg"])
	return e


func _force(w: World, e: Enemy, id: String) -> void:
	e.move_cd.clear()
	e._start_move(e._move_def(id), w)


## 부른 것이 나오는 모양(g1.3.922): 망자는 부른 이 곁에서 일어나고, 산 짐승은 멀리서 달려와 닿는다.
func _check_who_runs() -> void:
	for kind: String in ["husk", "hound"]:
		var w := _world()
		w.player.hp_max = 99999.0
		w.player.hp = 99999.0
		var e := _boss(w)
		w._boss_act(e, {"do": "summon", "kind": kind, "n": 2, "r": 3.0, "cap": 2})
		var come: Array[Enemy] = []
		for o in w.enemies:
			if o.summoner == e.id:
				come.append(o)
		check(come.size() == 2, kind + ": 둘이 온다")
		for m in come:
			if kind == "husk":
				check(m.state == Enemy.State.RISE and m.pos.distance_to(e.pos) < 6.0, "망자는 곁에서 일어난다")
			else:
				check(m.state != Enemy.State.RISE and m.pos.distance_to(w.player.pos) > 8.0, "들개는 멀리서 온다 (%.1f m)" % m.pos.distance_to(w.player.pos))
		var c := PlayerCmd.new()
		c.cursor = w.player.pos
		var near := 99.0
		for i in int(8.0 / w.dt):
			w.step(c)
			w.events.drain()
			for m in come:
				near = minf(near, m.pos.distance_to(w.player.pos))
		check(near < 4.0, kind + ": 주인공에게 닿는다 (%.1f m)" % near)


## 부르기: 졸개가 곁에 나오고(최대 cap), 순간이동: 상대 뒤로, 갈고리: 맞으면 끌려옴, 남는 장판: 여러 번 판정.
func test_boss_new_mechanics() -> void:
	var w := _world()
	w.player.hp_max = 99999.0
	w.player.hp = 99999.0
	var c := PlayerCmd.new()
	c.cursor = w.player.pos
	var e := _boss(w)
	var bs := w.data.section("boss")
	e.set_moves(bs["moves"], ["grave_call", "smash"], bs["boss_cfg"])   # 문지기에게서 뺀 기술(g1.3.241) — 부르기 규칙은 그대로 본다
	_force(w, e, "grave_call")
	_run(w, c, 2.2)
	var adds := 0
	for o in w.enemies:
		if o.summoner == e.id:
			adds += 1
	check(adds == 3, "망자 부르기: 졸개 3 (%d)" % adds)
	_force(w, e, "grave_call")
	_run(w, c, 2.2)
	adds = 0
	for o in w.enemies:
		if o.summoner == e.id and o.state != Enemy.State.DEAD:
			adds += 1
	check(adds == 5, "부르기 최대 5 (%d)" % adds)
	_check_who_runs()
	# 순간이동
	var w2 := _world()
	w2.player.hp_max = 99999.0
	w2.player.hp = 99999.0
	var e2 := _boss(w2)
	e2.set_moves(bs["moves"], ["rift_blink", "smash"], bs["boss_cfg"])   # 균열의 어미에게서 뺀 기술(g1.3.245) — 순간이동 규칙은 그대로 본다
	e2.teleport(w2.player.pos + Vector2(9, 0))
	_force(w2, e2, "rift_blink")
	var evs := _run(w2, c, 0.7)
	var blinked := false
	for ev in evs:
		blinked = blinked or ev["kind"] == &"enemy_blink"
	check(blinked and e2.pos.distance_to(w2.player.pos) < 4.0, "균열 넘어 베기: 상대 곁으로 순간이동 (%.1fm)" % e2.pos.distance_to(w2.player.pos))
	# 갈고리
	var w3 := _world()
	w3.player.hp_max = 99999.0
	w3.player.hp = 99999.0
	var e3 := _kit_boss(w3, "dungeon_02", "slaver")
	e3.set_moves(bs["moves"], ["chain_hook", "smash"], bs["boss_cfg"])   # 482: 적은 주인공을 끌어당기지 않는다
	e3.teleport(w3.player.pos + Vector2(7, 0))
	var p0 := w3.player.pos
	_force(w3, e3, "chain_hook")
	_run(w3, c, 1.0)
	check(w3.player.pos.distance_to(p0) < 0.1, "사슬 내리박기: 맞아도 끌려오지 않음 (%.1fm 옮겨짐)" % w3.player.pos.distance_to(p0))
	for group: String in ["boss", "named"]:
		var moves: Dictionary = default_data().section(group)["moves"]
		for id: String in moves:
			for st: Dictionary in moves[id].get("strikes", []) + moves[id].get("after", []):
				check(not st.has("pull"), "%s: 끌어당기는 판정이 없다" % id)
	# 남는 장판
	var w4 := _world()
	w4.player.hp_max = 99999.0
	w4.player.hp = 99999.0
	var e4 := _boss(w4)
	e4.set_moves(bs["moves"], ["void_pool", "smash"], bs["boss_cfg"])   # 균열의 어미에게서 뺀 기술(g1.3.245) — 남는 장판 규칙은 그대로 본다
	_force(w4, e4, "void_pool")
	var ev4 := _run(w4, c, 5.0)
	var strikes := 0
	for ev in ev4:
		if ev["kind"] == &"boss_strike":
			strikes += 1
	check(strikes >= 12, "공허 웅덩이: 남아서 여러 번 판정 (%d)" % strikes)


## g1.3.143(성훈 님 「보스 패턴이 너무 빠르다」): 다섯 지도 보스 모두 — 예고는 판정보다 0.8초 이상 먼저,
## 기술이 끝나고 다음 기술까지 평균 1.3초 이상 숨 돌릴 틈(쉬는 동안엔 옆걸음이라 멍하니 서 있지는 않음).
func test_boss_pacing_leaves_room() -> void:
	var bb := default_data().section("boss")
	for map_id: String in (bb["kits_by_map"] as Dictionary):
		if map_id.begins_with("_"):
			continue
		var w := _world()
		w.player.hp_max = 99999.0
		w.player.hp = 99999.0
		var e := _boss(w)
		e.set_moves(bb["moves"], bb["kits_by_map"][map_id], bb["boss_cfg"])
		e.hp_max *= 50.0
		e.hp = e.hp_max
		e.stagger_max = e.hp_max * 9.0
		var min_delay := 99.0
		var rests: Array[float] = []
		var rest := 0.0
		var was_move := false
		var c := PlayerCmd.new()
		for i in int(40.0 / w.dt):
			w.step(c)
			for ev in w.events.drain():
				if ev["kind"] == &"enemy_tele" and int(ev["id"]) == e.id and float(ev["o"].get("linger_left", 0.0)) <= 0.0 and not bool(ev["o"].get("lingering", false)):
					min_delay = minf(min_delay, float(ev["o"]["delay"]))
			var mv := e.state == Enemy.State.MOVE
			if mv and not was_move and rest > 0.0:
				rests.append(rest)
			rest = 0.0 if mv else rest + w.dt
			was_move = mv
		var avg := 0.0
		for r in rests:
			avg += r
		avg /= maxf(float(rests.size()), 1.0)
		check(min_delay >= 0.8, "%s 보스 예고가 가장 짧아도 %.2f초 ≥ 0.8초" % [map_id, min_delay])
		check(rests.size() >= 4 and avg >= 1.3, "%s 보스 기술 사이 평균 %.2f초 ≥ 1.3초(%d번)" % [map_id, avg, rests.size()])


## 지적 14번: 네임드는 몸마다 다른 기술 묶음, 돌진·부채꼴은 몸집에 맞게(돌진 5m 이하·부채꼴 120° 이하).
func test_named_kits_fit_body() -> void:
	var b := default_data().section("boss")
	var kits: Dictionary = b["named_kits"]
	var moves: Dictionary = b["moves"]
	var seen := {}
	for kind: String in kits:
		if kind.begins_with("_"):
			continue
		seen[str(kits[kind])] = true
		for mname: Variant in kits[kind]:
			var mv: Dictionary = moves[str(mname)]
			for l: Variant in mv.get("lunges", []):
				check(float((l as Array)[2]) <= 5.0, "%s %s 내딛기 %.1fm ≤ 5" % [kind, mname, float((l as Array)[2])])
			for s: Variant in mv["strikes"]:
				if str((s as Dictionary).get("shape", "")) == "cone":
					check(float((s as Dictionary)["angle"]) <= 120.0, "%s %s 부채꼴 %d° ≤ 120" % [kind, mname, int((s as Dictionary)["angle"])])
	check(seen.size() >= 3, "네임드 기술 묶음이 몸마다 다르다(%d가지)" % seen.size())
	var w := World.new(default_data(), 1, "ash_01")
	var names := {}
	for e in w.enemies:
		if e.rank == "named":
			check(not names.has(e.name), "한 지도에 같은 이름 네임드 둘 없음: %s" % e.name)
			names[e.name] = true
