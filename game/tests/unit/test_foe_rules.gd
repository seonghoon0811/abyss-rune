extends TestCase
## 이름 있는 적의 그 싸움에만 있는 규칙(FoeRules, g1.3.690): 가스의 부른 이름, 보른의 빚 장부 …


func _world(map := "bulwark_top") -> World:
	World.spawn_default = false
	var w := World.new(default_data(), 7, map)
	w.player.hp_max = 1e7
	w.player.hp = 1e7
	return w


func _named(w: World, nid: String, at: Vector2) -> Enemy:
	var nd := w.data.section("named")
	var foe: Dictionary = nd["foes"][nid]
	var e := w.add_enemy(str(foe["kind"]), at)
	e.apply_named(nid, foe, nd["tiers"][str(foe["tier"])])
	w.give_moves(e)
	e.hp_max = 1e7
	e.hp = 1e7
	e.wake()
	return e


func _run(w: World, sec: float, each := Callable()) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in roundi(sec / w.dt):
		w.step(PlayerCmd.new())
		if each.is_valid():
			each.call()
		out.append_array(w.events.drain())
	return out


func _of(evs: Array[Dictionary], kind: StringName) -> Array[Dictionary]:
	return evs.filter(func(ev: Dictionary) -> bool: return ev["kind"] == kind)


func _gas_pack(w: World) -> Array:
	var at := w.player.pos
	var gas := _named(w, "chain_gas", at + Vector2(6.0, 0.0))
	var dogs: Array[Enemy] = []
	for i in 4:
		var d := w.add_enemy("chain_hound", at + Vector2(5.0, -3.0 + 2.0 * i))
		d.hp_max = 1e6
		d.hp = 1e6
		d.wake()
		dogs.append(d)
	return [gas, dogs]


## 이름이 불린 개만 문다. 다른 개의 이름은 차례로 다 불린다.
func test_only_called_hound_bites() -> void:
	var w := _world()
	var dogs: Array = _gas_pack(w)[1]
	var bad := [0]
	var began := {}
	var evs := _run(w, 30.0, func() -> void:
		for d: Enemy in dogs:
			var on := d.state in [Enemy.State.WINDUP, Enemy.State.MOVE]
			if on and not began.has(d.id):
				began[d.id] = true
				if d != w.foe_rules.called:
					bad[0] += 1
			elif not on:
				began.erase(d.id))
	var calls := _of(evs, &"hound_called")
	var who := {}
	for c in calls:
		who[int(c["n"])] = true
		check(str(c["text"]).ends_with(", 물어!"), "이름을 부른다: %s" % c["text"])
	var tags := {}
	for d in _of(evs, &"hound_named"):
		tags[int(d["n"])] = true
	eq(tags.size(), _of(evs, &"hound_named").size(), "개마다 다른 이름과 목줄 빛깔")
	check(calls.size() >= 4, "30초에 부른 이름 %d" % calls.size())
	check(who.size() >= 4, "차례로 다 불린다: %d" % who.size())
	eq(bad[0], 0, "부르지 않은 개는 물지 않는다")


## 불린 개를 그사이 쓰러뜨리면 가스가 말을 잃는다.
func test_lost_hound_silences() -> void:
	var w := _world()
	_gas_pack(w)
	while w.foe_rules.called == null and w.time < 10.0:
		_run(w, 0.05)
	check(w.foe_rules.called != null, "이름을 부른다")
	w.foe_rules.called.hp = 0.0
	w.foe_rules.called.alive = false
	eq(_of(_run(w, 0.1), &"hound_lost").size(), 1, "불린 개를 잃음")
	var stun := float(w.data.section("named")["rules"]["chain_gas"]["names"]["stun"])
	eq(_of(_run(w, stun - 0.3), &"hound_called").size(), 0, "말을 잃은 동안은 부르지 않는다")
	eq(_of(_run(w, 6.0), &"hound_called").is_empty(), false, "다시 남은 개를 부른다")


