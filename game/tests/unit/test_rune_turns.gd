extends TestCase
## 켜진 룬(공격 순번)·화면 밖 공격 막기·빛 끊기(g1.3.216·217)와 타오름·큰 무리(g1.3.227).


## 빛 끊기·타오름은 켜고 본다(들판 어디에 켜 둘지는 balance가 정한다).
func _all_on() -> GameData:
	return data_with({"turns.break_on": true, "kindle.zones": {"ash_04": ["c_town"]}})


func _world() -> World:
	var w := World.new(_all_on(), 7, "test_open")
	w.player.hp_max = 1.0e6
	w.player.hp = 1.0e6
	return w


func _foe(w: World, kind: String, at: Vector2) -> Enemy:
	var e := w.add_enemy(kind, at)
	w.turns.enlist(e)
	return e


func _idle(w: World) -> PlayerCmd:
	var c := PlayerCmd.new()
	c.cursor = w.player.pos
	return c


func _winding(w: World) -> int:
	var n := 0
	for e in w.enemies:
		if e.state == Enemy.State.WINDUP:
			n += 1
	return n


func test_caps_hold_and_everyone_gets_a_turn() -> void:
	var w := _world()
	for i in 14:
		_foe(w, "husk", w.player.pos + Vector2.from_angle(TAU * i / 14.0) * 4.0).wake()
	var most := 0
	var hit_ids := {}
	var cmd := _idle(w)
	for i in int(40.0 / w.dt):
		w.step(cmd)
		most = maxi(most, _winding(w))
		for ev in w.events.drain():
			if ev["kind"] == &"rune_lit":
				hit_ids[ev["id"]] = true
	between(most, 1, 2, "레벨 1: 근접은 함께 둘까지만 켜진다")
	eq(hit_ids.size(), 14, "오래 기다린 적부터라 모두 한 번은 차례가 온다")


func test_no_attack_from_off_screen() -> void:
	var w := _world()
	check(not w.turns.on_screen(w.player.pos + Vector2(5, 5), w.player.pos), "화면 아래로 7m는 밖")
	check(w.turns.on_screen(w.player.pos - Vector2(5, 5), w.player.pos), "화면 위로 7m는 안")
	var e := _foe(w, "xbow", w.player.pos + Vector2(6, 6))
	e.wake()
	var cmd := _idle(w)
	var bad := 0
	var lit := 0
	for i in int(8.0 / w.dt):
		w.step(cmd)
		for ev in w.events.drain():
			if ev["kind"] == &"rune_lit":
				lit += 1
				if not w.turns.on_screen(e.pos, w.player.pos):
					bad += 1
	eq(bad, 0, "화면 밖에서는 켜지지 않는다")
	check(lit >= 1, "화면 안으로 들어와 쏜다")


func test_break_spreads_to_three_neighbours() -> void:
	var w := _world()
	var a := _foe(w, "brute", w.player.pos + Vector2(3, 0))
	a.rank = "normal"
	var foes: Array[Enemy] = []
	for i in 5:
		foes.append(_foe(w, "husk", a.pos + Vector2.from_angle(TAU * i / 5.0) * 1.6))
	a._enter(Enemy.State.WINDUP)
	w.turns.light(a, w)
	for e in foes:
		e.hp_max = 1000.0
		e.hp = 1000.0
	a.hp = 1.0
	w.hit_enemy(a, 5.0, 0.0, Vector2.RIGHT, "combo", &"")
	eq(a.state, Enemy.State.DEAD, "켜진 적이 쓰러졌다")
	var cmd := _idle(w)
	for i in 12:
		w.step(cmd)
	var hurt := 0
	for e in foes:
		if e.hp < 1000.0:
			hurt += 1
			near(1000.0 - e.hp, a.hp_max * 0.35, 0.01, "튄 빛의 피해 = 끊긴 적 최대 생명의 35%")
			eq(e.state, Enemy.State.HURT, "잠깐 묶인다")
	eq(hurt, 3, "가까운 셋에게만 튄다")


func test_no_break_when_not_lit_or_after_strike() -> void:
	var w := _world()
	var a := _foe(w, "husk", w.player.pos + Vector2(3, 0))
	a.hp = 1.0
	w.hit_enemy(a, 5.0, 0.0, Vector2.RIGHT, "combo", &"")
	eq(w.turns.breaks, 0, "꺼진 적은 튀지 않는다")
	var b := _foe(w, "husk", w.player.pos + Vector2(3, 1))
	b._enter(Enemy.State.RECOVER)
	b.hp = 1.0
	w.hit_enemy(b, 5.0, 0.0, Vector2.RIGHT, "combo", &"")
	eq(w.turns.breaks, 0, "이미 친 적도 튀지 않는다")


