extends TestCase
## 쌍도끼(파수꾼 넷째 무기, 12-23 — 시트 02 무기_기술 da.* · 무기_평타 da.hit1~3 · 무기 da · redesign/04_da) 기술 열둘의 규칙.
## 몸 기술 여덟(참극의 회전·쌍아 교차·야성 해방·살기 질주·쌍익 투척·상흔 개화·거수 사냥·귀신 난무) + 전직 넷
## (도끼춤꾼 광란의 장단·무아지경, 핏길꾼 천 개의 상처·마지막 황혼). 무기 바꾸기 틀(g1.3.322) 위에서 kits.da로 쥔다.
## 새 규칙: 상처(적마다 10겹, kits.da.wounds — 터뜨리는 per_wound·상처 난 적만 wounded_only·꽃잎 wound_spread·금 crack) ·
## 불씨를 쥐고 있을수록 평타가 빨라짐(kits.da.ember_speed) · 몸을 꿰뚫는 돌진(dash_ghost)과 깔린 줄 터뜨리기(pop_zones) ·
## 돌아가며 한 적씩(tick_spread) · 평타 울림의 큰 박자(echo_combo big_every) · 무아지경(trance) · 큰 적에게 뛰기(leap_big).
## 연출 전: 두 도끼 모델·동작·이펙트·소리가 없어 대검 것을 빌린다 → wip로 받는 판에서 빠짐. 판정·수치만 잰다.


const IDS := ["mulre", "gawi", "nanjang", "ssonsal", "jebi", "bongsunga", "ttakttaguri", "talchum", "bukchum", "sinbaram",
	"saengchaegi", "noeul"]


func _data() -> GameData:
	var d := default_data()
	d.class_id = "berserker"
	return d


func _world() -> World:
	var w := World.new(_data(), 1, "test_open")
	w.player.rune_regen = 0.0
	w.player.crit = 0.0
	w.auto_on = false
	w.player.since_fight = 99.0
	w.set_weapon("da")
	w.player.rune = w.player.rune_max
	return w


func _cmd(cursor: Vector2, key: StringName = &"") -> PlayerCmd:
	var c := PlayerCmd.new()
	c.cursor = cursor
	if key != &"":
		c.presses[key] = true
	return c


func _run(w: World, cmd: PlayerCmd, seconds: float) -> Array[Dictionary]:
	var evs: Array[Dictionary] = []
	for i in int(seconds / w.dt):
		w.step(cmd)
		cmd.clear_presses()
		for e in w.events.drain():
			evs.append(e)
	return evs


func _dummy(w: World, at: Vector2, hp := 50000.0) -> Enemy:
	var e := w.add_enemy("dummy", at)
	e.aggro = 0.0
	e.hp_max = hp
	e.hp = hp
	return e