## 가만히 맞고 있으면 빚 다섯 줄이 차고 장부 넘기기가 차례를 제치고 온다. 다 받아 내면 새 장을 편다.
func test_debt_fills_and_is_read() -> void:
	var w := _world()
	_named(w, "chain_tally", w.player.pos + Vector2(3.0, 0.0))
	var evs := _run(w, 60.0)
	var hows := {}
	var top := 0
	for d in _of(evs, &"debt_line"):
		hows[d["how"]] = int(hows.get(d["how"], 0)) + 1
		top = maxi(top, int(d["n"]))
	eq(top, 5, "다섯 줄까지 적힌다")
	check(int(hows.get("full", 0)) >= 1 and int(hows.get("read", 0)) >= 1, "차면 장부를 넘기고 새 장: %s" % str(hows))
	check(w.foe_rules.reads <= int(w.data.section("named")["rules"]["chain_tally"]["debt"]["max"]), "한 싸움에 정해진 번까지만")


## 한 바퀴를 안 맞고 넘기면 두 줄이 지워진다.
func test_debt_clears_when_dodged() -> void:
	var w := _world()
	var e := _named(w, "chain_tally", w.player.pos + Vector2(3.0, 0.0))
	_run(w, 0.5)
	w.foe_rules._write(3, "add")
	w.foe_rules._lap_hit = false
	e.laps += 1
	var evs := _run(w, 0.1)
	eq(w.foe_rules.lines, 1, "셋에서 두 줄이 지워져 하나")
	eq(str(_of(evs, &"debt_line").back()["how"]), "clear", "지움")


## 장부를 넘기는 동안 치면 한 줄이 찢긴다.
func test_ledger_tears() -> void:
	var w := _world()
	var e := _named(w, "chain_tally", w.player.pos + Vector2(3.0, 0.0))
	_run(w, 0.5)
	w.foe_rules._write(5, "full")
	var seen := [false]
	var evs := _run(w, 25.0, func() -> void:
		if e.state == Enemy.State.MOVE and str(e.move.get("id", "")) == "tally_ledger" and not seen[0]:
			seen[0] = true
			w.step(PlayerCmd.new())
			e.hits_taken += 4)
	check(seen[0], "빚이 차면 장부를 넘긴다")
	check(_of(evs, &"debt_line").any(func(d: Dictionary) -> bool: return d["how"] == "torn"), "넷을 치면 한 줄이 찢긴다")


## 깃발 없는 기수: 꽂기와 깃발은 그가 어디를 보든 땅에 누운 그림자 셋을 따라 나온다.
func test_flag_follows_shades() -> void:
	var w := _world()
	var e := _named(w, "hama_flagless", w.player.pos + Vector2(3.0, 1.0))
	_run(w, 0.2)
	var c: Dictionary = w.data.section("named")["rules"]["hama_flagless"]["shade"]
	for id: String in ["flag_plant", "flag_call"]:
		for face: float in [0.0, 2.0]:
			e.facing = face
			var got := w.foe_rules.shape_move(e, e._move_def(id))
			for st: Dictionary in got["strikes"]:
				if not st.has("shade"):
					check(not st.has("hub"), "%s: 그림자 아닌 판정은 그대로" % id)
					continue
				var deg := float(c["deg"]) + 120.0 * float(st["shade"])
				near(float(st["deg"]), deg, 0.01, "%s: 그림자 쪽" % id)
				var off := (st["hub"] as Vector2) - e.pos
				near(off.length(), float(st.get("at", 0.0)), 0.01, "%s: 그림자 끝" % id)
				if off.length() > 0.1:
					check(absf(angle_difference(off.angle(), deg_to_rad(deg))) < 0.01, "%s: 깃발이 그림자 위" % id)
	check(not (e._move_def("flag_plant")["strikes"] as Array).any(func(st: Dictionary) -> bool: return st.has("hub")), "원래 정의는 안 바뀐다")


