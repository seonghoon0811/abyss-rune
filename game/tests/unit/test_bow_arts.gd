extends TestCase
## 활(길잡이) 몸 기술 고침 여섯(g1.3.294, 시트 02 무기_기술 51~58행 · 기술 다시 짬 redesign/05_bow): 새 규칙과 판정.
## 동작·이펙트는 옛것을 빌려 씀(연출 전) — 판정·수치만 잰다.


func _data(cid: String) -> GameData:
	var d := default_data()
	d.class_id = cid
	return d


func _world() -> World:
	var w := World.new(_data("hunter"), 1, "test_open")
	w.player.rune_regen = 0.0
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
			e["_f"] = i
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


func _hits_on(evs: Array[Dictionary], e: Enemy) -> int:
	var n := 0
	for ev in evs:
		if ev["kind"] == &"hit" and int(ev.get("id", -1)) == e.id:
			n += 1
	return n


func _stone(kind: String, val: float) -> Dictionary:
	return {"id": "t_" + kind, "kind": "rune_mod", "mod": kind, "val": val, "lv": 40}


func _form(w: World, id: String, key := "", stones := []) -> void:
	var g := w.player.growth
	w.player.equip_skill(&"skill_w", id)
	if key != "":
		g.evo[id] = key.substr(0, 1)
		if key.length() == 1:
			g.set_open_all(false)
			g.level = 40
			g.learned[id] = 3
	g.mods[id] = stones
	w.player.rebuild_skills()


## 시트 이름·글자·뜻.
func test_names_from_sheet() -> void:
	var arts: Dictionary = _data("hunter").balance["classes"]["hunter"]["arts"]
	var want := {"dolgae": ["폭풍을 꿰는 살", "돌개"], "sonagi": ["질풍 연사", "몰이비"], "deot": ["바람 묶는 진", "매듭"],
		"mulsujebi": ["연쇄 번개살", "번개살"], "maenun": ["하늘눈의 일격", "매눈"], "jachwi": ["별의 추격자", "별찌"]}
	for id: String in want:
		var a: Dictionary = arts[id]
		check(str(a["name"]) == want[id][0] and str(a["rune"]) == want[id][1], "%s: %s 「%s」" % [id, a["name"], a["rune"]])


## 폭풍을 꿰는 살: 너비 4m 줄 — 옆 1.8m 적도 맞고, 끝(16m)에서 1초 갈아 냄.
func test_dolgae_wide_and_grinds() -> void:
	var w := _world()
	var p := w.player.pos
	var side := _dummy(w, p + Vector2(6.0, 1.8))
	var end := _dummy(w, p + Vector2(16.5, 0.0))
	_form(w, "dolgae")
	var evs := _run(w, _cmd(p + Vector2(16.5, 0.0), &"skill_w"), 2.6)   # g1.3.302: 머무는 탄은 겨눈 자리(커서)에서 멈춤 — 끝 적을 겨눔
	check(_hits_on(evs, side) >= 1, "옆 1.8m 적도 맞음(너비 4m)")
	check(_of(evs, &"proj_hold").size() == 1 and _of(evs, &"proj_grind").size() >= 4, "끝에서 머물며 갈아 냄(%d번)" % _of(evs, &"proj_grind").size())
	check(_hits_on(evs, end) >= 3, "겨눈 자리 회오리 곁 적이 여러 번 맞음(%d)" % _hits_on(evs, end))
	# 되돌아 부는 바람(b2): 갈고 터진 뒤 되돌아옴
	w = _world()
	p = w.player.pos
	_form(w, "dolgae", "b2")
	evs = _run(w, _cmd(p + Vector2(10.0, 0.0), &"skill_w"), 3.5)
	check(_of(evs, &"proj_turn").size() == 1 and _of(evs, &"proj_burst").size() == 1, "되돌아 부는 바람: 끝에서 터지고 되돌아옴")
	# 바람 칼날(칼날 룬, 맞힐 때 edge_wave): 맞은 적마다 칼바람 두 줄, 적마다 한 번
	w = _world()
	p = w.player.pos
	_dummy(w, p + Vector2(5.0, 0.0))
	_dummy(w, p + Vector2(8.0, 0.0))
	_form(w, "dolgae", "", [_stone("blade", 0.2)])
	evs = _run(w, _cmd(p + Vector2(10.0, 0.0), &"skill_w"), 1.6)
	var waves := _of(evs, &"delayed_strike").filter(func(e: Dictionary) -> bool: return e["sub"] == "edge_wave").size()
	check(waves == 4, "바람 칼날: 맞은 둘에게서 칼바람 두 줄씩(%d)" % waves)


