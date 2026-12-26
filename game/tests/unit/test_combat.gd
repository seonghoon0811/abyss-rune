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


func _walk_into(w: World, e: Enemy, seconds: float) -> void:
	var c := PlayerCmd.new()
	c.cursor = e.pos + (e.pos - w.player.pos).normalized() * 3.0
	c.move_held = true
	c.move_pressed = true
	_run(w, c, seconds)


func test_boss_and_named_are_not_pushed_by_player_body() -> void:
	for r: String in ["boss", "named"]:
		var w := _world()
		var p := w.player.pos
		var e := w.add_enemy("husk", p + Vector2(2.0, 0))
		e.apply_rank(r, w.data.section("spawn"), "")
		e.aggro = 0.0   # 제자리에 둠(쫓아오지 않게)
		var home := e.pos
		_walk_into(w, e, 2.0)
		check(e.pos.distance_to(home) < 0.05, "%s: 몸으로 밀어도 제자리(움직인 거리 %.2fm)" % [r, e.pos.distance_to(home)])
		check(w.player.pos.distance_to(e.pos) >= e.radius + w.player.radius - 0.02, "%s: 주인공이 몸에 막혀 겹치지 않는다" % r)
	var w2 := _world()
	var n := w2.add_enemy("husk", w2.player.pos + Vector2(2.0, 0))
	n.aggro = 0.0
	var home2 := n.pos
	_walk_into(w2, n, 2.0)
	check(n.pos.distance_to(home2) > 0.3, "일반 망자는 몸으로 밀고 지나갈 수 있다(무리에 갇히지 않게)")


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
	var w := World.new(default_data(), 7, "ash_01")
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


## 시작점에서 가장 먼 무리 번호.
func _far_pack(w: World) -> int:
	var best := -1
	var bd := -1.0
	for pi: int in w._pack_specs:
		if w._packs[pi].any(func(m: Enemy) -> bool: return m.rank in ["boss", "named"]):
			continue   # 우두머리가 이끄는 무리는 한 대에 쓰러지지 않는다(단계를 건너뛰지 않음)
		var d := (w._pack_specs[pi]["at"] as Vector2).distance_to(w.map.spawn)
		if d > bd:
			bd = d
			best = pi
	return best


func _kill_pack(w: World, pi: int) -> int:
	var n := 0
	for m: Enemy in w._packs[pi]:
		if not m.seq.is_empty():   # 이름 있는 적은 한 방에 다음 단계 문턱까지만 깎이므로 단계를 다 지난 것으로 놓고 친다
			m.phase = (m.seq["phases"] as Array).size()
		m.take_hit(99999.0, Vector2.RIGHT, 0.0)
		check(m.state == Enemy.State.DEAD, "%s 쓰러짐" % m.kind)
		n += 1
	return n


