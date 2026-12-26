extends TestCase
## 해독가 룬 해독대(g1.3.196): 다시 새기기(한 줄만 · 후보 셋 · 그대로 두기 · 값 1.5배씩 · 깨어남 유지 · 저장) ·
## 룬 옮기기·룬석·홈은 12-23 장비 판 8에서 뺌.


func _eq(a: Variant, b: Variant, msg: String) -> void:
	check(a == b, "%s (%s ≠ %s)" % [msg, a, b])


func _world() -> World:
	var w := World.new(default_data(), 3, "ash_01")
	w.spawn_enabled = false
	w.enemies.clear()
	return w


func _item(w: World, grade: int, slot := "armor", sd := 0) -> Dictionary:
	var cfg: Dictionary = w.data.balance["gear"]
	var rng := Rng.new(31 + grade + sd * 13)
	return Gear.roll_item(cfg, 30, "named", rng, w.player.class_id, w.data.balance["classes"], 900 + grade + sd, grade, slot, grade)


func _rich(w: World) -> void:
	w.player.growth.add_mats({"light": 99999, "dust": 99999})


func test_reread_offers_three_and_locks_line() -> void:
	var w := _world()
	var g := w.player.growth
	_rich(w)
	g.bag_add(_item(w, 3))
	var it: Dictionary = g.bag[0]
	check(w.craft_reread("bag:0", 1) != "", "해독가와 말하지 않으면 못 함")
	w.start_talk("reader", w.player.pos)
	var cfg: Dictionary = w.data.balance["gear"]
	var c0 := Gear.reread_cost(cfg, it, 1)
	_eq(int(c0.get("dust", 0)), 35, "각인된 첫 값 = 룬 먼지 35(판 8)")
	check(not c0.has("carve_shard"), "각인 파편 없음(판 8)")
	var d0 := g.mat("dust")
	_eq(w.craft_reread("bag:0", 1), "", "다시 새기기")
	_eq(g.mat("dust"), d0 - 35, "룬 먼지 냄")
	var offers: Array = it.get("reread_offers", [])
	_eq(offers.size(), 3, "후보 셋")
	var have := {}
	for l: Dictionary in it["lines"]:
		have[str(l["rune"])] = true
	for o: Dictionary in offers:
		check(not have.has(str(o["rune"])) or str(o["rune"]) == str(it["lines"][1]["rune"]), "후보는 장비에 없는 룬이거나 같은 룬 다시 읽기: " + str(o["rune"]))
		_eq(int(o["tier"]), int(it["lines"][1]["tier"]), "후보 단계 = 원래 줄 단계")
	check(w.craft_reread("bag:0", 1) != "", "고르기 전엔 다시 못 굴림")
	var pick: Dictionary = offers[2]
	_eq(w.craft_reread_pick("bag:0", 2), "", "후보 고름")
	_eq(str(it["lines"][1]["rune"]), str(pick["rune"]), "고른 후보가 새겨짐")
	check(not it.has("reread_offers"), "후보 지움")
	check(Gear.reread_cost(cfg, it, 0).is_empty(), "다른 줄은 굳어서 못 함")
	var c1 := Gear.reread_cost(cfg, it, 1)
	_eq(int(c1["dust"]), 53, "두 번째 값 = 35 × 1.5 올림")


func test_reread_keep_and_awake_survives() -> void:
	var w := _world()
	var g := w.player.growth
	_rich(w)
	var it := _item(w, 2, "helm")
	it["lines"][0]["awake"] = 1
	g.bag_add(it)
	w.start_talk("reader", w.player.pos)
	var before: Dictionary = (it["lines"][0] as Dictionary).duplicate()
	_eq(w.craft_reread("bag:0", 0), "", "룬 스민 다시 새기기")
	for o: Dictionary in it["reread_offers"]:
		_eq(int(o.get("awake", 0)), 1, "깨어남이 후보에도 남음")
	_eq(w.craft_reread_pick("bag:0", -1), "", "그대로 두기")
	_eq(str(it["lines"][0]["rune"]), str(before["rune"]), "원래 줄 그대로")
	_eq(float(it["lines"][0]["val"]), float(before["val"]), "값도 그대로")


func test_reread_offers_survive_save() -> void:
	var w := _world()
	var g := w.player.growth
	_rich(w)
	g.equip["gloves"] = _item(w, 3, "gloves")
	g._recount_gear()
	w.start_talk("reader", w.player.pos)
	_eq(w.craft_reread("equip:gloves", 0), "", "낀 장비도 됨")
	var d := JSON.parse_string(JSON.stringify(g.to_dict())) as Dictionary
	var g2 := Growth.new(w.data.balance, w.player.class_id)
	g2.load_dict(d)
	var it2: Dictionary = g2.equip["gloves"]
	_eq((it2.get("reread_offers", []) as Array).size(), 3, "후보 셋이 저장됨(다시 켜도 다시 못 굴림)")
	check(Gear.reread_cost(w.data.balance["gear"], it2, 0).is_empty(), "불러온 뒤에도 고르기 전엔 막힘")
	check(Gear.reread_pick(w.data.balance["gear"], it2, 0), "불러온 뒤 고르기")


## 다시 새기는 값은 두 번까지만 오르고 멈춘다(각인된 35 → 53 → 79 → 79).
func test_reread_cost_stops_growing() -> void:
	var w := _world()
	var cfg: Dictionary = w.data.balance["gear"]
	var want := {2: [15, 23, 34, 34, 34], 3: [35, 53, 79, 79, 79], 4: [80, 120, 180, 180, 180]}
	for grade: int in want:
		var it := Gear.roll_item(cfg, 30, "boss", w.rng, w.player.class_id, w.data.balance.get("classes", {}), grade, grade, "ring", grade)
		var got := []
		for n: int in [0, 1, 2, 3, 8]:
			it["rereads"] = n
			got.append(int(Gear.reread_cost(cfg, it, 0)["dust"]))
		_eq(got, want[grade], "다시 새기는 값(등급 %d)" % grade)