## 질풍 연사: 여덟 발, 뒤 화살일수록 굵고 여덟째는 창만 한 빛(꿰뚫음).
func test_sonagi_grows() -> void:
	var w := _world()
	var p := w.player.pos
	var a := _dummy(w, p + Vector2(5.0, 0.0))
	var b := _dummy(w, p + Vector2(7.0, 0.0))
	_form(w, "sonagi")
	var evs := _run(w, _cmd(p + Vector2(10.0, 0.0), &"skill_w"), 1.6)
	var fires := _of(evs, &"proj_fire").filter(func(e: Dictionary) -> bool: return e["skey"] == &"skill_w")
	check(fires.size() == 8 and fires[-1]["style"] == "arrow_spear", "여덟 발, 끝은 창(%d)" % fires.size())
	var st: Array = w.player.skills[&"skill_w"]["strikes"]
	var grows := true
	for i in range(1, 7):
		grows = grows and float(st[i]["width"]) > float(st[i - 1]["width"])
	check(grows and float(st[7]["width"]) >= 1.5, "뒤 화살일수록 굵음")
	check(_hits_on(evs, b) >= 1 and _hits_on(evs, a) >= 2, "창이 앞 적을 꿰고 뒤 적까지")


## 바람 묶는 진: 문양 둘레 4m를 묶음 · 봉화 빛 안에 놓으면 기다리지 않고 터짐 · 하늘 매듭(b2) 띄운 뒤 꿰뚫음.
func test_deot_knot() -> void:
	var w := _world()
	var p := w.player.pos
	var at := p + Vector2(7.0, 0.0)
	var near := _dummy(w, at + Vector2(1.6, 0.0))
	var mid := _dummy(w, at + Vector2(-3.5, 0.6))
	_form(w, "deot")
	var evs := _run(w, _cmd(at, &"skill_w"), 1.4)
	check(_of(evs, &"trap_snap").size() == 1, "밟혀 터짐")
	check(near.root_t > 0.5 and mid.hp < mid.hp_max, "둘레 4m 적까지 치고 묶음 (%.2f초)" % near.root_t)
	# 봉화 빛 안: 적이 없어도 바로 터짐
	w = _world()
	p = w.player.pos
	at = p + Vector2(7.0, 0.0)
	w.combat.add_zone({"kind": "flare", "r": 6.0, "time": 8.0, "light": true}, at, "skill", &"skill_q")
	_form(w, "deot")
	evs = _run(w, _cmd(at, &"skill_w"), 1.2)
	check(_of(evs, &"trap_snap").size() == 1, "봉화 빛 안의 문양은 적 없이도 바로 터짐")
	# 하늘 매듭(b2)
	w = _world()
	p = w.player.pos
	at = p + Vector2(7.0, 0.0)
	_dummy(w, at + Vector2(1.0, 0.0))
	_form(w, "deot", "b2")
	evs = _run(w, _cmd(at, &"skill_w"), 2.2)
	check(_of(evs, &"delayed_strike").filter(func(e: Dictionary) -> bool: return e["sub"] == "sky_knot").size() == 1,
		"하늘 매듭: 띄운 뒤 빛 화살 하나가 꿰뚫음")


## 연쇄 번개살: 일곱 번 뜀(여덟 적) · 지난 길에 번개 줄 · 표식 적에서는 두 갈래로.
func test_mulsujebi_chain() -> void:
	var w := _world()
	var p := w.player.pos
	var ds: Array[Enemy] = []
	for i in 8:
		ds.append(_dummy(w, p + Vector2(5.0 + 3.0 * (i / 2), 2.5 if i % 2 == 0 else -2.5)))
	_form(w, "mulsujebi")
	var evs := _run(w, _cmd(ds[0].pos, &"skill_w"), 3.0)
	var all_hit := true
	for e: Enemy in ds:
		all_hit = all_hit and e.hp < e.hp_max
	check(all_hit and _of(evs, &"proj_bounce").size() == 7, "일곱 번 뛰어 여덟 적 모두(%d)" % _of(evs, &"proj_bounce").size())
	check(_of(evs, &"zone_add").filter(func(e: Dictionary) -> bool: return str(e.get("zkind", "")) == "bolt_line").size() >= 3, "지난 길에 번개 줄")
	# 표식 적을 지나면 둘로
	w = _world()
	p = w.player.pos
	var m := _dummy(w, p + Vector2(5.0, 0.0))
	_dummy(w, m.pos + Vector2(3.0, 4.0))
	_dummy(w, m.pos + Vector2(3.0, -4.0))
	_form(w, "mulsujebi")
	_run(w, _cmd(p), 0.05)
	w.combat.set_mark(m)
	evs = _run(w, _cmd(p + Vector2(10.0, 0.0), &"skill_w"), 2.0)
	check(_of(evs, &"proj_fire").filter(func(e: Dictionary) -> bool: return e["skey"] == &"skill_w").size() == 2, "표식 적에서 두 갈래로 뜀")