func _of(evs: Array[Dictionary], kind: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in evs:
		if e["kind"] == kind:
			out.append(e)
	return out


func _subs(evs: Array[Dictionary], sub: String) -> Array[Dictionary]:
	return _of(evs, &"delayed_strike").filter(func(e: Dictionary) -> bool: return str(e.get("sub", "")) == sub)


func _strikes(evs: Array[Dictionary]) -> Array[Dictionary]:
	return _of(evs, &"skill_strike")


func _dmg_to(evs: Array[Dictionary], e: Enemy) -> float:
	var s := 0.0
	for ev in _of(evs, &"hit"):
		if int(ev["id"]) == e.id:
			s += float(ev["dmg"])
	return s


func _hits_on(evs: Array[Dictionary], e: Enemy) -> int:
	return _of(evs, &"hit").filter(func(ev: Dictionary) -> bool: return int(ev["id"]) == e.id).size()


## W에 끼움(레벨 45, 전직 기술이면 그 갈래).
func _form(w: World, id: String) -> void:
	var g := w.player.growth
	var pool := w.data.skill_pool()
	g.set_open_all(false)
	g.level = 45
	g.path = str((pool.get(id, {}) as Dictionary).get("path", ""))
	g.learned[id] = 1
	check(w.player.equip_skill(&"skill_w", id), "W에 %s" % id)
	w.player.rebuild_skills()
	w.player.rune = w.player.rune_max


## 한 적이 다 맞는 합(이 무기에서 쓰는 모양만): 터뜨리는 기술은 상처 ref(5)개로, 금은 쌓인 상처 수만큼 터짐, 다시 쓰기는 × (1 + n),
## 평타 울림은 n_ref번(다섯째마다 큰 울림).
func _sum(a: Dictionary, ref := 5) -> float:
	var s := 0.0
	for sp: Dictionary in a["strikes"]:
		s += _one(sp, ref)
	var rc: Dictionary = a.get("recast", {})
	if not rc.is_empty():
		s *= 1.0 + float(rc.get("n", 1))
	return s


func _one(sp: Dictionary, ref: int) -> float:
	var s := 0.0
	match str(sp.get("shape", "circle")):
		"zone":
			if float(sp.get("tick", 0.0)) > 0.0:
				s += float(sp.get("mul", 0.0)) * floorf(float(sp["time"]) / float(sp["tick"]) + 1e-6)
			s += float((sp.get("end_hit", {}) as Dictionary).get("mul", 0.0))
			var ec: Dictionary = sp.get("echo_combo", {})
			if not ec.is_empty():
				var n := int(ec["n_ref"])
				var nb := n / int(ec.get("big_every", 9999))
				s += float(ec["mul"]) * float(n - nb) + float((ec.get("big", {}) as Dictionary).get("mul", 0.0)) * float(nb)
		_:
			s += float(sp.get("mul", 0.0)) + float(sp.get("per_wound", 0.0)) * float(ref)
			if sp.get("crack") is Dictionary:
				s += float(sp["crack"]["mul"]) * float(1 + int(sp.get("wound_add", 0)))
	var q: Variant = sp.get("then")
	while q is Dictionary:
		s += float((q as Dictionary).get("mul", 0.0))
		q = (q as Dictionary).get("then")
	return s


func _attack(w: World, at: Vector2) -> PlayerCmd:
	var c := _cmd(at)
	c.attack_pressed = true
	c.attack_held = true
	return c


# ------------------------------------------------------------------ 표

## 시트 02 무기_기술(열리는 레벨·룬빛·대기·시간·피해 합 — 야성 해방은 밸런스 12-23 1.1초·4.1) · 갈래 · 무기 · 연출 전 표시 · 빌린 동작 칸 · 처음 칸 · 평타 · 무기 칸.
func test_da_table() -> void:
	var d := _data()
	d.weapon_id = "da"
	var pool := d.skill_pool()
	var paths: Dictionary = d.balance["growth"]["paths"]
	for row: Array in [["mulre", 1, 24, 0.4, 1.57, 3.74, ""], ["gawi", 3, 15, 6.0, 0.71, 3.4, ""], ["nanjang", 3, 20, 5.0, 1.1, 4.1, ""],
			["ssonsal", 5, 18, 7.0, 0.68, 2.58, ""], ["jebi", 7, 22, 6.0, 0.82, 3.13, ""], ["bongsunga", 10, 26, 8.0, 0.93, 4.01, ""],
			["ttakttaguri", 13, 30, 10.0, 1.04, 5.17, ""], ["talchum", 16, 28, 9.0, 0.96, 4.08, ""],
			["bukchum", 15, 30, 12.0, 1.0, 4.9, "da.dokkichumkkun/1"], ["sinbaram", 45, 36, 16.0, 1.14, 6.12, "da.dokkichumkkun/2"],
			["saengchaegi", 15, 30, 12.0, 1.0, 4.9, "da.pitgilkkun/1"], ["noeul", 45, 36, 16.0, 1.14, 6.12, "da.pitgilkkun/2"]]:
		var id := str(row[0])
		check(pool.has(id), "%s 쌍도끼 기술에 있음" % id)
		var a: Dictionary = pool.get(id, {})
		check(int(a.get("lv", 0)) == int(row[1]) and int(a.get("cost", 0)) == int(row[2]) and absf(float(a.get("cd", 0.0)) - float(row[3])) < 0.01,
			"%s: 레벨 %d · 룬빛 %d · 대기 %.1f" % [id, row[1], row[2], row[3]])
		check(absf(float(a.get("time", 0.0)) - float(row[4])) < 0.01, "%s: 시간 %.2f" % [id, row[4]])
		near(_sum(a), float(row[5]), 0.011, "%s: 한 적이 다 맞는 합 = 시트" % id)
		check(str(a.get("weapon", "")) == "da" and bool(a.get("wip", false)), "%s: 쌍도끼 · 연출 전(wip)" % id)
		check(str(a.get("icon_new", "")) != "" and str(a.get("desc", "")) != "", "%s: 새 그림 이름 · 설명" % id)
		check(ActorView.SKILL_CLIPS.has(StringName(id)), "%s: 동작 칸(빌림)" % id)
		if str(row[6]) != "":
			var pid := str(row[6]).get_slice("/", 0)
			var n := int(str(row[6]).get_slice("/", 1))
			check(str(a.get("path", "")) == pid and int(a.get("adv", 0)) == n, "%s: 갈래 %s %d" % [id, pid, n])
			check(str((paths[pid] as Dictionary)["adv%d" % n]) == id, "%s: 갈래 표의 adv%d" % [id, n])
		var last := 0.0
		for sp: Dictionary in a["strikes"]:
			last = maxf(last, float(sp.get("t", 0.0)))
		check(float(a.get("cancel", 0.0)) > last and float(a.get("cancel", 0.0)) < float(a["time"]) + 0.001,
			"%s: 마지막 판정 %.2f < 끊기 %.2f ≤ 시간" % [id, last, a.get("cancel", 0.0)])
	eq(pool.keys().filter(func(k: String) -> bool: return str(pool[k].get("kind", "")) == "art").size(), 12, "쌍도끼 몸·전직 기술 열둘")
	check(not pool.has("hoeri") and not pool.has("baramgaebi") and pool.has("jat"), "대검·양손도끼 기술은 없고 E 글자는 함께")
	var lo := d.loadout()
	eq(str(lo["skill_q"]), "mulre", "처음 Q = 참극의 회전")
	eq(str(lo["skill_w"]), "gawi", "처음 W = 쌍아 교차")
	var cb := d.section("combo")
	var hits: Array = cb["hits"]
	eq(hits.size(), 3, "평타 세 타")
	for i in 3:
		near(float(hits[i]["range"]), 2.6, 0.001, "평타 %d타 2.6m" % (i + 1))
		eq(int(hits[i]["arc"]), 120, "평타 %d타 120°" % (i + 1))
	near(float(hits[0]["mul"]) + float(hits[1]["mul"]) + float(hits[2]["mul"]), 1.29 + 1.39 + 2.35, 0.001, "평타 배수 = 시트")
	near(float(hits[2]["knock"]), 0.82, 0.001, "3타 밀침 0.82m")
	var cyc := 0.0
	for h: Dictionary in hits:
		cyc += float(h["windup"]) + float(h["active"]) + float(h["recovery"])
	near(cyc, 1.66, 0.001, "한 바퀴 1.66초")
	# 룬빛 = 대검 평타(한 타 20, 한 바퀴 1.92초) 초당의 0.75배(시트 무기 룬빛 배율)
	near(float(cb["rune_gain"]) * 3.0 / cyc, 20.0 * 3.0 / 1.92 * 0.75, 0.3, "초당 룬빛 = 대검 × 0.75")
	var kit := d.kit()
	near(float(kit.get("speed_k", 1.0)), 1.06, 0.001, "걷는 빠르기 1.06배(시트 무기)")
	check(float((kit.get("ember_speed", {}) as Dictionary).get("k", 0.0)) > 0.0, "불씨 쥐면 빨라짐 칸")
	eq(int((kit.get("wounds", {}) as Dictionary).get("max", 0)), 10, "상처 10겹")


## 받는 판(wip 꺼짐): 쌍도끼 무기·기술이 없다.
func test_shipped_has_no_da() -> void:
	var was := GameData.wip_force
	GameData.wip_force = false
	var d := GameData.load_default()
	GameData.wip_force = was
	check(d.kits("berserker").has("gs") and not d.kits("berserker").has("da"), "받는 판: 쌍도끼 없음")
	for id: String in IDS:
		check(not (d.balance["classes"]["berserker"]["arts"] as Dictionary).has(id), "받는 판: %s 없음" % id)
	d.class_id = "berserker"
	var w := World.new(d, 1, "test_open")
	w.player.since_fight = 99.0
	eq(w.request_weapon("da"), "없는 무기", "받는 판: 쌍도끼로 못 바꿈")


## 열둘 모두 오류 없이 써서 앞의 허수아비를 맞힌다(상처 터뜨리는 기술은 먼저 평타로 상처를 냄).
func test_every_da_art_casts() -> void:
	for id: String in IDS:
		var w := _world()
		_form(w, id)
		var ds: Array[Enemy] = []
		for at: Vector2 in [Vector2(3, 0), Vector2(5, 1), Vector2(7, -1), Vector2(9, 0)]:
			var e := _dummy(w, w.player.pos + at)
			e.add_wound(2, 10, 6.0)
			ds.append(e)
		var evs := _run(w, _cmd(w.player.pos + Vector2(6, 0), &"skill_w"), 5.5)
		var n := _of(evs, &"hit").size()
		check(n > 0, "%s: 써서 맞힘(%d)" % [id, n])
		check(_strikes(evs).size() + _of(evs, &"proj_fire").size() > 0, "%s: 판정이 나감" % id)


# ------------------------------------------------------------------ 무기 장치

## 상처: 평타가 맞을 때마다 하나, 10겹까지, 새로 나지 않으면 6초 뒤 아묾. 다른 무기(대검)는 상처를 내지 않음.
func test_wounds_stack_and_heal() -> void:
	var w := _world()
	var e := _dummy(w, w.player.pos + Vector2(1.6, 0))
	_run(w, _attack(w, e.pos), 1.0)
	check(e.wounds >= 2 and e.wounds <= 3, "1초 평타 = 상처 %d(두셋)" % e.wounds)
	_run(w, _attack(w, e.pos), 8.0)
	eq(e.wounds, 10, "10겹에서 멈춤")
	_run(w, _cmd(w.player.pos), 5.0)
	eq(e.wounds, 10, "5초는 남음(마지막 평타가 한 바퀴 안쪽)")
	_run(w, _cmd(w.player.pos), 1.5)
	eq(e.wounds, 0, "6초 지나 아묾")
	var w2 := _world()
	w2.set_weapon("gs")
	var e2 := _dummy(w2, w2.player.pos + Vector2(1.6, 0))
	_run(w2, _attack(w2, e2.pos), 2.0)
	eq(e2.wounds, 0, "대검은 상처 없음")


## 불씨를 쥐고 있으면 평타가 빨라짐: 불씨 다섯이면 같은 4초에 휘두름이 더 많다(+10%, 밸런스 12-23 하나마다 0.02).
func test_embers_quicken_attacks() -> void:
	var n := []
	for em: int in [0, 5]:
		var w := _world()
		var e := _dummy(w, w.player.pos + Vector2(1.6, 0))
		var c := _attack(w, e.pos)
		var sw := 0
		for i in int(4.0 / w.dt):
			w.player.embers = em
			w.step(c)
			c.clear_presses()
			for ev in w.events.drain():
				if ev["kind"] == &"swing":
					sw += 1
		n.append(sw)
		near(w.player.attack_speed(), 1.0 + 0.02 * em, 0.001, "불씨 %d = 빠르기 %.2f" % [em, 1.0 + 0.02 * em])
	check(int(n[1]) > int(n[0]), "불씨 다섯이 더 빨리 휘두름(%d > %d)" % [n[1], n[0]])


# ------------------------------------------------------------------ 기술 하나씩

## 참극의 회전: 바퀴마다 잔상 둘이 반 박자 늦게 처음 자리를 다시 벰(then) — 한 적이 열여섯 번(다섯 바퀴 × 셋 + 멈춤).
func test_mulre_afterimages() -> void:
	var w := _world()
	_form(w, "mulre")
	var e := _dummy(w, w.player.pos + Vector2(2.0, 0))
	var evs := _run(w, _cmd(w.player.pos + Vector2(2, 0), &"skill_w"), 2.2)
	eq(_hits_on(evs, e), 16, "한 적이 열여섯 번 맞음")
	eq(_subs(evs, "then").size(), 10, "잔상 열")
	eq(e.wounds, 10, "상처 10겹까지 쌓임")


## 쌍아 교차: X(셋째 판정)는 그때 상처 다섯 이상이면 하나마다 +0.16 세게 치고 상처를 다 씀.
func test_gawi_x_bursts_at_five() -> void:
	var dmg := {}
	for pre: int in [2, 3]:
		var w := _world()
		_form(w, "gawi")
		var e := _dummy(w, w.player.pos + Vector2(3.0, 0))
		e.add_wound(pre, 10, 6.0)
		var evs := _run(w, _cmd(e.pos, &"skill_w"), 1.0)
		var hs := _of(evs, &"hit").filter(func(ev: Dictionary) -> bool: return int(ev["id"]) == e.id)
		eq(hs.size(), 3, "상처 %d: 세 번 맞음" % pre)
		dmg[pre] = float(hs[2]["dmg"]) / maxf(float(hs[0]["dmg"]), 0.001)
		if pre == 3:
			eq(_of(evs, &"wound_burst").size(), 1, "상처 다섯: X가 터짐")
			eq(e.wounds, 0, "다 씀 — 터뜨린 한 대는 새 상처를 안 냄")
	near(float(dmg[2]), 1.0 / 0.8, 0.02, "상처 넷이면 X = 1.0배")
	near(float(dmg[3]), (1.0 + 0.16 * 5) / 0.8, 0.02, "상처 다섯이면 X = 1.0 + 0.16×5")


## 야성 해방: 3m 밀고 나가며 열두 번 + 뜯어 올림 — 앞의 한 적이 열세 번, 점점 빨라짐.
func test_nanjang_twelve_claws() -> void:
	var w := _world()
	_form(w, "nanjang")
	var p0 := w.player.pos
	var e := _dummy(w, p0 + Vector2(2.5, 0))
	var evs := _run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 1.4)
	eq(_hits_on(evs, e), 13, "열두 번 + 뜯어 올림")
	check(w.player.pos.distance_to(p0) > 1.5, "앞으로 밀고 나감(%.1fm)" % w.player.pos.distance_to(p0))


