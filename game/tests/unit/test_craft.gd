extends TestCase
## 장비 손보기 2판(g1.3.195, 설계안 「장비 손보기·상점·창고 v1」 — 룬과 빛): 재료 넷(빛 조각·불씨 / 룬 먼지·각인 파편) ·
## 부수기(여럿 한 번에, 빛 부은 몫 돌려받기) · 빛 붓기 +1~+15(확정 성공 · 바탕 +4%/단 · +5·+10·+15 룬 깨우기) ·
## 빛 색 공명 · 룬 모으기(같은 등급 셋 → 한 등급 위) · 저장.


func _eq(a: Variant, b: Variant, msg: String) -> void:
	check(a == b, "%s (%s ≠ %s)" % [msg, a, b])


func _world() -> World:
	var w := World.new(default_data(), 3, "ash_01")
	w.spawn_enabled = false
	w.enemies.clear()
	return w


func _item(w: World, grade: int, ilvl := 20, slot := "armor", sd := 0) -> Dictionary:
	var cfg: Dictionary = w.data.balance["gear"]
	var rng := Rng.new(11 + grade + sd * 7)
	return Gear.roll_item(cfg, ilvl, "named", rng, w.player.class_id, w.data.balance["classes"], 700 + grade + sd, grade, slot, grade)


func _rich(w: World) -> void:
	w.player.growth.add_mats({"light": 99999, "dust": 99999})


func test_salvage_gives_materials_by_grade() -> void:
	var w := _world()
	var g := w.player.growth
	for gr: int in [1, 2, 3, 4]:
		g.bag_add(_item(w, gr))
	check(w.craft_salvage([0]).is_empty(), "말 걸지 않으면 못 부숨")
	w.start_talk("durgan", w.player.pos)
	var got := w.craft_salvage([0, 1, 2, 3])
	check(g.bag.is_empty(), "넷 다 부서짐")
	_eq(int(got.get("dust", 0)), 2 + 5 + 10 + 25, "룬 먼지 = 등급표 합(장비 판 8)")
	check(not got.has("carve_shard") and not got.has("cinder"), "각인 파편·불씨는 없음(판 8)")
	_eq(g.mat("dust"), 42, "재료가 들어옴")


func test_pour_raises_base_awakens_and_never_fails() -> void:
	var w := _world()
	var g := w.player.growth
	_rich(w)
	g.bag_add(_item(w, 3))
	w.start_talk("durgan", w.player.pos)
	var cfg: Dictionary = w.data.balance["gear"]
	var it: Dictionary = g.bag[0]
	var b0: Dictionary = (it["base"] as Dictionary).duplicate()
	var tiers := []
	for l: Dictionary in it["lines"]:
		tiers.append(int(l["tier"]))
	for n in range(1, 16):
		var low := Gear.auto_awaken_line(it) if Gear.pour_awakens(cfg, it) > 0 else -1
		var low_t := int(it["lines"][low]["tier"]) if low >= 0 else 0
		_eq(w.craft_pour("bag:0"), "", "+%d 확정 성공(깨우기도 고르지 않고 저절로)" % n)
		if low >= 0:
			_eq(int(it["lines"][low]["tier"]), low_t + 1, "+%d 가장 낮은 줄이 깨어남" % n)
		_eq(int(it["lit"]), n, "빛 단계 %d" % n)
	check(w.craft_pour("bag:0", 0) != "", "+15가 끝")
	check(not it.has("hue"), "빛 색 없음(판 8)")
	for k: String in b0:
		check(absf(float(it["base"][k]) - float(b0[k]) * 1.6) < 0.0001, "바탕 ×1.6(+15 × 4%%): %s" % k)
	var up := 0
	for i in (it["lines"] as Array).size():
		up += int(it["lines"][i]["tier"]) - int(tiers[i])
	check(up >= 1 and up <= 3, "룬 깨우기로 단계가 1~3 오름(%d)" % up)


func test_pour_cost_light_only() -> void:
	var w := _world()
	var g := w.player.growth
	g.bag_add(_item(w, 2))
	w.start_talk("durgan", w.player.pos)
	var cfg: Dictionary = w.data.balance["gear"]
	check(w.craft_pour("bag:0") != "", "재료 없으면 못 함")
	var c := Gear.pour_cost(cfg, g.bag[0])
	_eq(c, {"light": 12}, "+1 = 빛 조각 12")
	g.add_mats(c)
	_eq(w.craft_pour("bag:0"), "", "모자람 채우면 됨")
	_eq(g.mat("light"), 0, "딱 그만큼 씀")
	g.bag[0]["lit"] = 4
	c = Gear.pour_cost(cfg, g.bag[0])
	_eq(c, {"light": 60}, "+5 깨우기 단도 빛 조각만(재료 없이 저절로)")
	g.bag[0]["lit"] = 10
	c = Gear.pour_cost(cfg, g.bag[0])
	_eq(c, {"light": 132}, "+11도 빛 조각만(불씨 없음)")


func test_poured_salvage_refunds_half() -> void:
	var w := _world()
	var g := w.player.growth
	g.bag_add(_item(w, 1))
	w.start_talk("durgan", w.player.pos)
	g.add_mats({"light": 36})
	w.craft_pour("bag:0")
	w.craft_pour("bag:0")   # +1 12 · +2 24 = 36
	var got := w.craft_salvage([0])
	_eq(int(got["light"]), 1 + 18, "빛 조각 1 + 36의 절반")


