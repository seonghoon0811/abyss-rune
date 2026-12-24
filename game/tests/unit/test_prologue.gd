extends TestCase
## 게임 첫 5분: 서쪽 고갯길에서 야영지까지(Prologue, ash_10).


func _begin() -> World:
	var w := World.new(default_data(), 1)
	Prologue.begin(w)
	return w


func test_starts_far_west_and_camp_gate_ends_it() -> void:
	var w := _begin()
	eq(w.map.id, Prologue.MAP, "새 캐릭터는 서쪽 끝 장에서 시작")
	var road := w.nav.find_path(w.player.pos, Vector2(-74, -4))
	var len := 0.0
	var last := w.player.pos
	for p in road:
		len += last.distance_to(p)
		last = p
	check(len > 440.0 and len < 560.0, "이 장에서 걷는 길 %.0fm" % len)
	_walk_out(w)
	eq(w.map.id, Prologue.MAP, "수레와 사람들을 두고는 다음 장으로 못 넘어간다")
	w.set_flag(PrologueTale.HELD)
	_walk_out(w)
	eq(w.map.id, "ash_01", "걸어서 야영지가 있는 장으로 넘어온다")
	check(not Prologue.active(w) and w.flags.has(Prologue.DONE), "넘어오면 프롤로그가 끝난다")
	check(not w.nav.find_path(w.player.pos, w.map.spawn).is_empty(), "서쪽 문을 지나 야영지 안까지 길이 이어진다")
	w.release_made()


func _walk_out(w: World) -> void:
	w.player.place(Vector2(-78, -4))
	for i in int(3.0 / w.dt):
		var c := PlayerCmd.new()
		c.move_held = true
		c.cursor = w.player.pos + Vector2(6, 0)
		w.step(c)


func test_every_spot_is_open_ground() -> void:
	var w := _begin()
	for id: String in ["pro_pass", "pro_inn", "pro_dark", "pro_yura", "pro_cart", "pro_hill"]:
		var hit := false
		for mk in w.map.markers_of("spot"):
			if str(mk["id"]) == id:
				hit = true
				var at := MapDef.marker_pos(mk)
				for k in 8:
					check(w.nav.walkable(at + Vector2.from_angle(k * TAU / 8.0) * 1.8), "%s 둘레는 사람이 누울 만큼 비었다" % id)
				check(not w.nav.find_path(w.player.pos, at).is_empty(), "%s까지 걸어갈 수 있다" % id)
		check(hit, "%s 표식" % id)
	w.release_made()


func test_dead_and_beasts_keep_apart_and_far_from_fire() -> void:
	World.spawn_default = true
	var w := _begin()
	World.spawn_default = false
	var dead: Array[Vector2] = []
	var beasts: Array[Vector2] = []
	for e in w.enemies:
		(dead if e.faction == "" else beasts).append(e.pos)
	eq(dead.size(), 35, "망자 서른다섯")
	eq(beasts.size(), 13, "밤짐승 열셋(등이 꺼진 길 여섯, 수레를 끌고 가는 길 일곱)")
	for p in beasts:
		check(p.distance_to(Vector2(-70, -4)) > 50.0, "야영지 서쪽 문 앞은 비었다(%s)" % p)
	for p in dead:
		check(p.distance_to(Vector2(-14, -12)) > 225.0, "망자는 야영지 불에서 225m 밖(%s)" % p)
		check(p.distance_to(w.map.spawn) > 45.0, "시작 자리 곁에는 적이 없다")
		for q in beasts:
			check(p.distance_to(q) > 70.0, "망자와 짐승은 떨어져 산다")
	w.release_made()


