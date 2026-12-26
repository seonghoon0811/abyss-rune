extends TestCase
## 패시브 나무(12-23 성훈 님 카드 「A 패시브 나무 하나」 — 시트 03 패시브_나무·패시브_규칙 → balance passive).
## 점 주기(레벨마다 1점, 한 길 끝 40) · 큰 칸 가·나 고르기 · 무기마다 따로 기억 · 저장 · 기술 점 49 끝 · 1점 몫 ·
## 힘 가 다섯(터지는 적·몰아 베기·큰 폭발·휩쓰는 기세·연쇄 폭발) · 큰 칸이 다른 큰 칸을 켜지 않음.


func _world(cid := "berserker") -> World:
	var d := default_data()
	d.class_id = cid
	var w := World.new(d, 1, "test_open")
	w.auto_on = false
	w.player.crit = 0.0
	w.player.since_fight = 99.0
	return w


func _lv(w: World, lv: int, tree := "") -> void:
	w.player.set_level(lv, 0.0)
	w.player.growth.tree_set_text(tree)
	w.player.tree_changed()


func _step(w: World, seconds: float) -> Array[Dictionary]:
	var evs: Array[Dictionary] = []
	var c := PlayerCmd.new()
	c.cursor = w.player.pos + Vector2(1, 0)
	for i in maxi(int(seconds / w.dt), 1):
		w.step(c)
		for e in w.events.drain():
			evs.append(e)
	return evs


func _dummy(w: World, at: Vector2, hp := 50000.0) -> Enemy:
	var e := w.add_enemy("dummy", at)
	e.aggro = 0.0
	e.hp_max = hp
	e.hp = hp
	return e


func _nd(w: World, id: String) -> Dictionary:   # 값은 표에서 읽는다(밸런스를 바꿔도 규칙 시험은 그대로)
	return w.tree.cfg["nodes"][id]


func _kill(w: World, e: Enemy) -> void:
	w.hit_enemy(e, 1.0e7, 0.0, Vector2.RIGHT, "combo", &"")


