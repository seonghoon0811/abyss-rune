extends TestCase
## 손 스킬 Q·W·E·R·F(g1.3.53, balance skills): 모양대로 맞힘(부채꼴·지나온 길·원·2초 회오리), 룬빛 값,
## 재사용 대기, 돌진·도약 거리, 기절·띄움, 룬 해방의 늦은 두 번째 폭발.


func _world() -> World:
	var w := World.new(default_data(), 1, "test_open")
	w.player.rune_regen = 0.0   # 룬빛 값을 정확히 세는 시험(서서히 회복 g1.3.101은 test_player_regen이 본다)
	return w


func _cmd(cursor: Vector2, key: StringName = &"", hold := false) -> PlayerCmd:
	var c := PlayerCmd.new()
	c.cursor = cursor
	if key != &"":
		c.presses[key] = true
		if hold:
			c.holds[key] = true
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


func _hits_of(evs: Array[Dictionary], key: StringName) -> int:
	var n := 0
	for e in evs:
		if e["kind"] == &"hit" and e.get("skill", &"") == key:
			n += 1
	return n


func _dummy(w: World, at: Vector2) -> Enemy:
	var e := w.add_enemy("dummy", at)
	e.aggro = 0.0
	return e


func test_q_whirlwind_spins_two_seconds_on_one_press() -> void:
	# g1.3.80 성훈 님 12-17 18:02: 한 번 누르면 2초 돈다, 룬빛은 처음 한 번만
	var w := _world()
	var p := w.player.pos
	w.player.rune = 100.0
	var a := _dummy(w, p + Vector2(2.0, 0))
	var b := _dummy(w, p + Vector2(-2.0, 0.5))
	var far := _dummy(w, p + Vector2(0, 6.0))
	var c := _cmd(p, &"skill_q")   # 누르고 있지 않음 — 한 번 누름
	var evs := _run(w, c, 1.0)
	check(w.player.act == Player.Act.SKILL, "한 번 누르면 손을 떼도 계속 돈다")
	var n := _count(evs, &"skill_strike")
	check(n >= 4 and n <= 6, "1초에 판정 약 5번 (%d)" % n)
	check(a.hp < a.hp_max and b.hp < b.hp_max, "앞뒤 둘레 적을 모두 벤다")
	check(far.hp == far.hp_max, "6m 밖은 안 맞는다")
	var def: Dictionary = w.player.skills[&"skill_q"]
	check(absf((100.0 - w.player.rune) - float(def["cost"])) < 0.01, "룬빛은 처음 한 번만 쓴다 (%.1f)" % (100.0 - w.player.rune))
	evs.append_array(_run(w, c, 1.25))   # g1.3.109: 감았다 풀기(0.2초) 뒤 2초 → 2.2초에 끝
	check(w.player.act != Player.Act.SKILL, "약 2초 돌고 멈춘다")
	var total := _count(evs, &"skill_strike")
	check(total >= 9 and total <= 11, "2초 동안 판정 약 10번 (%d)" % total)


func test_q_whirlwind_moves_toward_cursor_at_full_speed() -> void:
	var w := _world()
	var p := w.player.pos
	w.player.rune = 100.0
	_run(w, _cmd(p + Vector2(8, 0), &"skill_q"), 1.0)
	var moved := w.player.pos.x - p.x
	var expect := w.player.speed * float(w.player.skills[&"skill_q"]["move_k"])
	check(float(w.player.skills[&"skill_q"]["move_k"]) >= 1.0, "도는 동안 걸음이 느려지지 않는다")
	check(moved > expect * 0.6 and moved < expect * 1.1, "도는 동안 커서 쪽으로 걷는다 (%.2fm)" % moved)