func test_field_packs_vary_in_size_and_some_wander() -> void:
	World.spawn_default = true
	var w := World.new(default_data(), 7, "ash_01")
	World.spawn_default = false
	# g1.3.203: 들판 무리 크기는 주인공 레벨을 따라 커진다(레벨 1 = 최대 4마리) → 큰 떼는 레벨이 오른 뒤의 배치로 본다
	w.player.growth.level = 10
	w._spawn_enemies()
	var sizes: Dictionary = {}
	var wanderers: Array[Enemy] = []
	for e in w.enemies:
		sizes[e.pack] = int(sizes.get(e.pack, 0)) + 1
		if e.wander_r > 0.0:
			wanderers.append(e)
	var big := 0
	var small := 0
	for k: int in sizes:
		if int(sizes[k]) >= 6:
			big += 1
		if int(sizes[k]) <= 2:
			small += 1
	# g1.3.218: 야영지 둘레 100m는 작은 짐승 무리뿐이라 큰 떼는 그 밖에만 선다 — 시드 하나에 몇 개 서는지는 지도 자리에 달려
	# 시드 셋을 합쳐 본다(시드 7 = 1, 11 = 4, 23 = 1)
	for sd: int in [11, 23]:
		World.spawn_default = true
		var w2 := World.new(default_data(), sd, "ash_01")
		World.spawn_default = false
		w2.player.growth.level = 10
		w2._spawn_enemies()
		var s2: Dictionary = {}
		for e2: Enemy in w2.enemies:
			s2[e2.pack] = int(s2.get(e2.pack, 0)) + 1
		for k2: int in s2:
			if int(s2[k2]) >= 6:
				big += 1
	check(big >= 3, "큰 떼(6마리 이상)가 시드 셋에 걸쳐 있다(%d)" % big)
	check(small >= 3, "혼자·둘 무리가 있다(%d)" % small)
	check(wanderers.size() >= 3, "배회하는 몹이 있다(%d)" % wanderers.size())
	# 배회: 대기 중에도 움직이고, 집에서 반지름 안에 머문다. 따르는 개체는 앞 개체 곁에 있다
	var e0 := wanderers[0]
	var start := e0.pos
	var far := 0.0
	var idle := PlayerCmd.new()
	idle.cursor = w.player.pos
	# g1.3.179: 멀리(World.ACTIVE_R 밖) 쉬는 적은 재운다 → 알아채는 거리 밖이지만 깨어 있는 자리(약 35m)에 서서 본다
	var watch := w.nav.nearest_walkable(e0.home + Vector2(35, 0), 10.0)
	for a in 12:
		if watch == Vector2.INF:
			watch = w.nav.nearest_walkable(e0.home + Vector2.from_angle(TAU * a / 12.0) * 35.0, 10.0)
	w.player.place(watch)
	for i in int(20.0 / w.dt):
		w.step(idle)
		w.player.hp = w.player.hp_max   # 서 있는 자리 둘레의 다른 무리는 관심 밖
		far = maxf(far, e0.pos.distance_to(e0.home))
	check(e0.state == Enemy.State.IDLE, "플레이어가 멀면 계속 대기(배회) 상태")
	check(e0.pos.distance_to(start) > 1.0 or far > 1.5, "20초 동안 돌아다닌다(최대 %.1fm)" % far)
	check(far <= e0.wander_r + 1.0, "집에서 배회 반지름 안(%.1f ≤ %.1f)" % [far, e0.wander_r])
	for e in w.enemies:
		if e.leader != null and e.state == Enemy.State.IDLE:
			check(e.pos.distance_to(e.leader.pos) < 6.0, "따르는 개체가 앞 개체 곁(%.1fm)" % e.pos.distance_to(e.leader.pos))


## 떠도는 적의 수. 야영지에 다녀오면 상단·떠돌이가 자리를 옮겨 그 둘레 무리가 비켜서므로(g1.3.205) 비켜선 무리까지 센다.
func _field_count(w: World) -> int:
	var n := w.enemies.size() - (w._packs.get(Settlements.PACK_WANDER, []) as Array).size()
	for pi: int in w.places._benched:
		n += (((w.places._benched[pi] as Array)[1] as Dictionary)["mobs"] as Array).size()
	return n


## 멀리 쉬는 적은 재우고(자리·상태 그대로), 다가가면 깬다. 쫓던 적은 멀어져도 집까지 돌아온다(g1.3.179).
func test_far_enemies_sleep_and_wake() -> void:
	World.spawn_default = true
	var w := World.new(default_data(), 7, "ash_01")
	World.spawn_default = false
	var idle := PlayerCmd.new()
	idle.cursor = w.player.pos
	for i in 30:
		w.step(idle)
	check(w.active.size() < w.enemies.size() / 2, "멀리 있는 적은 재운다(%d / %d)" % [w.active.size(), w.enemies.size()])
	var e: Enemy = null
	for c in w.enemies:
		# 입구 둘레(entrance_guard)에 선 주인공은 알아채지 않는 규칙이라 입구에서 먼 적으로 본다
		if not w.active.has(c) and c.rank == "normal" and Spawner._dist_to(w.entry_spots, c.home) > w.entry_r + 12.0:
			e = c
			break
	var near := e.pos   # 6m 곁에서 곧게 보이는 자리(벽 너머로는 알아채지 않는다)
	for k in 12:
		var q := w.nav.nearest_walkable(e.pos + Vector2.from_angle(TAU * k / 12.0) * 6.0, 1.0)
		if q != Vector2.INF and w.nav.line_clear(e.pos, q) and not w.in_safe(q):
			near = q
			break
	w.player.place(near)
	for i in 90:
		w.player.hp = w.player.hp_max
		w.step(idle)
	check(w.active.has(e) and e.state != Enemy.State.IDLE, "다가가면 깨어나 알아챈다")
	w.player.place(w.map.spawn)
	for i in 60 * 40:
		w.step(idle)
	check(e.pos.distance_to(e.home) < 3.0 and e.state == Enemy.State.IDLE, "멀어지면 집으로 돌아와 쉰다(%.1fm)" % e.pos.distance_to(e.home))