func _of(evs: Array[Dictionary], kind: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in evs:
		if e.get("kind", &"") == kind:
			out.append(e)
	return out


func test_table() -> void:
	var pc: Dictionary = default_data().balance["passive"]
	var nodes: Dictionary = pc["nodes"]
	eq(nodes.size(), 40, "큰 칸 마흔")
	eq(Array(pc["steps"]).map(func(x: Variant) -> int: return int(x)), [4, 9, 18, 28, 40], "큰 칸이 열리는 점(10 → 9로 고친 값)")
	eq(int(pc["skill_pts_max"]), 49, "기술 점 끝")
	for id: String in nodes:
		var n: Dictionary = nodes[id]
		var p: Dictionary = nodes.get(str(n["pair"]), {})
		check(not p.is_empty() and p["path"] == n["path"] and int(p["at"]) == int(n["at"]) and p["side"] != n["side"], id + " 짝")
	var b1: Dictionary = nodes["str.burst1"]
	eq([float(b1["r"]), float(b1["share"])], [3.0, 0.4], "터지는 적 3m·40%(등불에서 켜는 값으로 줄임)")
	var b3: Dictionary = nodes["str.burst3"]
	eq([float(b3["r"]), float(b3["share"]), float(b3["chain_k"])], [4.0, 0.6, 0.5], "연쇄 폭발")


func test_points_and_picks() -> void:
	var w := _world()
	var g := w.player.growth
	w.player.set_level(10, 0.0)
	eq(g.tree_max(), 9, "레벨 10 = 9점")
	eq(g.tree_add("str", 20), 9, "남은 점까지만")
	eq(g.tree_left(), 0, "다 씀")
	check(not g.tree_on("str.burst1"), "고르기 전엔 꺼짐")
	check(g.tree_pick("str", 4, "a"), "4점 가")
	check(not g.tree_pick("str", 18, "a"), "18점은 아직 못 고름")
	check(g.tree_on("str.burst1") and not g.tree_on("str.wide_last"), "터지는 적 켜짐")
	check(g.tree_pick("str", 4, "b") and g.tree_on("str.wide_last") and not g.tree_on("str.burst1"), "가·나는 점을 빼지 않고 바꿈")
	w.player.set_level(100, 0.0)
	g.tree_add("agi", 99)
	eq(g.tree_pts("agi"), 40, "한 길 끝 40")
	g.tree_reset()
	eq(g.tree_left(), 99, "되돌리기")
	check(g.tree_nodes_on().is_empty(), "되돌리면 큰 칸도 꺼짐")
	World.release_made()


func test_skill_points_end_at_49() -> void:
	var w := _world()
	w.player.set_level(80, 0.0)
	eq(w.player.growth.train_max(), 49, "기술 점은 레벨 50(49점)에서 끝")
	w.player.set_level(20, 0.0)
	eq(w.player.growth.train_max(), 19, "그 전엔 레벨 − 1")
	World.release_made()


func test_per_weapon_and_save() -> void:
	var w := _world()
	_lv(w, 10, "str=9:aa")
	var g := w.player.growth
	w.set_weapon("ga")
	g = w.player.growth
	eq(g.tree_pts("str"), 0, "다른 무기는 제 모양")
	eq(g.tree_left(), 9, "점수는 함께 — 이 무기에도 9점")
	g.tree_add("vit", 9)
	w.set_weapon("gs")
	g = w.player.growth
	eq(g.tree_pts("str"), 9, "돌아오면 그 모양")
	check(g.tree_on("str.crowd"), "고른 칸도 그대로")
	var d := g.to_dict()
	var g2 := Growth.new(default_data().balance["growth"], "berserker")
	g2.tree_cfg = g.tree_cfg
	g2.art_weapon = g.art_weapon
	g2.default_slots = g.default_slots
	g2.load_dict(d)
	eq(g2.tree_pts("str"), 9, "저장 → 불러오기")
	check(g2.tree_on("str.burst1"), "고른 칸 저장")
	d["tree"]["gs"]["pts"]["str"] = 30
	g2.load_dict(d)
	eq(g2.tree_pts("str"), 0, "받은 점보다 많이 찍은 저장은 그 모양을 되돌림")
	World.release_made()


func test_point_stats() -> void:
	var w := _world()
	_lv(w, 41, "")
	var p := w.player
	var hp0 := p.hp_max
	var rune0 := p.rune_max
	var crit0 := p.crit
	var r0 := float(_radius(p))
	_lv(w, 41, "vit=10:bb,int=10:bb,agi=10:bb,str=10:bb")
	p = w.player
	near(p.hp_max / hp0, (1.0 + 0.10 + p.growth.oath("hp") + p.growth.gear("hp_pct")) / (1.0 + p.growth.oath("hp") + p.growth.gear("hp_pct")), 0.001, "체력 10점 = 최대 생명 +10%")
	near(p.rune_max - rune0, 10.0, 0.001, "지능 10점 = 룬빛 최대 +10")
	near(p.crit - crit0, 0.03, 1e-6, "민첩 10점 = 치명 +3%p")
	near(float(_radius(p)) / r0, 1.05, 0.002, "지능 10점 = 기술 넓이 +5%")
	_step(w, 0.05)
	var e := _dummy(w, p.pos + Vector2(20, 0))
	near(w.out_k(e, "combo", &"") / (1.0 - w._diff(e)), 1.05, 1e-4, "힘 10점 = 피해 +5%(한데 더한 자리)")
	World.release_made()


func _radius(p: Player) -> float:
	var keys := p.skills.keys()
	keys.sort()
	for k: Variant in keys:
		var r := _find_r(p.skills[k])
		if r > 0.0:
			return r
	return -1.0


func _find_r(node: Variant) -> float:
	if node is Dictionary:
		var d: Dictionary = node
		if d.has("radius") and (d["radius"] is float or d["radius"] is int):
			return float(d["radius"])
		for v: Variant in d.values():
			var r := _find_r(v)
			if r > 0.0:
				return r
	elif node is Array:
		for v: Variant in node:
			var r := _find_r(v)
			if r > 0.0:
				return r
	return -1.0


func test_dash_cd() -> void:
	var w := _world()
	_lv(w, 41, "agi=40")
	near(w.player.growth.tree_stat("dash_cd"), -0.16, 1e-6, "민첩 40점 = 회피 대기 −16%")
	World.release_made()


func test_burst_hits_around() -> void:
	var w := _world()
	_lv(w, 10, "str=4:a")
	_step(w, 0.05)
	var at := w.player.pos + Vector2(8, 0)
	var v := _dummy(w, at, 400.0)
	var near := _dummy(w, at + Vector2(2.0, 0))
	var far := _dummy(w, at + Vector2(0, 5.0))
	var boss := _dummy(w, at + Vector2(-2.0, 0))
	boss.rank = "named"
	_step(w, 0.05)
	_kill(w, v)
	var evs := _step(w, 0.2)
	near(near.hp_max - near.hp, 400.0 * float(_nd(w, "str.burst1")["share"]), 0.5, "3m 안 = 쓰러진 적 최대 생명의 정한 몫")
	near(boss.hp_max - boss.hp, 200.0 * float(_nd(w, "str.burst1")["share"]), 0.5, "네임드·보스는 절반")
	near(far.hp, far.hp_max, 0.01, "3m 밖은 안 맞음")
	eq(_of(evs, &"tree_burst").size(), 1, "터짐 사건 하나")
	World.release_made()


func test_burst_no_chain_without_40() -> void:
	var w := _world()
	_lv(w, 30, "str=29:aaaa")
	_step(w, 0.05)
	var at := w.player.pos + Vector2(8, 0)
	var v := _dummy(w, at, 400.0)
	var b := _dummy(w, at + Vector2(2.0, 0), 100.0)
	var c := _dummy(w, at + Vector2(5.0, 0), 50000.0)
	_step(w, 0.05)
	_kill(w, v)
	var evs := _step(w, 0.4)
	check(b.state == Enemy.State.DEAD, "둘째 단(3.5m·120%)에 쓰러짐")
	near(c.hp, c.hp_max, 0.01, "터져 죽은 적은 다시 터지지 않음")
	eq(_of(evs, &"tree_burst").size(), 1, "터짐 하나")
	near(float(_of(evs, &"tree_burst")[0]["r"]), 3.5, 1e-4, "고른 터짐 칸 둘 = 둘째 단 반지름")
	World.release_made()


func test_burst_tier_counts_picks() -> void:
	var w := _world()
	_lv(w, 20, "str=18:bba")
	eq(w.tree.burst_tier(), 1, "4점에서 다른 것을 골랐으면 18점에서 첫 단")
	_lv(w, 41, "str=40:aaaaa")
	eq(w.tree.burst_tier(), 3, "셋 다 = 셋째 단")
	World.release_made()


func test_chain_burst() -> void:
	var w := _world()
	_lv(w, 41, "str=40:aaaba")
	_step(w, 0.05)
	var at := w.player.pos + Vector2(6, 0)
	var row: Array[Enemy] = []
	var hp := 300.0
	for i in 6:   # 연쇄 몫 = 쓰러진 적 생명 × 0.6 × 0.5 → 다음 적은 그 아래여야 쓰러짐
		row.append(_dummy(w, at + Vector2(3.0 * i, 0), hp))
		hp *= 0.59 if i == 0 else 0.29
	var tough := _dummy(w, at + Vector2(3.0 * 6, 0))
	_step(w, 0.05)
	_kill(w, row[0])
	var evs := _step(w, 1.0)
	for e: Enemy in row:
		check(e.state == Enemy.State.DEAD, "줄지어 선 적이 연쇄로 쓰러짐")
	var bs := _of(evs, &"tree_burst")
	eq(bs.size(), 6, "쓰러진 적마다 하나씩")
	check(not bool(bs[0]["chain"]) and bool(bs[1]["chain"]), "첫 터짐 뒤로는 연쇄")
	near(tough.hp_max - tough.hp, row[5].hp_max * float(_nd(w, "str.burst3")["share"]) * 0.5, 0.5, "연쇄로 터진 것 = 셋째 단 몫 × 0.5")
	World.release_made()


func test_chain_cap_per_second() -> void:
	var w := _world()
	_lv(w, 41, "str=40:aaaaa")
	_step(w, 0.05)
	var at := w.player.pos + Vector2(6, 0)
	var all: Array[Enemy] = []
	for i in 70:
		all.append(_dummy(w, at + Vector2(float(i % 10) * 0.8, float(i / 10) * 0.8), 60.0))
	_step(w, 0.05)
	_kill(w, all[0])
	var evs := _step(w, 0.9)
	var chain := 0
	var fx := 0
	for e: Dictionary in _of(evs, &"tree_burst"):
		chain += int(bool(e["chain"]))
		fx += int(bool(e["fx"]))
	check(chain <= 40, "연쇄는 1초에 마흔 번까지(%d)" % chain)
	check(fx <= 12 + 12, "그림은 한꺼번에 열둘까지(%d)" % fx)
	World.release_made()


func test_heavy_burst_capped() -> void:
	var w := _world()
	_lv(w, 10, "str=4:a")
	_step(w, 0.05)
	var at := w.player.pos + Vector2(8, 0)
	for i in 3:
		_dummy(w, at + Vector2(0, 10.0 + float(i)), 200.0)   # 그곳 보통 적(생명 200)
	var named := _dummy(w, at, 20000.0)
	named.rank = "named"
	var t := _dummy(w, at + Vector2(2, 0))
	_step(w, 0.05)
	_kill(w, named)
	_step(w, 0.2)
	near(t.hp_max - t.hp, 600.0 * float(_nd(w, "str.burst1")["share"]), 0.5, "네임드가 터지면 보통 적 셋의 생명까지만")
	World.release_made()


func test_crowd() -> void:
	var w := _world()
	_lv(w, 10, "str=9:aa")
	_step(w, 0.05)
	var p := w.player.pos
	var es: Array[Enemy] = []
	for i in 6:
		es.append(_dummy(w, p + Vector2.from_angle(i * 1.0) * 3.0))
	_step(w, 0.3)
	var base := (1.0 - w._diff(es[0])) * (1.0 + 9 * 0.005)
	near(w.out_k(es[0], "combo", &""), base, 1e-4, "여섯은 아직")
	es.append(_dummy(w, p + Vector2(0, 2.0)))
	_step(w, 0.3)
	near(w.out_k(es[0], "combo", &""), base + (1.0 - w._diff(es[0])) * 0.3, 1e-4, "여섯 넘게 = +30%를 한데 더함")
	World.release_made()


func test_crowd_hunter_counts_at_target() -> void:
	var w := _world("hunter")
	_lv(w, 10, "str=9:aa")
	_step(w, 0.05)
	var far := w.player.pos + Vector2(14, 0)
	var es: Array[Enemy] = []
	for i in 7:
		es.append(_dummy(w, far + Vector2.from_angle(i * 0.9) * 2.0))
	_step(w, 0.3)
	eq(w.tree.crowd_n(es[0]), 7, "길잡이는 맞은 적 둘레에서 셈")
	check(w.out_k(es[0], "combo", &"") > (1.0 - w._diff(es[0])) * (1.0 + 9 * 0.005) + 0.1, "먼 무리에도 켜짐")
	World.release_made()


func test_spree() -> void:
	var w := _world()
	_lv(w, 30, "str=29:aaaa")
	_step(w, 0.05)
	var at := w.player.pos + Vector2(10, 0)
	var a0 := w.player.attack_speed()
	for i in 5:
		_kill(w, _dummy(w, at + Vector2(0, 8.0 * i), 10.0))
	eq(w.player.spree_t, 0.0, "다섯은 아직")
	_kill(w, _dummy(w, at + Vector2(-4, 0), 10.0))
	near(w.player.spree_t, 3.0, 1e-6, "1초 안에 여섯 = 3초")
	eq(w.tree.gales.size(), 1, "마지막으로 쓰러진 자리에 회오리 하나")
	near(w.player.attack_speed() - a0, 0.35, 1e-6, "공격 +35%")
	_step(w, 1.0)
	w.player.skill_cd[&"skill_q"] = 0.0
	var prey := _dummy(w, (w.tree.gales[0]["pos"] as Vector2) + Vector2(0, -6))
	_step(w, 2.0)
	check(prey.hp < prey.hp_max, "회오리가 6m 밖의 적을 쫓아가 벰")
	_step(w, 1.4)
	eq(w.tree.gales.size(), 0, "4초 뒤 스러짐")
	eq(w.player.spree_t, 0.0, "3초 뒤 꺼짐")
	World.release_made()


## 12-23 기획서 스레드: 터짐으로 쓰러진 적도 휩쓰는 기세의 처치 수에 든다(큰 칸 피해가 큰 칸을 켜지 않는 규칙의 예외 — 처치 세기).
func test_burst_kills_feed_spree() -> void:
	var w := _world()
	_lv(w, 30, "str=29:aaaa")
	_step(w, 0.05)
	var at := w.player.pos + Vector2(8, 0)
	var v := _dummy(w, at, 500.0)
	for i in 12:
		_dummy(w, at + Vector2.from_angle(i * 0.5) * 1.5, 50.0)
	_step(w, 0.05)
	_kill(w, v)
	_step(w, 0.3)
	check(w.player.spree_t > 0.0, "손으로 하나 + 터짐으로 열둘 = 1초에 열셋 → 휩쓰는 기세가 켜짐")
	World.release_made()


# ------------------------------------------------------------------ 지능 가 다섯(g1.3.366)

## 더 튀는 자동 룬(지능 4 가): 자동 룬 피해 +20%, 맞은 적 둘레 6m의 가까운 둘에게 1.5배 — 같은 자동 룬은 auto_gap초에 한 번.
func test_auto_jump() -> void:
	var dealt := []
	for tree: String in ["", "int=4:a"]:
		var w := _world()
		_lv(w, 10, tree)
		_step(w, 0.05)
		var at := w.player.pos + Vector2(4, 0)
		var e := _dummy(w, at)
		var a := _dummy(w, at + Vector2(2, 0))
		var b := _dummy(w, at + Vector2(0, 3))
		var far := _dummy(w, at + Vector2(0, -8))
		_step(w, 0.05)   # 칸 나눔(hash)은 한 번 돌아야 새 적을 앎
		w._auto_hit(e, 1.0, 0.0, Vector2.RIGHT, &"wave")
		var evs: Array[Dictionary] = w.events.drain()
		dealt.append(e.hp_max - e.hp)
		var jumps := evs.filter(func(ev: Dictionary) -> bool: return ev.get("kind") == &"hit" and str(ev.get("tree", "")) == "jump")
		if tree == "":
			eq(jumps.size(), 0, "칸 없으면 안 튐")
		else:
			eq(jumps.size(), 2, "둘에게 튐")
			check(a.hp < a.hp_max and b.hp < b.hp_max and far.hp == far.hp_max, "6m 안 가까운 둘만(8m는 안 맞음)")
			near(a.hp_max - a.hp, (e.hp_max - e.hp) * float(_nd(w, "int.auto_jump")["share"]), 0.5, "튀는 몫")
			w._auto_hit(e, 1.0, 0.0, Vector2.RIGHT, &"wave")
			var again := w.events.drain().filter(func(ev: Dictionary) -> bool: return str(ev.get("tree", "")) == "jump")
			eq(again.size(), 0, "같은 자동 룬은 0.5초 안에 다시 안 튐")
			w._auto_hit(e, 1.0, 0.0, Vector2.RIGHT, &"blades")
			var other := w.events.drain().filter(func(ev: Dictionary) -> bool: return str(ev.get("tree", "")) == "jump")
			eq(other.size(), 2, "다른 자동 룬은 따로")
		World.release_made()
	near(float(dealt[1]) / float(dealt[0]), 1.2 * (1.0 + 4 * 0.0), 0.01, "자동 룬 피해 +20%(지능 길 점은 피해 아님)")


## 물드는 자동 룬(지능 18 가): 기술을 쓴 뒤 5초 동안 자동 룬이 그 기술 색(속성 돌)으로 2.6m 터지고 상태 한 겹.
func test_auto_color() -> void:
	var w := _world()
	_lv(w, 20, "int=18:aaa")
	_step(w, 0.05)
	var at := w.player.pos + Vector2(4, 0)
	var e := _dummy(w, at)
	var nb := _dummy(w, at + Vector2(1.5, 0))
	_step(w, 0.05)
	w._auto_hit(e, 1.0, 0.0, Vector2.RIGHT, &"wave")
	eq(_of(w.events.drain(), &"tree_color").size(), 0, "기술을 안 썼으면 안 물듦")
	w.player.skills[&"skill_q"]["elems"] = {"frost": 0.2}
	w.tree.skill_t = w.time
	w.tree.skill_key = &"skill_q"
	w.tree._color_at.clear()
	var hp0 := nb.hp
	w._auto_hit(e, 1.0, 0.0, Vector2.RIGHT, &"blades")
	var tc := _of(w.events.drain(), &"tree_color")
	eq(tc.size(), 1, "물들어 터짐")
	eq(str(tc[0]["elem"]) if not tc.is_empty() else "", "frost", "방금 쓴 기술의 색(서리)")
	check(nb.hp < hp0 and nb.slow_t > 0.0, "2.6m 안 옆 적이 맞고 느려짐")
	w.player.skills[&"skill_q"]["elems"] = {}
	w.player.growth.vessel = ["berserker.afterimage", "", "", "", ""]
	w.reso_dirty()
	eq(w.tree.skill_elem(), "blade", "돌 없는 기술 = 자동 룬 공명 색(칼날 잔향)")
	_step(w, 5.2)
	w.events.drain()
	w._auto_hit(e, 1.0, 0.0, Vector2.RIGHT, &"blades")
	eq(_of(w.events.drain(), &"tree_color").size(), 0, "5초 지나면 안 물듦")
	World.release_made()


## 빠른 맺음(지능 28 가): 맺음 기술 대기 −20%(다른 대기 줄임과 더해 40%까지).
func test_ult_cd() -> void:
	var cds := []
	for tree: String in ["", "int=28:aaaa"]:
		var w := _world()
		_lv(w, 30, tree)
		w.player.rune = w.player.rune_max
		var c := PlayerCmd.new()
		c.cursor = w.player.pos + Vector2(3, 0)
		c.presses[&"ult"] = true
		w.step(c)
		cds.append(float(w.player.skill_cd.get(&"ult", 0.0)))
		World.release_made()
	check(float(cds[0]) > 1.0, "맺음 기술을 씀(대기 %.1f초)" % float(cds[0]))
	near(float(cds[1]) / float(cds[0]), 0.8, 0.01, "대기 20% 짧음")


## 세 번째는 두 번(지능 40 가): 맺음을 뺀 기술 셋째마다 판정이 0.25초 뒤 0.6배로 한 번 더(룬빛·대기 없음).
func test_third_twice() -> void:
	var w := _world()
	_lv(w, 45, "int=40:aaaaa")
	_step(w, 0.05)
	var e := _dummy(w, w.player.pos + Vector2(2, 0))
	var twins := 0
	var echo_hits := 0
	for n in 4:
		var key: StringName = &"ult" if n == 1 else &"skill_w"
		w.player.skill_cd[key] = 0.0
		w.player.rune = w.player.rune_max
		var c := PlayerCmd.new()
		c.cursor = e.pos
		c.presses[key] = true
		w.step(c)
		var evs: Array[Dictionary] = w.events.drain()
		evs.append_array(_step(w, 2.5))
		var tw := _of(evs, &"tree_twin")
		twins += tw.size()
		if n == 3:
			eq(tw.size(), 1, "셋째(맺음 빼고 W·W·W의 셋째)에 두 번")
			echo_hits = _of(evs, &"delayed_strike").filter(func(ev: Dictionary) -> bool: return str(ev.get("sub", "")) == "twin" and int(ev["hits"]) > 0).size()
	eq(twins, 1, "네 번 써서(맺음 하나 포함) 한 번만")
	check(echo_hits >= 1, "둘째 판정이 적을 맞힘")
	World.release_made()


# ------------------------------------------------------------------ 민첩 가 다섯(g1.3.371)

func _dash_once(w: World) -> bool:
	var n0 := w.player.dash_n
	var c := PlayerCmd.new()
	c.cursor = w.player.pos + Vector2(-6, 0)
	c.presses[&"dash"] = true
	w.step(c)
	var ok := w.player.dash_n > n0
	_step(w, 0.5)   # 대시가 끝나기까지
	return ok


## 튄 치명타가 쓰러뜨리면 거기서 또 둘에게(28 가 again). 안 쓰러뜨리면 이어지지 않고, 한 번에 relay_cap번까지.
func test_arc_relay() -> void:
	for weak: bool in [true, false]:
		var w := _world()
		_lv(w, 30, "agi=28:aaaa")
		_step(w, 0.05)
		var at := w.player.pos + Vector2(3, 0)
		var e := _dummy(w, at)
		var line: Array[Enemy] = []
		for k in 30:   # 5m 안에는 앞의 몇 마리뿐인 긴 줄
			line.append(_dummy(w, at + Vector2(1.2 * (k + 1), 0)))
		_step(w, 0.05)
		if weak:
			for o: Enemy in line:
				o.hp = 0.01
		w.player.crit = 1.0
		w.hit_enemy(e, 1.0, 0.0, Vector2.RIGHT, "skill", &"skill_q")
		var evs: Array[Dictionary] = w.events.drain()
		var n := _tree_hits(evs, "arc").size()
		if weak:
			check(n > 4, "쓰러뜨리면 이어짐(%d)" % n)
			check(n <= 4 + 4 * int(w.tree.cfg["relay_cap"]), "끝이 있음(%d)" % n)
			check(line[4].hp <= 0.0, "5m 밖까지 이어짐")
		else:
			eq(n, int(_nd(w, "agi.arc2")["n"]), "안 쓰러지면 처음 튄 수에서 멈춤")


## 튀는 치명타(민첩 4 가): 치명 +10%p, 치명타가 4m 안 가까운 둘에게(튄 피해는 치명 없고 다시 안 튐). 28 가 = 5m 셋에게 더 세게.
func test_arc_crit() -> void:
	for tree: String in ["agi=4:a", "agi=28:aaaa", "agi=28:baba"]:
		var w := _world()
		_lv(w, 30, tree)
		var crit0 := w.player.crit
		_step(w, 0.05)
		var at := w.player.pos + Vector2(3, 0)
		var e := _dummy(w, at)
		var ns: Array[Enemy] = []
		for k in 5:
			ns.append(_dummy(w, at + Vector2.from_angle(TAU * k / 5.0) * (1.5 + 0.3 * k)))
		var far := _dummy(w, at + Vector2(0, 7))
		_step(w, 0.05)
		w.player.crit = 1.0
		w.hit_enemy(e, 1.0, 0.0, Vector2.RIGHT, "skill", &"skill_q")
		var evs: Array[Dictionary] = w.events.drain()
		var arcs := evs.filter(func(ev: Dictionary) -> bool: return ev.get("kind") == &"hit" and str(ev.get("tree", "")) == "arc")
		var nd := _nd(w, "agi.arc1" if tree == "agi=4:a" else "agi.arc2")
		var want := int(nd["n"])
		eq(arcs.size(), want, "%s: %d에게 튐(튄 피해는 다시 안 튐)" % [tree, want])
		check(far.hp == far.hp_max, "%s: 7m는 안 맞음" % tree)
		check(ns[4].hp == ns[4].hp_max or tree != "agi=4:a", "4점: 가까운 둘만")
		var main_dmg := e.hp_max - e.hp
		if not arcs.is_empty():
			var sh := float(nd["share"])
			near(float(arcs[0]["dmg"]), main_dmg * sh, main_dmg * 0.01, "%s: 치명타 피해의 %d%%" % [tree, roundi(sh * 100.0)])
			check(not bool(arcs[0]["crit"]), "%s: 튄 피해는 치명 없음" % tree)
		var w0 := _world()
		_lv(w0, 30, "")
		var c_none := w0.player.crit
		if tree == "agi=4:a":
			near(crit0 - c_none, 0.1 + 4 * 0.003, 0.0001, "치명 +10%p(+ 민첩 4점 몫)")
		elif tree == "agi=28:baba":
			near(crit0 - c_none, 28 * 0.003, 0.0001, "4점에서 「가벼운 발」을 골랐으면 치명 +10%p는 없음(튐만 28점에서 셋)")
		World.release_made()


## 이어 달리기(민첩 9 가): 처치마다 회피 대기 −0.3초, 한 번 차는 대기에서 1.5초까지 — 터짐 처치도 셈.
func test_kill_dodge() -> void:
	var w := _world()
	_lv(w, 12, "agi=9:aa")
	_step(w, 0.05)
	check(_dash_once(w), "회피")
	var cd0 := w.player.dash_cd_t
	var e := _dummy(w, w.player.pos + Vector2(3, 0), 10.0)
	_kill(w, e)
	near(cd0 - w.player.dash_cd_t, 0.3, 0.02, "처치 하나 = 0.3초")
	w.tree.node_src = "burst"
	var b := _dummy(w, w.player.pos + Vector2(4, 0), 10.0)
	_kill(w, b)
	w.tree.node_src = ""
	near(cd0 - w.player.dash_cd_t, 0.6, 0.02, "터짐으로 쓰러진 것도 셈")
	for i in 10:
		_kill(w, _dummy(w, w.player.pos + Vector2(3, float(i) * 0.3), 10.0))
	near(cd0 - w.player.dash_cd_t, 1.5, 0.05, "한 번 차는 대기에서 1.5초까지")
	World.release_made()


## 두 번째 회피(민첩 18 가): 회피를 둘까지 모아 둠, 대기는 하나씩 참.
func test_dodge2() -> void:
	var w := _world()
	_lv(w, 20, "agi=18:aaa")
	_step(w, 2.0)
	var cd := w.player.dash_cd_full()
	eq(w.player.dash_stock(), 2, "처음엔 둘")
	check(_dash_once(w), "첫 회피")
	check(_dash_once(w), "곧바로 둘째 회피")
	check(not _dash_once(w), "셋째는 못 함")
	_step(w, cd - 0.9)
	eq(w.player.dash_stock(), 1, "한 번 대기 뒤 하나")
	_step(w, cd)
	eq(w.player.dash_stock(), 2, "두 번 대기 뒤 둘(하나씩 참)")
	var w2 := _world()
	_lv(w2, 20, "")
	_step(w2, 0.05)
	check(_dash_once(w2), "칸 없음: 회피")
	check(not _dash_once(w2), "칸 없음: 곧바로 둘째는 못 함")
	World.release_made()


## 멈추지 않는 칼(민첩 40 가): 기술 치명타로 쓰러뜨리면 그 기술 대기가 풀리고 3초 안 한 번은 룬빛 없이 — 맺음 빼고, 거저 쓴 기술은 안 켬, 6초에 한 번.
func test_free_recast() -> void:
	var w := _world()
	_lv(w, 45, "agi=40:aaaaa")
	_step(w, 0.05)
	var e := _dummy(w, w.player.pos + Vector2(2, 0), 5.0)
	_step(w, 0.05)
	w.player.crit = 1.0
	w.player.rune = w.player.rune_max
	var c := PlayerCmd.new()
	c.cursor = e.pos
	c.presses[&"skill_w"] = true
	w.step(c)
	var evs := _step(w, 1.2)
	eq(_of(evs, &"tree_free").size(), 1, "치명타 처치 → 켜짐")
	near(float(w.player.skill_cd[&"skill_w"]), 0.0, 0.001, "대기 풀림")
	check(w.player.free_t.has(&"skill_w"), "룬빛 없이 한 번")
	w.player.rune = 0.0
	var e2 := _dummy(w, w.player.pos + Vector2(2, 0), 5.0)
	_step(w, 0.05)
	var c2 := PlayerCmd.new()
	c2.cursor = e2.pos
	c2.presses[&"skill_w"] = true
	w.step(c2)
	check(w.player.act == Player.Act.SKILL and w.player.cast_free, "룬빛 0에서도 씀(거저)")
	var evs2 := _step(w, 1.2)
	check(e2.hp <= 0.0 or e2.state == Enemy.State.DEAD, "거저 쓴 기술도 맞힘")
	eq(_of(evs2, &"tree_free").size(), 0, "거저 쓴 기술은 다시 안 켬")
	World.release_made()


# ------------------------------------------------------------------ 체력 길 열(g1.3.373)

## 싸워서 낫기(4 가): 열 마리마다 생명 5% — 터짐 처치도 셈.
func test_vit_feast() -> void:
	var w := _world()
	_lv(w, 10, "vit=4:a")
	_step(w, 0.05)
	var p := w.player
	p.hp = p.hp_max * 0.5
	var hp0 := p.hp
	for i in 9:
		_kill(w, _dummy(w, p.pos + Vector2(3, float(i) * 0.3), 10.0))
	near(p.hp, hp0, 0.001, "아홉은 아직")
	w.tree.node_src = "burst"
	_kill(w, _dummy(w, p.pos + Vector2(4, 0), 10.0))
	w.tree.node_src = ""
	near(p.hp - hp0, p.hp_max * 0.05, 0.01, "열째(터짐 처치) = 5%")
	World.release_made()


## 밝은 숨등(4 나): 붓는 회복 +20%.
func test_vit_lamp_heal() -> void:
	var heal := []
	for tree: String in ["", "vit=4:b"]:
		var w := _world()
		_lv(w, 10, tree)
		var p := w.player
		p.hp = p.hp_max * 0.2
		var hp0 := p.hp
		p.pour()
		heal.append((p.hp - hp0 + p._heal_left) / p.hp_max)
		World.release_made()
	near(float(heal[1]) / float(heal[0]), 1.2, 0.001, "+20%")


## 받는 피해 줄임: 둘러싸여도(9 나, 적 하나 3% 끝 24%, 보스는 다섯으로) · 물러서지 않기(18 가, 절반 아래 25%) · 버티는 자세(28 나, 기술 중 10%) · 함께 60%까지.
func test_vit_guard() -> void:
	var w := _world()
	_lv(w, 30, "vit=28:bbab")
	_step(w, 0.05)
	var p := w.player
	for i in 10:
		_dummy(w, p.pos + Vector2.from_angle(TAU * i / 10.0) * 2.5)
	_step(w, 0.3)
	eq(p.tree_near, 10, "4m 안 열")
	p.hp = p.hp_max
	near(p.tree_guard(), 0.24, 0.001, "둘러싸여도 끝 24%")
	p.hp = p.hp_max * 0.4
	near(p.tree_guard(), 0.49, 0.001, "절반 아래면 +25%")
	p.act = Player.Act.SKILL
	near(p.tree_guard(), 0.59, 0.001, "기술 중이면 +10%")
	p.act = Player.Act.FREE
	for en: Enemy in w.enemies.duplicate():
		en.pos = p.pos + Vector2(20, 0)
	var boss := _dummy(w, p.pos + Vector2(2.5, 0))
	boss.rank = "boss"
	p.hp = p.hp_max
	_step(w, 0.3)
	near(p.tree_guard(), 0.15, 0.001, "보스 하나 = 다섯 몫")
	p.growth._gear_sum["guard"] = 0.4
	p.hp = p.hp_max * 0.4
	var hp0 := p.hp
	p.iframe_t = 0.0
	p._still_t = 99.0
	p.take_hit(100.0)
	near(hp0 - p.hp, 100.0 * 0.4, 0.5, "장비 40% + 나무 31% → 함께 60%까지")
	World.release_made()


## 되미는 힘(9 가): 맞으면 4m 안 적을 밀침(6초에 한 번).
func test_vit_push_back() -> void:
	var w := _world()
	_lv(w, 12, "vit=9:aa")
	_step(w, 0.05)
	var p := w.player
	var e := _dummy(w, p.pos + Vector2(2, 0))
	_step(w, 0.05)
	p.iframe_t = 0.0
	p.take_hit(1.0)
	var evs := _step(w, 0.4)
	eq(_of(evs, &"tree_push").size(), 1, "밀침")
	check(e.pos.x - p.pos.x > 2.5, "적이 밀려남(%.2fm)" % (e.pos.x - p.pos.x))
	p.iframe_t = 0.0
	p.take_hit(1.0)
	eq(_of(_step(w, 0.2), &"tree_push").size(), 0, "6초 안엔 다시 안 함")
	World.release_made()


## 타오르는 숨등(18 나): 부으면 내 둘레 5m가 3초 탐(1초에 0.6배).
func test_vit_lamp_fire() -> void:
	var w := _world()
	_lv(w, 20, "vit=18:bbb")
	_step(w, 0.05)
	var p := w.player
	var e := _dummy(w, p.pos + Vector2(3, 0))
	var far := _dummy(w, p.pos + Vector2(8, 0))
	_step(w, 0.05)
	p.hp = p.hp_max * 0.3
	var c := PlayerCmd.new()
	c.cursor = p.pos + Vector2(1, 0)
	c.presses[&"flask"] = true
	w.step(c)
	var evs: Array[Dictionary] = w.events.drain()
	evs.append_array(_step(w, 3.5))
	eq(_of(evs, &"tree_fire").size(), 1, "탐")
	var hits := evs.filter(func(ev: Dictionary) -> bool: return ev.get("kind") == &"hit" and str(ev.get("tree", "")) == "fire" and int(ev["id"]) == e.id)
	eq(hits.size(), 6, "0.5초마다 3초 = 여섯 번")
	check(far.hp == far.hp_max, "5m 밖은 안 탐")
	World.release_made()


## 몸이 곧 힘(28 가): 늘어난 최대 생명 1배마다 +6%, 끝 18%. 가득한 숨등(40 나): 숨등 90% 넘게 차면 +20%, 부으면 꺼짐.
func test_vit_life_and_lamp_power() -> void:
	var w := _world()
	_lv(w, 30, "vit=28:aaaa")
	var p := w.player
	var extra := p.hp_max / (p._hp_base * p.growth.life_k()) - 1.0
	near(p.life_power_k(), minf(0.06 * extra, 0.18), 0.0001, "나무 생명 몫(+%.0f%%) × 6%%" % (extra * 100.0))
	p.growth._gear_sum["hp_pct"] = 5.0
	p.refresh_stats()
	near(p.life_power_k(), 0.18, 0.0001, "끝 18%")
	World.release_made()
	var w2 := _world()
	_lv(w2, 45, "vit=40:bbbbb")
	var e := _dummy(w2, w2.player.pos + Vector2(3, 0))
	w2.player.light = w2.player.light_cap
	var k_full := w2.tree.dmg_k(e)
	w2.player.light = w2.player.light_cap * 0.5
	near(k_full - w2.tree.dmg_k(e), 0.2, 0.0001, "가득하면 +20%, 아니면 없음")
	World.release_made()


## 꺼지지 않는 숨(40 가): 쓰러질 공격을 한 번 버팀(생명 20%, 1초 무적), 120초에 한 번.
func test_vit_cheat_death() -> void:
	var w := _world()
	_lv(w, 45, "vit=40:aaaaa")
	_step(w, 0.05)
	var p := w.player
	p.iframe_t = 0.0
	p._still_t = 99.0
	p.take_hit(p.hp_max * 10.0)
	check(p.act != Player.Act.DOWN, "안 쓰러짐")
	near(p.hp, p.hp_max * 0.2, 0.5, "생명 20%")
	check(p.iframe_t > 0.9, "1초 무적")
	eq(_of(_step(w, 0.1), &"tree_cheat").size(), 1, "사건")
	_step(w, 1.2)
	p.take_hit(p.hp_max * 10.0)
	check(p.act == Player.Act.DOWN, "120초 안 둘째는 쓰러짐")
	World.release_made()


# ------------------------------------------------------------------ 힘 길 「나」 다섯(g1.3.374)

func _last_swing(w: World, dir := Vector2.RIGHT) -> Array[Dictionary]:
	var p := w.player
	p.strike = p.combo_hits.size() - 1
	p.swing_dir = dir
	w._resolve_player_strike()
	return w.events.drain()


## 밀려가는 물결(휩쓸기 첫 단): 스킬을 쓰면 물결 하나가 앞으로 나아가 닿은 적마다 한 번. 폭 밖·길이 밖은 안 맞고, 네임드는 heavy만큼만 맞고 안 밀림.
func test_wave() -> void:
	var w := _world()
	_lv(w, 10, "str=4:b")
	_step(w, 0.05)
	var p := w.player
	var nd := p.growth.tree_node("str.wide_last")
	var small := _dummy(w, p.pos + Vector2(4, 0))
	var big := _dummy(w, p.pos + Vector2(5, 1.5))
	big.rank = "named"
	var out := _dummy(w, p.pos + Vector2(4, 6))
	var far := _dummy(w, p.pos + Vector2(float(nd["length"]) + 3.0, 0))
	_step(w, 0.05)
	w.events.drain()
	var x0 := small.pos.x
	w.tree.wave(Vector2.RIGHT)
	var evs := w.events.drain()
	evs.append_array(_step(w, 0.35))
	check(small.pos.x > x0 + 0.5, "보통 적은 밀림(%.2fm)" % (small.pos.x - x0))
	evs.append_array(_step(w, 0.65))
	eq(_of(evs, &"tree_wave").size(), 1, "한 갈래")
	var hits := _of(evs, &"hit").filter(func(e: Dictionary) -> bool: return str(e.get("tree", "")) == "wave")
	eq(hits.size(), 2, "길 위의 둘이 한 번씩")
	eq([out.hp, far.hp], [out.hp_max, far.hp_max], "폭 밖·길이 밖은 안 맞음")
	near((big.hp_max - big.hp) / (small.hp_max - small.hp), float(nd["heavy"]), 0.02, "네임드는 heavy만큼")
	World.release_made()


## 세 갈래 물결(셋째 단): 셋으로 벌어지고, 겹친 자리의 적도 한 번만 맞음.
func test_wave_three() -> void:
	var w := _world()
	_lv(w, 12, "int=9:aa")
	_step(w, 0.05)
	var p := w.player
	var close := _dummy(w, p.pos + Vector2(2, 0))
	var side := _dummy(w, p.pos + Vector2.from_angle(deg_to_rad(36)) * 9.0)
	_step(w, 0.05)
	w.events.drain()
	w.tree.wave(Vector2.RIGHT)
	var evs := w.events.drain()
	evs.append_array(_step(w, 1.0))
	eq(_of(evs, &"tree_wave").size(), 3, "세 갈래")
	var ids := _of(evs, &"hit").filter(func(e: Dictionary) -> bool: return str(e.get("tree", "")) == "wave").map(func(e: Dictionary) -> int: return int(e["id"]))
	eq(ids.count(close.id), 1, "겹쳐도 한 번")
	eq(ids.count(side.id), 1, "옆 갈래에도 맞음")
	World.release_made()


## 빈틈 노리기(9 나): 무력화된 적 +25% · 큰 적 사냥(18 나): 정예·네임드·보스 +12%.
func test_broken_and_big_game() -> void:
	var w := _world()
	_lv(w, 20, "str=18:bbb")
	var e := _dummy(w, w.player.pos + Vector2(3, 0))
	var k0 := w.tree.dmg_k(e)
	e.state = Enemy.State.GROGGY
	near(w.tree.dmg_k(e) - k0, 0.25, 0.0001, "무력화 +25%")
	e.state = Enemy.State.IDLE
	e.rank = "elite"
	near(w.tree.dmg_k(e) - k0, 0.2, 0.0001, "정예 +20%")
	World.release_made()


## 땅울림(28 나): 룬빛 24 넘는 기술이 끝나면 0.1초 뒤 그 자리 3.5m가 한 적 합의 35%로 한 번 더(파수꾼 = 내 자리).
func test_aftershock() -> void:
	var w := _world()
	_lv(w, 30, "str=28:bbbb")
	_step(w, 0.05)
	var p := w.player
	var e := _dummy(w, p.pos + Vector2(1.5, 0))
	_step(w, 0.05)
	p.rune = p.rune_max
	var c := PlayerCmd.new()
	c.cursor = e.pos
	c.presses[&"skill_q"] = true
	w.step(c)
	var evs: Array[Dictionary] = w.events.drain()
	evs.append_array(_step(w, 3.0))
	var sk := 0.0
	var shock := 0.0
	var rang := false
	for ev: Dictionary in evs:   # 울리기 앞의 기술 피해만(잿불 회오리가 남긴 불길은 기술이 끝난 뒤에도 탐)
		if ev.get("kind") == &"tree_shock":
			rang = true
		if ev.get("kind") == &"hit" and int(ev["id"]) == e.id:
			if str(ev.get("tree", "")) == "shock":
				shock += float(ev["dmg"])
			elif str(ev.get("src", "")) == "skill" and not rang:
				sk += float(ev["dmg"])
	eq(_of(evs, &"tree_shock").size(), 1, "한 번 울림")
	check(sk > 0.0, "기술이 맞힘")
	near(shock, sk * 0.35, sk * 0.07, "그 기술 한 적 합의 35%")
	World.release_made()


## 되치는 마무리(40 나): 평타 마지막 타에 10초 안 마지막 기술(맺음 빼고)이 절반 세기로 다시 — 3초에 한 번.
func test_echo_last() -> void:
	var w := _world()
	_lv(w, 45, "str=40:bbbbb")
	_step(w, 0.05)
	var p := w.player
	var e := _dummy(w, p.pos + Vector2(2, 0))
	_step(w, 0.05)
	p.rune = p.rune_max
	var c := PlayerCmd.new()
	c.cursor = e.pos
	c.presses[&"skill_w"] = true
	w.step(c)
	var evs: Array[Dictionary] = w.events.drain()
	evs.append_array(_step(w, 1.5))
	var first := 0.0
	for ev: Dictionary in evs:
		if ev.get("kind") == &"hit" and int(ev["id"]) == e.id and str(ev.get("src", "")) == "skill":
			first += float(ev["dmg"])
	var rune0 := p.rune
	var cd0 := float(p.skill_cd[&"skill_w"])
	var ev2 := _last_swing(w)
	eq(_of(ev2, &"tree_echo").size(), 1, "다시 나감")
	ev2.append_array(_step(w, 1.5))
	check(p.rune >= rune0, "룬빛 안 씀")
	check(float(p.skill_cd[&"skill_w"]) <= cd0, "대기 안 돎")
	var echo := 0.0
	for ev: Dictionary in ev2:
		if ev.get("kind") == &"hit" and int(ev["id"]) == e.id and str(ev.get("src", "")) == "skill":
			echo += float(ev["dmg"])
	near(echo, first * 0.5, first * 0.05, "절반 세기")
	eq(_of(_last_swing(w), &"tree_echo").size(), 0, "3초 안엔 다시 안 함")
	World.release_made()


# ------------------------------------------------------------------ 민첩 길 「나」 다섯(g1.3.375)

func _dash_left(w: World) -> Array[Dictionary]:
	var c := PlayerCmd.new()
	c.cursor = w.player.pos + Vector2(-6, 0)
	c.presses[&"dash"] = true
	w.step(c)
	var evs: Array[Dictionary] = w.events.drain()
	evs.append_array(_step(w, 0.6))
	return evs


func _tree_hits(evs: Array[Dictionary], how: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ev: Dictionary in evs:
		if ev.get("kind") == &"hit" and str(ev.get("tree", "")) == how:
			out.append(ev)
	return out


## 가벼운 발(4 나): 회피 뒤 2초 +30% — 이동 빠르기 끝 +40%에 함께.
func test_after_dodge() -> void:
	var w := _world()
	_lv(w, 10, "agi=4:b")
	_step(w, 0.05)
	var p := w.player
	near(p.move_extra(), 0.0, 0.0001, "회피 전")
	_dash_left(w)
	near(p.move_extra(), 0.3, 0.0001, "회피 뒤 +30%")
	p.haste_k = 0.3
	near(p.move_extra(), 0.4, 0.0001, "바람길과 더해 끝 40%")
	p.haste_k = 0.0
	_step(w, 2.0)
	near(p.move_extra(), 0.0, 0.0001, "2초 뒤 끝")
	World.release_made()


## 스치는 칼바람(9 나): 회피로 지나간 폭 3m 안 적마다 평타 한 대 × 1.5(한 번만), 길 밖은 안 맞음.
func test_dodge_cut() -> void:
	var w := _world()
	_lv(w, 10, "agi=9:bb")
	_step(w, 0.05)
	var p := w.player
	var on := _dummy(w, p.pos + Vector2(-2.0, 1.2))
	var off := _dummy(w, p.pos + Vector2(-2.0, 3.2))
	_step(w, 0.05)
	var evs := _dash_left(w)
	var hs := _tree_hits(evs, "dodge_cut")
	eq(hs.size(), 1, "길 위 적 하나만, 한 번")
	eq(int(hs[0]["id"]) if hs.size() > 0 else -1, on.id, "길 위 적")
	var avg := 0.0
	for h: Dictionary in p.combo_hits:
		avg += float(h["mul"])
	avg /= float(p.combo_hits.size())
	if hs.size() > 0:
		near(float(hs[0]["dmg"]), w.combo_amt(on, avg) * 1.5, w.combo_amt(on, avg) * 0.02, "평타 한 대 × 1.5")
	check(off.hp == off.hp_max, "길 밖 적은 안 맞음")
	eq(_of(evs, &"tree_dodge_cut").size(), 1, "사건 하나")
	World.release_made()


## 날 선 손(18 나): 치명타마다 맺음 뺀 기술 대기 −0.2초, 1초에 0.6초까지.
func test_crit_cd() -> void:
	var w := _world()
	_lv(w, 20, "agi=18:bbb")
	var e := _dummy(w, w.player.pos + Vector2(2, 0))
	_step(w, 0.05)
	var p := w.player
	p.skill_cd[&"skill_q"] = 5.0
	p.skill_cd[&"ult"] = 5.0
	for i in 4:
		w.tree.on_crit(e, 100.0, "combo", &"", false)
	near(float(p.skill_cd[&"skill_q"]), 4.4, 0.0001, "넷 쳐도 1초에 0.6초까지")
	near(float(p.skill_cd[&"ult"]), 5.0, 0.0001, "맺음은 안 줄어듦")
	_step(w, 1.05)
	var q0 := float(p.skill_cd[&"skill_q"])
	w.tree.on_crit(e, 100.0, "combo", &"", false)
	near(float(p.skill_cd[&"skill_q"]), q0 - 0.2, 0.0001, "1초 지나면 다시")
	World.release_made()


## 급소 거리(28 나): 직업 제 거리(파수꾼 4m 안 · 길잡이 8m 넘게 · 점등사 6m 넘게)의 치명타 +15%.
func test_far_crit() -> void:
	for cid: String in ["berserker", "hunter", "mage"]:
		var w := _world(cid)
		_lv(w, 30, "agi=28:bbbb")
		var p := w.player
		var a := _dummy(w, p.pos + Vector2(2.0 + 0.5, 0))
		var b := _dummy(w, p.pos + Vector2(10.0 + 0.5, 0))
		var near_k := p.crit_k(a) - p.crit_mul
		var far_k := p.crit_k(b) - p.crit_mul
		if cid == "berserker":
			eq([snappedf(near_k, 0.01), snappedf(far_k, 0.01)], [0.25, 0.0], "파수꾼: 가까운 적만")
		else:
			eq([snappedf(near_k, 0.01), snappedf(far_k, 0.01)], [0.0, 0.25], cid + ": 먼 적만")
		World.release_made()


## 지나간 자리의 폭풍(40 나): 폭 5m 안 지나간 적마다 평타 한 바퀴(타마다), 1.5초에 한 번.
func test_dodge_storm() -> void:
	var w := _world()
	_lv(w, 45, "agi=40:bbbbb")
	_step(w, 0.05)
	var p := w.player
	var e1 := _dummy(w, p.pos + Vector2(-1.5, 1.5))
	var e2 := _dummy(w, p.pos + Vector2(-2.5, -1.4))
	_step(w, 0.05)
	var evs := _dash_left(w)
	var hs := _tree_hits(evs, "dodge_storm")
	eq(hs.size(), 2 * p.combo_hits.size(), "적마다 평타 한 바퀴")
	var tot := 0.0
	for h: Dictionary in p.combo_hits:
		tot += float(h["mul"])
	var got := 0.0
	for ev: Dictionary in hs:
		if int(ev["id"]) == e1.id:
			got += float(ev["dmg"])
	near(got, w.combo_amt(e1, tot), w.combo_amt(e1, tot) * 0.03, "세 타 배 합 × 1.0")
	check(e2.hp < e2.hp_max, "둘째 적도")
	_step(w, 0.6)
	p.dash_cd_t = 0.0
	p.dash_spare = 0
	e1.pos = p.pos + Vector2(-1.5, 0.9)
	_step(w, 0.05)
	var ev2 := _dash_left(w)
	eq(_tree_hits(ev2, "dodge_storm").size(), 0, "1.5초 안엔 다시 안 함")
	eq(_tree_hits(ev2, "dodge_cut").size(), 1, "(그 길 위에 적이 있었음 — 칼바람은 맞음)")
	World.release_made()


# ------------------------------------------------------------------ 지능 길 「나」 다섯(g1.3.376)

func _cast(w: World, key: StringName, at: Vector2) -> Array[Dictionary]:
	var c := PlayerCmd.new()
	c.cursor = at
	c.presses[key] = true
	w.step(c)
	var evs: Array[Dictionary] = w.events.drain()
	evs.append_array(_step(w, 2.0))
	return evs


## 채우는 손(4 나): 기술을 쓴 뒤 평타 세 대가 룬빛을 두 배로(다시 써도 세 대로만).
func test_refill() -> void:
	var w := _world()
	_lv(w, 10, "int=4:b")
	_step(w, 0.05)
	var p := w.player
	var e := _dummy(w, p.pos + Vector2(1.5, 0))
	_step(w, 0.05)
	p.rune = p.rune_max
	_cast(w, &"skill_q", e.pos)
	_cast(w, &"skill_w", e.pos)
	eq(p.refill_n, 3, "두 번 써도 세 대")
	var got := []
	for i in 4:
		p.rune = 0.0
		p.strike = 0
		p.swing_dir = Vector2.RIGHT
		w._resolve_player_strike()
		w.events.drain()
		got.append(snappedf(p.rune, 0.01))
	var b: float = got[3]
	check(b > 0.0, "평타가 룬빛을 채움")
	eq(got, [b * 2.0, b * 2.0, b * 2.0, b], "세 대만 두 배")
	World.release_made()


## 넘치는 룬빛(9 나): 누를 때 룬빛 90% 넘으면 그 기술 피해 +20%.
func test_full_light() -> void:
	var w := _world()
	_lv(w, 10, "int=9:bb")
	_step(w, 0.05)
	var p := w.player
	var e := _dummy(w, p.pos + Vector2(2, 0))
	_step(w, 0.05)
	p.rune = p.rune_max
	_cast(w, &"skill_q", e.pos)
	near(w.tree.dmg_k(e, "skill", &"skill_q") - w.tree.dmg_k(e, "skill", &"skill_w"), 0.2, 0.0001, "가득할 때 누른 기술 +20%")
	p.rune = p.rune_max * 0.5
	_cast(w, &"skill_w", e.pos)
	eq(bool(p.full_cast.get(&"skill_w", true)), false, "반만 찼으면 안 붙음")
	World.release_made()


## 오래 남는 빛(18 나): 기술이 남긴 장판 +2초, 장판 없는 기술은 끝자리 3m가 1초 동안 한 적 합의 35%.
func test_linger() -> void:
	var w := _world()
	_lv(w, 20, "int=18:bbb")
	_step(w, 0.05)
	var z := w.combat.add_zone({"kind": "fire", "r": 2.0, "time": 3.0, "tick": 0.5, "mul": 0.1}, w.player.pos, "skill", &"skill_q")
	near(float(z["time"]), 5.0, 0.0001, "기술 장판 +2초")
	var z2 := w.combat.add_zone({"kind": "fire", "r": 2.0, "time": 3.0, "tick": 0.5, "mul": 0.1}, w.player.pos, "auto", &"x")
	near(float(z2["time"]), 3.0, 0.0001, "기술 아닌 장판은 그대로")
	World.release_made()
	var found := false
	for key: StringName in [&"skill_q", &"skill_w", &"skill_e", &"skill_r"]:
		var w2 := _world()
		_lv(w2, 20, "int=18:bbb")
		_step(w2, 0.05)
		var p := w2.player
		var e := _dummy(w2, p.pos + Vector2(2, 0))
		_step(w2, 0.05)
		p.rune = p.rune_max
		var evs := _cast(w2, key, e.pos)
		if not _of(evs, &"zone_add").is_empty() or _of(evs, &"tree_linger").is_empty():
			check(_of(evs, &"zone_add").is_empty() or _of(evs, &"tree_linger").is_empty(), "장판 남긴 기술은 끝자리 몫 없음")
			World.release_made()
			continue
		found = true
		var sk := 0.0
		var ln := 0.0
		var lt := 0
		var after := false
		for ev: Dictionary in evs:
			if ev.get("kind") == &"tree_linger":
				after = true
			if ev.get("kind") == &"hit" and int(ev["id"]) == e.id:
				if str(ev.get("tree", "")) == "linger":
					ln += float(ev["dmg"])
					lt += 1
				elif str(ev.get("src", "")) == "skill" and not after:
					sk += float(ev["dmg"]) / (p.crit_k(e) if bool(ev.get("crit", false)) else 1.0)
		eq(lt, 4, str(key) + ": 1초에 네 번")
		near(ln, sk * 0.35, sk * 0.04, str(key) + ": 한 적 합의 35%(g1.3.378)")
		World.release_made()
		break
	check(found, "장판 없는 기술을 찾음")


## 생명으로 쓰는 기술(28 나): 모자란 룬빛 1마다 최대 생명 0.5%, 생명 20% 아래로는 못 씀.
func test_blood_cast() -> void:
	var w := _world()
	_lv(w, 30, "int=28:bbbb")
	_step(w, 0.05)
	var p := w.player
	var e := _dummy(w, p.pos + Vector2(2, 0))
	_step(w, 0.05)
	var cost := float(p.skills[&"skill_q"].get("cost", 0.0))
	check(cost > 0.0, "룬빛 드는 기술")
	p.rune = 0.0
	p.hp = p.hp_max
	var c := PlayerCmd.new()
	c.cursor = e.pos
	c.presses[&"skill_q"] = true
	w.step(c)
	near(p.hp_max - p.hp, cost * 0.005 * p.hp_max, p.hp_max * 0.002, "모자란 몫만큼 생명")
	eq(p.w_blood_n, 1, "생명으로 씀")
	_step(w, 2.0)
	p.skill_cd[&"skill_w"] = 0.0
	p.rune = 0.0
	var cw := float(p.skills[&"skill_w"].get("cost", 0.0))
	p.hp = p.hp_max * 0.2 + cw * 0.005 * p.hp_max * 0.5
	var c2 := PlayerCmd.new()
	c2.cursor = e.pos
	c2.presses[&"skill_w"] = true
	w.step(c2)
	eq(p.w_blood_n, 1, "생명 20% 아래로 떨어질 거면 못 씀")
	World.release_made()


## 넘쳐흐르는 룬빛(룬빛 3단): 쓴 룬빛이 40 모이면 스킬이 끝날 때 8m가 터짐 — 배 4(네임드·보스 1.8), 남은 양은 다음으로.
func test_empty_burst() -> void:
	var w := _world()
	_lv(w, 45, "int=40:bbbbb")
	_step(w, 0.05)
	var p := w.player
	var e := _dummy(w, p.pos + Vector2(5, 0))
	_step(w, 0.05)
	p.rune_spent += 30.0
	eq(_of(_step(w, 0.05), &"tree_empty").size(), 0, "30으로는 아직")
	p.rune_spent += 25.0
	var evs := _step(w, 0.05)
	eq(_of(evs, &"tree_empty").size(), 1, "40을 넘으면 터짐")
	near(w.tree.spill, 15.0, 0.001, "남은 15는 다음 폭발로")
	var dmg := 0.0
	for h in _tree_hits(evs, "empty"):
		dmg += float(h["dmg"])
	near(dmg, w.tree_amt(e, 4.0), w.tree_amt(e, 4.0) * 0.02, "5m 적이 400%를 맞음")
	e.rank = "boss"
	p.rune_spent += 25.0
	dmg = 0.0
	for h in _tree_hits(_step(w, 0.05), "empty"):
		dmg += float(h["dmg"])
	near(dmg, w.tree_amt(e, 1.8), w.tree_amt(e, 1.8) * 0.02, "보스는 180%")
	World.release_made()


## 룬빛을 회복만 하고 안 쓰면 안 터지고, 스킬을 쓰는 동안에는 끝날 때까지 기다림.
func test_empty_burst_waits_for_skill() -> void:
	var w := _world()
	_lv(w, 45, "int=40:bbbbb")
	_step(w, 0.05)
	var p := w.player
	p.rune = 5.0
	eq(_of(_step(w, 0.05), &"tree_empty").size(), 0, "쓰지 않고 줄기만 한 룬빛은 안 셈")
	p.rune_spent += 45.0
	p.act = Player.Act.SKILL
	w.tree._tick_empty()
	near(w.tree.spill, 45.0, 0.001, "스킬 중에는 모으기만")
	p.act = Player.Act.FREE
	w.tree._tick_empty()
	near(w.tree.spill, 5.0, 0.001, "스킬이 끝나면 터짐")
	World.release_made()


# ------------------------------------------------------------------ 모양 저장 둘째 벌(g1.3.377)

## 레벨 75부터 무기마다 두 벌 — 맞바꾸면 다른 모양, 점수는 함께, 저장에 남음.
func test_save2() -> void:
	var w := _world()
	_lv(w, 74, "str=40:aaaaa")
	var g := w.player.growth
	check(not g.tree_swap(), "74엔 못 바꿈")
	_lv(w, 75, "str=40:aaaaa")
	g = w.player.growth
	check(g.tree_save2_open(), "75에 열림")
	check(g.tree_swap(), "바꿈")
	w.player.tree_changed()
	eq([g.tree_slot_now(), g.tree_pts("str"), g.tree_left()], [1, 0, 74], "둘째 벌은 비어 있고 점은 다 남음")
	g.tree_set_text("int=40:bbbbb")
	check(g.tree_on("int.empty_burst"), "둘째 벌 찍음")
	check(g.tree_swap(), "다시 바꿈")
	w.player.tree_changed()
	eq([g.tree_slot_now(), g.tree_pts("str"), g.tree_pts("int")], [0, 40, 0], "첫째 벌 그대로")
	check(g.tree_on("str.burst3") and not g.tree_on("int.empty_burst"), "고른 칸도 그대로")
	w.set_weapon("ga")
	g = w.player.growth
	eq(g.tree_slot_now(), 0, "다른 무기는 제 벌")
	w.set_weapon("gs")
	g = w.player.growth
	var d := g.to_dict()
	var g2 := Growth.new(default_data().balance["growth"], "berserker")
	g2.tree_cfg = g.tree_cfg
	g2.art_weapon = g.art_weapon
	g2.default_slots = g.default_slots
	g2.load_dict(d)
	check(g2.tree_swap(), "불러온 뒤 바꿈")
	eq([g2.tree_slot_now(), g2.tree_pts("int")], [1, 40], "둘째 벌 저장 → 불러오기")
	World.release_made()