func test_no_lamp_no_recall_and_revive_on_the_road() -> void:
	var w := _begin()
	var lamp := MapDef.marker_pos(w.map.markers_of("lamp")[0])
	w.player.place(w.nav.nearest_walkable(lamp + Vector2(1, 1), 4.0))
	for i in 5:
		w.step(PlayerCmd.new())
	check(w.lit_lamps.is_empty(), "아직 등불이 켜지지 않는다")
	check(not w.start_recall(), "돌아갈 불이 없어 귀환도 안 된다")
	_fall_at(w, Vector2(-298, 20))
	check(w.player.pos.distance_to(Vector2(-300, 22)) > 30.0 and w.player.pos.x > -480.0, "수레를 되찾기 전에는 병사들 한가운데가 아니라 그 앞에서 일어난다(%s)" % w.player.pos)
	w.set_flag(PrologueTale.HELD)
	_fall_at(w, Vector2(-262, 2))
	check(w.player.pos.distance_to(Vector2(-300, 22)) < 6.0, "쓰러지면 바로 앞에서 지나온 자리에서 일어난다(%s)" % w.player.pos)
	w.release_made()


func _fall_at(w: World, at: Vector2) -> void:
	w.player.place(w.nav.nearest_walkable(at, 4.0))
	w.player.hp = 0.0
	w.player.act = Player.Act.DOWN
	w.player.down_t = 99.0
	w.step(PlayerCmd.new())


func test_save_in_the_middle_and_old_saves() -> void:
	var w := _begin()
	w.player.place(Vector2(-372, -12))
	var d := w.save_state()
	var n := World.new(default_data(), 1)
	n.load_state(d)
	eq(n.map.id, Prologue.MAP, "도중에 껐다 켜면 그 길에서 이어 한다")
	check(Prologue.active(n) and n.player.pos.distance_to(Vector2(-372, -12)) < 6.0, "지나온 자리에서")
	var o := World.new(default_data(), 1)
	o.load_state({"map": "ash_01", "pos": [], "visited": ["ash_01"]})
	eq(o.map.id, "ash_01", "옛 저장은 야영지에서 그대로")
	check(not Prologue.active(o), "옛 저장은 프롤로그를 겪지 않는다")
	for v: World in [w, n, o]:
		v.release_made()


## 새 들판의 싸우는 구역에는 모두 적이 있다(12-23: 첫 구역 여섯 곳이 야영지로 잘못 읽혀 비어 있었다).
func test_no_fighting_zone_is_empty() -> void:
	for id: String in ["ash_04", "ash_05", "ash_06", "ash_07", "ash_08", "ash_09"]:
		World.spawn_default = true
		var w := World.new(default_data(), 1, id)
		World.spawn_default = false
		var z: Dictionary = w.map.zones.filter(func(o: Dictionary) -> bool: return str(o["id"]) not in ["e_post", "s_post"])[0]   # 징발군 초소는 열여덟이 서는 작은 자리다
		var c := 0
		for e in w.enemies:
			c += 1 if str(w.map.zone_at(e.pos).get("id", "")) == str(z["id"]) else 0
		check(c > 25, "%s %s 적 %d" % [id, z["name"], c])
		w.release_made()


# ------------------------------------------------------------------ 「수레와 사람들」(PrologueTale, g1.3.463)

func _run(w: World, sec: float, until := Callable()) -> Array[String]:
	var said: Array[String] = []
	for i in int(sec / w.dt):
		w.step(PlayerCmd.new())
		for e: Dictionary in w.events.drain():
			if e["kind"] == &"quest_line":
				said.append(str(e["who"]))
		if until.is_valid() and bool(until.call()):
			break
	return said