func test_field_packs_respawn_after_camp_visit() -> void:
	World.spawn_default = true
	var w := World.new(default_data(), 7, "ash_01")
	World.spawn_default = false
	var n0 := _field_count(w)
	var pi := _far_pack(w)
	var killed := _kill_pack(w, pi)
	var idle := PlayerCmd.new()
	# 거점 밖 먼 곳에 서 있으면 5분 전엔 다시 생기지 않는다
	var out_at: Vector2 = w._pack_specs[w._pack_specs.keys().filter(func(k: int) -> bool: return k != pi)[0]]["at"]   # 무리 번호는 이어져 있지 않다
	for e in w.enemies:
		e.aggro = 0.0
	w.player.place(out_at)
	var evs := _run(w, idle, 5.0)
	eq(_count(evs, &"pack_respawned"), 0, "5분 전·거점에 안 갔으면 그대로")
	eq(_field_count(w), n0 - killed, "쓰러진 몸은 치워짐")
	# 거점(야영지)에 들어가면 → 먼 곳의 줄어든 무리가 처음 모습으로
	w.player.place(w.map.spawn)
	evs = _run(w, idle, 2.5)
	eq(_count(evs, &"pack_respawned"), 1, "거점에 다녀오면 다시 생김")
	eq(_field_count(w), n0, "몹 수가 처음과 같다")
	for m: Enemy in w._packs[pi]:
		check(m.state == Enemy.State.IDLE and m.hp == m.hp_max, "새 무리는 쉬는 중·체력 가득")


func test_field_packs_respawn_after_time_not_near_player() -> void:
	World.spawn_default = true
	var w := World.new(data_with({"spawn.respawn_time": 2.0}), 7, "ash_01")
	World.spawn_default = false
	var n0 := w.enemies.size()
	var pi := _far_pack(w)
	var at: Vector2 = w._pack_specs[pi]["at"]
	for e in w.enemies:
		e.aggro = 0.0
	_kill_pack(w, pi)
	var idle := PlayerCmd.new()
	# 플레이어가 무리 자리 가까이 있으면 눈앞에서 생기지 않는다
	w.player.place(w.nav.nearest_walkable(at + Vector2(6, 0), 6.0))
	var evs := _run(w, idle, 6.0)
	eq(_count(evs, &"pack_respawned"), 0, "가까이 있으면 안 생김")
	# 멀어지면 정한 시간이 지난 무리가 다시 생김
	var out_at := at
	for k: int in w._pack_specs:   # 가장 먼 무리 자리로(지상 밀도 +50% 뒤로 이웃 번호는 가깝다)
		if ((w._pack_specs[k] as Dictionary)["at"] as Vector2).distance_to(at) > out_at.distance_to(at):
			out_at = (w._pack_specs[k] as Dictionary)["at"]
	check(out_at.distance_to(at) > 32.0, "다른 무리 자리는 충분히 멀다")
	w.player.place(out_at)
	evs = _run(w, idle, 1.5)
	eq(_count(evs, &"pack_respawned"), 1, "시간이 지나고 멀면 다시 생김")
	eq(w.enemies.size(), n0, "몹 수가 처음과 같다")


func test_dungeon_packs_do_not_respawn() -> void:
	World.spawn_default = true
	var w := World.new(data_with({"spawn.respawn_time": 1.0}), 7, "dungeon_01")
	World.spawn_default = false
	var n0 := w.enemies.size()
	var pi := _far_pack(w)
	var killed := _kill_pack(w, pi)
	var evs := _run(w, PlayerCmd.new(), 6.0)
	eq(_count(evs, &"pack_respawned"), 0, "던전 무리는 다시 생기지 않는다")
	eq(w.enemies.size(), n0 - killed, "줄어든 그대로")