## 할베르: 방패를 든 동안 무덤 곁에 서면 모서리만 쓴다. 떨어지면 다른 기술도 쓴다.
func test_halbert_keeps_the_grave() -> void:
	for near: bool in [true, false]:
		var w := _world()
		var e := _named(w, "hama_halb", w.player.pos + Vector2(0.0, 3.4 if near else 6.0))
		if not near:
			e.home += Vector2(0.0, 30.0)
		w.foe_rules.tick(0.0)   # 싸움이 붙은 것을 규칙이 먼저 안다
		var seen := {}
		var evs := _run(w, 24.0, func() -> void:
			if e.state == Enemy.State.MOVE:
				seen[str(e.move["id"])] = true)
		if near:
			eq(seen.keys(), ["halb_ram"], "무덤 곁에서는 모서리만")
			eq(_of(evs, &"enemy_say").size(), 1, "비키라는 말은 한 번")
		else:
			check(seen.size() >= 3, "무덤에서 멀면 여러 기술 (%s)" % [seen.keys()])


## 할베르: 반이 되면 방패가 깨지고 한참 빈틈, 그 뒤로는 무덤도 지켜 주지 않는다. 쓰러지면 방패가 무덤에 선다.
func test_halbert_shield_breaks_once() -> void:
	var w := _world()
	var e := _named(w, "hama_halb", w.player.pos + Vector2(0.0, 3.4))
	_run(w, 1.0)
	e.hp = e.hp_max * 0.45
	var seen := {}
	var open := [0.0]
	var evs := _run(w, 24.0, func() -> void:
		if e.state == Enemy.State.GROGGY:
			open[0] += w.dt
		if e.phase == 2 and e.state == Enemy.State.MOVE:
			seen[str(e.move["id"])] = true)
	eq(_of(evs, &"off_broken").size(), 1, "방패는 한 번 깨진다")
	check(open[0] > 1.8, "깨진 뒤 빈틈 (%.1f초)" % open[0])
	check(seen.size() >= 3 and not seen.has("halb_wall"), "무덤 곁이라도 칼을 다 쓴다 (%s)" % [seen.keys()])
	e.hp = 0.0
	e._enter(Enemy.State.DEAD)
	eq(_of(_run(w, 0.5), &"shield_laid").size(), 1, "방패가 무덤에 기대어 선다")


## 셋째 줄 방패: 왼쪽 옆자리에 서면 하던 기술을 마치고 앞만 본다. 오른쪽은 통하지 않고, 정해진 번까지만이다.
func test_row_takes_a_side_mate() -> void:
	for left: bool in [true, false]:
		var w := _world()
		var e := _named(w, "glim_row", w.player.pos + Vector2(2.0, 0.0))
		var c: Dictionary = w.data.section("named")["rules"]["glim_row"]["beside"]
		var bitten := [0]
		var evs := _run(w, 60.0, func() -> void:
			if e.state == Enemy.State.GROGGY and e.daze_why == "beside" and not e.move.is_empty():
				bitten[0] += 1
			if e.state == Enemy.State.MOVE:
				w.player.pos = e.pos + Vector2.from_angle(e.facing + (-PI if left else PI) * 0.5) * 1.8)
		var n := _of(evs, &"row_joined").size()
		if left:
			check(n >= 2 and n <= int(c["max"]), "옆자리를 알아본다 (%d번)" % n)
			eq(bitten[0], 0, "알아본 동안엔 덤비지 않는다")
		else:
			eq(n, 0, "오른쪽 자리는 아니다")


## 물알이 붙은 쪽에서 때리면 그 물알만 터지고, 그 몫의 물결 줄이 안 나온다.
func test_mother_loses_the_struck_roe() -> void:
	for i in 4:
		var w := _world()
		var e := _named(w, "rust_mother", w.player.pos + Vector2(3.0, 0.0))
		_run(w, 0.2)
		eq(w.foe_rules.roe.count(true), 4, "처음엔 넷이 다 찼다")
		var lines := (w.foe_rules.shape_move(e, e._move_def("rust_wave"))["strikes"] as Array).size()
		var ang: float = [-0.7, 0.7, -2.4, 2.4][i]
		w.player.pos = e.pos + Vector2.from_angle(e.facing + ang) * 2.5
		e.hp -= e.hp_max * 0.05
		w.foe_rules.tick(w.dt)
		eq(w.foe_rules.roe.find(false), i, "때린 쪽의 물알이 터진다")
		eq(w.foe_rules.roe.count(true), 3, "하나만 터진다")
		eq(_of(w.events.drain(), &"roe_burst").size(), 1, "한 번만 알린다")
		var after := w.foe_rules.shape_move(e, e._move_def("rust_wave"))["strikes"] as Array
		check(after.size() < lines, "물결 줄이 준다 (%d → %d)" % [lines, after.size()])
		check(after.any(func(st: Dictionary) -> bool: return not st.has("roe")), "물알이 없어도 가운데 줄은 온다")