func test_five_set_out_and_eight_come_back() -> void:
	var w := _begin()
	_run(w, 0.1)
	eq(w.tale.crew.size(), 4, "길동무 넷")
	eq(w.quests.marks().size(), 0, "프롤로그 동안 느낌표가 없다")
	eq(w.quests.todo(), "사라진 수레 찾기", "맡은 일이 할 일로 나온다")
	check(_run(w, 45.0, func() -> bool: return w.flags.has("pro:pass")).has("holen"), "고갯길에서 말한다")
	w.spawn_enabled = true
	for at: Vector2 in [Vector2(-500, -60), Vector2(-420, -36)]:
		w.player.place(w.nav.nearest_walkable(at, 6.0))
		_run(w, 60.0, func() -> bool: return w.tale.beat == "" and w.player.pos.x < -430.0 or w.flags.has("pro:dark"))
	w.player.hp = w.player.hp_max
	w.player.place(w.nav.nearest_walkable(Vector2(-300, 20), 6.0))
	_run(w, 1.0)
	eq(w.tale.beat, "cart", "빼앗긴 수레 자리")
	eq(w.tale.guards.size(), 4, "수레를 지키는 병사 넷")
	for e in w.tale.guards:
		eq(e.pack, w.tale.guards[0].pack, "네 병사는 한 조다")
		check(e.state != Enemy.State.IDLE or e.pos.distance_to(w.tale.cart["pos"]) < 14.0, "순찰하러 떠나지 않고 수레를 지킨다")
	for who: String in ["hamel", "rie", "toban"]:
		eq(str(w.tale.crew[who]["act"]), "tied", "%s 묶여 있다" % who)
	_run(w, 12.0)
	check(not w.flags.has(PrologueTale.HELD) and not w.tale.crew["hamel"]["act"] == "cart", "병사가 서 있는 동안은 풀어 줄 수 없다")
	for e in w.tale.guards:
		e.hp = 0.0
		e.alive = false
		e.state = Enemy.State.DEAD
	w.enemies = w.enemies.filter(func(e: Enemy) -> bool: return e.alive and e.pos.distance_to(w.player.pos) > 60.0)
	w.player.hp = w.player.hp_max   # 여기서부터는 대롱에 빼앗기는 몫만 본다
	var least := [1.0]
	_run(w, 90.0, func() -> bool:
		least[0] = minf(least[0], w.player.hp / w.player.hp_max)
		return w.flags.has(PrologueTale.HELD))
	check(w.flags.has(PrologueTale.HELD), "수레를 되찾았다")
	eq(w.tale.crew.size(), 7, "길동무 넷과 되찾은 셋")
	check(least[0] > 0.3, "대롱에 룬을 빼앗겨도 죽지는 않는다(%.2f)" % least[0])
	_run(w, 0.5)
	eq(str(w.tale.cart["tow"]), "holen", "홀렌이 수레를 끈다")
	# 언덕을 넘을 때까지 수레가 따라온다
	var far := 0.0
	for i in int(20.0 / w.dt):
		var c := PlayerCmd.new()
		c.move_held = true
		c.cursor = w.tale.target_pos()
		w.step(c)
		w.events.drain()
		far = maxf(far, w.player.pos.distance_to(w.tale.cart["pos"]))
	check(w.player.pos.x > -250.0, "앞으로 갔다(%s)" % w.player.pos)
	check(w.player.pos.distance_to(w.tale.cart["pos"]) < PrologueTale.FAR, "수레가 뒤에 있다(가장 멀 때 %.0fm)" % far)
	check(far < 22.0, "앞서 달려가도 수레가 순간이동할 만큼 처지지 않는다(%.0fm)" % far)
	check(w.tale.tossed, "등을 받아 들었다")
	w.release_made()