func test_dungeon_mid_lamp_becomes_shortcut() -> void:
	var w := World.new(default_data(), 7, "dungeon_01")
	var lamps := w.map.markers_of("lamp")
	eq(lamps.size(), 1, "던전 2구역 끝에 꺼진 등불 하나")
	var at := MapDef.marker_pos(lamps[0])
	check(at.distance_to(w.map.spawn) > 40.0, "입구에서 충분히 깊은 곳(%.0fm)" % at.distance_to(w.map.spawn))
	check(not w.is_lamp_lit("lamp_mid"), "처음엔 꺼짐")
	w.player.place(w.nav.nearest_walkable(at + Vector2(1.5, 1.5), 4.0))
	var evs := _run(w, PlayerCmd.new(), 0.2)
	eq(_count(evs, &"lamp_lit"), 1, "가까이 가면 밝힘")
	eq(w.return_points().size(), 2, "귀환 지점 = 시작점 + 등불")
	w.load_map("ash_01")
	w.load_map("dungeon_01")
	check(w.player.pos.distance_to(at) < 4.0, "다시 들어오면 등불 곁에서 시작(%.1fm)" % w.player.pos.distance_to(at))


## g1.3.274 숨등: 개수가 아니라 이어진 빛. 부은 만큼 낫고, 처치·시간·보스로 차고, 등불을 켜면 더 많이 담는다.
func test_breath_pours_and_refills() -> void:
	var w := _world()
	var p := w.player
	eq(p.light, p.light_cap, "처음에 가득")
	check(p.light_cap >= p.light_sip * 4.0, "처음부터 네 번은 부을 수 있다")
	p.hp = p.hp_max * 0.2
	var cmd := PlayerCmd.new()
	cmd.presses[&"flask"] = true
	w.step(cmd)
	check(absf(p.light - (p.light_cap - p.light_sip)) < 0.1, "한 번 붓는 양만 줄어듦(%.1f)" % p.light)
	# 값은 balance flask에서(g1.3.276 회복 값이 0.45 → 0.2로 바뀜): 바로 낫는 몫 = heal × burst, 나머지는 time초에 퍼짐
	var now := p.flask_heal * float(p._light_cfg.get("burst", 0.0))
	check(p.hp > p.hp_max * (0.2 + now * 0.9) and p.hp < p.hp_max * (0.2 + p.flask_heal * 0.95), "앞몫은 바로, 나머지는 퍼져서(%.0f)" % p.hp)
	w.step(cmd)
	eq(p.pour_n, 1, "연달아 눌러도 잠깐은 한 번만")
	cmd.clear_presses()
	for i in 90:
		w.step(cmd)
	check(p.hp >= p.hp_max * (0.2 + p.flask_heal) - 1.0, "1.5초 뒤 한 번 붓는 몫(%.0f%%)을 다 나음(%.0f)" % [p.flask_heal * 100.0, p.hp])
	var before := p.light
	p.on_kill()
	var one := p.light - before
	p.on_kill("elite")
	check(one > 0.0 and p.light - before - one > one, "강한 적일수록 빛이 많이 담긴다")


func test_breath_pours_what_is_left() -> void:
	var w := _world()
	var p := w.player
	p.hp = p.hp_max * 0.2
	p.light = p.light_sip * 0.5
	check(p.pour(), "모자라도 부어진다")
	check(is_equal_approx(p.hp - p.hp_max * 0.2 + p._heal_left, p.hp_max * p.flask_heal * 0.5), "절반이면 절반만큼 낫는다")
	p.pour_wait = 0.0
	check(not p.pour() and p.dry_n == 1, "바닥이면 못 붓는다")
	p.light = p.light_cap
	p.hp = p.hp_max
	check(not p.pour() and p.light == p.light_cap, "다 나아 있으면 헛되이 쓰지 않는다")