## 녹물 속에 들어갔다 나오면 물알이 다시 찬다.
func test_mother_refills_underwater() -> void:
	var w := _world()
	var e := _named(w, "rust_mother", w.player.pos + Vector2(3.0, 0.0))
	_run(w, 0.2)
	w.foe_rules.roe[1] = false
	w.foe_rules.roe[2] = false
	var back := [false]
	var evs := _run(w, 60.0, func() -> void:
		if e.gone:
			back[0] = true)
	check(back[0], "한 번은 녹물 속으로 들어간다")
	check(not _of(evs, &"roe_full").is_empty(), "다시 찬 것을 알린다")
	eq(w.foe_rules.roe.count(true), 4, "넷이 다시 찬다")


## 등짐 곁에 서면 거상의 손이 비켜 간다. 그 탓에 못 치면 비틀거리고 짐 하나가 넘어진다. 짐 밖이면 그대로 맞는다.
func test_half_giant_spares_the_bales() -> void:
	for near: bool in [true, false]:
		var w := _world()
		var e := _named(w, "cog_half", w.player.pos + Vector2(3.0, 0.0))
		_run(w, 0.1)
		eq(w.foe_rules.bales.size(), 3, "짐은 셋")
		w.player.iframe_t = 0.0
		var at := w.foe_rules.bales[0]
		w.player.pos = at if near else at + Vector2(0.0, 3.0)
		var hp := w.player.hp
		var o := {"shape": "circle", "center": w.player.pos, "r": 3.0, "dir": Vector2.RIGHT, "dmg": 10.0, "fx": "slam", "move": "half_palm", "safe": []}
		e.state = Enemy.State.MOVE
		w._enemy_order(e, o.merged({"delay": 0.0, "linger": 0.0, "tick": 0.5, "tag": ""}))
		var evs := w.events.drain()
		evs.append_array(_run(w, 0.1))
		if near:
			eq(w.player.hp, hp, "짐 곁에서는 안 맞는다")
			eq(_of(evs, &"bale_spared").size(), 1, "짐 하나가 넘어진다")
			eq(w.foe_rules.bales.size(), 2, "둘이 남는다")
			eq(e.state, Enemy.State.GROGGY, "비틀거린다")
			eq(e.daze_why, "spare", "제 비틀거림")
			check(w.foe_rules.spared.is_empty(), "한동안은 다른 짐도 지켜 주지 않는다")
		else:
			check(bool(_of(evs, &"boss_strike")[0]["landed"]), "짐 밖에서는 맞는다")
			eq(w.foe_rules.bales.size(), 3, "짐은 그대로")


## 짐은 셋뿐이고, 한 번 지켜 준 뒤에는 again초를 기다려야 남은 짐이 다시 지켜 준다.
func test_bales_rest_between() -> void:
	var w := _world()
	var e := _named(w, "cog_half", w.player.pos + Vector2(3.0, 0.0))
	_run(w, 0.1)
	w.player.pos = w.foe_rules.bales[1]
	w.foe_rules._spare(e, {"shape": "circle", "center": w.player.pos, "r": 3.0, "dir": Vector2.RIGHT, "safe": [w.player.pos], "safe_r": 2.0})
	w.player.pos = e.pos + Vector2(4.0, 0.0)
	var again := float(w.foe_rules.cfg["bales"]["again"])
	check(_of(_run(w, again - 1.0), &"bales_lit").is_empty(), "아직 꺼져 있다")
	eq(_of(_run(w, 1.5), &"bales_lit").size(), 1, "다시 켜진다")
	eq(w.foe_rules.spared.size(), 2, "남은 둘만")