## 하늘눈의 일격: 너비 3m · 끝까지 당긴 활(b)은 키를 누르고 있으면 더 당겨 세짐.
func test_maenun_wide_and_charge() -> void:
	var w := _world()
	var p := w.player.pos
	var off := _dummy(w, p + Vector2(12.0, 1.3), 1.0e6)
	_form(w, "maenun")
	var evs := _run(w, _cmd(p + Vector2(10.0, 0.0), &"skill_w"), 1.8)
	check(_hits_on(evs, off) == 1, "줄에서 1.3m 옆 적도 맞음(너비 3m)")
	var dmg := []
	for hold: bool in [false, true]:
		w = _world()
		p = w.player.pos
		w.player.crit = 0.0
		var d := _dummy(w, p + Vector2(8.0, 0.0), 1.0e6)
		_form(w, "maenun", "b")
		var c := _cmd(p + Vector2(10.0, 0.0), &"skill_w")
		if hold:
			c.holds[&"skill_w"] = true
		_run(w, c, 3.0)
		dmg.append(d.hp_max - d.hp)
		if hold:
			check(w.player.charge_t > 0.9, "누르고 있으면 1초 더 당김 (%.2f)" % w.player.charge_t)
	check(float(dmg[1]) > float(dmg[0]) * 1.4, "끝까지 당기면 1.6배 (%.0f → %.0f)" % [dmg[0], dmg[1]])


## 별의 추격자: 열두 별을 둘레 적에게 나눠 쫓음 — 표식 적 셋, 나머지 하나씩, 적이 적으면 한 적에 셋까지 · 별의 무덤(b2) 모두 한꺼번에 터짐.
func test_jachwi_spread() -> void:
	var w := _world()
	var p := w.player.pos
	var ds: Array[Enemy] = []
	for i in 9:
		ds.append(_dummy(w, p + Vector2(9.0 + 0.4 * i, 0.0).rotated(deg_to_rad(-64.0 + 16.0 * i))))
	_form(w, "jachwi")
	_run(w, _cmd(p), 0.05)
	w.combat.set_mark(ds[4])
	var sp: Dictionary = w.player.skills[&"skill_w"]["strikes"][0]["seek_spread"]
	var got := w.combat.spread_targets(sp, 12, p)
	var cnt := {}
	for id: Variant in got:
		cnt[int(id)] = int(cnt.get(int(id), 0)) + 1
	check(got.size() == 12 and int(cnt.get(ds[4].id, 0)) == 3 and cnt.size() == 9, "나눔: 표식 셋 · 아홉 적 모두 (%s)" % str(cnt))
	var one := [ds[0]]
	for e: Enemy in ds.slice(1):
		e.hp = 0.0
		e.state = Enemy.State.DEAD
	got = w.combat.spread_targets(sp, 12, p)
	check(got.size() == 3 and int(got[0]) == one[0].id, "적이 하나면 셋까지(%d)" % got.size())
	# 실제로 쏴 봄: 열두 별이 모두 꽂히고 표식 적에 셋 넘게
	w = _world()
	p = w.player.pos
	ds.clear()
	for i in 9:
		ds.append(_dummy(w, p + Vector2(9.0 + 0.4 * i, 0.0).rotated(deg_to_rad(-64.0 + 16.0 * i))))
	_form(w, "jachwi")
	_run(w, _cmd(p), 0.05)
	w.combat.set_mark(ds[4])
	var evs := _run(w, _cmd(p + Vector2(10.0, 0.0), &"skill_w"), 3.0)
	var tot := 0
	var touched := 0
	for e: Enemy in ds:
		tot += _hits_on(evs, e)
		touched += 1 if _hits_on(evs, e) > 0 else 0
	check(tot == 12 and _hits_on(evs, ds[4]) >= 3 and touched >= 8, "열두 별 모두 꽂힘(%d) · 표식 %d · 맞은 적 %d" % [tot, _hits_on(evs, ds[4]), touched])
	w = _world()
	p = w.player.pos
	for i in 4:
		_dummy(w, p + Vector2(4.0 + 3.0 * i, -3.0 + 2.0 * i))
	_form(w, "jachwi", "b2")
	evs = _run(w, _cmd(p + Vector2(10.0, 0.0), &"skill_w"), 3.0)
	var pops := _of(evs, &"delayed_strike").filter(func(e: Dictionary) -> bool: return e["sub"] == "star_grave")
	check(pops.size() >= 4, "별의 무덤: 꽂힌 별마다 터짐(%d)" % pops.size())
	var same := true
	for e: Dictionary in pops:
		same = same and absi(int(e["_f"]) - int(pops[0]["_f"])) <= 1
	check(same, "모두 한꺼번에")