func test_breath_grows_with_lamps_and_survives_class_change() -> void:
	var w := _world()
	var cap := w.player.light_cap
	w.player.light = 10.0
	w.player.set_lamps(3)
	check(w.player.light_cap > cap and is_equal_approx(w.player.light, 10.0 + w.player.light_cap - cap), "등불 셋 = 더 많이 담고 는 몫은 채워 줌")
	w.player.set_lamps(999)
	check(w.player.light_cap <= float(w.data.section("flask")["cap_max"]), "끝이 있다")


func test_boss_spills_light_once_per_step() -> void:
	var w := _world()
	var e := w.add_enemy("husk", w.player.pos + Vector2(6, 0))
	e.rank = "boss"
	e.hp_max = 1000.0
	e.hp = 1000.0
	w.player.light = 0.0
	w._boss_spill(e)
	eq(w.player.light, 0.0, "안 맞으면 안 흘림")
	e.hp = 690.0
	w._boss_spill(e)
	var got := w.player.light
	check(is_equal_approx(got, 3.0 * float(w.data.section("flask")["boss_spill"])), "세 구간만큼 흘림(%.0f)" % got)
	e.hp = 1000.0
	w._boss_spill(e)
	e.hp = 690.0
	w._boss_spill(e)
	eq(w.player.light, got, "도로 나아도 두 번은 안 흘림")


## g1.3.70 거점 해방: 목책(z8)의 무리를 모두 쓰러뜨리면 해방 → 목책 등불이 켜지고(귀환 지점) 약탈단은 다시 생기지 않는다.
func test_stronghold_frees_after_all_packs_down() -> void:
	World.spawn_default = true
	var w := World.new(default_data(), 7, "ash_07")
	World.spawn_default = false
	var hold: Array[int] = []
	for pi: int in w._pack_zone:
		if w._pack_zone[pi] == "s_stock":
			hold.append(pi)
	check(hold.size() >= 3, "목책에 무리가 여럿(%d)" % hold.size())
	eq(w.hold_left("s_stock"), hold.size(), "남은 무리 = 처음 무리 수")
	check(not w.is_lamp_lit("s_lamp_stock"), "해방 전 목책 등불은 꺼짐")
	# 해방 전엔 등불 곁에 가도 켜지지 않고 '지키는 등불' 알림만
	for e in w.enemies:
		e.aggro = 0.0
	var idle := PlayerCmd.new()
	var lamp_at := MapDef.marker_pos(w.map.markers.filter(func(k: Dictionary) -> bool: return str(k["id"]) == "s_lamp_stock")[0])
	w.player.place(w.nav.nearest_walkable(lamp_at + Vector2(1.0, 0.0), 3.0))
	var evs := _run(w, idle, 0.3)
	eq(_count(evs, &"hold_locked"), 1, "지키는 등불 알림")
	eq(_count(evs, &"lamp_lit"), 0, "해방 전엔 안 켜짐")
	# 하나만 남기고 쓰러뜨리면 남은 무리 1 알림, 마지막 무리를 쓰러뜨리면 해방
	var down := 0
	for k in hold.size():
		for m: Enemy in w._packs[hold[k]]:
			if m.take_hit(99999.0, Vector2.RIGHT, 0.0):
				w._on_kill(m, Vector2.RIGHT)
				down += 1
	check(down >= hold.size(), "목책 몹을 모두 쓰러뜨림(%d)" % down)
	evs.clear()
	for e in w.events.drain():
		evs.append(e)
	eq(_count(evs, &"hold_progress"), hold.size() - 1, "무리마다 남은 수 알림")
	eq(_count(evs, &"hold_freed"), 1, "해방 소식 한 번")
	check(w.is_freed("s_stock"), "목책 해방")
	check(NpcTalk.need_ok("freed:z8", w, "") and w.happened("z8"), "야영지 사람들도 안다(다른 장)")
	check(w.is_lamp_lit("s_lamp_stock"), "목책 등불이 켜짐(귀환 지점)")
	check(w.return_points().size() >= 2, "귀환 지점에 들어감")
	# 야영지에 다녀오고 시간이 지나도 목책 무리는 다시 생기지 않는다
	w.player.place(w.map.spawn)
	evs = _run(w, idle, 2.5)
	for pi in hold:
		check(not w._pack_specs.has(pi), "되찾은 거점 무리는 다시 놓지 않음(%d)" % pi)
	# 지도를 다시 불러도(지하에 다녀옴) 목책 구역엔 무리가 없다
	w.load_map("ash_07")
	var in_stock := 0
	for pi: int in w._pack_zone:
		if w._pack_zone[pi] == "s_stock":
			in_stock += 1
	eq(in_stock, 0, "다시 와도 목책은 비어 있음")
	check(w.hold_left("s_ore") > 0, "다른 거점(광산)은 그대로")