func test_kindle_rises_cools_and_calls_a_horde() -> void:
	var w := World.new(_all_on(), 7, "ash_04")
	w.player.hp_max = 1.0e6
	w.player.hp = 1.0e6
	var at := w.nav.nearest_walkable(Vector2(1003, -262), 6.0)
	w.player.place(at)
	var cmd := _idle(w)
	w.step(cmd)
	eq(w.zone_id, "c_town", "묻힌 성읍 안")
	w.kindle.add(w.kindle.at_step(1), w)
	eq(w.kindle.step, 1, "1단")
	for i in int(5.5 / w.dt):
		w.step(cmd)
	check(w.kindle.heat < w.kindle.at_step(1), "멈추면 식는다")
	for i in int(40.0 / w.dt):
		w.step(cmd)
	eq(w.kindle.step, 0, "다 식으면 처음으로")
	w.kindle.add(w.kindle.at_step(3), w)
	eq(w.kindle.phase, Kindle.Phase.HUSH, "3단이면 고요")
	var rose := 0
	var most := 0
	var won := false
	for i in int(120.0 / w.dt):
		w.step(cmd)
		var alive := 0
		for e in w.enemies:
			if e.called and e.state != Enemy.State.DEAD:
				alive += 1
				if e.state == Enemy.State.CHASE and i % 40 == 0:
					e.hp = 1.0
					w.hit_enemy(e, 5.0, 0.0, Vector2.RIGHT, "combo", &"")
		most = maxi(most, alive)
		for ev in w.events.drain():
			if ev["kind"] == &"enemy_rise":
				rose += 1
			elif ev["kind"] == &"horde_end":
				won = bool(ev["won"])
		if w.kindle.hordes_won > 0:
			break
	check(rose >= 36, "세 물결이 일어난다(%d)" % rose)
	check(most <= 40, "함께 사는 수의 끝(%d)" % most)
	check(won, "다 쓰러뜨리면 이긴다")
	w.kindle.add(50.0, w)
	eq(w.kindle.heat, 0.0, "이긴 뒤 한동안 쌓이지 않는다")


func test_bank_light_at_lamp() -> void:
	var w := World.new(_all_on(), 7, "ash_04")
	w.player.place(w.nav.nearest_walkable(Vector2(1003, -230), 6.0))
	w.step(_idle(w))
	check(not w.kindle.can_bank(w), "달아오르지 않았으면 옮길 빛이 없다")
	w.kindle.add(w.kindle.at_step(1), w)
	var had := w.player.growth.shards
	var cmd := _idle(w)
	cmd.presses[&"interact"] = true
	w.step(cmd)
	eq(w.player.growth.shards - had, 2, "1단 빛을 옮기면 빛 조각 2")
	eq(w.kindle.step, 0, "등불이 처음으로")


func test_arrival_is_not_an_instant_hit() -> void:
	var w := _world()
	var e := _foe(w, "beast", w.player.pos - Vector2(4, 4))
	check(e.run_speed <= 4.0, "레벨 1 짐승은 나(6.4)보다 훨씬 느리다")
	check(e.windup >= 0.55, "준비 동작이 0.55초 넘게 보인다(%.2f)" % e.windup)
	e.wake()
	var cmd := _idle(w)
	var near_at := -1.0
	var lit_at := -1.0
	for i in int(10.0 / w.dt):
		w.step(cmd)
		if near_at < 0.0 and e.pos.distance_to(w.player.pos) - e.radius - w.player.radius <= e.reach + RuneTurns.NEAR:
			near_at = w.time
		if lit_at < 0.0 and e.state == Enemy.State.WINDUP:
			lit_at = w.time
	check(lit_at - near_at >= 0.85, "다가온 뒤 바로 치지 않는다(%.2f초 뒤)" % (lit_at - near_at))


func test_whole_field_follows_turns() -> void:
	var w := World.new(_all_on(), 7, "ash_01")
	w._spawn_enemies()
	if w.enemies.is_empty():
		w.spawn_enabled = true
		w._spawn_enemies()
	var inside := 0
	for e in w.enemies:
		if e.turns:
			inside += 1
			check(e.rank != "named" and e.rank != "boss", "네임드·보스는 빠진다")
		else:
			check(e.rank == "named" or e.rank == "boss", "나머지는 모두 순번을 따른다(%s)" % e.kind)
	# 수는 시드마다 103~120으로 흔들려(여섯 판 셈) 한 판의 수 대신 몫으로 본다
	check(w.enemies.size() > 90, "들판에 적이 있다(%d)" % w.enemies.size())
	check(inside > w.enemies.size() * 0.8, "들판 전체가 순번을 따른다(%d / %d)" % [inside, w.enemies.size()])


