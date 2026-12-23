extends TestCase
## 여섯째 징발군(g1.3.434, Troops): 줄지어 순찰 · 줄 세우기 · 옆을 내주는 줄 · 나팔과 끊기 · 물러나 합치기 · 되살리기 · 그물 · 기록병.

const FULL := ["levy_chief", "levy_shield", "levy_shield", "levy_shield", "levy_shield", "levy_bow", "levy_bow", "levy_bow", "levy_catch", "levy_draw"]


func _world() -> World:
	var w := World.new(default_data(), 3, "test_open")
	w.auto_on = false
	w.player.hp_max = 1e7
	w.player.hp = 1e7
	return w


func _squad(w: World, kinds: Array, at: Vector2) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for i in kinds.size():
		var p := w.nav.nearest_walkable(at + Vector2(float(i % 3) - 1.0, float(i / 3) * 1.2), 4.0)
		var e := w.add_enemy(str(kinds[i]), p)
		if i > 0:
			w.join_pack(e, out[0].pack)
		e.faction = "levy"
		out.append(e)
	return out


func _run(w: World, sec: float, each := Callable()) -> Array[Dictionary]:
	var cmd := PlayerCmd.new()
	cmd.cursor = w.player.pos
	var evs: Array[Dictionary] = []
	for i in roundi(sec / w.dt):
		w.step(cmd)
		for ev in w.events.drain():
			evs.append(ev)
		if each.is_valid():
			each.call()
	return evs


func _has(evs: Array[Dictionary], kind: StringName) -> int:
	var n := 0
	for e in evs:
		n += 1 if e["kind"] == kind else 0
	return n


func _spot(w: World, off: Vector2) -> Vector2:
	return w.nav.nearest_walkable(w.player.pos + off, 6.0)


func test_patrol_walks_in_file() -> void:
	var w := _world()
	var sq := _squad(w, FULL, _spot(w, Vector2(26, 0)))
	for e in sq:
		e.aggro = -1.0
	var from := Watch._middle(sq)
	_run(w, 6.0)
	var far := 0.0
	for e in sq:
		check(e.state == Enemy.State.IDLE and e.stance == "drill", "%s: 순찰하는 몸이다" % e.kind)
		far = maxf(far, e.pos.distance_to(w.troops.spot(w.troops.squad_of(e), e)))
	check(Watch._middle(sq).distance_to(from) > 3.0, "조가 함께 걷는다(%.1fm)" % Watch._middle(sq).distance_to(from))
	check(far < 1.2, "줄에서 벗어난 병사가 없다(최대 %.2fm)" % far)


func test_line_forms_shields_in_front() -> void:
	var w := _world()
	var sq := _squad(w, FULL, _spot(w, Vector2(11, 0)))
	w.wake_pack(sq[0])
	var evs := _run(w, 3.2)
	check(_has(evs, &"troop_form") == 1, "줄을 세운다")
	var s := w.troops.squad_of(sq[0])
	var shield := 0.0
	var bow := 0.0
	for e in sq:
		var d := e.pos.distance_to(w.player.pos)
		if e.post == "shield":
			shield += d / 4.0
			var c := cos(angle_difference(e.facing, (w.player.pos - e.pos).angle()))
			check(c > 0.5, "방패는 나를 향한다(%.2f)" % c)
		elif e.post == "bow":
			bow += d / 3.0
	check(shield + 1.0 < bow, "방패가 석궁보다 앞이다(%.1f < %.1f)" % [shield, bow])
	check(s.phase == Troops.Phase.LINE, "줄이 섰다")


func test_line_turns_slower_than_i_can_circle() -> void:
	var w := _world()
	var c := w.data.section("troops")
	var r := float(c["keep"]) + 2.0
	check(float(c["wheel"]) < w.player.speed / r, "%.1fm 밖을 도는 내가 줄보다 빠르다" % r)


func test_horn_brings_next_squad() -> void:
	var w := _world()
	var a := _squad(w, FULL, _spot(w, Vector2(9, 0)))
	var b := _squad(w, FULL, _spot(w, Vector2(24, 0)))
	for e in b:
		e.aggro = -1.0
	w.wake_pack(a[0])
	var evs := _run(w, 14.0)
	check(_has(evs, &"troop_horn") == 1, "조장이 나팔을 한 번 분다(%d)" % _has(evs, &"troop_horn"))
	check(_has(evs, &"troop_called") == 1, "옆 조가 부름을 받는다")
	_run(w, 6.0)
	check(w.troops.squad_of(b[0]).phase in [Troops.Phase.LINE, Troops.Phase.FORM], "불려 온 조도 줄을 세운다")


