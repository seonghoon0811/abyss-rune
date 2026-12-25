extends TestCase
## 장비(g1.3.186, 장비 기준서 v1 · src/sim/gear.gd · loot.gd · growth 장비 칸): 만들기(등급·줄 수·단계·이름) ·
## 떨굼(네임드·보스 확정, 빈 것 = 빛 조각) · 줍기(좌클릭 다가가기·G) · 끼우기·빼기·능력치 반영 · 고대 유물 고유 룬 · 저장.


var _data: GameData


func _d() -> GameData:
	if _data == null:
		_data = default_data()
	return _data


func _cfg() -> Dictionary:
	return _d().balance["gear"]


func _classes() -> Dictionary:
	return _d().balance["classes"]


func _world() -> World:
	var w := World.new(_d(), 7, "test_open")
	return w


func test_roll_item_grades_lines_tiers() -> void:
	var rng := Rng.new(11)
	var counts := [0, 0, 0, 0, 0]
	var bad := 0
	for i in 2000:
		var ilvl := 1 + i % 50
		var it := Gear.roll_item(_cfg(), ilvl, "normal", rng, "berserker", _classes(), i)
		var g := int(it["grade"])
		counts[g] += 1
		var n := (it["lines"] as Array).size()
		if (g == 1 and n != 0) or (g == 2 and (n < 1 or n > 2)) or (g == 3 and (n < 3 or n > 4)) or (g == 4 and n != 3):
			bad += 1
		if g == 4 and (not it.has("unique") or ilvl < int(_cfg()["unique_lv"])):
			bad += 1
		for l: Dictionary in it["lines"]:
			var gates: Array = _cfg()["tier_lv"]
			if ilvl < int(gates[int(l["tier"]) - 1]):
				bad += 1   # 아이템 레벨이 못 넘은 단계
		if str(it["name"]) == "":
			bad += 1
	check(bad == 0, "등급마다 룬 줄 수 · 고대 유물 = 고유 룬 + 문턱 · 단계 ≤ 아이템 레벨 문턱 · 이름 있음 (어긋남 %d)" % bad)
	check(counts[1] > counts[2] and counts[2] > counts[3] and counts[3] > counts[4] and counts[4] > 0,
		"빈 것 > 룬 스민 > 각인된 > 고대 유물 > 0 (%s)" % str(counts))


func test_weapon_mostly_own_class() -> void:
	var rng := Rng.new(3)
	var own := 0
	var all := 0
	for i in 600:
		var it := Gear.roll_item(_cfg(), 10, "named", rng, "hunter", _classes(), i, 1, "weapon")
		all += 1
		if str(it["cls"]) == "hunter":
			own += 1
	check(abs(float(own) / float(all) - float(_cfg()["own_weapon"])) < 0.06, "내 직업 무기 약 80%% (%.2f)" % (float(own) / float(all)))


## 쓸 수 있는 무기가 여럿이면 지금 쥔 종류가 주로(held_weapon) 떨어지고 나머지도 섞인다(12-24).
func test_held_weapon_kind_mostly() -> void:
	var rng := Rng.new(5)
	var held := 0
	var other := 0
	for i in 600:
		var it := Gear.roll_item(_cfg(), 10, "named", rng, "hunter", _classes(), i, 1, "weapon", 3, {}, "dual_crossbow")
		if str(it["cls"]) != "hunter":
			continue
		if str(it["kind"]) == "dual_crossbow":
			held += 1
		else:
			other += 1
			check(str(it["kind"]) in ["bow", "heavy_crossbow"], "나머지는 길잡이의 다른 켜진 무기")
	check(abs(float(held) / float(held + other) - float(_cfg()["held_weapon"])) < 0.06, "쥔 종류 약 70%% (%.2f)" % (float(held) / float(held + other)))


func test_named_and_boss_drops() -> void:
	var w := _world()
	var e := w.add_enemy("husk", w.player.pos + Vector2(1.5, 0))
	e.rank = "named"
	e.level = 5
	w.loot.on_kill(w, e)
	check(w.loot.drops.size() >= 1, "네임드는 장비 하나 이상 확정 (%d)" % w.loot.drops.size())
	for d: Dictionary in w.loot.drops:
		check(int(d["item"]["grade"]) >= 2, "네임드 확정 몫은 룬 스민 이상")
	w.loot.clear()
	e.rank = "boss"
	w.loot.on_kill(w, e)
	var engraved := w.loot.drops.filter(func(d: Dictionary) -> bool: return int(d["item"]["grade"]) >= 3).size()
	check(engraved >= 2, "보스는 각인된 이상 둘 확정 (%d)" % engraved)


