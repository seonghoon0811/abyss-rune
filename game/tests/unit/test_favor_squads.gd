extends TestCase
## 조건이 걸린 무리를 손으로 조건을 켜지 않고 정말 쓰러뜨려 본다(g1.3.542). 예전엔 이름 있는 적이 없는 조는 다 쓰러뜨려도
## 다음 할 일로 안 넘어갔는데, 부탁 시험이 조건을 손으로 켜서 못 잡았다.

const SPOTS := [
	["ash_07", "l02_rear", ["l02_ask"], "l02_won"],
	["monastery_01", "l03_yard", ["l03_ask"], "l03_won"],
	["bulwark_01", "l04_sien", ["l04_ask"], "l04_sien"],
	["bulwark_01", "l04_berhan", ["l04_ask", "l04_sien", "l04_meet"], "l04_won"],
]


func _place(row: Array) -> World:
	World.release_made()
	World.spawn_default = true
	var w := World.new(default_data(), 5, str(row[0]))
	World.spawn_default = false
	w.auto_on = false
	for k: String in ["pro_woke", "q_m03b", "q_m04", "q_l01", "abbey_ember"] + (row[2] as Array):
		w.set_flag(k)
	for sid: String in w.data.quests["scenes"]:
		w.quests.said[sid] = true
	w.quests.cur = ""
	w.player.hp_max = 1e7
	w.player.hp = 1e7
	_wait(w, 0.5)
	return w


func _wait(w: World, sec: float) -> void:
	var cmd := PlayerCmd.new()
	cmd.cursor = w.player.pos
	for i in roundi(sec / w.dt):
		w.step(cmd)
	w.events.drain()


func _team(w: World, flag: String) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for e: Enemy in w.enemies:
		if str((w._pack_specs.get(e.pack, {}) as Dictionary).get("flag", "")) == flag:
			out.append(e)
	return out


func _kill(w: World, e: Enemy) -> void:
	e.hp = 0.0
	e.drop_dead()
	w.call("_on_kill", e, Vector2.ZERO)


func test_flag_comes_from_killing_the_squad() -> void:
	for row: Array in SPOTS:
		var w := _place(row)
		var flag := str(row[3])
		var team := _team(w, flag)
		check(team.size() >= 5, "%s: 조가 서 있다(%d)" % [row[1], team.size()])
		var chief: Array = team.filter(func(e: Enemy) -> bool: return e.rank == "named")
		var rest: Array = team.filter(func(e: Enemy) -> bool: return e.rank != "named" and e.post != "clerk")
		for i in rest.size():
			check(not w.flags.has(flag), "%s: 남은 병사가 있으면 아직" % row[1])
			_kill(w, rest[i])
		if not chief.is_empty():
			check(not w.flags.has(flag), "%s: 이끄는 이가 서 있으면 아직" % row[1])
			_kill(w, chief[0])
		check(w.flags.has(flag), "%s: 다 쓰러뜨리면 다음으로 넘어간다(기록병은 안 세움)" % row[1])


func test_squad_notices_a_visitor() -> void:
	for row: Array in SPOTS:
		var w := _place(row)
		var team := _team(w, str(row[3]))
		var mid := Watch._middle(team)
		var at := Vector2.INF
		for k in 16:   # 여덟 걸음 앞, 막힌 데 없이 보이는 자리
			var p := mid + Vector2.from_angle(TAU * k / 16.0) * 8.0
			if w.nav.walkable(p) and w.nav.line_clear(p, mid):
				at = p
				break
		check(at != Vector2.INF, "%s: 설 자리가 있다" % row[1])
		if at == Vector2.INF:
			continue
		check(not w.in_safe(at), "%s: 싸움터는 안전한 곳이 아니다" % row[1])
		w.player.place(at)
		_wait(w, 1.5)
		check(team.any(func(e: Enemy) -> bool: return e.state != Enemy.State.IDLE), "%s: 곁에 가면 알아챈다" % row[1])


func test_named_leader_never_melts_into_another_squad() -> void:
	var w := _place(SPOTS[3])
	var team := _team(w, "l04_won")
	var boss: Enemy = team.filter(func(e: Enemy) -> bool: return e.rank == "named")[0]
	var pack := boss.pack
	w.player.place(w.nav.nearest_walkable(boss.pos + Vector2(3, 0), 4.0))
	_wait(w, 1.0)
	for e in team:
		if e != boss:
			_kill(w, e)
	_wait(w, 6.0)
	eq(boss.pack, pack, "베르한은 제 조에 남는다")
	check(boss.duty != "march", "물러나지 않는다")