func test_q_needs_cost_and_dash_cancels() -> void:
	var w := _world()
	var p := w.player.pos
	var def: Dictionary = w.player.skills[&"skill_q"]
	w.player.rune = float(def["cost"]) - 1.0
	_run(w, _cmd(p, &"skill_q"), 0.2)
	check(w.player.act != Player.Act.SKILL, "룬빛이 모자라면 못 쓴다")
	var w2 := _world()
	w2.player.rune = 100.0
	_run(w2, _cmd(w2.player.pos, &"skill_q"), 0.5)
	var c := _cmd(w2.player.pos + Vector2(5, 0), &"dash")
	_run(w2, c, 0.1)
	check(w2.player.act != Player.Act.SKILL, "도는 중에도 대시로 끊는다")


func test_w_execute_sweeps_300_and_resets_on_kill() -> void:
	var w := _world()
	var p := w.player.pos
	var front := _dummy(w, p + Vector2(3.0, 0.5))
	var side := _dummy(w, p + Vector2(-0.6, 3.2))     # 옆·조금 뒤(100°) — 300° 안
	var back := _dummy(w, p + Vector2(-3.2, 0.0))     # 바로 뒤 — 빈 60° 안
	var far := _dummy(w, p + Vector2(6.5, 0.0))
	var evs := _run(w, _cmd(p + Vector2(6, 0), &"skill_w"), 1.1)
	check(_count(evs, &"skill_strike") == 1, "W 한 번 = 판정 한 번")
	check(front.hp < front.hp_max and side.hp < side.hp_max, "앞·옆까지 300°를 벤다")
	check(back.hp == back.hp_max, "바로 뒤(빈 60°)는 안 맞는다")
	check(far.hp == far.hp_max, "4.4m 밖은 안 맞는다")
	check(float(w.player.skill_cd[&"skill_w"]) > 4.0, "못 쓰러뜨리면 재사용 대기 그대로")
	# 약한 적을 쓰러뜨리면 재사용 대기가 바로 풀린다
	var w2 := _world()
	var p2 := w2.player.pos
	var weak := _dummy(w2, p2 + Vector2(2.5, 0.0))
	weak.hp = 1.0
	weak.respawn = -1.0
	var evs2 := _run(w2, _cmd(p2 + Vector2(6, 0), &"skill_w"), 1.1)
	check(weak.state == Enemy.State.DEAD, "약한 적은 쓰러진다")
	check(float(w2.player.skill_cd[&"skill_w"]) <= 0.01, "쓰러뜨리면 재사용 대기가 풀린다")
	var reset := false
	for e: Dictionary in evs2:
		if e["kind"] == &"skill_strike" and bool(e.get("reset", false)):
			reset = true
	check(reset, "화면에 알리는 표시(reset)가 사건에 실린다")


func test_e_ash_bulwark_guards_then_counters() -> void:
	# g1.3.115 파수꾼 E 잿빛 방벽(직업 기준서 v2): 0.8초 버팀(피해 −70%) → 둘레 받아치기, 버틴 만큼 세짐
	var w := _world()
	var p := w.player.pos
	var near := _dummy(w, p + Vector2(2.5, 1.0))
	var far := _dummy(w, p + Vector2(6.0, 0))
	var r0 := w.player.rune
	var evs := _run(w, _cmd(p + Vector2(3, 0), &"skill_e"), 0.3)
	check(w.player.guarding(), "누르면 버틴다")
	var hp0 := w.player.hp
	w.player.take_hit(20.0)
	check(is_equal_approx(hp0 - w.player.hp, 20.0 * w.player.growth.early_hurt_k() * 0.3 * (1.0 - w.player.ember_guard * w.player.ember_max)), "버티는 동안 피해 −70%%(불씨 감쇠 포함, %.2f)" % (hp0 - w.player.hp))
	check(w.player.embers == w.player.ember_max, "버티며 맞으면 불씨가 가득 찬다")
	check(w.player.guard_hits == 1, "버틴 수를 센다")
	evs.append_array(_run(w, _cmd(p + Vector2(3, 0)), 0.9))
	check(_count(evs, &"skill_strike") == 1, "끝에 받아치기 한 번")
	check(near.hp < near.hp_max, "둘레 3.4m 적을 받아친다")
	check(far.hp == far.hp_max, "6m 밖은 안 맞는다")
	check(not w.player.guarding(), "버팀이 끝난다")
	check(w.player.rune > r0, "룬빛이 조금 찬다(쓰지 않음)")
	# 맞지 않고 받아친 것보다 버틴 받아치기가 세다
	var w2 := _world()
	var p2 := w2.player.pos
	var n2 := _dummy(w2, p2 + Vector2(2.5, 1.0))
	_run(w2, _cmd(p2 + Vector2(3, 0), &"skill_e"), 1.2)
	check(near.hp_max - near.hp > n2.hp_max - n2.hp, "버틴 받아치기가 더 세다 (%.1f > %.1f)" % [near.hp_max - near.hp, n2.hp_max - n2.hp])
	evs = _run(w2, _cmd(p2 + Vector2(3, 0), &"skill_e"), 0.5)
	check(not w2.player.guarding(), "재사용 대기 중엔 다시 안 나간다")


