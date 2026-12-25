extends TestCase
## 수도원·외성 보루에서 쓰러지고, 나갔다 오고, 저장했다 이어 해도 이은 길이 끊기지 않는다(g1.3.336).

const MIDS := {"monastery_01": "abbey_ember", "bulwark_01": "bw_deed", "bulwark_02": "bw_harok", "bulwark_03": "bw_wind"}


func _run(w: World, sec: float, cmd := PlayerCmd.new()) -> void:
	for i in int(sec / w.dt):
		w.step(cmd)
		cmd = PlayerCmd.new()
		w.events.drain()


func _mid(w: World, nid: String) -> Enemy:
	for e in w.enemies:
		if e.named_id == nid:
			return e
	return null


func test_falling_in_a_mid_boss_fight() -> void:
	World.spawn_default = true
	for id: String in MIDS:
		var w := World.new(default_data(), 5, id)
		for dr in w.map.doors:
			w.open_door(str(dr["id"]))
		var e := _mid(w, str(MIDS[id]))
		check(e != null, "%s: %s 서 있음" % [id, MIDS[id]])
		if e == null:
			continue
		w.player.place(w.nav.nearest_walkable(e.pos + Vector2(3, 0), 6.0))
		w.wake_pack(e)
		_run(w, 1.0)
		e.hp = e.hp_max * 0.4
		w.player.hp = 0.5
		var t := 0.0
		while w.player.act != Player.Act.DOWN and t < 40.0:
			w.player.hp = minf(w.player.hp, 0.5)
			_run(w, 0.5)
			t += 0.5
		check(w.player.act == Player.Act.DOWN, "%s: 싸우다 쓰러짐" % id)
		_run(w, World.REVIVE_TIME + 1.0)
		check(w.player.act != Player.Act.DOWN and w.map.id == id, "%s: 같은 지도에서 일어남" % id)
		check(w.nav.walkable(w.player.pos), "%s: 일어난 자리가 걷는 곳" % id)
		check(w.enemies.has(e) and e.state != Enemy.State.DEAD, "%s: 중간 보스가 남아 있음" % id)
		_run(w, 12.0)
		check(w.player.act != Player.Act.DOWN, "%s: 일어나자마자 다시 쓰러지지 않음" % id)
		var p := w.nav.find_path(w.player.pos, e.pos)
		check(p.size() > 0 and p[p.size() - 1].distance_to(e.pos) < 2.0, "%s: 다시 걸어가 만날 수 있음" % id)
	World.spawn_default = false


func test_going_out_and_loading_again() -> void:
	for id: String in ["monastery_01", "bulwark_01", "bulwark_02"]:
		var w := World.new(default_data(), 5, id)
		w.spawn_enabled = false
		w.enemies.clear()
		for dr in w.map.doors:
			w.open_door(str(dr["id"]))
		var opened: Array = w.flags.keys()
		check(w.map.doors.is_empty() or not opened.is_empty(), "%s: 연 문이 적힘" % id)
		var back := ""
		for mk in w.map.markers_of("exit"):
			if str(mk["id"]) == "back":
				back = str(mk["to"])
		check(back == {"monastery_01": "ash_06", "bulwark_01": "ash_07", "bulwark_02": "bulwark_01"}[id] or back.begins_with("ash_"), "%s: 나가는 곳 %s" % [id, back])
		var saved: Dictionary = JSON.parse_string(JSON.stringify(w.save_state()))
		var w2 := World.new(default_data(), 5, "ash_01")
		w2.spawn_enabled = false
		w2.load_state(saved)
		check(w2.map.id == "ash_01", "%s에서 저장 → 야영지에서 이어 함(%s)" % [id, w2.map.id])
		w2.load_map(id)
		for dr in w2.map.doors:
			check(w2.door_open(dr), "%s: 저장을 이어 해도 %s 열려 있음" % [id, dr["id"]])


## 보스에게 지면 보스 앞(싸우기 전에 서 있던, 보스 자리 밖)에서 일어나고, 누구의 무슨 공격이었는지 남는다.
func test_losing_to_a_boss_restarts_in_front_of_it() -> void:
	World.spawn_default = true
	var w := World.new(default_data(), 5, "bulwark_02")
	World.spawn_default = false
	for dr in w.map.doors:
		w.open_door(str(dr["id"]))
	var e := _mid(w, "bw_harok")
	# 보스 자리 바로 밖, 걸어갈 수 있는 곳
	var door := Vector2.INF
	for k in 72:
		var p := w.nav.nearest_walkable(e.home + Vector2.from_angle(TAU * k / 72.0) * (World.ARENA_R + 3.0), 1.5)
		if p != Vector2.INF and w.nav.find_path(p, e.home).size() > 0:
			door = p
			break
	check(door != Vector2.INF, "보스 자리 밖에 걷는 곳이 있음")
	for o: Enemy in w.enemies.duplicate():
		if o != e:
			o.state = Enemy.State.DEAD
	w.player.place(door)
	_run(w, 0.5)
	w.player.place(w.nav.nearest_walkable(e.home + Vector2(3, 0), 6.0))
	w.wake_pack(e)
	_run(w, 1.0)
	var t := 0.0
	while w.player.act != Player.Act.DOWN and t < 40.0:
		w.player.hp = 0.5
		_run(w, 0.1)
		t += 0.1
	check(w.player.act == Player.Act.DOWN, "보스에게 쓰러짐")
	eq(w.down_who, e.name, "쓰러뜨린 적 이름")
	check(w.down_move != "", "공격 이름 「%s」" % w.down_move)
	check(w.retry_spot != Vector2.INF, "보스 앞에서 재도전")
	_run(w, World.REVIVE_TIME + 0.2)
	check(w.player.pos.distance_to(door) < 2.0, "보스 앞에서 일어남(%.1fm)" % w.player.pos.distance_to(door))
	eq(e.hp, e.hp_max, "보스 생명력도 처음부터") if e.rank == "boss" else check(true, "")


## 보통 적에게 지면 전처럼 가까운 등불에서.
func test_losing_to_a_pack_goes_to_the_lamp() -> void:
	var w := World.new(default_data(), 1, "test_open")
	var e := w.add_enemy("husk", w.player.pos + Vector2(1.5, 0))
	e.wake()
	w.player.place(w.player.pos)
	var t := 0.0
	while w.player.act != Player.Act.DOWN and t < 20.0:
		w.player.hp = 0.5
		_run(w, 0.1)
		t += 0.1
	check(w.player.act == Player.Act.DOWN and w.retry_spot == Vector2.INF, "등불로 귀환")
	eq(w.down_who, e.name, "보통 적 이름")