## 살기 질주: 몸을 꿰뚫고 8m를 스침(적이 떠밀려 날아가지 않음) — 세 번 그어 셋째에 지나온 줄 셋이 한꺼번에 벌어짐.
func test_ssonsal_three_lines_open() -> void:
	var w := _world()
	_form(w, "ssonsal")
	var p0 := w.player.pos
	var e := _dummy(w, p0 + Vector2(4.0, 0))
	var e0 := e.pos
	var evs := _run(w, _cmd(p0 + Vector2(8, 0), &"skill_w"), 0.7)
	check(w.player.pos.x > e.pos.x + 2.0, "적을 지나 앞으로(%.1f > %.1f)" % [w.player.pos.x, e.pos.x])
	check(e.pos.distance_to(e0) < 1.0, "몸에 떠밀리지 않음(%.2fm)" % e.pos.distance_to(e0))
	check(w.player.recast_ready(&"skill_w"), "다시 쓸 수 있음")
	evs.append_array(_run(w, _cmd(p0 - Vector2(2, 0), &"skill_w"), 0.7))
	eq(_subs(evs, "line_open").size(), 0, "둘째까지는 줄이 벌어지지 않음")
	evs.append_array(_run(w, _cmd(p0 + Vector2(10, 0), &"skill_w"), 0.8))
	eq(_subs(evs, "line_open").size(), 3, "셋째에 줄 셋이 한꺼번에 벌어짐")
	eq(_hits_on(evs, e), 6, "스침 셋 + 벌어짐 셋")