## 돌담 너머 가까운 적도 발소리로 알아채고 돌아서 온다(g1.3.226, 성훈 님 12-22 15:58).
func test_hears_through_wall_and_walks_around() -> void:
	var w := World.new(default_data(), 11, "ash_01")
	w.spawn_enabled = false
	w._spawn_enemies()
	var home := w.nav.nearest_walkable(Vector2(210, -130), 2.0)   # 꾸밈이 바뀌면 이 자리에 물건이 설 수 있다
	var at := w.nav.nearest_walkable(Vector2(214, -126), 1.0)
	check(not w.nav.line_clear(home, at), "사이에 담이 있다")
	check(w.nav.path_length(home, at) > 0.0, "돌아갈 길은 있다")
	var e := _foe(w, "slaver", home)
	w.player.place(at)
	w.player.hp_max = 1.0e6
	w.player.hp = 1.0e6
	var cmd := _idle(w)
	var saw := -1.0
	var moved := -1.0
	for i in int(15.0 / w.dt):
		w.step(cmd)
		w.player.pos = at
		if saw < 0.0 and e.state != Enemy.State.IDLE:
			saw = w.time
		if moved < 0.0 and e.pos.distance_to(home) > 0.5:
			moved = w.time
		if e.state == Enemy.State.WINDUP and not e._behind_wall(e.pos.distance_to(at), w):
			break   # 제 공격이 닿는 데까지 왔다(노예상 사슬은 3.8m에서 친다)
	check(saw >= 0.0 and saw < 1.5, "알아챈다(%.1f초)" % saw)
	check(moved - saw >= 0.45, "먼저 돌아보고 나서 움직인다(%.2f초)" % (moved - saw))
	check(e.pos.distance_to(at) < 4.2 and not e._behind_wall(e.pos.distance_to(at), w), "담을 돌아 곁까지 온다(%.1fm)" % e.pos.distance_to(at))


func test_stuck_enemy_gives_up_and_goes_home() -> void:
	var w := _world()
	var e := _foe(w, "husk", w.player.pos + Vector2(-8, -8))
	e.wake()
	e._notice_t = 0.0
	var back := false
	for i in int(30.0 / w.dt):
		e.speed_now = 0.0
		if e.state == Enemy.State.RETURN:
			back = true
			break
		e._unstick(8.0, w.dt, w)
	check(back, "길이 없으면 자리를 옮겨 보다 물러난다")


## 우두머리 싸움을 지켜보는 무리(g1.3.882·913): 한쪽에서 몰려와도 둘레로 벌려 서고, 하나씩 제 몸짓으로 으르렁댄다.
func test_watching_crowd_spreads_and_jeers() -> void:
	var w := _world()
	var lead := w.add_enemy("gatekeeper", w.player.pos + Vector2(3, 0))
	lead.rank = "boss"
	lead.wake()
	var crowd: Array[Enemy] = []
	for i in 16:   # 모두 한쪽 60도 안에서 온다
		var e := _foe(w, "husk", w.player.pos + Vector2.from_angle(PI + deg_to_rad(-30.0 + 4.0 * i)) * (8.0 + 0.5 * (i % 3)))
		e.wake()
		crowd.append(e)
	var cmd := _idle(w)
	var jeers := {}
	for i in int(14.0 / w.dt):
		w.step(cmd)
		for ev in w.events.drain():
			if ev["kind"] == &"foe_cue" and str(ev["cue"]) == "jeer":
				jeers[ev["id"]] = true
	var bins := {}
	for e in crowd:
		if e.hold > 0.0:
			bins[int(fposmod((e.pos - w.player.pos).angle(), TAU) / (TAU / 12.0))] = true
	check(bins.size() >= 7, "열두 쪽 가운데 일곱 쪽 넘게 벌려 선다 (%d)" % bins.size())
	check(jeers.size() >= 6, "여럿이 번갈아 으르렁댄다 (%d)" % jeers.size())


## 둘레에서 지켜볼 수 있는 떼 적은 저마다 제 몸짓이 있다.
func test_every_melee_pack_kind_has_its_own_jeer() -> void:
	var moves: AnimationLibrary = load("res://assets/characters/boss_moves.res")
	var beasts: AnimationLibrary = load("res://assets/characters/beast/beast_moves.res")
	var kinds: Dictionary = default_data().balance["enemies"]
	for kind: String in kinds:
		var c: Dictionary = kinds[kind] if kinds[kind] is Dictionary else {}
		if not c.has("gaits") or c.has("shot"):
			continue
		var nm := str((c["gaits"] as Array)[0]) + "_jeer"
		check(moves.has_animation(nm) or beasts.has_animation(nm), "%s의 으르렁대는 몸짓 %s" % [kind, nm])