func test_plain_gear_becomes_shards() -> void:
	var w := _world()
	var g := w.player.growth
	var s0 := g.shards
	var rng_drops := 0
	var e := w.add_enemy("husk", w.player.pos + Vector2(1.5, 0))
	for i in 400:
		w.loot._spawn(w, 5, "normal", e.pos, 1)
	rng_drops = w.loot.drops.size()
	for d: Dictionary in w.loot.drops:
		check(int(d["item"]["grade"]) >= 2, "바닥엔 룬 스민 이상만")
	check(g.shards > s0 and rng_drops < 400, "빈 것은 바닥에 남지 않고 빛 조각으로 (조각 +%d, 바닥 %d)" % [g.shards - s0, rng_drops])


func test_pickup_by_click_walks_and_picks() -> void:
	var w := _world()
	var e := w.add_enemy("husk", w.player.pos + Vector2(6, 0))
	e.rank = "named"
	w.loot.on_kill(w, e)
	w.enemies.clear()
	var id := int(w.loot.drops[0]["id"])
	var c := PlayerCmd.new()
	c.cursor = w.loot.drops[0]["pos"]
	c.attack_pressed = true
	c.loot_id = id
	var picked := false
	for i in int(4.0 / w.dt):
		w.step(c)
		c.clear_presses()
		c.loot_id = -1
		for ev in w.events.drain():
			if ev["kind"] == &"loot_pick" and int(ev["id"]) == id:
				picked = true
	check(picked, "바닥 장비를 누르면 걸어가 줍는다")
	check(w.player.growth.bag.size() >= 1, "짐에 들어감")


func test_equip_changes_stats_and_unequip() -> void:
	var w := _world()
	var p := w.player
	var g := p.growth
	var hp0 := p.hp_max
	var dm0 := p.dmg_mul()
	var weapon := {"uid": 1, "slot": "weapon", "kind": "greatsword", "cls": "berserker", "grade": 2, "ilvl": 10, "name": "시험 대검",
		"base": {"wdmg": 0.3}, "lines": [{"rune": "life", "stat": "hp", "tier": 2, "val": 20.0}]}
	var bow := {"uid": 2, "slot": "weapon", "kind": "bow", "cls": "hunter", "grade": 2, "ilvl": 10, "name": "시험 활", "base": {}, "lines": []}
	g.bag_add(bow)
	check(g.equip_from_bag(0) == "", "다른 직업 무기는 못 낌")
	g.bag_add(weapon)
	check(g.equip_from_bag(1) == "weapon", "제 직업 무기는 무기 칸에")
	p.refresh_stats()
	check(is_equal_approx(p.dmg_mul(), dm0 * 1.3), "무기 피해 +30%% (%.3f → %.3f)" % [dm0, p.dmg_mul()])
	check(is_equal_approx(p.hp_max, hp0 + 20.0), "생명 룬 줄 +20")
	check(g.unequip("weapon"), "빼면 짐으로")
	p.refresh_stats()
	check(is_equal_approx(p.hp_max, hp0) and is_equal_approx(p.dmg_mul(), dm0), "빼면 되돌아옴")
	var r1 := {"uid": 3, "slot": "ring", "kind": "ring", "grade": 2, "ilvl": 5, "name": "a", "base": {}, "lines": [{"rune": "eye", "stat": "crit", "tier": 1, "val": 0.01}]}
	var r2 := {"uid": 4, "slot": "ring", "kind": "ring", "grade": 2, "ilvl": 5, "name": "b", "base": {}, "lines": [{"rune": "eye", "stat": "crit", "tier": 1, "val": 0.02}]}
	var r3 := {"uid": 5, "slot": "ring", "kind": "ring", "grade": 3, "ilvl": 5, "name": "c", "base": {}, "lines": [{"rune": "eye", "stat": "crit", "tier": 3, "val": 0.04}]}
	for r: Dictionary in [r1, r2, r3]:
		g.bag_add(r)
		g.equip_from_bag(g.bag.size() - 1)
	check(g.equip.has("ring1") and g.equip.has("ring2"), "반지 둘")
	check(not (g.equip.values().map(func(x: Dictionary) -> String: return str(x["name"])) as Array).has("a"), "셋째 반지는 약한 쪽을 바꿈")


