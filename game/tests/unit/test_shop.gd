extends TestCase
## 행상인 장비 사고팔기(g1.3.198): 진열(장비·재료·봉인된 장비) · 들판으로 돌아오면 바뀜 · 팔기 · 되사기 12 · 저장.


func _eq(a: Variant, b: Variant, msg: String) -> void:
	check(a == b, "%s (%s ≠ %s)" % [msg, a, b])


func _world() -> World:
	var w := World.new(default_data(), 3, "field_01")
	w.spawn_enabled = false
	w.enemies.clear()
	w.player.set_level(20, 0.0)
	return w


func _item(w: World, grade: int, sd := 0) -> Dictionary:
	var cfg: Dictionary = w.data.balance["gear"]
	return Gear.roll_item(cfg, 20, "named", Rng.new(51 + sd), w.player.class_id, w.data.balance["classes"], 1100 + sd, grade, "helm", grade)


func _ids(w: World, kind: String) -> Array:
	return Vendor.stock(w).filter(func(s: Dictionary) -> bool: return str(s["kind"]) == kind)


func test_stock_has_gear_mats_sealed() -> void:
	var w := _world()
	var gear := _ids(w, "gear")
	_eq(gear.size(), 4, "장비 넷")
	for s: Dictionary in gear:
		var it: Dictionary = s["item"]
		check(int(it["grade"]) in [2, 3], "룬 스민·각인된만")
		_eq(int(it["ilvl"]), 20, "내 레벨")
	_eq(_ids(w, "mat").size(), 2, "재료 둘(불씨는 레벨 70부터)")
	_eq(_ids(w, "sealed").size(), Gear.SLOTS.size(), "봉인된 장비 = 부위마다")


func test_buy_gear_and_restock_on_return() -> void:
	var w := _world()
	var g := w.player.growth
	g.add_shards(5000)
	w.start_talk("masked", w.player.pos)
	var first: Dictionary = _ids(w, "gear")[0]
	var p := int(first["price"])
	var s0 := g.shards
	_eq(w.buy("gear:0"), "", "장비 사기")
	_eq(g.shards, s0 - p, "값 냄")
	_eq(str(g.bag[g.bag.size() - 1]["name"]), str(first["name"]), "짐에 들어옴")
	_eq(_ids(w, "gear").size(), 3, "진열에서 빠짐")
	var gen := int(g.shop["gen"])
	w.load_map("field_01")
	_eq(_ids(w, "gear").size(), 4, "들판으로 돌아오면 다시 넷")
	check(int(g.shop["gen"]) != gen, "진열 바뀜")


func test_buy_mats_and_sealed() -> void:
	var w := _world()
	var g := w.player.growth
	g.add_shards(5000)
	w.start_talk("masked", w.player.pos)
	var d0 := g.mat("dust")
	_eq(w.buy("mat:dust"), "", "룬 먼지 사기")
	_eq(g.mat("dust"), d0 + 5, "룬 먼지 5")
	var n0 := g.bag.size()
	_eq(w.buy("sealed:boots"), "", "봉인된 장화 사기")
	_eq(g.bag.size(), n0 + 1, "짐에 하나")
	var it: Dictionary = g.bag[g.bag.size() - 1]
	_eq(str(it["slot"]), "boots", "고른 부위")
	check(int(it["grade"]) >= 2, "룬 스민 이상")


func test_sell_and_buyback() -> void:
	var w := _world()
	var g := w.player.growth
	w.start_talk("masked", w.player.pos)
	for i in 14:
		g.bag_add(_item(w, 2 + (i % 2), i))
	var it: Dictionary = g.bag[0]
	var p := Vendor.sell_price(w, it)
	var s0 := g.shards
	_eq(w.sell(0), p, "팔기")
	_eq(g.shards, s0 + p, "빛 조각 받음")
	for i in 13:
		w.sell(0)
	_eq((g.shop["buyback"] as Array).size(), 12, "되사기는 최근 12개")
	var last: Dictionary = (g.shop["buyback"] as Array)[11]
	_eq(w.buy_back(11), "", "되사기")
	_eq(str(g.bag[g.bag.size() - 1]["name"]), str(last["item"]["name"]), "판 것이 돌아옴")
	check(w.buy_back(50) != "", "없는 칸")


func test_sell_price_rewards_poured_light() -> void:
	var w := _world()
	var it := _item(w, 3)
	var p0 := Vendor.sell_price(w, it)
	it["lit_spent"] = {"light": 100, "dust": 10}
	_eq(Vendor.sell_price(w, it), p0 + 50, "부은 빛 절반을 더 받음")
	check(Vendor.sell_price(w, it) > int((Gear.salvage_yield(w.data.balance["gear"], it)).get("light", 0)) - 1, "팔기 빛 ≥ 부수기 빛")


func test_shop_saved() -> void:
	var w := _world()
	var g := w.player.growth
	Vendor.restock(w)
	g.bag_add(_item(w, 2))
	w.start_talk("masked", w.player.pos)
	w.sell(0)
	var d := JSON.parse_string(JSON.stringify(g.to_dict())) as Dictionary
	var g2 := Growth.new(w.data.balance, w.player.class_id)
	g2.load_dict(d)
	_eq((g2.shop["gear"] as Array).size(), 4, "진열 저장")
	_eq((g2.shop["buyback"] as Array).size(), 1, "되사기 저장")
	_eq(g2.restocks, g.restocks, "진열 차례 저장")


func test_mat_limits_and_level_gate() -> void:
	var w := _world()
	var g := w.player.growth
	g.add_shards(10000)
	w.start_talk("masked", w.player.pos)
	check(_ids(w, "mat").filter(func(s: Dictionary) -> bool: return str(s["id"]) == "mat:cinder").is_empty(), "불씨는 레벨 70 전엔 진열 안 함")
	_eq(w.buy("mat:carve_shard"), "", "각인 파편 1")
	_eq(w.buy("mat:carve_shard"), "", "각인 파편 2")
	check(w.buy("mat:carve_shard") != "", "들판 한 번에 둘까지")
	w.load_map("field_01")
	w.start_talk("masked", w.player.pos)
	_eq(w.buy("mat:carve_shard"), "", "다녀오면 다시 삼")
	w.data.section("vendor")["mats"]["cinder"]["min_lv"] = 20   # 지금 최고 레벨이 70 밑인 가지에서도 문턱을 시험
	check(not _ids(w, "mat").filter(func(s: Dictionary) -> bool: return str(s["id"]) == "mat:cinder").is_empty(), "문턱 레벨부터 불씨")


func test_prices_follow_sheet() -> void:
	var w := _world()
	var it := _item(w, 3)
	_eq(Vendor.sell_price(w, it), 15, "파는 값은 레벨 몫 없음")
	it["ilvl"] = 50
	_eq(Vendor.gear_price(w, it), 420, "사는 값 = 280 × 1.5")
