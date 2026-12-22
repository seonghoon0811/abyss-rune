extends TestCase
## 장비 손보기 2판(g1.3.195, 설계안 「장비 손보기·상점·창고 v1」 — 룬과 빛): 재료 넷(빛 조각·불씨 / 룬 먼지·각인 파편) ·
## 부수기(여럿 한 번에, 빛 부은 몫 돌려받기) · 빛 붓기 +1~+15(확정 성공 · 바탕 +4%/단 · +5·+10·+15 룬 깨우기) ·
## 빛 색 공명 · 룬 모으기(같은 등급 셋 → 한 등급 위) · 저장.


func _eq(a: Variant, b: Variant, msg: String) -> void:
	check(a == b, "%s (%s ≠ %s)" % [msg, a, b])


func _world() -> World:
	var w := World.new(default_data(), 3, "field_01")
	w.spawn_enabled = false
	w.enemies.clear()
	return w


func _item(w: World, grade: int, ilvl := 20, slot := "armor", sd := 0) -> Dictionary:
	var cfg: Dictionary = w.data.balance["gear"]
	var rng := Rng.new(11 + grade + sd * 7)
	return Gear.roll_item(cfg, ilvl, "named", rng, w.player.class_id, w.data.balance["classes"], 700 + grade + sd, grade, slot, grade)


func _rich(w: World) -> void:
	w.player.growth.add_mats({"light": 99999, "dust": 99999, "carve_shard": 9999, "cinder": 999})


func test_salvage_gives_materials_by_grade() -> void:
	var w := _world()
	var g := w.player.growth
	for gr: int in [1, 2, 3, 4]:
		g.bag_add(_item(w, gr))
	check(w.craft_salvage([0]).is_empty(), "말 걸지 않으면 못 부숨")
	w.start_talk("durgan", w.player.pos)
	var got := w.craft_salvage([0, 1, 2, 3])
	check(g.bag.is_empty(), "넷 다 부서짐")
	_eq(int(got.get("dust", 0)), 2 + 5 + 8 + 12, "룬 먼지 = 등급표 합")
	_eq(int(got.get("carve_shard", 0)), 1 + 3, "각인 파편 = 각인된 1 + 고대 유물 3")
	_eq(int(got.get("cinder", 0)), 1, "불씨 = 고대 유물에서만")
	_eq(g.mat("dust"), 27, "재료가 들어옴")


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
		var line := -1
		if Gear.pour_awakens(cfg, it) > 0 and not Gear.awaken_lines(it).is_empty():
			check(w.craft_pour("bag:0", -1, "frost") != "", "깨우기 단은 줄을 골라야 함(+%d)" % n)
			line = int(Gear.awaken_lines(it)[0])
		_eq(w.craft_pour("bag:0", line, "frost"), "", "+%d 확정 성공" % n)
		_eq(int(it["lit"]), n, "빛 단계 %d" % n)
	check(w.craft_pour("bag:0", 0) != "", "+15가 끝")
	_eq(str(it["hue"]), "frost", "처음 고른 빛 색")
	for k: String in b0:
		check(absf(float(it["base"][k]) - float(b0[k]) * 1.6) < 0.0001, "바탕 ×1.6(+15 × 4%%): %s" % k)
	var up := 0
	for i in (it["lines"] as Array).size():
		up += int(it["lines"][i]["tier"]) - int(tiers[i])
	check(up >= 1 and up <= 3, "룬 깨우기로 단계가 1~3 오름(%d)" % up)


func test_pour_cost_two_axes() -> void:
	var w := _world()
	var g := w.player.growth
	g.bag_add(_item(w, 2))
	w.start_talk("durgan", w.player.pos)
	var cfg: Dictionary = w.data.balance["gear"]
	check(w.craft_pour("bag:0") != "", "재료 없으면 못 함")
	var c := Gear.pour_cost(cfg, g.bag[0])
	_eq(c, {"light": 15}, "+1 = 빛 조각 15만(빛 축)")
	g.add_mats(c)
	_eq(w.craft_pour("bag:0"), "", "모자람 채우면 됨")
	_eq(g.mat("light"), 0, "딱 그만큼 씀")
	g.bag[0]["lit"] = 4
	c = Gear.pour_cost(cfg, g.bag[0])
	check(int(c.get("dust", 0)) == 10 and int(c.get("carve_shard", 0)) == 1, "+5 깨우기 단엔 룬 축 재료가 더 듦: %s" % c)
	g.bag[0]["lit"] = 10
	c = Gear.pour_cost(cfg, g.bag[0])
	_eq(int(c.get("cinder", 0)), 1, "+11부터 꺼지지 않는 불씨")


func test_poured_salvage_refunds_half() -> void:
	var w := _world()
	var g := w.player.growth
	g.bag_add(_item(w, 1))
	w.start_talk("durgan", w.player.pos)
	g.add_mats({"light": 45})
	w.craft_pour("bag:0")
	w.craft_pour("bag:0")   # +1 15 · +2 30 = 45
	var got := w.craft_salvage([0])
	_eq(int(got["light"]), 1 + 22, "빛 조각 1 + 45의 절반(내림)")


func test_hue_resonance() -> void:
	var w := _world()
	var g := w.player.growth
	_rich(w)
	w.start_talk("durgan", w.player.pos)
	var keys := ["helm", "armor", "gloves", "boots"]
	for k: String in keys:
		g.equip[k] = _item(w, 2, 20, k)
	g._recount_gear()
	var crit0 := g.gear("crit")
	for i in 3:
		w.craft_pour("equip:" + keys[i], -1, "storm")
	check(absf(g.gear("crit") - crit0 - 0.02) < 0.0001, "번개 빛 셋 = 문턱 2 공명(치명 +2%%): %s" % (g.gear("crit") - crit0))
	w.craft_pour("equip:boots", -1, "storm")
	check(absf(g.gear("crit") - crit0 - 0.05) < 0.0001, "넷 = 문턱 4(+5%%)")
	_eq(w.craft_rehue("equip:boots", "ember"), "", "빛 색 바꾸기")
	check(absf(g.gear("crit") - crit0 - 0.02) < 0.0001, "다시 셋 → +2%%")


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


func test_mats_saved() -> void:
	var w := _world()
	w.player.growth.add_mats({"dust": 7, "carve_shard": 2, "cinder": 1})
	var g2 := Growth.new(w.data.balance.get("growth", {}), w.player.class_id)
	g2.load_dict(w.player.growth.to_dict())
	_eq(g2.mat("dust"), 7, "룬 먼지 저장")
	_eq(g2.mat("cinder"), 1, "불씨 저장")
