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
	eq([float(b1["r"]), float(b1["share"])], [3.0, 1.0], "터지는 적 3m·100%(10:20 고친 값)")
	var b3: Dictionary = nodes["str.burst3"]
	eq([float(b3["r"]), float(b3["share"]), float(b3["chain_k"])], [4.0, 1.2, 0.5], "연쇄 폭발")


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
	near(near.hp_max - near.hp, 400.0, 0.5, "3m 안 = 쓰러진 적 최대 생명의 100%")
	near(boss.hp_max - boss.hp, 200.0, 0.5, "네임드·보스는 절반")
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
	_lv(w, 41, "str=40:aaaaa")
	_step(w, 0.05)
	var at := w.player.pos + Vector2(6, 0)
	var row: Array[Enemy] = []
	var hp := 300.0
	for i in 6:   # 연쇄 몫 = 쓰러진 적 생명 × 1.2 × 0.5 → 다음 적은 그 아래여야 쓰러짐
		row.append(_dummy(w, at + Vector2(3.0 * i, 0), hp))
		if i >= 1:
			hp *= 0.59
	var tough := _dummy(w, at + Vector2(3.0 * 6, 0))
	_step(w, 0.05)
	_kill(w, row[0])
	var evs := _step(w, 1.0)
	for e: Enemy in row:
		check(e.state == Enemy.State.DEAD, "줄지어 선 적이 연쇄로 쓰러짐")
	var bs := _of(evs, &"tree_burst")
	eq(bs.size(), 6, "쓰러진 적마다 하나씩")
	check(not bool(bs[0]["chain"]) and bool(bs[1]["chain"]), "첫 터짐 뒤로는 연쇄")
	near(tough.hp_max - tough.hp, row[5].hp_max * 1.2 * 0.5, 0.5, "연쇄로 터진 것 = 셋째 단 몫 × 0.5")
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
	near(t.hp_max - t.hp, 600.0, 0.5, "네임드가 터지면 보통 적 셋의 생명까지만")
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
	near(w.out_k(es[0], "combo", &""), base + (1.0 - w._diff(es[0])) * 0.15, 1e-4, "여섯 넘게 = +15%를 한데 더함")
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
	for i in 9:
		_kill(w, _dummy(w, at + Vector2(0, 8.0 * i), 10.0))
	eq(w.player.spree_t, 0.0, "아홉은 아직")
	_kill(w, _dummy(w, at + Vector2(30, 0), 10.0))
	near(w.player.spree_t, 3.0, 1e-6, "1초 안에 열 = 3초")
	near(w.player.attack_speed() - a0, 0.2, 1e-6, "공격 +20%")
	_step(w, 3.2)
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