## 쌍익 투척: 두 날개가 6m 앞에서 만나 1.5초 돌고(여섯 번) 손으로 돌아오며 그 길을 벰.
func test_jebi_wings_meet_and_return() -> void:
	var w := _world()
	_form(w, "jebi")
	var p0 := w.player.pos
	var mid := _dummy(w, p0 + Vector2(6.0, 0))
	var way := _dummy(w, p0 + Vector2(3.0, 0))
	var evs := _run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 2.5)
	eq(_hits_on(evs, mid), 2 + 6 + 1, "만나는 자리: 날개 둘 + 소용돌이 여섯 + 돌아옴")
	eq(_subs(evs, "axe_return").size(), 1, "손으로 돌아옴")
	check(_hits_on(evs, way) >= 1, "돌아오는 길(3m)의 적도 벰")


## 쌍익 투척: 도끼가 만나는 자리는 커서 거리(가장 가까워도 3m, 멀어도 6m) — 커서를 3m에 두면 소용돌이도 3m에.
func test_jebi_meets_at_cursor() -> void:
	var w := _world()
	_form(w, "jebi")
	var p0 := w.player.pos
	var near := _dummy(w, p0 + Vector2(3.0, 0))
	var far := _dummy(w, p0 + Vector2(6.5, 0))
	var evs := _run(w, _cmd(p0 + Vector2(3, 0), &"skill_w"), 2.5)
	near(w.player.meet_k, 0.5, 0.01, "커서 3m → 앞 칸 절반")
	check(_hits_on(evs, near) >= 2 + 6, "3m 적이 날개 둘·소용돌이를 다 맞음")
	eq(_hits_on(evs, far), 0, "6.5m 적은 안 닿음")
	var w2 := _world()
	_form(w2, "jebi")
	_run(w2, _cmd(w2.player.pos + Vector2(1.0, 0), &"skill_w"), 0.2)
	near(w2.player.meet_k, 0.5, 0.01, "커서가 1m여도 가장 가까운 자리는 3m")
	var w3 := _world()
	_form(w3, "jebi")
	_run(w3, _cmd(w3.player.pos + Vector2(10.0, 0), &"skill_w"), 0.2)
	near(w3.player.meet_k, 1.0, 0.01, "커서가 10m여도 6m")


