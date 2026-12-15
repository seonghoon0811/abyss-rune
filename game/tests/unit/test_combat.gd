extends TestCase
## 전투 규칙(g1.3.0): 좌클릭 3타, 적 클릭 다가가 베기, 대시 무적, 몹 공격 준비·타격, 쓰러짐 → 귀환, 무리 배치.


func _world() -> World:
	var w := World.new(default_data(), 1, "test_open")
	return w


func _attack(cursor: Vector2, held := true, target := -1) -> PlayerCmd:
	var c := PlayerCmd.new()
	c.cursor = cursor
	c.attack_held = held
	c.attack_pressed = true
	c.target_id = target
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


func test_three_hit_combo_hits_and_kills() -> void:
	var w := _world()
	var p := w.player.pos
	var e := w.add_enemy("husk", p + Vector2(1.6, 0))
	var evs := _run(w, _attack(p + Vector2(3, 0)), 1.6)
	check(_count(evs, &"swing") >= 3, "누르고 있으면 연속으로 벤다(1.6초에 3번 이상)")
	check(_count(evs, &"hit") >= 2, "앞에 선 망자를 맞힌다")
	check(e.hp < e.hp_max, "체력이 준다")
	var combos: Array[int] = []
	for ev in evs:
		if ev["kind"] == &"swing":
			combos.append(int(ev["combo"]))
	check(combos.size() >= 3 and combos[0] == 0 and combos[1] == 1 and combos[2] == 2, "사선 → 역사선 → 내려찍기 순서")
	evs = _run(w, _attack(p + Vector2(3, 0)), 3.0)
	check(_count(evs, &"enemy_died") + (1 if e.state == Enemy.State.DEAD else 0) >= 1, "계속 베면 쓰러진다")
	check(w.player.rune > float(default_data().section("player")["rune_start"]), "맞히면 룬빛이 찬다")


func test_swing_misses_behind() -> void:
	var w := _world()
	var p := w.player.pos
	var e := w.add_enemy("husk", p + Vector2(-1.6, 0))
	e.aggro = 0.0   # 깨지 않게
	_run(w, _attack(p + Vector2(3, 0), false), 0.4)
	eq(e.hp, e.hp_max, "등 뒤 적은 안 맞는다(부채꼴)")


func test_click_enemy_walks_then_attacks() -> void:
	var w := _world()
	var p := w.player.pos
	var e := w.add_enemy("husk", p + Vector2(9, 0))
	e.aggro = 0.0
	var evs := _run(w, _attack(e.pos, true, e.id), 2.5)
	check(w.player.pos.distance_to(p) > 4.0, "멀리 있는 적을 누르면 다가간다")
	check(_count(evs, &"hit") >= 1, "닿으면 벤다")


func test_enemy_windup_then_hits_player() -> void:
	var w := _world()
	var p := w.player.pos
	var e := w.add_enemy("husk", p + Vector2(6, 0))
	var idle := PlayerCmd.new()
	idle.cursor = p
	var evs := _run(w, idle, 4.0)
	check(_count(evs, &"enemy_windup") >= 1, "다가와 공격 준비 동작을 한다")
	check(_count(evs, &"player_hurt") >= 1, "준비가 끝나면 친다")
	check(w.player.hp < w.player.hp_max, "내 체력이 준다")
	check(e.pos.distance_to(p) < 3.0, "쫓아온다")


func test_dash_iframes_dodge_strike() -> void:
	var w := _world()
	var p := w.player.pos
	var e := w.add_enemy("husk", p + Vector2(1.5, 0))
	e.wake()
	var idle := PlayerCmd.new()
	idle.cursor = p + Vector2(-8, 0)
	# 공격 준비가 시작될 때까지 기다렸다가 대시
	var n := 0
	while e.state != Enemy.State.WINDUP and n < 300:
		w.step(idle)
		n += 1
	var dash := PlayerCmd.new()
	dash.cursor = p + Vector2(-8, 0)
	dash.presses[&"dash"] = true
	var hp := w.player.hp
	var evs := _run(w, dash, 0.7)
	eq(w.player.hp >= hp - 0.01 or _count(evs, &"player_hurt") == 0, true, "준비 중 대시로 피함(무적·거리)")
	check(w.player.dash_cd_t > 0.0, "대시 재사용 대기")


func test_down_and_revive_at_return_point() -> void:
	var w := _world()
	w.player.take_hit(9999.0)
	eq(w.player.act, Player.Act.DOWN, "체력 0이면 쓰러짐")
	var idle := PlayerCmd.new()
	_run(w, idle, World.REVIVE_TIME + 0.2)
	eq(w.player.act, Player.Act.FREE, "잠시 뒤 일어남")
	eq(w.player.hp, w.player.hp_max, "체력이 다 참")


func test_field_packs_spawn_outside_camp() -> void:
	World.spawn_default = true
	var w := World.new(default_data(), 7, "field_01")
	World.spawn_default = false
	check(w.enemies.size() >= 20, "들판에 몹이 충분히 있다(%d)" % w.enemies.size())
	var camp := 0
	for e in w.enemies:
		if str(w.map.zone_at(e.pos).get("id", "")) == "z0":
			camp += 1
		check(w.nav.walkable(e.pos), "걷는 곳에 선다")
	eq(camp, 0, "야영지 안에는 없다")
	var near_start := 0
	for e in w.enemies:
		if e.pos.distance_to(w.map.spawn) < 25.0:
			near_start += 1
	eq(near_start, 0, "시작점 둘레는 비어 있다")


func test_flask_heals_over_time_and_refills_on_kills() -> void:
	var w := _world()
	var p := w.player
	var start := p.flask_charges
	check(start > 0, "물약이 처음에 차 있다")
	p.hp = p.hp_max * 0.3
	var cmd := PlayerCmd.new()
	cmd.presses[&"flask"] = true
	w.step(cmd)
	eq(p.flask_charges, start - 1, "물약 하나 씀")
	var after_one := p.hp
	check(after_one < p.hp_max * 0.5, "한 번에 다 차지 않고 퍼져서 찬다")
	cmd.clear_presses()
	for i in 120:
		w.step(cmd)
	check(p.hp >= p.hp_max * 0.7, "1.2초 뒤에는 45%% 넘게 찼다(%.0f)" % p.hp)
	for i in 4:
		p.on_kill()
	eq(p.flask_charges, start, "4마리 처치로 하나 다시 참")
