extends TestCase
## 해독가 룬 해독대(g1.3.196): 다시 새기기(한 줄만 · 후보 셋 · 그대로 두기 · 값 1.5배씩 · 깨어남 유지 · 저장) ·
## 룬 옮기기(뽑은 장비 사라짐 · 부위 · 같은 룬 · 장비마다 한 줄).


func _eq(a: Variant, b: Variant, msg: String) -> void:
	check(a == b, "%s (%s ≠ %s)" % [msg, a, b])


func _world() -> World:
	var w := World.new(default_data(), 3, "field_01")
	w.spawn_enabled = false
	w.enemies.clear()
	return w


func _item(w: World, grade: int, slot := "armor", sd := 0) -> Dictionary:
	var cfg: Dictionary = w.data.balance["gear"]
	var rng := Rng.new(31 + grade + sd * 13)
	return Gear.roll_item(cfg, 30, "named", rng, w.player.class_id, w.data.balance["classes"], 900 + grade + sd, grade, slot, grade)


func _rich(w: World) -> void:
	w.player.growth.add_mats({"light": 99999, "dust": 99999, "carve_shard": 9999, "cinder": 999})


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
	_eq(int(c0.get("dust", 0)), 30, "각인된 첫 값 = 룬 먼지 30")
	_eq(int(c0.get("carve_shard", 0)), 1, "각인된 첫 값 = 각인 파편 1")
	var d0 := g.mat("dust")
	_eq(w.craft_reread("bag:0", 1), "", "다시 새기기")
	_eq(g.mat("dust"), d0 - 30, "룬 먼지 냄")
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
	_eq(int(c1["dust"]), 45, "두 번째 값 = 30 × 1.5")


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


func test_move_rune_consumes_source() -> void:
	var w := _world()
	var g := w.player.growth
	_rich(w)
	var cfg: Dictionary = w.data.balance["gear"]
	var src := _item(w, 3, "amulet", 1)
	var dst := _item(w, 3, "amulet", 2)
	g.bag_add(src)
	g.equip["amulet"] = dst
	g._recount_gear()
	w.start_talk("reader", w.player.pos)
	# 받을 장비에 없는 룬 줄 하나를 고름
	var si := -1
	for i in (src["lines"] as Array).size():
		var dup := false
		for l: Dictionary in dst["lines"]:
			if str(l["rune"]) == str(src["lines"][i]["rune"]):
				dup = true
		if not dup:
			si = i
			break
	check(si >= 0, "옮길 줄 있음")
	var moved: Dictionary = (src["lines"][si] as Dictionary).duplicate()
	var chk := Gear.move_check(cfg, src, si, dst, 0)
	_eq(int((chk.get("cost", {}) as Dictionary).get("carve_shard", 0)), 5, "각인된에서 뽑기 = 각인 파편 5")
	var c0 := g.mat("carve_shard")
	_eq(w.craft_move(0, si, "equip:amulet", 0), "", "룬 옮기기")
	check(g.bag.is_empty(), "뽑힌 장비는 사라짐")
	_eq(g.mat("carve_shard"), c0 - 5, "각인 파편 냄")
	_eq(str(dst["lines"][0]["rune"]), str(moved["rune"]), "룬이 옮겨 새겨짐")
	_eq(float(dst["lines"][0]["val"]), float(moved["val"]), "수치 그대로")
	_eq(int(dst["moved_line"]), 0, "옮겨 받은 줄 표시")
	# 두 번째: 다른 자리에는 못 받음
	var src2 := _item(w, 3, "amulet", 3)
	g.bag_add(src2)
	check(Gear.move_check(cfg, src2, 0, dst, 1).has("why"), "장비마다 옮겨 받는 줄은 하나")


func test_move_checks_slot_and_duplicates() -> void:
	var w := _world()
	var cfg: Dictionary = w.data.balance["gear"]
	var a := _item(w, 3, "weapon", 4)
	var b := _item(w, 3, "boots", 5)
	# 무기에만 붙는 룬이 장화로 못 감
	var wi := -1
	for i in (a["lines"] as Array).size():
		var ld: Dictionary = cfg["lines"][str(a["lines"][i]["rune"])]
		if not (ld.get("slots", []) as Array).has("boots"):
			wi = i
	if wi >= 0:
		check(Gear.move_check(cfg, a, wi, b, 0).has("why"), "그 부위에 못 붙는 룬은 막힘")
	# 같은 룬
	var c := (b.duplicate(true) as Dictionary)
	check(Gear.move_check(cfg, c, 0, b, 1).has("why") or (b["lines"] as Array).size() < 2, "같은 룬이 이미 있으면 막힘")
	check(Gear.move_check(cfg, a, 0, a, 0).has("why"), "같은 장비끼리 막힘")