func test_embers_fill_burn_and_cool() -> void:
	# g1.3.115 불씨: 맞히면 1씩(최대 5), 무거운 기술이 다 태워 피해↑, 가진 동안 받는 피해↓, 싸움을 멈추면 식는다
	var w := _world()
	var pl := w.player
	check(pl.ember_max == 5, "파수꾼은 불씨 5칸")
	pl.add_ember(9)
	check(pl.embers == 5, "최대 5")
	var hp0 := pl.hp
	pl.take_hit(10.0)
	check(is_equal_approx(hp0 - pl.hp, 10.0 * pl.growth.early_hurt_k() * (1.0 - 0.03 * 5)), "불씨 5개 = 받는 피해 −15%%")
	var p := pl.pos
	_dummy(w, p + Vector2(2.0, 0))
	pl.rune = 100.0
	_run(w, _cmd(p + Vector2(2, 0), &"skill_w"), 0.1)
	check(pl.embers == 0 and pl.burned == 5, "무거운 기술이 불씨를 다 태운다")
	check(is_equal_approx(pl.burn_k, 1.0 + 0.12 * 5), "태운 만큼 피해 배수(×1.6)")
	var w2 := _world()
	w2.player.add_ember(3)
	_run(w2, _cmd(w2.player.pos), 6.0 + 1.5 * 3 + 0.3)
	check(w2.player.embers == 0, "싸움을 멈추면 식는다")
	var w3 := World.new(default_data(), 1, "test_open")
	w3.set_class("hunter")
	w3.player.add_ember(3)
	check(w3.player.embers == 0, "길잡이엔 불씨가 없다")


func test_q_whirl_leaves_fire_trail() -> void:
	var w := _world()
	var p := w.player.pos
	w.player.rune = 100.0
	_run(w, _cmd(p + Vector2(8, 0), &"skill_q"), 1.5)
	var fires := 0
	for z in w.combat.zones:
		if String(z.get("kind", "")) == "fire":
			fires += 1
	check(fires >= 2, "잿불 회오리가 지나간 자리에 불길을 남긴다 (%d)" % fires)


func test_r_leap_lands_at_cursor_and_slams() -> void:
	var w := _world()
	var p := w.player.pos
	var land := p + Vector2(5.0, 0)
	var near := _dummy(w, land + Vector2(2.5, 0.5))
	var far := _dummy(w, land + Vector2(0, 6.0))
	var r0 := w.player.rune
	var evs := _run(w, _cmd(land, &"skill_r"), 0.8)
	check(w.player.pos.distance_to(land) < 0.5, "커서 자리에 내린다 (%.2fm)" % w.player.pos.distance_to(land))
	check(near.hp < near.hp_max, "내린 자리 둘레를 친다")
	check(far.hp == far.hp_max, "6m 밖은 안 맞는다")
	check(_count(evs, &"skill_strike") == 1, "판정 한 번(내릴 때)")
	check(w.player.rune > r0, "룬빛이 조금 찬다")
	var w2 := _world()
	var p2 := w2.player.pos
	_run(w2, _cmd(p2 + Vector2(30, 0), &"skill_r"), 0.8)
	check(w2.player.pos.distance_to(p2) < 7.6, "최대 7.5m까지만 뛴다")