## 직업마다 다른 말: 제 직업의 말만 나오고, 뼈대의 말과 일은 셋이 같다.
func test_each_class_notices_its_own() -> void:
	for cid: String in NpcTalk.CLASSES:
		var w := _begin()
		w.set_class(cid)
		var heard: Array[String] = []
		for at: Vector2 in [Vector2(-500, -60), Vector2(-420, -36)]:
			w.player.place(w.nav.nearest_walkable(at, 6.0))
			for i in int(70.0 / w.dt):
				w.step(PlayerCmd.new())
				for e: Dictionary in w.events.drain():
					if e["kind"] == &"quest_line":
						heard.append(str(e["text"]))
				if w.flags.has("pro:inn" if at.x < -480.0 else "pro:dark"):
					break
		var all := "\n".join(heard)
		check(w.flags.has("pro:inn") and w.flags.has("pro:dark"), "%s: 두 장면이 끝난다" % cid)
		check(all.contains("왼발을 세게") == (cid == "berserker"), "%s: 발소리는 파수꾼만" % cid)
		check(all.contains("바퀴 자국이 더 깊은데요") == (cid == "hunter"), "%s: 바퀴 자국은 길잡이만" % cid)
		check(all.contains("룬만 빼 갔네요") == (cid == "mage"), "%s: 빈 등은 점등사만" % cid)
		check(all.contains("저건 군대야") == (cid != "berserker"), "%s: 그란의 말은 파수꾼이 대신한다" % cid)
		check(all.contains("작년에 망한 성채") and w.tale.lit, "%s: 홀렌의 말과 등 켜기는 셋이 같다" % cid)
		w.release_made()


## 지나가는 군대: 길 어디에서 멈춰 서도 화면 안을 가로지르고, 벽이나 집을 뚫지 않는다.
func test_march_crosses_the_screen() -> void:
	var w := _begin()
	for x: float in [-438.0, -434.0, -428.0, -420.0]:
		var from := w.nav.nearest_walkable(Vector2(x, -46.0 + (x + 438.0) * 0.45), 6.0)
		var way := PrologueTale.march_way(w.nav, from, w.map.floods)
		var shut := 0
		for i in range(int(PrologueTale.MARCH_BEFORE) - 11, int(PrologueTale.MARCH_BEFORE) + 12):   # 화면에 보이는 폭
			shut += 0 if w.nav.walkable(way[0] + way[1] * float(i)) else 1
		var mid := way[0] + way[1] * PrologueTale.MARCH_BEFORE
		print("  군대 길: %s에서 %.1fm 떨어져, 막힌 데 %d" % [from, mid.distance_to(from), shut])
		check(shut <= 2, "%s 앞을 지나는 길이 막히지 않는다(%d)" % [from, shut])
		check(mid.distance_to(from) < 11.0, "화면 안을 지난다")
		check(mid.distance_to(from) > 5.5, "사람들을 뚫고 지나가지 않는다")
	check(not PrologueTale.trod_way(w.map.floods, Vector2(-435, -43)).is_empty(), "늘 서는 자리에서는 밟힌 흙길로 지나간다")
	w.release_made()