## 열린 문턱을 밟으면 오슬란이 걸어와 빗장을 지르고 등을 보인다. 닫힌 문은 길을 막고, 둘째 단계의 빗장은 열린 문에서만 뻗는다.
func test_king_shuts_the_open_door() -> void:
	var w := _world("cathedral_02")
	w.player.pos = Vector2(-48.0, -68.0)
	var e := _named(w, "oslan", Vector2(-44.17, -68.06))   # 지도에 선 자리
	_run(w, 0.1)
	eq(w.foe_rules.doors.count(true), 4, "문 넷이 열려 있다")
	var gates := w.data.section("named")["moves"]["oslan_gates"] as Dictionary
	eq((w.foe_rules.shape_move(e, gates.merged({"id": "oslan_gates"}))["strikes"] as Array).size(), 9, "열린 문 넷과 제 앞 한 줄, 어긋난 넷")
	var door := FoeRules.door_at(e, w.foe_rules.cfg, 0)
	var seen := [0.0]
	var evs := _run(w, 16.0, func() -> void:
		if w.foe_rules.doors[0]:
			w.player.pos = door
		if e.state == Enemy.State.GROGGY and e.daze_why == "shut":
			seen[0] += w.dt
			check(absf(angle_difference(e.facing, (door - e.pos).angle())) < 0.2, "문을 보고 있다"))
	eq(_of(evs, &"king_door_go").size(), 1, "한 번 부른다")
	eq(_of(evs, &"king_door_shut").size(), 1, "한 번 닫는다")
	near(float(seen[0]), float(w.foe_rules.cfg["doors"]["shut"]), 0.15, "빗장을 지르는 동안")
	eq(w.foe_rules.doors.count(true), 3, "셋이 남는다")
	check(not w.nav.walkable(door), "닫힌 문은 막는다")
	check(w.nav.walkable(w.player.pos), "문턱에 섰던 이는 밀려난다")
	eq((w.foe_rules.shape_move(e, gates.merged({"id": "oslan_gates"}))["strikes"] as Array).size(), 8, "닫힌 문에서는 안 뻗는다")
	e.hp = 0.0
	e.alive = false
	_run(w, 0.1)
	check(w.nav.walkable(door), "그가 쓰러지면 길이 트인다")


## 문서함 곁에 들면 파수장이 달려와 감싼다: 막는 앞이 함을 보니 뒤에서는 다 맞는다. 절반 아래에서는 함이 넘어져 더는 안 온다.
func test_warden_hugs_the_case() -> void:
	var w := _world("bulwark_01")
	w.player.pos = Vector2(72.0, 1.0)
	var e := _named(w, "bw_deed", Vector2(75.6, 0.0))
	_run(w, 0.1)
	check(w.foe_rules.case_on, "문서함이 서 있다")
	var box := FoeRules.case_at(e, w.foe_rules.cfg)
	check(not w.nav.walkable(box), "문서함은 길을 막는다")
	var hug := [0]
	var bare := [true]
	var each := func() -> void:
		w.player.pos = w.nav.nearest_walkable(box + (box - e.pos).normalized() * 1.5, 2.0)
		if e.state == Enemy.State.MOVE and str(e.move["id"]) == "deed_hug":
			hug[0] += 1
			bare[0] = bool(bare[0]) and not e.blocks((box - e.pos).normalized()) and e.blocks((e.pos - box).normalized())
	var evs := _run(w, 14.0, each)
	eq(_of(evs, &"case_touched").size(), 1, "한 번 부른다")
	near(float(hug[0]) * w.dt, 3.2 * e.tempo, 0.2, "감싸는 동안")
	check(bool(bare[0]), "함 쪽은 막히고 등은 빈다")
	e.hp = e.hp_max * 0.4
	evs = _run(w, 20.0, each)
	eq(_of(evs, &"case_fell").size(), 1, "함이 넘어진다")
	check(_of(evs, &"case_touched").is_empty(), "더는 안 온다")
	check(w.nav.walkable(box), "넘어진 뒤에는 막지 않는다")


