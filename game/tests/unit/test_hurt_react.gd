extends TestCase
## 맞기 규칙(g1.3.390, 기획서 스레드 12-23 답, balance player.hurt): 보통 맞음은 안 멈춤 · 비틀거림 = 정예 이상이 최대 생명 15%를 넘게 친
## 한 방에 0.4초 · 넘어짐 = 보스·네임드의 찍기·도약·돌진 판정에 누웠다 일어남(일어나는 동안 무적), 누운 동안·뒤 10초는 다시 안 넘어짐,
## 누운 채 대시 = 구르며 일어남. 기본값은 모두 꺼짐.


func _world(stagger_on := true, knock_on := true) -> World:
	var w := World.new(default_data(), 1, "test_open")
	var hc: Dictionary = w.player._hurt_cfg.duplicate(true)
	(hc["stagger"] as Dictionary)["on"] = stagger_on
	(hc["knock"] as Dictionary)["on"] = knock_on
	w.player._hurt_cfg = hc
	return w


func _cmd(cursor: Vector2) -> PlayerCmd:
	var c := PlayerCmd.new()
	c.cursor = cursor
	return c


func _run(w: World, cmd: PlayerCmd, seconds: float) -> Array[Dictionary]:
	var evs: Array[Dictionary] = []
	for i in int(round(seconds / w.dt)):
		w.step(cmd)
		cmd.clear_presses()
		for e in w.events.drain():
			evs.append(e)
	return evs


## g1.3.400부터 기본값으로 켬(본판 사람 손 봇으로 잼 — 묶인 시간 싸움의 4% 아래).
func test_on_by_default() -> void:
	var w := World.new(default_data(), 1, "test_open")
	var p := w.player
	p.last_hit = p.hp_max * 0.5
	eq(p.hurt_react("elite", "", p.pos + Vector2(2, 0)), "stagger", "기본값: 정예의 큰 한 방에 비틀거림")
	eq(p.held_kind, "stagger", "비틀거리는 동안 묶임")
	var w2 := World.new(default_data(), 1, "test_open")
	var p2 := w2.player
	eq(p2.hurt_react("boss", "slam", p2.pos + Vector2(2, 0), "smash"), "knock", "기본값: 보스 찍기에 넘어짐")
	eq(p2.hurt_react("normal", "", p2.pos + Vector2(2, 0)), "", "보통 적은 묶지 않음")


func test_stagger() -> void:
	var w := _world(true, false)
	var p := w.player
	var from := p.pos + Vector2(2, 0)
	p.last_hit = p.hp_max * 0.2
	eq(p.hurt_react("normal", "", from), "", "보통 적은 아무리 세게 쳐도 안 비틀거림")
	p.last_hit = p.hp_max * 0.1
	eq(p.hurt_react("elite", "", from), "", "정예라도 최대 생명 15% 밑이면 안 비틀거림")
	p.last_hit = p.hp_max * 0.16
	eq(p.hurt_react("elite", "", from), "stagger", "정예가 15% 넘게 치면 비틀거림")
	near(p.held_t, 0.4, 0.001, "0.4초")
	var start := p.pos
	var c := _cmd(p.pos + Vector2(10, 0))
	c.move_held = true
	_run(w, c, 0.3)
	check(p.pos.distance_to(start) < 0.05, "비틀거리는 동안 못 움직임(%.2fm)" % p.pos.distance_to(start))
	_run(w, c, 0.2)
	eq(p.held_kind, "", "0.4초 뒤 풀림")
	check(p.pos.distance_to(start) > 0.1, "풀리면 다시 걸어감")
	p.last_hit = p.hp_max * 0.3
	eq(p.hurt_react("boss", "", from), "", "4초 안엔 다시 안 비틀거림(g1.3.401 again 2 → 4)")
	_run(w, _cmd(p.pos), 2.0)
	eq(p.hurt_react("boss", "", from), "", "2초 뒤에도 아직")
	_run(w, _cmd(p.pos), 2.0)
	eq(p.hurt_react("named", "", from), "stagger", "4초 뒤엔 다시")