## g1.3.294: 벽·담 쪽으로 도약해도 한 프레임에 훌쩍 건너뛰지 않고, 벽 너머로 넘어가지 않는다(들판 지도 여러 자리·여러 쪽).
func test_r_leap_never_teleports() -> void:
	var worst := 0.0
	var crossed := 0
	var blocked := 0
	var w := World.new(default_data(), 1, "field_01")
	var home := w.player.pos
	w.enemies.clear()
	for seed_i in 60:
		w.player.rune = 100.0
		for k: StringName in w.player.skill_cd:
			w.player.skill_cd[k] = 0.0
		var ang := seed_i * 2.399
		var spot := w.nav.nearest_walkable(home + Vector2.from_angle(ang) * (4.0 + seed_i * 0.6), 6.0)
		if spot == Vector2.INF:
			continue
		w.player.pos = spot
		var to := spot + Vector2.from_angle(ang * 1.7) * 7.0
		if not w.nav.line_clear(spot, to):
			blocked += 1
		var last := spot
		for i in 60:
			w.step(_cmd(to, &"skill_r") if i == 0 else _cmd(to))
			worst = maxf(worst, w.player.pos.distance_to(last))
			last = w.player.pos
		if w.nav.path_length(spot, last) > 16.0:
			crossed += 1
	check(blocked >= 10, "막힌 쪽으로 뛴 경우가 충분 (%d)" % blocked)
	check(worst < 0.55, "한 프레임에 가장 멀리 %.2fm" % worst)
	eq(crossed, 0, "벽 너머로 넘어간 적 없음")


func test_ult_cleave_then_delayed_blast() -> void:
	var w := _world()
	var p := w.player.pos
	w.player.rune = 100.0
	var front := _dummy(w, p + Vector2(4.0, 0.5))
	var blast_only := _dummy(w, p + Vector2(3.4, 3.6))   # 부채꼴(70°) 밖, 두 번째 폭발(앞 3.4m · 반지름 4.4) 안
	var back := _dummy(w, p + Vector2(-4.0, 0))
	var evs := _run(w, _cmd(p + Vector2(6, 0), &"ult"), 0.9)
	check(front.hp < front.hp_max, "내려벤 부채꼴 안 적을 맞힌다")
	check(blast_only.hp == blast_only.hp_max, "두 번째 폭발 전엔 옆 적이 멀쩡하다")
	evs = _run(w, _cmd(p + Vector2(6, 0)), 0.7)
	check(_count(evs, &"delayed_strike") == 1, "늦게 한 번 더 터진다")
	for e in evs:
		if e["kind"] == &"delayed_strike":
			check(str(e.get("sub", "")) == "then", "늦은 판정 종류가 사건 이름에 덮이지 않는다(화면이 then 폭발을 그림)")
	check(blast_only.hp < blast_only.hp_max, "두 번째 폭발이 둘레를 친다")
	check(back.hp == back.hp_max, "뒤 4m 적은 안 맞는다")
	check(w.player.skill_cd[&"ult"] > 10.0, "재사용 대기 12초")


func test_skill_low_rune_fails() -> void:
	var w := _world()
	var p := w.player.pos
	w.player.rune = 10.0
	var evs := _run(w, _cmd(p + Vector2(3, 0), &"ult"), 1.2)
	check(_count(evs, &"skill_strike") == 0, "룬빛 60이 없으면 룬 해방이 안 나간다")
	check(w.player.skill_fail_n == 1 and w.player.skill_fail == &"ult", "못 쓴 것을 화면에 알린다")
	check(is_equal_approx(w.player.rune, 10.0), "룬빛을 쓰지 않는다")
	check(w.player.act == Player.Act.FREE, "멈칫하지 않고 그대로 움직일 수 있다")