## 길동무는 모이려고 뛰지 않고 서로 길을 가로지르지 않고, 내가 달려도 놓치지 않는다(성훈 님 12-23 「왜 갑자기 냅다 뛰어서 모이냐」).
func test_crew_follows_without_dashing_or_crossing() -> void:
	var w := _begin()
	w.spawn_enabled = false
	w.tale.gather()
	var ring := {"gran": Vector2(-571.6, -98.3), "holen": Vector2(-566.3, -104.7), "yura": Vector2(-570.0, -98.7), "pale": Vector2(-565.9, -102.8)}
	for who: String in ring:   # 불을 둘러싸고 있다가 나선다
		w.tale.crew[who]["pos"] = ring[who]
	var last: Dictionary = {}
	var trail: Dictionary = {}
	var still := 0.0
	var dash := 0.0
	var crossed := 0
	var lag := 0.0
	var near_t := 0.0
	for i in int(40.0 / w.dt):
		var t := i * w.dt
		var cmd := PlayerCmd.new()
		# 조금 걷다 서고(2~6초), 다시 달리고, 되돌아온다
		if (t > 1.0 and t < 2.0) or (t > 7.0 and t < 17.0) or (t > 25.0 and t < 29.0):
			cmd.move_held = true
			var way := w.tale.target_pos() - w.player.pos
			cmd.cursor = w.player.pos + way.normalized() * (6.0 if t < 20.0 else -6.0)
		w.step(cmd)
		w.events.drain()
		still = still + w.dt if w.player.vel.length() < 0.5 else 0.0
		for who: String in w.tale.crew:
			var p: Dictionary = w.tale.crew[who]
			if str(p["act"]) != "follow":
				continue
			if still > 2.0 and float(p["speed"]) > 3.0 and w.player.pos.distance_to(p["pos"]) < 9.0:
				dash += w.dt
			if last.has(who):
				check(Vector2(last[who]).distance_to(p["pos"]) < 0.3, "%s 뛰어넘지 않음 %.1f초" % [who, t])
			last[who] = p["pos"]
			lag = maxf(lag, w.player.pos.distance_to(p["pos"]))
			near_t += w.dt if w.player.pos.distance_to(p["pos"]) < 8.0 else 0.0
			if i % 15 == 0 and t < 12.0:   # 모여서 달려가기까지
				if not trail.has(who):
					trail[who] = {}
				trail[who][i / 15] = p["pos"]
	for a: String in trail:
		for b: String in trail:
			if a >= b:
				continue
			for i: int in trail[a]:
				for j in range(i - 6, i + 7):   # 앞뒤 1.5초 사이에 같은 데를 가로지르나
					if trail[a].has(i + 1) and trail[b].has(j) and trail[b].has(j + 1) \
							and Geometry2D.segment_intersects_segment(trail[a][i], trail[a][i + 1], trail[b][j], trail[b][j + 1]) != null:
						crossed += 1
	check(dash < 0.2, "내가 서 있을 때 뛰는 시간 %.1f초" % dash)
	eq(crossed, 0, "떠날 때 서로 가로지르지 않음")
	check(lag < 14.0, "가장 멀리 처진 거리 %.1fm" % lag)
	print("  길동무: 선 동안 뜀 %.1f초, 가장 처짐 %.1fm, 8m 안 %.0f%%" % [dash, lag, near_t / 160.0 * 100.0])
	w.release_made()


func test_fall_at_the_gate_and_wake_by_the_fire() -> void:
	var w := _begin()
	_run(w, 0.1)
	w.load_map("ash_01")
	w.player.place(Vector2(-60, -4))
	check(w.tale.running() and not w.start_recall(), "아직 야영지 불에 이어지지 않았다")
	_run(w, 1.0)
	eq(w.tale.beat, "", "문 앞에 닿기 전")
	w.player.place(w.quests.spot("pro_gate"))
	_run(w, 0.5)
	check(w.tale.held and w.player.act == Player.Act.DOWN, "문 앞에서 쓰러진다")
	_run(w, 40.0, func() -> bool: return w.tale.beat == "wake" and not w.tale.held)
	check(w.player.act != Player.Act.DOWN and w.player.pos.distance_to(w.quests.spot("sera")) < 7.0, "세라 곁에서 깨어난다")
	near(w.player.hp, w.player.hp_max, 1.0, "다 나아서")
	_run(w, 60.0, func() -> bool: return not w.tale.running())
	w.step(PlayerCmd.new())
	check(w.flags.has("pro_woke") and w.tale.crew.is_empty(), "이야기가 끝났다")
	for pr in w.map.props:   # 수레를 끌고 온 넷은 야영지에 남고, 깨어난 장면에서 서 있던 자리 그대로다
		var who := str(pr.get("talk", ""))
		if str(pr.get("after", "")) == "pro_woke":
			check(w.shown(pr) and str(NpcTalk.greet(w.data.npcs[who], w, who)) != "", "%s에게 말을 걸 수 있다" % who)
			if w.data.prologue["wake_at"].has(who):
				near(float(pr["at"][0]), float(w.data.prologue["wake_at"][who][0]), 0.01, who)
	check("벌써 일어났구나" in NpcTalk.greet(w.data.npcs["sera"], w, "sera"), "살려 준 사람은 처음 만난 듯 말하지 않는다")
	check(_run(w, 30.0).has("sera"), "이어서 세라가 첫 일을 말한다")
	eq(w.quests.todo(), "초소 길 등불에 불 붙이기", "첫 퀘스트")
	w.release_made()