## 상흔 개화: 상처 난 적만 — 상처 여섯이면 1.21 + 0.56×6, 상처를 다 씀. 상처 없는 적은 이 판정을 안 맞고 꽃잎에 새 상처 하나.
func test_bongsunga_blooms_wounds() -> void:
	var w := _world()
	_form(w, "bongsunga")
	var p0 := w.player.pos
	var a := _dummy(w, p0 + Vector2(4.0, 0))
	a.add_wound(6, 10, 6.0)
	var b := _dummy(w, p0 + Vector2(4.0, 3.0))
	var evs := _run(w, _cmd(p0 + Vector2(4, 0), &"skill_w"), 1.0)
	var ha := _of(evs, &"hit").filter(func(ev: Dictionary) -> bool: return int(ev["id"]) == a.id)
	eq(ha.size(), 1, "상처 난 적 한 번")
	eq(a.wounds, 0, "상처를 다 씀")
	var hb := _of(evs, &"hit").filter(func(ev: Dictionary) -> bool: return int(ev["id"]) == b.id)
	eq(hb.size(), 1, "상처 없는 적은 꽃잎만")
	eq(b.wounds, 1, "꽃잎이 새 상처")
	if ha.size() == 1 and hb.size() == 1:
		near(float(ha[0]["dmg"]) / float(hb[0]["dmg"]), (1.21 + 0.56 * 6) / 0.2, 0.3, "꽃 = 1.21 + 0.56×6, 꽃잎 = 0.2")
	eq(_of(evs, &"petal").size(), 1, "꽃잎 하나(옆에 안 맞은 적 하나)")


## 거수 사냥: 커서 둘레 4m에 정예가 있으면 그 몸 위로 뜀(커서가 아니라), 없으면 커서 자리.
func test_ttakttaguri_leaps_on_big() -> void:
	var w := _world()
	_form(w, "ttakttaguri")
	var p0 := w.player.pos
	var big := _dummy(w, p0 + Vector2(6.0, 2.5), 200000.0)
	big.rank = "elite"
	var small := _dummy(w, p0 + Vector2(6.0, -1.0))
	var evs := _run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 1.2)
	check(w.player.pos.distance_to(big.pos) < 2.2, "정예 위로(%.1fm)" % w.player.pos.distance_to(big.pos))
	check(_hits_on(evs, big) >= 11, "정예가 열 번 + 터짐(%d)" % _hits_on(evs, big))
	var w2 := _world()
	_form(w2, "ttakttaguri")
	var q0 := w2.player.pos
	_dummy(w2, q0 + Vector2(6.0, 2.5))
	_run(w2, _cmd(q0 + Vector2(6, 0), &"skill_w"), 1.2)
	check(w2.player.pos.distance_to(q0 + Vector2(6, 0)) < 1.5, "보통 적뿐이면 커서 자리(%.1fm)" % w2.player.pos.distance_to(q0 + Vector2(6, 0)))
	check(small != null, "")


## 귀신 난무: 12m 안 적 넷을 돌아가며 — 틱 열둘이 넷에게 셋씩, 끝에 모두 한 번 더.
func test_talchum_spreads_over_all() -> void:
	var w := _world()
	_form(w, "talchum")
	var p0 := w.player.pos
	var ds: Array[Enemy] = []
	for at: Vector2 in [Vector2(3, 0), Vector2(0, 5), Vector2(-6, 0), Vector2(4, -8)]:
		ds.append(_dummy(w, p0 + at))
	var evs := _run(w, _cmd(p0 + Vector2(3, 0), &"skill_w"), 3.8)
	for e: Enemy in ds:
		eq(_hits_on(evs, e), 4, "적 하나에 틱 셋 + 끝 하나")
	eq(_subs(evs, "ghost_all").size(), 1, "끝에 잔상 모두")


## 광란의 장단: 5초 동안 평타마다 둘레 4m 울림, 다섯째마다 8m — 6m 적은 다섯째 울림에만 맞음. 울림이 쌓여 평타가 빨라짐.
func test_bukchum_drum_beats() -> void:
	var w := _world()
	_form(w, "bukchum")
	var p0 := w.player.pos
	var near_e := _dummy(w, p0 + Vector2(1.6, 0))
	var far := _dummy(w, p0 + Vector2(-6.0, 0))
	_run(w, _cmd(near_e.pos, &"skill_w"), 1.0)
	var hf := far.hp
	var evs := _run(w, _attack(w, near_e.pos), 3.0)
	var beats := _subs(evs, "arm_echo").size()
	check(beats >= 5, "평타마다 울림(%d)" % beats)
	check(far.hp < hf, "다섯째 울림이 8m까지(6m 적이 맞음)")
	eq(_hits_on(evs, far), beats / 5, "6m 적은 다섯째마다만")
	check(w.player.attack_speed() > 1.05, "울림이 쌓여 빨라짐(%.2f)" % w.player.attack_speed())