## 제7호가 번호를 부르면 받은 번호의 판 위만 비켜 간다. 다른 번호 위에서는 맞는다.
func test_only_my_number_is_spared() -> void:
	for mine: bool in [true, false]:
		var w := _world("test_open")
		var e := _named(w, "vt_seven", w.player.pos + Vector2(4.0, 0.0))
		var evs := _run(w, 0.1)
		eq(_of(evs, &"ticket_given").size(), 1, "번호를 받는다")
		var n := w.foe_rules.number
		e.phase = 2
		e.state = Enemy.State.CHASE
		e._start_move(e._move_def("seven_ticket"), w)
		eq(w.foe_rules.plates.size(), 3, "번호판 셋")
		var at := w.foe_rules.plates[n if mine else (n + 1) % 3]
		evs = _run(w, 3.4 * e.tempo, func() -> void:
			w.player.pos = at
			w.player.iframe_t = 0.0)
		var hits := _of(evs, &"boss_strike")
		check(not hits.is_empty(), "내리찍는다")
		eq(bool(hits[0]["landed"]), not mine, "제 번호 위에서만 안 맞는다")


## 톨이 귀를 댄 동안: 뛰어다니면 발밑에 떨어지고, 멈춰 서면 못 듣고 제 등 너머를 무너뜨린 뒤 엎드린다.
func test_tol_hears_only_footsteps() -> void:
	for quiet: bool in [true, false]:
		var w := _world("test_open")
		var e := _named(w, "mn_tol", w.player.pos + Vector2(5.0, 0.0))
		_run(w, 0.1)
		e.state = Enemy.State.CHASE
		e._start_move(e._move_def("tol_hear"), w)
		var evs := _run(w, 4.9 * e.tempo, func() -> void: w.player._still_t = 1.0 if quiet else 0.0)
		eq(_of(evs, &"ear_listen").size(), 1, "한마디")
		var hits := _of(evs, &"boss_strike")
		eq(hits.size(), 4, "바위 넷")
		eq(_of(evs, &"ear_miss").size(), 4 if quiet else 0, "못 들은 수")
		eq(_of(evs, &"ear_fooled").size(), 1 if quiet else 0, "멈춰 섰을 때만 속는다")
		eq(e.state == Enemy.State.GROGGY and e.daze_why == "hush", quiet, "엎드린다")


## 마딘이 굴린 장작은 제가 적신 땅에서 꺼진다. 마른 땅에서는 끝까지 구른다.
func test_madin_douses_his_own_log() -> void:
	for wet: bool in [true, false]:
		var w := _world("test_open")
		var from := w.player.pos + Vector2(8.0, 0.0)
		var e := _named(w, "madin", from)
		_run(w, 0.1)
		if wet:
			w.foe_rules.struck(e, {"move": "madin_skin", "center": e.pos + Vector2(-5.0, 0.6), "r": 1.8}, false)
		eq(w.foe_rules.wets.size(), 1 if wet else 0, "젖은 자리")
		e.state = Enemy.State.CHASE
		e._start_move(e._move_def("madin_log"), w)
		var evs := _run(w, 2.0 * e.tempo, func() -> void: w.player.iframe_t = 1.0)
		eq(_of(evs, &"log_doused").size(), 1 if wet else 0, "젖은 땅에서만 꺼진다")
		eq(e.state == Enemy.State.GROGGY and e.daze_why == "steam", wet, "김을 뒤집어쓴다")
		var far := 0.0
		for h: Dictionary in _of(evs, &"boss_strike"):
			far = maxf(far, ((h["o"] as Dictionary)["center"] as Vector2).distance_to(from))
		check(far < 5.0 if wet else far > 9.0, "꺼진 자리 너머로는 안 닿는다(%.1f)" % far)


## 기름칠하는 기계는 미끄러지다 벽에 막히면 박힌다. 다른 기술로는 안 박힌다.
func test_grease_unit_wedges_in_a_wall() -> void:
	var w := _world()
	var e := _named(w, "cog_grease", w.player.pos + Vector2(3.0, 0.0))
	_run(w, 0.1)
	e.state = Enemy.State.MOVE
	e.move = {"id": "grease_arc"}
	check(not w.foe_rules.try_wedge(e), "팔을 돌리다가는 안 박힌다")
	e.move = {"id": "grease_slip"}
	check(w.foe_rules.try_wedge(e), "미끄러지다 박힌다")
	eq(e.daze_why, "stuck", "박힌 몸짓")
	eq(_of(w.events.drain(), &"foe_stuck").size(), 1, "한 번 알린다")