func test_stagger_breaks_skill() -> void:
	var w := _world(true, false)
	var p := w.player
	p.rune = p.rune_max
	var c := _cmd(p.pos + Vector2(4, 0))
	c.presses[&"skill_q"] = true
	_run(w, c, 0.1)
	eq(p.act, Player.Act.SKILL, "기술을 쓰는 중")
	p.last_hit = p.hp_max * 0.3
	eq(p.hurt_react("elite", "", p.pos + Vector2(1, 0)), "", "기술을 쓰는 동안은 안 비틀거림(g1.3.401 skill_armor, 기획서 스레드 12-24)")
	eq(p.act, Player.Act.SKILL, "하던 기술이 그대로")
	eq(p.hurt_react("boss", "slam", p.pos + Vector2(1, 0), "smash"), "", "넘어짐 규칙이 꺼져 있으면 안 넘어짐")
	(p._hurt_cfg["stagger"] as Dictionary)["skill_armor"] = false
	eq(p.hurt_react("elite", "", p.pos + Vector2(1, 0)), "stagger", "skill_armor를 끄면 비틀거림")
	eq(p.act, Player.Act.FREE, "하던 기술이 끊김")


## 넘어짐은 기술 중에도 그대로(예고가 있는 큰 공격 — 피할 까닭이 남아야 함).
func test_knock_during_skill() -> void:
	var w := _world(true, true)
	var p := w.player
	p.rune = p.rune_max
	var c := _cmd(p.pos + Vector2(4, 0))
	c.presses[&"skill_q"] = true
	_run(w, c, 0.1)
	eq(p.act, Player.Act.SKILL, "기술을 쓰는 중")
	eq(p.hurt_react("boss", "slam", p.pos + Vector2(1, 0), "smash"), "knock", "기술 중에도 보스 찍기에 넘어짐")


## 길잡이·점등사는 최대 생명 20%부터 비틀(g1.3.401 frac_class — 생명이 적어 15%면 서툰 손 한 판 23번).
func test_frac_class() -> void:
	var w := _world(true, false)
	var p := w.player
	p.class_id = "hunter"
	p.last_hit = p.hp_max * 0.18
	eq(p.hurt_react("elite", "", p.pos + Vector2(2, 0)), "", "길잡이는 18%에 안 비틀거림")
	p.last_hit = p.hp_max * 0.21
	eq(p.hurt_react("elite", "", p.pos + Vector2(2, 0)), "stagger", "길잡이는 20% 넘게 치면 비틀거림")


func test_knock_rules() -> void:
	var w := _world(false, true)
	var p := w.player
	var from := p.pos + Vector2(0, 3)
	eq(p.hurt_react("elite", "slam", from, "smash"), "", "정예의 찍기는 안 넘어뜨림")
	eq(p.hurt_react("boss", "ring", from, "lamp_slam"), "", "찍기 기술의 고리 판정은 안 넘어뜨림")
	eq(p.hurt_react("boss", "swipe", from, "cleave3"), "", "베기 기술은 안 넘어뜨림")
	eq(p.hurt_react("boss", "slam", from, "smash"), "knock", "보스의 내려찍기는 넘어뜨림")
	near(p.facing, (from - p.pos).angle(), 0.01, "친 쪽을 보며 뒤로 넘어짐")
	check(p.shove.length() > 0.1 and p.shove.dot(p.pos - from) > 0.0, "친 반대쪽으로 밀려남")
	eq(p.hurt_react("named", "rush", from, "charge"), "", "누워 있는 동안 다시 안 넘어짐")
	var kn: Dictionary = p._hurt_cfg["knock"]   # g1.3.393: 누움 0.75초·일어남 0.8초(값은 balance에서 읽음)
	_run(w, _cmd(p.pos), float(kn["time"]) + 0.05)
	eq(p.held_kind, "rise", "누운 뒤 일어남")
	check(p.iframe_t > float(kn["rise"]) - 0.15, "일어나는 동안 무적")
	check(not p.take_hit(30.0), "일어나는 동안 안 맞음")
	_run(w, _cmd(p.pos), float(kn["rise"]) + 0.05)
	eq(p.held_kind, "", "일어나 풀림")
	eq(p.hurt_react("boss", "slam", from, "leap"), "", "넘어진 뒤 10초 안엔 다시 안 넘어짐")
	_run(w, _cmd(p.pos), float(kn["again"]) - float(kn["rise"]))   # 넘어진 때부터 누움 + 10초가 지나도록
	eq(p.hurt_react("boss", "slam", p.pos + Vector2(0, 3), "leap"), "knock", "10초 뒤엔 다시 넘어짐")