## 무아지경: 7초 동안 대기가 두 배로 빨리 돌고, 다른 기술의 판정마다 잔상이 0.35배로 한 번 더.
func test_sinbaram_trance() -> void:
	var w := _world()
	_form(w, "sinbaram")
	var p0 := w.player.pos
	var e := _dummy(w, p0 + Vector2(2.5, 0))
	_run(w, _cmd(p0 + Vector2(2, 0), &"skill_w"), 1.2)
	check(w.player.trance_t > 5.0, "무아지경 켜짐(%.1f초 남음)" % w.player.trance_t)
	var cd0 := float(w.player.skill_cd[&"skill_w"])
	_run(w, _cmd(p0), 1.0)
	near(cd0 - float(w.player.skill_cd[&"skill_w"]), 2.0, 0.05, "1초에 대기 2초가 돎")
	w.player.rune = w.player.rune_max
	w.player.skill_cd[&"skill_q"] = 0.0
	var evs := _run(w, _cmd(e.pos, &"skill_q"), 2.2)
	var tr := _subs(evs, "trance")
	check(tr.size() >= 5, "참극의 회전 판정마다 잔상(%d)" % tr.size())


## 천 개의 상처: 적마다 상처 셋 + 금(6초) — 맞을 때마다 상처 하나가 1.3배로 터짐, 셋 다 터지면 금이 끝(더 안 터짐).
func test_saengchaegi_cracks() -> void:
	var w := _world()
	_form(w, "saengchaegi")
	var p0 := w.player.pos
	var e := _dummy(w, p0 + Vector2(1.6, 0))
	var far := _dummy(w, p0 + Vector2(8.0, 0))
	_run(w, _cmd(p0, &"skill_w"), 1.0)
	eq(e.wounds, 3, "상처 셋")
	eq(far.wounds, 3, "8m 적도 상처 셋")
	check(e.crack_t > 4.0, "금이 감")
	var evs := _run(w, _attack(w, e.pos), 3.0)
	var cr := _of(evs, &"hit").filter(func(ev: Dictionary) -> bool: return int(ev["id"]) == e.id and bool(ev.get("crack", false)))
	eq(cr.size(), 3, "금 셋이 터짐(더는 안 터짐)")
	near(e.crack_t, 0.0, 0.001, "금이 다 터져 끝")


## 마지막 황혼: 14m 안 상처 난 적만 — 상처 넷이면 1.62 + 0.6×4, 상처 없는 12m 적은 안 맞음. 끝에 둘레 6m가 환해짐.
func test_noeul_dusk() -> void:
	var w := _world()
	_form(w, "noeul")
	var p0 := w.player.pos
	var a := _dummy(w, p0 + Vector2(12.0, 0))
	a.add_wound(4, 10, 6.0)
	var b := _dummy(w, p0 + Vector2(-12.0, 0))
	var evs := _run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 1.4)
	eq(_hits_on(evs, a), 1, "상처 난 12m 적이 터짐")
	eq(_hits_on(evs, b), 0, "상처 없는 12m 적은 안 맞음")
	eq(a.wounds, 0, "상처를 다 씀")
	eq(_of(evs, &"wound_burst").size(), 1, "터짐 하나")


# ------------------------------------------------------------------ 진화(g1.3.336 — 시트 02 기술_진화 147~194행, tools/skills/evo_nine.py add_da)

## W에 끼우고 진화 갈래를 켬(a·b = 랭크 3, a2·b2 = 랭크 5).
func _evo(w: World, id: String, key: String) -> void:
	_form(w, id)
	var g := w.player.growth
	g.learned[id] = 5 if key.length() == 2 else 3
	g.evo[id] = key.substr(0, 1)
	w.player.rebuild_skills()
	w.player.rune = w.player.rune_max
	check(str((w.player.skills[&"skill_w"] as Dictionary).get("evo_keys", [""]).back()) == key, "%s %s 켜짐" % [id, key])


## 쌍도끼 진화 48줄·룬 변화 60줄이 모두 들어감(진화 줄마다 이름·한 대 배, 룬 변화 다섯 계열).
func test_evo_rows() -> void:
	var d := _data()
	d.weapon_id = "da"
	var pool := d.skill_pool()
	for id: String in IDS:
		var a: Dictionary = pool[id]
		eq((a.get("evo", {}) as Dictionary).size(), 4, "%s 진화 넷" % id)
		eq((a.get("fam", {}) as Dictionary).size(), 5, "%s 룬 변화 다섯" % id)
		for k: String in ["a", "b", "a2", "b2"]:
			check(float(a["evo"][k].get("hit_k", 0.0)) > 0.2, "%s %s 한 대 배" % [id, k])


## 상흔 개화 b 한 송이: 둘레 상처를 가장 상처가 많은 적 하나에게 모음 — 그 적만 맞고 다른 적의 상처는 사라짐.
func test_bongsunga_b_gathers() -> void:
	var w := _world()
	_evo(w, "bongsunga", "b")
	var p0 := w.player.pos
	var a := _dummy(w, p0 + Vector2(4, 0))
	var b := _dummy(w, p0 + Vector2(-4, 0))
	a.add_wound(3, 10, 6.0)
	b.add_wound(6, 10, 6.0)
	var evs := _run(w, _cmd(p0 + Vector2(3, 0), &"skill_w"), 1.2)
	eq(_hits_on(evs, a), 0, "상처 적은 적은 안 맞음")
	eq(_hits_on(evs, b), 1, "상처 많은 적이 핌")
	eq(a.wounds, 0, "모인 상처는 떠남")
	eq(b.wounds, 0, "모은 아홉을 다 씀")
	check(_of(evs, &"petal").size() >= 1, "꽃잎이 모여 감")