func test_socket_open_set_take_and_stats() -> void:
	var w := _world()
	var g := w.player.growth
	_rich(w)
	var cfg: Dictionary = w.data.balance["gear"]
	g.equip["weapon"] = _item(w, 3, "weapon", 6)
	g.equip["weapon"]["cls"] = w.player.class_id
	g._recount_gear()
	w.player.refresh_stats(false)
	w.start_talk("reader", w.player.pos)
	_eq(Gear.socket_max(cfg, g.equip["weapon"]), 2, "무기 홈 상한 2")
	var c0 := g.mat("carve_shard")
	_eq(w.craft_socket_open("equip:weapon"), "", "첫 홈")
	_eq(g.mat("carve_shard"), c0 - 4, "첫 홈 = 각인 파편 4")
	_eq(w.craft_socket_open("equip:weapon"), "", "둘째 홈")
	_eq(g.mat("carve_shard"), c0 - 4 - 8, "둘째 홈 = 각인 파편 8")
	check(w.craft_socket_open("equip:weapon") != "", "셋째는 못 엶")
	var atk0 := float(g._gear_sum.get("atk", 0.0))
	check(w.craft_stone_set("equip:weapon", 0, "blade:2") != "", "없는 룬석은 못 박음")
	g.add_stone("blade:2", 1)
	_eq(w.craft_stone_set("equip:weapon", 0, "blade:2"), "", "칼날 룬석 박기")
	_eq(int(g.stones.get("blade:2", 0)), 0, "주머니에서 빠짐")
	check(absf(float(g._gear_sum.get("atk", 0.0)) - atk0 - 0.07) < 0.0001, "무기에 박은 온전한 칼날 = 공격 +7%")
	var l0 := g.shards
	_eq(w.craft_stone_take("equip:weapon", 0), "", "빼기")
	_eq(g.shards, l0 - 40, "빼기 = 빛 조각 20 × 등급 2")
	_eq(int(g.stones.get("blade:2", 0)), 1, "룬석은 돌아옴")
	check(absf(float(g._gear_sum.get("atk", 0.0)) - atk0) < 0.0001, "효과도 빠짐")
	check(Gear.socket_max(cfg, _item(w, 1, "helm")) == 0, "빈 것은 홈 없음")


func test_stone_effect_by_slot_group() -> void:
	var cfg: Dictionary = default_data().balance["gear"]
	_eq(Gear.stone_effect(cfg, "ember:1", "weapon"), {"vessel": 0.04}, "잿불 무기 = 그릇 룬 피해")
	_eq(Gear.stone_effect(cfg, "ember:3", "boots"), {"hp": 40.0}, "잿불 방어구 = 생명의 빛")
	_eq(Gear.stone_effect(cfg, "ember:2", "ring"), {"regen": 0.8}, "잿불 장신구 = 생명 회복")
	_eq(Gear.stone_name("storm:3"), "빛나는 번개 룬석", "이름")


func test_stone_fuse_and_save() -> void:
	var w := _world()
	var g := w.player.growth
	_rich(w)
	w.start_talk("reader", w.player.pos)
	g.add_stone("frost:1", 4)
	_eq(w.craft_stone_fuse("frost:1"), "", "셋 → 하나")
	_eq(int(g.stones.get("frost:1", 0)), 1, "하나 남음")
	_eq(int(g.stones.get("frost:2", 0)), 1, "온전한 하나")
	check(w.craft_stone_fuse("frost:1") != "", "하나로는 못 모음")
	g.add_stone("frost:3", 3)
	check(w.craft_stone_fuse("frost:3") != "", "빛나는이 끝")
	var d := JSON.parse_string(JSON.stringify(g.to_dict())) as Dictionary
	var g2 := Growth.new(w.data.balance, w.player.class_id)
	g2.load_dict(d)
	_eq(int(g2.stones.get("frost:2", 0)), 1, "룬석 주머니 저장")


func test_enemies_drop_stones() -> void:
	var w := _world()
	var cfg: Dictionary = w.data.balance["gear"]
	var rng := Rng.new(5)
	var seen := {}
	for i in 200:
		var id := Gear.roll_stone(cfg, "boss", rng)
		seen[id.get_slice(":", 0)] = true
		check(int(id.get_slice(":", 1)) in [1, 2, 3], "등급 1~3")
	_eq(seen.size(), 5, "빛 색 다섯이 다 나옴")