## g1.3.142(QA 12-21 「몬스터들이 공격할 때 순간이동」): 뛰어드는 몹은 한 틱에 통째로 옮겨지지 않고
## 준비 끝 구간에 걸쳐 미끄러진다 — 한 틱 움직임이 달리기 한 틱 + 뛰어들기 거리 ÷ LUNGE_T × dt 를 넘지 않고, 거리는 다 간다.
func test_enemy_lunge_is_not_a_teleport() -> void:
	var w := World.new(default_data(), 3, "test_open")
	var cmd := PlayerCmd.new()
	for kind: String in ["lunger", "beast"]:
		var e := w.add_enemy(kind, w.player.pos + Vector2(e_gap(w, kind), 0))
		e.wake()
		var max_step := 0.0
		var prev := e.pos
		var lunged := false
		for i in int(4.0 / w.dt):
			w.step(cmd)
			w.events.drain()
			var st := e.pos.distance_to(prev)
			if e.state == Enemy.State.WINDUP or e.state == Enemy.State.RECOVER:
				max_step = maxf(max_step, st)
				if e.state == Enemy.State.RECOVER:
					lunged = true
			prev = e.pos
			w.player.hp = w.player.hp_max
		# g1.3.184: 공격이 여러 가지면 가장 긴 뛰어들기·가장 짧은 준비 기준
		var lg := e.lunge
		var wu := e.windup
		for a: Dictionary in e.attacks:
			if float(a.get("lunge", 0.0)) >= lg:
				lg = float(a.get("lunge", 0.0))
				wu = float(a.get("windup", wu))
		var bound := lg / minf(Enemy.LUNGE_T, wu * 0.5) * w.dt + 0.05
		check(lunged, "%s가 공격까지 갔다" % kind)
		check(max_step <= bound, "%s 한 틱 움직임 %.2fm ≤ %.2fm(예전엔 %.1fm 한 번에)" % [kind, max_step, bound, e.lunge])
		e.state = Enemy.State.DEAD


func e_gap(w: World, kind: String) -> float:
	var cfg: Dictionary = w.data.section("enemies")[kind]
	return float(cfg.get("reach", 1.0)) + 1.0


## 지적 4번: 좁은 틈에 막혀 더 못 다가가면 제자리에서 적 쪽으로 벤다(멈춰 서 있지 않는다).
func test_blocked_approach_still_swings() -> void:
	var w := _world()
	var p := w.player.pos
	var e := w.add_enemy("husk", p + Vector2(3.2, 0))
	e.aggro = 0.0
	var evs: Array[Dictionary] = []
	var cmd := _attack(e.pos, true, e.id)
	for i in int(1.2 / w.dt):
		w.player.pos = p   # 틈에 끼어 앞으로 못 나가는 상태
		w.step(cmd)
		cmd.clear_presses()
		for ev in w.events.drain():
			evs.append(ev)
	check(_count(evs, &"swing") >= 1, "막혀서 못 다가가도 0.3초 뒤에는 적 쪽으로 벤다")


## 지적 1·19번: 사람(NPC) 곁에는 적이 서지 않고, 쫓던 적도 거점 안까지 들어오지 않는다.
func test_no_enemies_near_people() -> void:
	for id: String in ["ash_01", "under_01"]:
		var w := World.new(default_data(), 1, id)
		var spots := Spawner.npc_spots(w.map)
		check(not spots.is_empty(), "%s 사람 자리가 있다" % id)
		var near := 0
		for e in w.enemies:
			for c in spots:
				if e.pos.distance_to(c) < 12.0:
					near += 1
		eq(near, 0, "%s: 사람 12m 안에 적이 없다(우리에 갇힌 사람 빼고)" % id)