## 마지막 황혼 a2 이어지는 노을: 쓰러진 적의 빛이 6m 안 다음 적에게 옮아감.
func test_noeul_a2_light_jumps() -> void:
	var w := _world()
	_evo(w, "noeul", "a2")
	var p0 := w.player.pos
	var weak := _dummy(w, p0 + Vector2(8, 0), 5.0)
	weak.add_wound(3, 10, 6.0)
	var next := _dummy(w, p0 + Vector2(11, 0))
	var evs := _run(w, _cmd(p0 + Vector2(4, 0), &"skill_w"), 0.9)
	check(not weak.targetable() or weak.hp <= 0.0, "약한 적이 쓰러짐")
	eq(_of(evs, &"light_jump").size(), 1, "빛이 옮아감")
	check(_hits_on(evs, next) >= 1, "상처 없는 다음 적도 맞음")


## 천 개의 상처 a 번지는 금: 금 간 적이 쓰러지면 4m 안 적에게 금과 상처 둘.
## a2 산산조각: 금이 터질 때 곁의 금 간 적까지 깨짐. b2 만 개의 상처: 6초 끝에 남은 상처가 한꺼번에 터짐.
func test_saengchaegi_evo_cracks() -> void:
	var w := _world()
	_evo(w, "saengchaegi", "a")
	var p0 := w.player.pos
	var weak := _dummy(w, p0 + Vector2(8, 0))
	var side := _dummy(w, p0 + Vector2(11.5, 0))
	_run(w, _cmd(p0, &"skill_w"), 1.0)
	check(side.crack_t <= 0.0 and weak.crack_t > 0.0, "9m 밖 적은 금 없음, 안쪽 적은 금")
	weak.hp = 1.0
	weak.pos = w.player.pos + Vector2(1.6, 0)   # 허수아비는 맞으면 다가오므로 자리를 다시 잡음
	side.pos = weak.pos + Vector2(3.0, 0)
	var evs := _run(w, _attack(w, weak.pos), 1.0)
	check(not weak.targetable() or weak.hp <= 0.0, "금 간 적이 쓰러짐")
	eq(_of(evs, &"crack_spread").size(), 1, "금이 번짐")
	check(side.crack_t > 0.0 and side.wounds >= 2, "곁 적에게 금과 상처 둘(%d)" % side.wounds)

	w = _world()
	_evo(w, "saengchaegi", "a2")
	p0 = w.player.pos
	var x := _dummy(w, p0 + Vector2(1.6, 0))
	var y := _dummy(w, p0 + Vector2(3.4, 0))
	_run(w, _cmd(p0, &"skill_w"), 1.0)
	evs = _run(w, _attack(w, x.pos), 1.0)
	check(_of(evs, &"hit").filter(func(ev: Dictionary) -> bool: return int(ev["id"]) == y.id and bool(ev.get("shatter", false))).size() >= 1,
		"곁의 금 간 적이 함께 깨짐")
	check(_of(evs, &"hit").filter(func(ev: Dictionary) -> bool: return bool(ev.get("crack", false))).all(
		func(ev: Dictionary) -> bool: return ev["skill"] == &"skill_w"), "터지는 금은 천 개의 상처의 피해 배를 따름")

	w = _world()
	_evo(w, "saengchaegi", "b2")
	p0 = w.player.pos
	var z := _dummy(w, p0 + Vector2(1.6, 0))
	_run(w, _cmd(p0, &"skill_w"), 1.0)
	eq(z.wounds, 6, "깊은 금: 상처 여섯")
	var hp0 := z.hp
	_run(w, _cmd(p0), 4.0)
	eq(z.wounds, 6, "금 간 동안 상처가 아물지 않음")
	evs = _run(w, _cmd(p0), 2.0)
	eq(z.wounds, 0, "6초 끝에 남은 상처가 모두 터짐")
	check(z.hp < hp0, "한꺼번에 피해")


## 야성 해방 a2 굶주린 폭주: 쓰러뜨리면 가까운 적 쪽으로 틀어 나아감.
func test_nanjang_a2_kill_turn() -> void:
	var w := _world()
	_evo(w, "nanjang", "a2")
	var p0 := w.player.pos
	_dummy(w, p0 + Vector2(1.8, 0), 5.0)
	var off := _dummy(w, p0 + Vector2(2.0, 4.0))
	var evs := _run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 1.6)
	eq(_of(evs, &"kill_turn").size(), 1, "쓰러뜨리고 틂")
	check(_hits_on(evs, off) >= 3, "옆 적 쪽으로 가서 벰(%d)" % _hits_on(evs, off))


## 살기 질주 a2 이어진 살기: 다섯째에 멈추면 줄들이 두른 안쪽이 통째로 벌어짐.
func test_ssonsal_a2_inner_burst() -> void:
	var w := _world()
	_evo(w, "ssonsal", "a2")
	var p0 := w.player.pos
	var tgt := [p0 + Vector2(8, 0), p0 + Vector2(8, 8), p0 + Vector2(0, 8), p0 + Vector2(0, 0), p0 + Vector2(8, 0)]
	var evs: Array[Dictionary] = []
	for t: Vector2 in tgt:
		evs.append_array(_run(w, _cmd(t, &"skill_w"), 0.9))
	eq(_subs(evs, "inner_burst").size(), 1, "다섯째에 안쪽이 벌어짐")