## 서리 등은 제가 얼린 고리 위로 뛰어내리면 미끄러진다. 고리 밖이면 멀쩡하고, 한 번 미끄러지면 고리도 깨진다.
func test_frost_lamp_slips_on_its_own_ice() -> void:
	for on_ring: bool in [true, false]:
		var w := _world()
		var e := _named(w, "cis_frost", w.player.pos + Vector2(9.0, 0.0))
		_run(w, 0.1)
		e.state = Enemy.State.MOVE
		var ring := {"shape": "ring", "center": e.pos, "r0": 2.8, "r": 5.0, "dir": Vector2.RIGHT, "dmg": 0.0, "fx": "ice", "move": "frost_ring"}
		w.foe_rules.struck(e, ring, false)
		check(not w.foe_rules.rime.is_empty(), "고리가 남는다")
		w.foe_rules.struck(e, ring.merged({"move": "frost_beam", "shape": "line"}, true), false)
		eq(e.state, Enemy.State.MOVE, "뛰지 않았으면 안 미끄러진다")
		e.pos += Vector2(3.8 if on_ring else 7.0, 0.0)
		w.foe_rules.struck(e, {"shape": "circle", "center": e.pos, "r": 1.9, "dir": Vector2.RIGHT, "dmg": 0.0, "fx": "ice", "move": "frost_hop"}, false)
		eq(e.state == Enemy.State.GROGGY, on_ring, "고리 위에서만 미끄러진다")
		eq(w.foe_rules.rime.is_empty(), on_ring, "미끄러지면 고리가 깨진다")
		if on_ring:
			eq(e.daze_why, "slip", "제 미끄러짐")


## 서리 고리는 life초 뒤에 녹는다.
func test_rime_melts() -> void:
	var w := _world()
	var e := _named(w, "cis_frost", w.player.pos + Vector2(9.0, 0.0))
	_run(w, 0.1)
	w.foe_rules.struck(e, {"shape": "ring", "center": e.pos, "r0": 2.8, "r": 5.0, "move": "frost_ring"}, false)
	w.foe_rules.rime["t"] = 0.05
	eq(_of(_run(w, 0.2), &"rime_gone").size(), 1, "녹는다")
	check(w.foe_rules.rime.is_empty(), "남지 않는다")


## 얼음 낚는 자는 구멍 곁에서 쓴 기술을 입질로 안다. 구멍 하나에 한 번이고, 멀리서 쓰면 모른다.
func test_angler_takes_a_skill_for_a_bite() -> void:
	for near: bool in [true, false]:
		var w := _world()
		var e := _named(w, "cis_angler", w.player.pos + Vector2(6.0, 0.0))
		_run(w, 0.1)
		e.state = Enemy.State.MOVE
		w.foe_rules.struck(e, {"shape": "circle", "center": w.player.pos + Vector2(1.0 if near else 9.0, 0.0), "r": 1.5, "move": "hole_line"}, false)
		eq(w.foe_rules.holes.size(), 1, "구멍이 남는다")
		w.player.act = Player.Act.SKILL
		w.player.skill_spot = w.player.pos
		w.foe_rules.tick(1.0 / 60.0)
		eq(e.state == Enemy.State.GROGGY, near, "곁에서 쓴 기술만 입질로 안다")
		eq(w.foe_rules.holes.size(), 0 if near else 1, "속은 구멍은 닫힌다")
		if near:
			eq(e.daze_why, "bite", "제 헛입질")