func test_horn_is_cut_by_a_heavy_hit() -> void:
	var w := _world()
	var a := _squad(w, FULL, _spot(w, Vector2(9, 0)))
	var b := _squad(w, FULL, _spot(w, Vector2(24, 0)))
	for e in b:
		e.aggro = -1.0
	w.wake_pack(a[0])
	var chief := a[0]
	var evs := _run(w, 14.0, func() -> void:
		if chief.duty == "horn" and chief.duty_t < 1.0:
			chief.hp = minf(chief.hp, chief.duty_hp - 1.0))
	check(_has(evs, &"troop_horn_cut") >= 1, "크게 다치면 나팔이 끊긴다")
	check(_has(evs, &"troop_called") == 0, "끊긴 나팔은 아무도 못 부른다")


func test_leaderless_squad_falls_back_and_merges() -> void:
	var w := _world()
	var a := _squad(w, FULL, _spot(w, Vector2(9, 0)))
	var b := _squad(w, FULL, _spot(w, Vector2(24, 0)))
	for e in b:
		e.aggro = -1.0
	w.wake_pack(a[0])
	_run(w, 1.5)
	a[0].hp = 0.0
	a[0].drop_dead()
	var evs := _run(w, 1.0)
	check(_has(evs, &"troop_fall") == 1, "조장이 쓰러지면 물러난다")
	_run(w, 14.0)
	for i in range(1, a.size()):
		check(a[i].pack == b[0].pack, "%s: 옆 조에 합친다" % a[i].kind)


func test_alone_squad_fights_to_the_end() -> void:
	var w := _world()
	var a := _squad(w, FULL, _spot(w, Vector2(6, 0)))
	w.wake_pack(a[0])
	a[0].hp = 0.0
	a[0].drop_dead()
	var evs := _run(w, 12.0)
	check(_has(evs, &"troop_fall") == 0, "합칠 조가 없으면 물러나지 않는다")
	check(_has(evs, &"player_hurt") > 0, "남은 병사가 나를 친다")


func test_drawer_raises_the_fallen_once_each() -> void:
	var w := _world()
	var a := _squad(w, FULL, _spot(w, Vector2(10, 0)))
	w.wake_pack(a[0])
	_run(w, 1.5)
	a[1].hp = 0.0
	a[1].drop_dead()
	var evs := _run(w, 8.0)
	check(_has(evs, &"troop_draw") >= 1, "추출병이 쓰러진 병사에게 간다")
	check(_has(evs, &"troop_raised") == 1, "한 번 일으킨다(%d)" % _has(evs, &"troop_raised"))
	check(a[1].state != Enemy.State.DEAD and a[1].hp <= a[1].hp_max * 0.5 + 0.1, "생명 반으로 일어난다")
	check(is_zero_approx(a[1].share), "다시 쓰러뜨려도 더 주지 않는다")
	a[1].hp = 0.0
	a[1].drop_dead()
	evs = _run(w, 6.0)
	check(_has(evs, &"troop_raised") == 0, "같은 병사를 두 번 일으키지 않는다")
	check(not a[1].alive, "몸이 끝내 스러진다")


func test_net_slows_and_dash_frees() -> void:
	var w := _world()
	w.player.snare(1.6)
	var cmd := PlayerCmd.new()
	cmd.cursor = w.player.pos + Vector2(8, 0)
	cmd.move_held = true
	var p0 := w.player.pos
	for i in roundi(0.8 / w.dt):
		w.step(cmd)
	var slow := w.player.pos.distance_to(p0)
	check(slow < w.player.speed * 0.8 * 0.55, "그물에 걸리면 느리다(%.1fm)" % slow)
	cmd.presses = {&"dash": true}
	w.step(cmd)
	check(is_zero_approx(w.player.snare_t), "회피하면 벗는다")


func test_clerk_runs_and_never_hits() -> void:
	var w := _world()
	var a := _squad(w, ["levy_clerk"], _spot(w, Vector2(4, 0)))
	w.wake_pack(a[0])
	var evs := _run(w, 5.0)
	check(_has(evs, &"player_hurt") == 0 and a[0].pos.distance_to(w.player.pos) > 7.0, "기록병은 달아나기만 한다(%.1fm)" % a[0].pos.distance_to(w.player.pos))


func test_squads_in_the_bulwark() -> void:
	var mobs := Spawner._mix_faction("levy", 0)["mobs"] as Array
	check(mobs.size() >= 8, "한 조는 여덟이 넘는다")
	for n in 5:
		var chiefs := 0
		for m: Array in Spawner._mix_faction("levy", n)["mobs"]:
			chiefs += 1 if str(m[0]) == "levy_chief" else 0
		check(chiefs == 1, "조마다 조장은 하나다")