func test_skill_cancels_attack_recovery() -> void:
	var w := _world()
	var p := w.player.pos
	var c := PlayerCmd.new()
	c.cursor = p + Vector2(3, 0)
	c.attack_pressed = true
	_run(w, c, 0.5)
	check(w.player.act == Player.Act.ATTACK or w.player.act == Player.Act.FREE, "베는 중")
	var evs := _run(w, _cmd(p + Vector2(3, 0), &"skill_e"), 1.0)
	check(_count(evs, &"skill_strike") >= 1, "베기 뒤 바로 스킬로 이어진다")


## QA 12-21 #6 「가까이 있는 장판은 그냥 맞게 됨」: 회피(Space)는 느린 스킬의 첫 순간에도 끊고 나가며 무적이 붙는다(직업 셋 모두).
func test_dodge_cancels_skill_windup_any_class() -> void:
	for cid: String in ["berserker", "hunter", "mage"]:
		var w := _world()
		w.set_class(cid)
		w.player.rune = 200.0
		var p := w.player.pos
		_run(w, _cmd(p + Vector2(5, 0), &"skill_r"), 0.05)
		check(w.player.act == Player.Act.SKILL, "%s R 시작" % cid)
		_run(w, _cmd(p + Vector2(-5, 0), &"dash"), 0.04)
		check(w.player.act == Player.Act.DASH or w.player.act == Player.Act.FREE, "%s R 시작 순간에도 회피로 끊는다" % cid)
		check(w.player.iframe_t > 0.0 or w.player.act == Player.Act.FREE, "%s 회피 무적" % cid)


## 같은 순간(t)에 판정이 둘인 스킬은 둘 다 나간다(g1.3.148 — 예전엔 마지막 판정만 나가 대일몰 본 폭발·서리 문자 피해·신호탄 첫 피해가 빠졌다).
func test_same_time_strikes_all_fire() -> void:
	for pair: Array in [["mage", &"ult"], ["mage", &"skill_q"], ["hunter", &"skill_w"]]:
		var w := _world()
		w.set_class(str(pair[0]))
		w.player.rune = 200.0
		var key: StringName = pair[1]
		var strikes: Array = (w.player.skills[key] as Dictionary)["strikes"]
		var evs := _run(w, _cmd(w.player.pos + Vector2(4, 0), key), 2.0)
		var seen := {}
		for e in evs:
			if e["kind"] == &"skill_strike" and e["key"] == key:
				seen[int(e["i"])] = true
		check(seen.size() == strikes.size(), "%s %s 판정 %d개 모두(본 것 %s)" % [pair[0], key, strikes.size(), str(seen.keys())])


## 공격 단추를 누른 채 기술을 써도 판정이 나간 뒤에야 끊긴다(g1.3.271 — 점등사 서리 각인·잿불 각인이 터지기 전에 평타로 끊겨 룬빛만 쓰고 아무 일도 없었다).
func test_held_attack_never_cuts_a_skill_before_it_lands() -> void:
	var balance := default_data().balance
	for cid: String in balance["classes"]:
		var arts: Variant = balance["classes"][cid]
		if not arts is Dictionary:
			continue
		for pool: String in ["arts", "letters", "words"]:
			for id: Variant in (arts as Dictionary).get(pool, {}):
				var def: Variant = arts[pool][id]
				if not def is Dictionary or not (def as Dictionary).has("cancel") or not (def as Dictionary).has("strikes"):
					continue
				var last := 0.0
				for sp: Dictionary in def["strikes"]:
					last = maxf(last, float(sp.get("t", 0.0)))
				check(float(def["cancel"]) > last, "%s %s 끊을 수 있는 때 %.2f > 마지막 판정 %.2f" % [cid, id, def["cancel"], last])
	var w := _world()
	w.set_class("mage")
	w.player.rune = 200.0
	var cmd := _cmd(w.player.pos + Vector2(4, 0), &"skill_q")
	cmd.attack_held = true
	var seen := 0
	for e in _run(w, cmd, 1.0):
		if e["kind"] == &"skill_strike" and e["key"] == &"skill_q":
			seen += 1
	check(seen == 2, "공격을 누른 채 쓴 서리 각인도 판정 둘이 나감(본 것 %d)" % seen)