func test_unique_mods_skill_def() -> void:
	var w := _world()
	var p := w.player
	var g := p.growth
	var t0 := float(p.skills[&"skill_q"]["time"])
	# 고치기 장치 시험용 유물(g1.3.378부터 「꺼지지 않는 잿불 심장」은 시간 더하기가 아니라 불고리라 따로 만듦)
	var u: Dictionary = {"id": "t_time", "name": "시험 유물", "slot": "armor", "skill": "hoeri", "text": "", "lore": "",
		"mods": [{"skill": "hoeri", "path": "time", "add": 0.8}]}
	var it := {"uid": 9, "slot": str(u["slot"]), "kind": str(u["slot"]), "grade": 4, "ilvl": 20, "name": str(u["name"]),
		"base": {}, "lines": [], "unique": u}
	g.bag_add(it)
	g.equip_from_bag(g.bag.size() - 1)
	p.refresh_stats()
	check(is_equal_approx(float(p.skills[&"skill_q"]["time"]), t0 + 0.8), "고유 룬: 회오리 0.8초 더 (%.2f → %.2f)" % [t0, float(p.skills[&"skill_q"]["time"])])
	check(is_equal_approx(float(default_data().balance["classes"]["berserker"]["arts"]["hoeri"]["time"]), t0), "원본 정의는 그대로")
	g.unequip(str(u["slot"]))
	p.refresh_stats()
	check(is_equal_approx(float(p.skills[&"skill_q"]["time"]), t0), "빼면 되돌아옴")


func test_gear_saved() -> void:
	var w := _world()
	var g := w.player.growth
	var rng := Rng.new(5)
	for i in 6:
		g.bag_add(Gear.roll_item(_cfg(), 20, "boss", rng, "berserker", _classes(), i, 3))
	g.auto_equip()
	var n_eq := g.equip.size()
	var d := g.to_dict()
	var g2 := Growth.new(default_data().balance["growth"], "berserker")
	g2.gear_cfg = _cfg()
	g2.load_dict(JSON.parse_string(JSON.stringify(d)))
	check(n_eq > 0 and g2.equip.size() == n_eq, "낀 장비가 저장·불러오기로 남음 (%d)" % n_eq)
	check(is_equal_approx(g2.gear("hp_pct") + g2.gear("hp"), g.gear("hp_pct") + g.gear("hp")), "능력치 합도 같음")


func test_salvage() -> void:
	var w := _world()
	var g := w.player.growth
	g.bag_add({"uid": 1, "slot": "helm", "kind": "helm", "grade": 3, "ilvl": 5, "name": "x", "base": {}, "lines": []})
	var s0 := g.shards
	check(g.salvage(0) == int((_cfg()["salvage"] as Array)[2]) and g.shards > s0 and g.bag.is_empty(), "각인된 장비를 부수면 빛 조각")


## 깊이마다 등급 무게(g1.3.297, 시트 04 파밍_단계): 보통 적이 떨군 것 가운데 고대 유물 몫이 깊을수록 늘고, 보스·상점·봉인된 장비의 무게는 그대로.
func test_grade_weights_by_depth() -> void:
	var rng := Rng.new(21)
	var share := func(lv: int, rank: String, min_g: int) -> float:
		var n := 0
		for i in 20000:
			if Gear.roll_grade(_cfg(), lv, rank, rng, min_g) == 4:
				n += 1
		return n / 20000.0
	var a: Array = [10, 20, 30, 45, 60, 80, 105].map(func(lv: int) -> float: return share.call(lv, "normal", 1))
	check(a[0] == 0.0 and a[2] == 0.0 and abs(a[3] - 0.023) < 0.005 and abs(a[4] - 0.039) < 0.006 and abs(a[5] - 0.064) < 0.007,
		"유물 몫 레벨 10·20·30·45·60·80·105 = %s (판 8: 36 전엔 0)" % str(a))
	check(a[3] < a[4] and a[4] < a[5] and a[5] < a[6], "깊을수록 유물이 잦음")
	var base: Array = _cfg()["grade_w"]
	var want := float(base[3]) / (float(base[1]) + float(base[2]) + float(base[3]))
	var sealed: float = share.call(80, "elite", 2)
	check(abs(sealed - want) < 0.008, "봉인된 장비(바닥 룬 스민)의 유물 몫은 깊어도 그대로 (%.3f, 바람 %.3f)" % [sealed, want])
	var lv := 0
	for b: Dictionary in _cfg()["grade_w_by"]:
		check(int(b["lv"]) > lv and (b["w"] as Array).size() == base.size(), "깊이 줄은 레벨 차례, 무게 넷 (%s)" % str(b["lv"]))
		lv = int(b["lv"])