## 구멍은 life초 뒤에 얼고, 기술을 쓰던 채로 구멍이 뚫리면 입질이 아니다.
func test_holes_freeze_over() -> void:
	var w := _world()
	var e := _named(w, "cis_angler", w.player.pos + Vector2(6.0, 0.0))
	_run(w, 0.1)
	w.player.act = Player.Act.SKILL
	w.player.skill_spot = w.player.pos
	w.foe_rules.tick(1.0 / 60.0)
	w.foe_rules.struck(e, {"shape": "circle", "center": w.player.pos, "r": 1.5, "move": "hole_line"}, false)
	w.foe_rules.tick(1.0 / 60.0)
	check(e.state != Enemy.State.GROGGY, "이미 쓰던 기술은 입질이 아니다")
	w.foe_rules.holes[0]["t"] = 0.01
	w.foe_rules.tick(0.05)
	check(w.foe_rules.holes.is_empty(), "다시 언다")


## 승강로 파수병: 추를 매단 줄을 쥔 동안 세게 맞으면 놓치고, 남은 추의 판정도 사라진다. 다른 기술 도중에는 안 놓친다.
func test_lift_warden_loses_the_rope() -> void:
	for id: String in ["lift_drop", "lift_swing"]:
		var w := _world()
		var e := _named(w, "post_lift", w.player.pos + Vector2(4.0, 0.0))
		_run(w, 0.1)
		e.state = Enemy.State.MOVE
		e.move = (w.data.section("named")["moves"][id] as Dictionary).merged({"id": id})
		w.foe_rules.tick(w.dt)
		e.hp -= e.hp_max * 0.06
		w.foe_rules.tick(w.dt)
		eq(e.daze_why == "rope", id == "lift_drop", id + ": 줄을 놓치나")
		eq(_of(w.events.drain(), &"rope_lost").size(), 1 if id == "lift_drop" else 0, id + ": 알림")


## 명령을 기다리는 기관: 기술 다섯을 마칠 때마다 멈춰 서서 다음 명령을 기다린다.
func test_order_engine_waits_for_orders() -> void:
	var w := _world()
	var e := _named(w, "post_order", w.player.pos + Vector2(5.0, 0.0))
	var used := [0]
	var last := [Enemy.State.IDLE]
	var at: Array[int] = []
	var evs := _run(w, 45.0, func() -> void:
		if e.state != Enemy.State.MOVE and last[0] == Enemy.State.MOVE:
			used[0] += 1
		if e.state == Enemy.State.GROGGY and last[0] != Enemy.State.GROGGY:
			at.append(used[0])
		last[0] = e.state)
	var waits := _of(evs, &"order_wait")
	check(waits.size() >= 1, "45초에 기다린 횟수 %d (기술 %d)" % [waits.size(), used[0]])
	check(not at.is_empty() and at[0] == 5, "다섯을 마치고 처음 멈춘다: %s" % [at])
	eq(str(waits[0]["text"]), "다음 명령 대기.", "말한다")


## 피리 부는 이벤은 피리를 세 번 불면 숨을 고르고(물러서기는 세지 않는다), 태엽을 감는 이는 기술 여섯이면 굳는다.
func test_breath_and_spring_run_out() -> void:
	for who: Array in [["even", "breath"], ["bw_wind", "wound"]]:
		var w := _world()
		var rule: Dictionary = w.data.section("named")["rules"][who[0]]["wait"]
		var only: Array = rule.get("only", [])
		var e := _named(w, str(who[0]), w.player.pos + Vector2(5.0, 0.0))
		var used := [0]
		var last := [Enemy.State.IDLE, ""]
		var at: Array[int] = []
		_run(w, 60.0, func() -> void:
			if e.state != Enemy.State.MOVE and last[0] == Enemy.State.MOVE and (only.is_empty() or last[1] in only):
				used[0] += 1
			if e.state == Enemy.State.GROGGY and last[0] != Enemy.State.GROGGY and e.daze_why == str(who[1]):
				at.append(used[0])
			last[0] = e.state
			last[1] = str(e.move.get("id", "")))
		check(not at.is_empty() and at[0] == int(rule["every"]), "%s: %d번 뒤 처음 멈춘다 %s (센 기술 %d)" % [who[0], int(rule["every"]), at, used[0]])
		check((e.manner.cfg.get("clips", {}) as Dictionary).has(str(who[1])) if e.manner != null else false, str(who[0]) + ": 그 틈의 몸짓이 있다")
