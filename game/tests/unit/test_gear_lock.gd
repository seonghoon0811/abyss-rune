extends TestCase
## 장비 잠그기 · 짐 정렬(g1.3.200): 잠근 장비는 부수기·팔기·룬 모으기·룬 뽑기에서 빠짐. 짐 정렬 = 부위 → 등급 → 아이템 레벨.


func _world() -> World:
	var w := World.new(default_data(), 3, "field_01")
	w.spawn_enabled = false
	w.player.growth.add_mats({"light": 9999, "dust": 9999, "carve_shard": 999, "cinder": 99})
	return w


func _it(w: World, slot: String, grade: int, ilvl: int, sd := 0) -> Dictionary:
	return Gear.roll_item(w.data.balance["gear"], ilvl, "named", Rng.new(70 + sd), w.player.class_id, w.data.balance["classes"], 1300 + sd, grade, slot, grade)


func test_locked_gear_is_safe() -> void:
	var w := _world()
	var g := w.player.growth
	for i in 3:
		g.bag_add(_it(w, "helm", 2, 10, i))
	check(w.gear_lock("bag:1"), "잠금")
	w.start_talk("durgan", w.player.pos)
	check(w.craft_fuse([0, 1, 2]) != "", "잠근 것이 섞이면 못 모음")
	w.craft_salvage([0, 1, 2])
	check(g.bag.size() == 1 and g.bag[0].has("locked"), "잠근 것만 남음")
	w.start_talk("masked", w.player.pos)
	check(w.sell(0) < 0 and g.bag.size() == 1, "잠근 것은 못 팖")
	check(not w.gear_lock("bag:0") and w.sell(0) > 0, "풀면 팖")


func test_bag_sort() -> void:
	var w := _world()
	var g := w.player.growth
	g.bag_add(_it(w, "ring", 2, 10, 1))
	g.bag_add(_it(w, "helm", 2, 5, 2))
	g.bag_add(_it(w, "helm", 3, 4, 3))
	g.bag_add(_it(w, "helm", 3, 9, 4))
	w.bag_sort()
	check(str(g.bag[0]["slot"]) == "helm" and int(g.bag[0]["grade"]) == 3 and int(g.bag[0]["ilvl"]) == 9, "투구·각인된·높은 레벨 먼저")
	check(int(g.bag[2]["grade"]) == 2 and str(g.bag[3]["slot"]) == "ring", "등급 낮은 것, 반지 끝")