## 네임드의 등급도 깊이를 따른다(0044): 룬 스민 이상 가운데 각인된 비율이 같은 깊이의 보통 적과 같고, 유물은 노리는 표가 따로 주므로 안 나온다.
func test_named_grade_by_depth() -> void:
	var rng := Rng.new(22)
	var last := 0.0
	for lv: int in [20, 60, 100]:
		var w: Array = Gear.grade_weights(_cfg(), lv)
		var want := float(w[2]) / (float(w[1]) + float(w[2]))
		var n3 := 0
		var bad := 0
		for i in 20000:
			var gr := Gear.roll_grade(_cfg(), lv, "named", rng, 2)
			n3 += 1 if gr == 3 else 0
			bad += 1 if gr == 1 or gr == 4 else 0
		var got := n3 / 20000.0
		check(bad == 0 and abs(got - want) < 0.015, "레벨 %d 네임드의 각인된 비율 %.3f (바람 %.3f), 빈 것·유물 %d" % [lv, got, want, bad])
		check(got >= last, "깊을수록 각인된 것이 잦음")
		last = got


## 탐욕의 맹세(0044): 보통 적의 1.2가 1로 반올림되어 사라지지 않고 다섯에 하나 더.
func test_greed_oath_shards() -> void:
	for greed: bool in [false, true]:
		var w := _world()
		var g := w.player.growth
		g.oaths = ["greed"] if greed else []
		var s0 := g.shards
		for i in 50:
			g.add_shards(w.whole_shards(g.kill_shards("normal")))
		check(g.shards - s0 == (60 if greed else 50), "보통 적 50의 빛 조각 %d (맹세 %s)" % [g.shards - s0, str(greed)])


## 빈 칸 먼저(g1.3.298): 처치에서 떨어진 것을 줍는 대로 끼울 때, 여섯 칸 · 여덟 칸이 차기까지 떨어진 장비 수(가운데 값).
func _fill_counts(k: float) -> Array:
	var six: Array = []
	var all: Array = []
	for run in 120:
		var w := World.new(_d(), 100 + run, "test_open")
		var g := w.player.growth
		g.gear_cfg = g.gear_cfg.duplicate()
		g.gear_cfg["slot_empty_k"] = k
		g.equip.clear()
		g.bag.clear()
		var s6 := 0
		for n in range(1, 400):
			w.loot._spawn(w, 6, "normal", w.player.pos, 1)
			for d: Dictionary in w.loot.drops:
				var it: Dictionary = d["item"]
				if g.can_equip(it):
					g.equip[g.equip_key_for(it)] = it
			w.loot.clear()
			if g.equip.size() >= 6 and s6 == 0:
				s6 = n
			if g.equip.size() >= 8:
				all.append(n)
				break
		six.append(s6)
	six.sort()
	all.sort()
	return [six[60], all[all.size() / 2], all[int(all.size() * 0.9)]]


func test_empty_slots_drop_first() -> void:
	var a := _fill_counts(1.0)
	var b := _fill_counts(float(_cfg().get("slot_empty_k", 1.0)))
	print("  여섯 칸 · 여덟 칸 · 운 나쁜 열에 하나의 여덟 칸(떨어진 장비 수): 배 1 = %s, 지금 = %s" % [str(a), str(b)])
	check(b[1] < a[1] and b[2] < a[2], "빈 칸이 먼저 참 (%s → %s)" % [str(a), str(b)])
	var w := _world()
	var g := w.player.growth
	for key: String in Gear.EQUIP_KEYS:
		g.equip[key] = {"slot": Gear.slot_of_key(key), "cls": g.class_id, "grade": 2}
	check(g.empty_slot_k().is_empty(), "다 끼면 무게는 그대로")
	g.equip.erase("ring2")
	check(g.empty_slot_k().keys() == ["ring"], "반지 하나만 비어도 반지가 먼저")
	check(g.empty_slot_k([{"slot": "ring", "grade": 2}]).is_empty(), "바닥에 이미 있으면 더 몰아주지 않음")


func test_fuse_keeps_relic_level() -> void:
	var low := [{"grade": 3, "ilvl": 9}, {"grade": 3, "ilvl": 14}, {"grade": 3, "ilvl": 2}]
	check(Gear.fuse_cost(_cfg(), low, false).is_empty(), "레벨 15 전 각인된 셋으로는 유물을 못 만듦")
	low[0]["ilvl"] = 15
	check(not Gear.fuse_cost(_cfg(), low, false).is_empty(), "하나라도 15면 됨")