func test_tale_survives_saving_and_rushing() -> void:
	var w := _begin()
	_run(w, 0.5)
	w.player.place(w.nav.nearest_walkable(Vector2(-305, 12), 6.0))   # 말을 안 듣고 달려온 사람
	_run(w, 0.5)
	check(w.flags.has("pro:pass") and w.flags.has("pro:inn") and w.flags.has("pro:dark"), "지나친 장면은 일어난 일만 남는다")
	var n := World.new(default_data(), 1)
	n.load_state(w.save_state())
	_run(n, 0.2)
	check(n.player.pos.x < -340.0 and not n.flags.has(PrologueTale.HELD) and not n.tale.crew.has("hamel"), "수레를 못 찾고 껐으면 병사들 앞에서 이어 한다")
	w.set_flag(PrologueTale.HELD)
	var h := World.new(default_data(), 1)
	h.load_state(w.save_state())
	_run(h, 0.2)
	check(h.tale.crew.has("hamel") and not h.tale.cart.is_empty(), "되찾고 껐다 켜면 풀린 사람과 수레가 함께 있다")
	check(n.tale.crew.has("gran") and n.tale.crew["gran"]["pos"].distance_to(n.player.pos) < 9.0, "산 사람은 곁에 있다")
	w.load_map("ash_01", Vector2(-60, -4))
	var c := World.new(default_data(), 1)
	c.load_state(w.save_state())
	_run(c, 0.2)
	eq(c.tale.beat, "wake", "야영지 장에서 껐다 켜면 불가에서 깨어나는 데부터")
	var o := World.new(default_data(), 1)
	o.load_state({"map": "ash_01", "pos": [], "visited": ["ash_01"]})
	_run(o, 0.2)
	check(not o.tale.running() and o.tale.crew.is_empty(), "옛 저장에는 아무 일도 없다")
	for v: World in [w, n, h, c, o]:
		v.release_made()


## 캐릭터 고르는 불가(HearthStage): 표식이 있고, 앉고 일어서는 자리와 길동무 자리가 모두 걷는 땅이다.
func test_hearth_seats() -> void:
	var w := World.new(GameData.load_default(), 1, Prologue.MAP)
	var fire := Quests.place_of(w.map, HearthStage.HEARTH)
	check(fire != Vector2.INF, "불가 표식")
	for n: int in HearthStage.SEATS:
		for s: Array in HearthStage.SEATS[n]:
			var at := fire + HearthStage._r * float(s[0]) + HearthStage._b * float(s[1])
			check(w.nav.walkable(at), "%d명일 때 자리 %s" % [n, s])
	Prologue.begin(w)
	w.tale.gather()
	eq(w.tale.crew.size(), 4, "길동무 넷")
	for who: String in w.tale.crew:
		check(w.nav.walkable(w.tale.crew[who]["pos"]) and fire.distance_to(w.tale.crew[who]["pos"]) < 7.0, "%s 불 둘레" % who)


## 지도 사람(MapView.npcs)이 아닌 몸도 바닥 그림자를 가진다(성훈 님 12-23 「왜 다른 인물들은 그림자가 없냐」).
func test_crew_and_ambush_have_shadows() -> void:
	var host := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(host)
	var sh := ContactShadows.new()
	host.add_child(sh)
	var amb := AmbushView.new()
	host.add_child(amb)
	sh.begin(Vector2.ZERO, amb.fires(), 0.1)
	amb.shade(sh)
	sh.finish()
	check(sh.multimesh.visible_instance_count >= AmbushView.DEAD.size() * 2 + AmbushView.THINGS.size(), "쓰러진 둘과 떨어진 물건마다 그림자(%d)" % sh.multimesh.visible_instance_count)
	var wv := FileAccess.get_file_as_string("res://src/view/world_view.gd")
	check("crew_view.shade(_shadows)" in wv, "길동무 그림자를 화면이 그린다")
	host.free()