func test_roll_getup() -> void:
	var w := _world(false, true)
	var p := w.player
	eq(p.hurt_react("boss", "rush", p.pos + Vector2(3, 0), "charge"), "knock", "돌진에 넘어짐")
	var c := _cmd(p.pos + Vector2(0, 6))
	c.presses[&"dash"] = true
	_run(w, c, 0.1)
	eq(p.held_kind, "knock", "넘어진 바로 뒤(0.25초 전)엔 대시가 안 먹힘")
	p._dash_buf = -1.0   # (일찍 누른 것이 버퍼에 남아 있으면 0.25초에 곧장 구름 — 여기선 새로 누르는 것을 봄)
	_run(w, _cmd(p.pos), 0.2)
	eq(p.held_kind, "knock", "누르지 않으면 그대로 누움")
	var c2 := _cmd(p.pos + Vector2(0, 6))
	c2.presses[&"dash"] = true
	var at := p.pos
	_run(w, c2, 0.05)
	eq(p.held_kind, "", "누운 채 대시 = 구르며 일어남")
	eq(p.act, Player.Act.DASH, "대시로")
	check(p.iframe_t >= 0.9, "구르며 일어나는 동안 무적")
	_run(w, _cmd(p.pos), 0.5)
	check(p.pos.y > at.y + 1.0, "커서 쪽으로 굴러감(%s → %s)" % [at, p.pos])
	eq(p.rise_roll_n, 1, "센 수")


func test_world_order_knocks() -> void:
	var w := _world(true, true)
	var p := w.player
	var e := w.add_enemy("dummy", p.pos + Vector2(3, 0))
	e.aggro = 0.0
	e.rank = "boss"
	w.step(_cmd(p.pos))
	w.events.drain()
	var o := {"shape": "circle", "center": p.pos, "dir": Vector2.LEFT, "r": 2.5, "dmg": 10.0, "fx": "slam", "move": "smash", "delay": 0.0,
		"linger": 0.0, "push": 0.0}
	w._resolve_order(e.id, o)
	var evs := w.events.drain()
	eq(p.held_kind, "knock", "보스 내려찍기 판정에 맞으면 넘어짐")
	var how := ""
	for ev in evs:
		if ev["kind"] == &"player_react":
			how = str(ev["how"])
	eq(how, "knock", "player_react 사건(how = knock)")
	var lo := o.duplicate()
	lo["lingering"] = true
	p.held_kind = ""
	p.held_t = 0.0
	p.knock_safe_t = 0.0
	p.iframe_t = 0.0
	w._resolve_order(e.id, lo)
	eq(p.held_kind, "", "남는 장판의 다시 맞음은 안 넘어뜨림")


## g1.3.394: 길잡이는 일어나며 뒤로 짚고 넘어 구름 — 친 쪽 반대로 rise_move 거리만큼 옮겨 감(동작 forge/hurt.py ROLL_H와 같은 박자), 파수꾼은 제자리.
func test_rise_move() -> void:
	for cid: String in ["hunter", "berserker"]:
		var w := _world(false, true)
		var p := w.player
		p.class_id = cid
		var kn: Dictionary = p._hurt_cfg["knock"]
		var from := p.pos + Vector2(0, 3)
		eq(p.hurt_react("boss", "slam", from, "smash"), "knock", "%s 넘어짐" % cid)
		_run(w, _cmd(p.pos), float(kn["time"]) + 0.02)
		eq(p.held_kind, "rise", "%s 일어나는 중" % cid)
		var at := p.pos
		_run(w, _cmd(p.pos), float(kn["rise"]))
		var mv: Array = (kn.get("rise_move", {}) as Dictionary).get(cid, [0.0, 0.0, 1.0])
		near(p.pos.distance_to(at), float(mv[0]), 0.15, "%s 일어나며 옮겨 간 거리" % cid)
		if float(mv[0]) > 0.0:
			check((p.pos - at).dot(at - from) > 0.0, "%s 친 쪽 반대로 물러남" % cid)


## 장대가 홱 꺾이거나 몸이 튕겨도 매달린 등불이 고리 위로 넘어가 거꾸로 서지 않는다(g1.3.860).
func test_hung_lamp_never_flips() -> void:
	for to: Vector3 in [Vector3.UP, Vector3(0.3, 1.0, 0.0), Vector3(1.0, 0.1, -0.4), Vector3(0.0, -0.2, 1.0)]:
		var d := HangingLamp._within(to)
		check(d.angle_to(Vector3.DOWN) <= HangingLamp.WIDE + 0.001 and absf(d.length() - 1.0) < 0.001, "등불이 고리 아래에 머문다 %s" % to)
	check(HangingLamp._within(Vector3(0.1, -1.0, 0.0)).x > 0.0, "조금 흔들린 것은 그대로")