## g1.3.347: 1/60초씩 더한 동작 시간은 0.25초에서 눈금 오차로 두 칸 모두 판정을 건너뛰었다(대검 칼바람 첫 검기가 한 번도 안 나감).
## 판정 시각마다 꼭 한 번 — 0.25초에 첫 검기, 모두 셋.
func test_strike_at_quarter_second_fires_once() -> void:
	var d := default_data()
	d.class_id = "berserker"
	var w := World.new(d, 1, "test_open")
	w.auto_on = false
	w.player.since_fight = 99.0
	var g := w.player.growth
	g.set_open_all(false)
	g.level = 45
	g.learned["kalbaram"] = 1
	check(w.player.equip_skill(&"skill_w", "kalbaram"), "W에 칼바람")
	w.player.rebuild_skills()
	w.player.rune = w.player.rune_max
	var ts: Array = (w.player.skills[&"skill_w"]["strikes"] as Array).map(func(x: Dictionary) -> float: return float(x["t"]))
	check(ts.has(0.25), "첫 검기 0.25초")
	var at: Array[float] = []
	var c := _cmd(w.player.pos + Vector2(6, 0), &"skill_w")
	for i in int(1.5 / w.dt):
		w.step(c)
		c.clear_presses()
		for e in w.events.drain():
			if e["kind"] == &"skill_strike":
				at.append(w.player.act_t)
	eq(at.size(), ts.size(), "판정 시각마다 한 번(%s)" % [at])
	if at.size() > 0:
		near(at[0], 0.25, w.dt + 0.001, "첫 검기가 0.25초에")


## g1.3.350: 장판 틱은 남은 몫을 이어 더해 설계 간격 그대로 — 예전엔 tick으로 다시 놓아 1/60초 눈금만큼 늦어져 0.1초 틱이 0.117초
## (2초에 열일곱~열여덟)였다. 2초 장판에서 틱은 나이 0·tick·2tick… 2초 앞까지(끝 칸은 넣지 않음), 간격은 tick 그대로.
func test_zone_ticks_keep_design_interval() -> void:
	for tk: float in [0.1, 0.25, 0.5, 0.3]:
		var w := _world()
		w.auto_on = false
		var e := _dummy(w, w.player.pos + Vector2(3, 0))
		e.hp_max = 1e6
		e.hp = 1e6
		w.combat.add_zone({"kind": "tick_probe", "r": 5.0, "time": 2.0, "tick": tk, "burn": 2.0, "mul": 0.1}, w.player.pos, "skill", &"skill_w")
		var at: Array[float] = []
		for i in 150:
			w.step(PlayerCmd.new())
			for ev in w.events.drain():
				if ev["kind"] == &"zone_tick":
					at.append(w.time)
		var want := ceili(2.0 / tk - 1e-6)   # 나이 0·tick·2tick… 2초 앞까지(0.3초면 0~1.8초 일곱)
		eq(at.size(), want, "%.2f초 틱: 2초에 %d번" % [tk, want])
		if at.size() >= 3:   # 첫 틱은 놓인 다음 칸(나이 1/60초)이라 둘째부터 잼
			near((at[at.size() - 1] - at[1]) / float(at.size() - 2), tk, 0.001, "%.2f초 틱 간격" % tk)
		World.release_made()