func test_v8_old_save_becomes_dust() -> void:
	var w := _world()
	var g := w.player.growth
	var it := _item(w, 3, 20, "ring")
	it["hue"] = "storm"
	it["sockets"] = ["blade:2", ""]
	(it["lines"] as Array)[0] = {"rune": "split", "stat": "crit_mul", "tier": 2, "val": 0.1}
	var had_eye := false
	for l: Dictionary in it["lines"]:
		had_eye = had_eye or str(l["rune"]) == "eye"
	g.bag_add(it)
	var d := g.to_dict()
	d["mats"] = {"dust": 3, "carve_shard": 2, "cinder": 1}
	d["stones"] = {"frost:1": 2}
	var g2 := Growth.new(w.data.balance.get("growth", {}), w.player.class_id)
	g2.gear_cfg = g.gear_cfg
	g2.load_dict(d)
	_eq(g2.mat("dust"), 3 + 2 * 22 + 75 + 2 * 10 + 20, "남은 재료·룬석·박힌 룬석 = 룬 먼지")
	var it2: Dictionary = g2.bag[0]
	check(not it2.has("hue") and not it2.has("sockets"), "빛 색·홈 지움")
	if not had_eye:
		_eq(str(it2["lines"][0]["rune"]), "eye", "뺀 쪼갬(치명 배) → 치명 줄")
	check((w.data.balance["gear"]["lines"] as Dictionary).has(str(it2["lines"][0]["rune"])), "남은 줄로 바뀜")
	_eq(int(it2["lines"][0]["tier"]), 2, "단계는 그대로")


func test_fuse_three_into_next_grade() -> void:
	var w := _world()
	var g := w.player.growth
	_rich(w)
	for i in 3:
		g.bag_add(_item(w, 2, 20 + i * 3, "helm", i))
	g.bag_add(_item(w, 3, 20, "boots"))
	w.start_talk("durgan", w.player.pos)
	check(w.craft_fuse([0, 1, 3]) != "", "등급이 다르면 못 합침")
	check(w.craft_fuse([0, 1]) != "", "둘로는 못 합침")
	_eq(w.craft_fuse([0, 1, 2], "ring"), "", "같은 등급 셋 + 부위 고름")
	_eq(g.bag.size(), 2, "셋이 하나가 됨")
	var it: Dictionary = g.bag[1]
	_eq(int(it["grade"]), 3, "한 등급 위(각인된)")
	_eq(str(it["slot"]), "ring", "고른 부위")
	_eq(int(it["ilvl"]), 26, "가장 높은 아이템 레벨")
	var relics := [_item(w, 4, 30, "amulet", 1), _item(w, 4, 30, "amulet", 2), _item(w, 4, 30, "amulet", 3)]
	check(Gear.fuse_cost(w.data.balance["gear"], relics, false).is_empty(), "고대 유물은 합칠 수 없음")


## 룬 모으기에 강화한 장비를 넣어도 부수기와 같이 부은 빛의 절반을 돌려받는다.
func test_fuse_refunds_half_of_poured_light() -> void:
	var w := _world()
	var g := w.player.growth
	_rich(w)
	for i in 3:
		g.bag_add(_item(w, 2, 20, "helm", i))
	(g.bag[0] as Dictionary)["lit_spent"] = {"light": 181}
	(g.bag[2] as Dictionary)["lit_spent"] = {"light": 36}
	w.start_talk("durgan", w.player.pos)
	var light := g.mat("light")
	var dust := g.mat("dust")
	_eq(w.craft_fuse([0, 1, 2]), "", "합침")
	_eq(g.mat("light") - light, 90 + 18, "부은 빛의 절반(버림)")
	_eq(dust - g.mat("dust"), 20, "룬 먼지 값은 그대로")


## 빈 장비는 그 자리에서 부서지며 빛 조각과 룬 먼지를 준다.
func test_plain_gear_gives_dust() -> void:
	var w := _world()
	var g := w.player.growth
	var want: Dictionary = (w.data.balance["gear"]["craft"]["salvage"] as Array)[0]
	var n := 0
	var light := 0
	for k in 400:
		w.events.drain()
		w.loot._spawn(w, 1, "normal", w.player.pos, 1)
		for e: Dictionary in w.events.drain():
			if str(e.get("source", "")) == "plain_gear":
				n += 1
				light += int(e["n"])
				_eq(int(e["dust"]), int(want["dust"]), "사건에 룬 먼지")
	check(n > 20, "빈 것이 나옴(%d)" % n)
	_eq(g.mat("dust"), n * int(want["dust"]), "룬 먼지")
	_eq(light, n * int(want["light"]), "빛 조각")


func test_mats_saved() -> void:
	var w := _world()
	w.player.growth.add_mats({"dust": 7})
	var g2 := Growth.new(w.data.balance.get("growth", {}), w.player.class_id)
	g2.load_dict(w.player.growth.to_dict())
	_eq(g2.mat("dust"), 7, "룬 먼지 저장")
	_eq(g2.mats.keys(), ["dust"], "재료는 룬 먼지만(판 8)")


## 빛 붓기 창: 정수로는 같아 보이는 작은 오름도 달라 보여야 한다(「방어력 +10 → +10」이던 것).
func test_pour_shows_small_gain() -> void:
	eq(Gear.base_pair("armor", 10.0, 10.4), ["방어력 +10.0", "방어력 +10.4"] as Array[String], "방어력 작은 오름")
	eq(Gear.base_pair("speed", 0.02, 0.0208), ["이동 속도 +2.0%", "이동 속도 +2.1%"] as Array[String], "이동 속도 작은 오름")
	eq(Gear.base_pair("armor", 10.0, 12.0), ["방어력 +10", "방어력 +12"] as Array[String], "큰 오름은 정수 그대로")
