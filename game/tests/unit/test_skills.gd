extends TestCase
## 임시 스킬 Q·W·E·R·F(g1.3.41, balance skills): 모양대로 맞힘, 룬빛 값, 재사용 대기, 돌진 거리, 함성 강화.


func _world() -> World:
	return World.new(default_data(), 1, "test_open")


func _cmd(cursor: Vector2, key: StringName = &"") -> PlayerCmd:
	var c := PlayerCmd.new()
	c.cursor = cursor
	if key != &"":
		c.presses[key] = true
	return c


func _run(w: World, cmd: PlayerCmd, seconds: float) -> Array[Dictionary]:
	var evs: Array[Dictionary] = []
	var n := int(seconds / w.dt)
	for i in n:
		w.step(cmd)
		cmd.clear_presses()
		for e in w.events.drain():
			evs.append(e)
	return evs


func _count(evs: Array[Dictionary], kind: StringName) -> int:
	var n := 0
	for e in evs:
		if e["kind"] == kind:
			n += 1
	return n


func _dummy(w: World, at: Vector2) -> Enemy:
	var e := w.add_enemy("dummy", at)
	e.aggro = 0.0
	return e


func test_skill_q_line_front_only_and_costs() -> void:
	var w := _world()
	var p := w.player.pos
	var front := _dummy(w, p + Vector2(5.5, 0.6))
	var side := _dummy(w, p + Vector2(2.0, 3.0))
	var back := _dummy(w, p + Vector2(-3.0, 0))
	var r0 := w.player.rune
	var evs := _run(w, _cmd(p + Vector2(6, 0), &"skill_q"), 1.0)
	check(_count(evs, &"skill_strike") == 1, "Q 한 번 = 판정 한 번")
	check(front.hp < front.hp_max, "앞으로 뻗은 띠 안(5.5m 앞)의 적을 맞힌다")
	check(side.hp == side.hp_max, "띠 옆(3m 비껴 선) 적은 안 맞는다")
	check(back.hp == back.hp_max, "뒤의 적은 안 맞는다")
	check(is_equal_approx(w.player.rune, r0 - 20.0), "룬빛 20을 쓴다")
	evs = _run(w, _cmd(p + Vector2(6, 0), &"skill_q"), 1.0)
	check(_count(evs, &"skill_strike") == 0, "재사용 대기(3초) 중엔 다시 안 나간다")


func test_skill_low_rune_fails() -> void:
	var w := _world()
	var p := w.player.pos
	w.player.rune = 10.0
	var evs := _run(w, _cmd(p + Vector2(3, 0), &"ult"), 1.2)
	check(_count(evs, &"skill_strike") == 0, "룬빛 60이 없으면 룬 폭발이 안 나간다")
	check(w.player.skill_fail_n == 1 and w.player.skill_fail == &"ult", "못 쓴 것을 화면에 알린다")
	check(is_equal_approx(w.player.rune, 10.0), "룬빛을 쓰지 않는다")
	check(w.player.act == Player.Act.FREE, "멈칫하지 않고 그대로 움직일 수 있다")


func test_skill_e_dashes_and_hits_path() -> void:
	var w := _world()
	var p := w.player.pos
	var mid := _dummy(w, p + Vector2(3.5, 0.5))
	var evs := _run(w, _cmd(p + Vector2(10, 0), &"skill_e"), 0.7)
	var moved := w.player.pos.x - p.x
	check(moved > 5.5 and moved < 7.6, "E는 약 7m 돌진한다 (%.2fm)" % moved)
	check(mid.hp < mid.hp_max, "돌진해 지나온 길의 적을 벤다")
	check(_count(evs, &"skill_strike") == 1, "판정 한 번")


func test_skill_w_spins_twice_all_around() -> void:
	var w := _world()
	var p := w.player.pos
	var back := _dummy(w, p + Vector2(-2.2, 0))
	var evs := _run(w, _cmd(p + Vector2(3, 0), &"skill_w"), 1.0)
	var n := 0
	for e in evs:
		if e["kind"] == &"hit" and e.get("skill", &"") == &"skill_w":
			n += 1
	check(n == 2, "회전베기는 두 번 맞힌다(%d)" % n)
	check(back.hp < back.hp_max, "뒤에 선 적도 맞는다")


func test_skill_r_buff_and_gain() -> void:
	var w := _world()
	var p := w.player.pos
	var r0 := w.player.rune
	_run(w, _cmd(p + Vector2(3, 0), &"skill_r"), 0.6)
	check(w.player.buff_t > 7.0, "함성 강화가 8초 걸린다")
	check(is_equal_approx(w.player.dmg_mul(), 1.3), "강화 중 공격력 ×1.3")
	check(is_equal_approx(w.player.rune, minf(r0 + 30.0, w.player.rune_max)), "룬빛 30을 채운다")
	_run(w, _cmd(p + Vector2(3, 0)), 8.0)
	check(is_equal_approx(w.player.dmg_mul(), 1.0), "8초 뒤 강화가 풀린다")


func test_ult_hits_all_around() -> void:
	var w := _world()
	var p := w.player.pos
	w.player.rune = 100.0
	var ds: Array[Enemy] = []
	for k in 4:
		ds.append(_dummy(w, p + Vector2.from_angle(float(k) * PI * 0.5) * 3.5))
	var far := _dummy(w, p + Vector2(0, 8))
	_run(w, _cmd(p + Vector2(3, 0), &"ult"), 1.2)
	var all_hit := true
	for d in ds:
		all_hit = all_hit and d.hp < d.hp_max
	check(all_hit, "둘레 3.5m 네 방향 적을 모두 맞힌다")
	check(far.hp == far.hp_max, "8m 밖은 안 맞는다")
	check(w.player.skill_cd[&"ult"] > 10.0, "재사용 대기 12초")


func test_skill_cancels_attack_recovery() -> void:
	var w := _world()
	var p := w.player.pos
	var c := PlayerCmd.new()
	c.cursor = p + Vector2(3, 0)
	c.attack_pressed = true
	_run(w, c, 0.5)
	check(w.player.act == Player.Act.ATTACK or w.player.act == Player.Act.FREE, "베는 중")
	var evs := _run(w, _cmd(p + Vector2(3, 0), &"skill_w"), 0.8)
	check(_count(evs, &"skill_strike") >= 1, "베기 뒤 바로 스킬로 이어진다")