## 무아지경 a 넘치는 신명: 다른 기술의 판정마다 잔상 둘. a2: 움직인 길마다 칼바람. b2: 쓰러뜨리면 길어짐.
func test_sinbaram_evo() -> void:
	var w := _world()
	_evo(w, "sinbaram", "a")
	var p0 := w.player.pos
	var e := _dummy(w, p0 + Vector2(2.5, 0))
	_run(w, _cmd(p0 + Vector2(2, 0), &"skill_w"), 1.2)
	w.player.rune = w.player.rune_max
	w.player.skill_cd[&"skill_q"] = 0.0
	var evs := _run(w, _cmd(e.pos, &"skill_q"), 2.2)
	var n_tr := _subs(evs, "trance").size()
	var n_st := _strikes(evs).filter(func(ev: Dictionary) -> bool: return ev["key"] == &"skill_q").size()
	eq(n_tr, n_st * 2, "판정마다 잔상 둘(%d · %d)" % [n_tr, n_st])

	w = _world()
	_evo(w, "sinbaram", "a2")
	p0 = w.player.pos
	_run(w, _cmd(p0 + Vector2(2, 0), &"skill_w"), 1.2)
	var mv := _cmd(p0 + Vector2(12, 0))
	mv.move_held = true
	_run(w, mv, 1.5)
	var gales := w.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["kind"]) == "gale")
	check(gales.size() >= 2, "움직인 길에 칼바람(%d)" % gales.size())

	w = _world()
	_evo(w, "sinbaram", "b2")
	p0 = w.player.pos
	_run(w, _cmd(p0 + Vector2(2, 0), &"skill_w"), 1.2)
	var t0 := w.player.trance_t
	_dummy(w, w.player.pos + Vector2(1.5, 0), 5.0)
	_run(w, _attack(w, w.player.pos + Vector2(1.5, 0)), 0.8)
	check(w.player.trance_t > t0 - 0.8 + 0.25, "쓰러뜨려 0.3초 길어짐(%.2f → %.2f)" % [t0, w.player.trance_t])


## 광란의 장단 b2 마지막 북: 끝날 때 친 박자마다 0.15를 한 번에. a2: 쓰러뜨리면 장단이 길어짐.
func test_bukchum_evo() -> void:
	var w := _world()
	_evo(w, "bukchum", "b2")
	var p0 := w.player.pos
	var e := _dummy(w, p0 + Vector2(1.6, 0))
	_run(w, _cmd(e.pos, &"skill_w"), 1.0)
	var evs := _run(w, _attack(w, e.pos), 7.5)
	var beats := _subs(evs, "arm_echo").size()
	var last := _subs(evs, "last_drum")
	eq(last.size(), 1, "마지막 북 한 번")
	check(beats >= 8, "박자 %d" % beats)

	w = _world()
	_evo(w, "bukchum", "a2")
	p0 = w.player.pos
	_run(w, _cmd(p0 + Vector2(2, 0), &"skill_w"), 1.0)
	var dz: Array = w.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["kind"]) == "drum")
	check(dz.size() == 1, "북 장판")
	var left0 := float(dz[0]["left"])
	_dummy(w, w.player.pos + Vector2(1.5, 0), 5.0)
	_run(w, _attack(w, w.player.pos + Vector2(1.5, 0)), 0.6)
	check(float(dz[0]["left"]) > left0 - 0.6 + 0.3, "쓰러뜨려 0.4초 길어짐(%.2f → %.2f)" % [left0, float(dz[0]["left"])])


## 귀신 난무 b 한 사람만: 둘 있어도 가장 가까운 한 적만 열여섯 번.
func test_talchum_b_one() -> void:
	var w := _world()
	_evo(w, "talchum", "b")
	var p0 := w.player.pos
	var a := _dummy(w, p0 + Vector2(3, 0))
	var b := _dummy(w, p0 + Vector2(-6, 0))
	var evs := _run(w, _cmd(a.pos, &"skill_w"), 3.6)
	check(_hits_on(evs, a) >= 15, "가까운 적만(%d)" % _hits_on(evs, a))
	eq(_hits_on(evs, b), 0, "6m 뒤 적은 안 맞음(끝도 4m)")


## 쌍아 교차 a2 찢긴 하늘: X 셋이 지난 길(±25°로 틀어)이 장판으로 남음.
func test_gawi_a2_torn_paths() -> void:
	var w := _world()
	_evo(w, "gawi", "a2")
	var p0 := w.player.pos
	_run(w, _cmd(p0 + Vector2(6, 0), &"skill_w"), 0.8)
	var zs: Array = w.combat.zones.filter(func(z: Dictionary) -> bool: return str(z["kind"]) == "torn_sky")
	eq(zs.size(), 3, "찢긴 길 셋")
	var angs: Array = zs.map(func(z: Dictionary) -> int: return roundi(rad_to_deg((z["dir"] as Vector2).angle())))
	angs.sort()
	eq(angs, [-25, 0, 25], "X 셋의 길로 틀어 깔림")


## 마지막 황혼 a 긴 저녁: 3초 동안 상처 난 적만 0.5초마다 — 새 상처도 터뜨림.
func test_noeul_a_long_dusk() -> void:
	var w := _world()
	_evo(w, "noeul", "a")
	var p0 := w.player.pos
	var a := _dummy(w, p0 + Vector2(10, 0))
	var b := _dummy(w, p0 + Vector2(-10, 0))
	_run(w, _cmd(p0 + Vector2(4, 0), &"skill_w"), 1.3)
	a.add_wound(2, 10, 6.0)
	var evs := _run(w, _cmd(p0), 1.0)
	eq(a.wounds, 0, "새 상처를 터뜨림")
	eq(_hits_on(evs, a), 1, "상처 난 적만 한 번")
	eq(_hits_on(evs, b), 0, "상처 없는 적은 안 맞음")
