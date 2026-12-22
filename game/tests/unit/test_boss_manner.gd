extends TestCase
## 보스의 몸가짐(g1.3.241, 성훈 님 12-22 「허수아비 마냥 서있고 뭔 패턴들만 나오는게 문제」): 지키는 문 앞에서 시작하고,
## 기술 사이에 사람을 본 채 걷고, 문에 다가가면 막고, 멀어지면 돌아가고, 쓰러진 몸이 남는다. 모든 공격은 몸동작이 있다.

const MAP := "dungeon_01_f2"


func _world() -> World:
	World.spawn_default = true
	var w := World.new(default_data(), 7, MAP)
	World.spawn_default = false
	w.auto_on = false
	w.player.hp_max = 1e6
	w.player.hp = 1e6
	return w


func _boss(w: World) -> Enemy:
	for e in w.enemies:
		if e.rank == "boss":
			return e
	return null


func test_gait_speeds_match_clips() -> void:
	var clips: GDScript = load("res://tools/anim/giant_clips.gd")
	var gaits: Dictionary = clips.get("GAITS")
	var lib: AnimationLibrary = load("res://assets/characters/boss_moves.res")
	for k: String in gaits:
		var g: Dictionary = gaits[k]
		check(GiantClips.SPEED.has(k), "%s 걸음 빠르기가 적혀 있다" % k)
		check(absf(GiantClips.gait_speed(k) - float(g["stride"]) / float(g["t"])) < 0.02, "%s: 발이 미끄러지지 않는 빠르기" % k)
		check(lib.has_animation(k), "%s 동작이 구워져 있다" % k)


func test_every_gatekeeper_move_has_its_own_motion() -> void:
	var b := default_data().section("boss")
	var lib: AnimationLibrary = load("res://assets/characters/boss_moves.res")
	for id: Variant in b["kits_by_map"]["dungeon_01"]:
		var m: Dictionary = b["moves"][str(id)]
		var n := 0
		for a: Array in m.get("anim", []):
			n += int(lib.has_animation(str(a[1])))
		check(n > 0, "%s: 이 보스 몸으로 짠 동작을 쓴다" % id)


func test_starts_in_front_of_the_gate() -> void:
	var w := _world()
	var e := _boss(w)
	check(e != null and e.manner != null, "문지기에게 몸가짐이 있다")
	check(e.manner.post != Vector2.INF, "지킬 문이 있다")
	check(e.pos.distance_to(e.manner.post) < 4.0, "문 바로 앞에 서 있다(%.1fm)" % e.pos.distance_to(e.manner.post))


func test_moves_between_attacks_and_keeps_facing() -> void:
	var w := _world()
	var e := _boss(w)
	var out := (e.pos - e.manner.post).normalized()
	w.player.place(e.pos + out * 4.0)
	e.wake()
	var walked := 0.0
	var still := 0.0
	var acts := {}
	for i in int(40.0 / w.dt):
		var at := e.pos
		w.player.hp = 1e6
		w.step(PlayerCmd.new())
		w.events.drain()
		if e.state == Enemy.State.CHASE and e.manner.rouse <= 0.0:
			var d := at.distance_to(e.pos)
			walked += d
			still += w.dt if d < 0.001 else 0.0
			acts[e.manner.act] = true
	check(walked > 6.0, "기술 사이에 걸어 다닌다(%.1fm)" % walked)
	check(acts.size() >= 3, "하는 몸짓이 여러 가지다(%s)" % str(acts.keys()))
	check(still < 14.0, "40초 가운데 가만히 선 시간 %.1f초" % still)


func test_turns_back_when_far_and_takes_less() -> void:
	var w := _world()
	var e := _boss(w)
	e.wake()
	e.manner.rouse = 0.0
	var out := (e.pos - e.manner.post).normalized()
	w.player.place(e.manner.post + out * 14.0)
	e.pos = e.manner.post + out * 7.0
	for i in 60:
		w.step(PlayerCmd.new())
	check(e.manner.away, "사람이 문에서 멀어지면 돌아선다")
	var hp := e.hp
	e.take_hit(100.0, out, 0.0)
	check(hp - e.hp < 60.0, "등(석판)으로 받으면 덜 아프다")


func test_slab_drops_at_last_phase_and_body_stays() -> void:
	var w := _world()
	var e := _boss(w)
	w.player.place(e.pos + (e.pos - e.manner.post).normalized() * 4.0)
	e.wake()
	var dropped := false
	var t := 0.0
	while t < 90.0 and not dropped:
		t += w.dt
		w.player.hp = 1e6
		if e.state != Enemy.State.MOVE and e.hp > e.hp_max * 0.28:
			e.take_hit(e.hp_max * 0.004, Vector2.RIGHT, 0.0)
		w.step(PlayerCmd.new())
		for ev in w.events.drain():
			dropped = dropped or ev["kind"] == &"slab_drop"
	check(dropped, "마지막 단계에서 등의 묘문이 떨어진다(%.0f초)" % t)
	e.take_hit(1e9, Vector2.RIGHT, 0.0)
	for i in int(8.0 / w.dt):
		w.step(PlayerCmd.new())
	check(w.enemies.has(e) and e.state == Enemy.State.DEAD, "쓰러진 몸이 문 앞에 남는다")


func test_gate_is_barred_while_he_lives() -> void:
	var w := _world()
	var e := _boss(w)
	w.player.place(e.manner.post + (e.pos - e.manner.post).normalized() * 1.2)
	var c := PlayerCmd.new()
	c.presses[&"interact"] = true
	w._exit_cool = 0.0
	w.step(c)
	w.step(PlayerCmd.new())
	check(w.map.id == MAP and w._pending_map == "", "문지기가 살아 있으면 그의 문으로 못 나간다")
	check(e.state != Enemy.State.IDLE, "문에 손을 대면 깨어난다")
	e.hp = 1.0
	e.phase = 3
	e.take_hit(1e9, Vector2.RIGHT, 0.0)
	for i in 120:   # 쓰러지는 순간의 멈춤이 지나간 뒤
		w.step(PlayerCmd.new())
	w.player.place(e.manner.post + Vector2(1.2, 0.0))
	c.presses[&"interact"] = true
	w._exit_cool = 0.0
	w.step(c)
	check(w._pending_map != "" or w.map.id != MAP, "쓰러뜨리면 열린다")
