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
			ok = ok and str(st.get("shape", "circle")) in ["circle", "ring", "cone", "line"]
		check(ok, "%s: 판정 시간·예고·모양이 기술 안에 맞다" % n)
		check((m.get("anim", []) as Array).size() > 0 and (m.get("anim_claw", []) as Array).size() > 0, "%s: 동작이 있다" % n)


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