func test_chasing_enemy_stops_at_camp() -> void:
	var w := World.new(default_data(), 1, "under_01")
	var c: Vector2 = Spawner.npc_spots(w.map)[0]
	w.player.pos = c
	var e := w.add_enemy("husk", c + Vector2(14.0, 0))
	e.home = e.pos
	e.leash = 100.0
	e._enter(Enemy.State.CHASE)
	var cmd := PlayerCmd.new()
	var closest := 99.0
	for i in int(6.0 / w.dt):
		w.player.pos = c
		w.step(cmd)
		closest = minf(closest, e.pos.distance_to(c))
	check(closest > 8.5, "쫓던 적이 사람 둘레 10m 안으로 거의 안 들어온다 (가장 가까이 %.1fm)" % closest)


## 지적 14(g1.3.184): 일반 몹은 공격이 2~3가지다 — 오래 싸우면 두 가지 넘게 나오고, 2m 안팎 뛰어들기는
## 떨어져 있을 때만(붙어서는 짧은 물기·할퀴기), 부채꼴은 몸집에 맞게(작은 몸·찌르기는 좁게).
func test_enemy_attacks_vary() -> void:
	var en: Dictionary = default_data().section("enemies")
	for kind: String in ["husk", "beast", "lunger", "raider", "brute"]:
		var cfg: Dictionary = en[kind]
		check((cfg.get("attacks", []) as Array).size() >= 2, "%s 공격 2가지 넘음" % kind)
		for a: Dictionary in cfg.get("attacks", []):
			var d: Array = a.get("d", [0.0, 9.0])
			if float(a.get("lunge", 0.0)) > 1.0:
				check(float(d[0]) >= 1.0, "%s.%s 긴 뛰어들기는 1m 넘게 떨어졌을 때만" % [kind, a["id"]])
			if float(cfg["radius"]) < 0.5 and float(a.get("dmg_k", 1.0)) <= 1.0:
				check(float(a.get("arc", 100)) <= 90.0, "%s.%s 작은 몸 보통 공격 부채꼴 90도 이하" % [kind, a["id"]])
	var w := World.new(default_data(), 5, "test_open")
	var cmd := PlayerCmd.new()
	for kind: String in ["husk", "raider", "beast"]:
		var e := w.add_enemy(kind, w.player.pos + Vector2(4.0, 0))
		e.wake()
		var seen: Dictionary = {}
		for i in int(30.0 / w.dt):
			w.step(cmd)
			w.events.drain()
			w.player.hp = w.player.hp_max
			if e.state == Enemy.State.WINDUP:
				seen[e.attack_id] = true
		check(seen.size() >= 2, "%s 30초 동안 공격 %d가지(2 넘게)" % [kind, seen.size()])
		e.state = Enemy.State.DEAD


## 정예의 바탕 값(시트 10): 작은 몸을 정예로 세워도 정예만큼 버티고 아프다. 초반 레벨에서는 짧다.
func test_elite_promoted_base() -> void:
	var w := World.new(GameData.load_default(), 1, "test_open")
	var s := w.data.section("spawn")
	var small := w.add_enemy("rift_beast", w.player.pos + Vector2(8, 0))
	small.apply_rank("elite", s, "")
	near(small.hp_max, float(s["elite_base_hp"]) * float(s["elite_hp"]), 0.01, "작은 몸은 정예 바탕까지")
	near(small.dmg, float(s["elite_base_dmg"]) * float(s["elite_dmg"]), 0.01, "피해도")
	var brute := w.add_enemy("brute", w.player.pos + Vector2(12, 0))
	var base := brute.hp_max
	brute.apply_rank("", s, "")
	near(brute.hp_max, base * float(s["elite_hp"]), 0.01, "본디 정예는 제 바탕 × 배율")
	var plain := w.add_enemy("rift_beast", w.player.pos + Vector2(16, 0))
	var was := plain.hp_max
	plain.apply_rank("", s, "")
	eq(plain.hp_max, was, "보통 적은 그대로")
	var g := w.player.growth.cfg
	near(float(g["early_elite"]), 0.35, 0.3, "초반 정예는 짧게")
	World.release_made()
