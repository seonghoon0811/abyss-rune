extends TestCase
## 짐 창 다시 짓기(12-22 성훈 님 「인벤 왤캐 작고 불편」): 60칸 · 정리 · 끌어 옮기기 · 잠그기 · 여럿 부수기 · 새로 주움 표시.


func _world() -> World:
	var w := World.new(default_data(), 3, "field_01")
	w.spawn_enabled = false
	w.enemies.clear()
	return w


func _item(w: World, grade: int, slot: String, sd: int) -> Dictionary:
	var rng := Rng.new(31 + grade + sd * 7)
	return Gear.roll_item(w.data.balance["gear"], 20 + sd, "named", rng, w.player.class_id, w.data.balance["classes"], 800 + sd, grade, slot, grade)


func test_bag_is_sixty() -> void:
	var w := _world()
	check(w.player.growth.bag_size() == 60, "짐 60칸: %d" % w.player.growth.bag_size())


func test_sort_move_lock() -> void:
	var w := _world()
	var g := w.player.growth
	g.bag_add(_item(w, 1, "ring", 1))
	g.bag_add(_item(w, 3, "helm", 2))
	g.bag_add(_item(w, 2, "helm", 3))
	g.bag_add(_item(w, 1, "boots", 4))
	g.bag_toggle_lock(3)
	g.bag_sort()
	check(bool(g.bag[0].get("locked", false)), "잠근 것이 맨 앞")
	check(str(g.bag[1]["slot"]) == "helm" and int(g.bag[1]["grade"]) == 3, "부위 → 등급 높은 것 차례")
	check(str(g.bag[3]["slot"]) == "ring", "반지는 끝")
	var last: Dictionary = g.bag[3]
	check(g.bag_move(3, 0) and g.bag[0] == last, "끌어 옮기기: 끝 → 맨 앞")
	check(g.bag.size() == 4, "옮겨도 수는 그대로")
	g.bag_toggle_lock(1)
	check(not bool(g.bag[1].get("locked", false)), "다시 누르면 잠금 풀림")


func test_salvage_many_skips_locked() -> void:
	var w := _world()
	var g := w.player.growth
	for k in 5:
		g.bag_add(_item(w, 2, "armor", 10 + k))
	g.bag_toggle_lock(2)
	var keep: Dictionary = g.bag[2]
	var d0 := g.mat("dust")
	var got := g.salvage_many([0, 2, 4])
	check(g.bag.size() == 3, "고른 셋 중 잠근 것 빼고 둘만 부서짐: 남은 %d" % g.bag.size())
	check(g.bag.has(keep), "잠근 장비는 남음")
	check(g.mat("dust") > d0 and int(got.get("dust", 0)) == g.mat("dust") - d0, "받은 재료 합 = 늘어난 재료")


func test_pick_marks_new() -> void:
	var w := _world()
	var it := _item(w, 2, "gloves", 20)
	w.loot.drops.append({"id": 77, "item": it, "pos": w.player.pos})
	w.loot._pick(w, 77)
	check(w.player.growth.bag.size() == 1 and bool(w.player.growth.bag[0].get("new", false)), "주운 장비 = 새로 주움 표시")


func test_compare_names_every_stat() -> void:
	# 비교 카드(끼면 ▲▼)에 날 이름(elite_dmg 같은)이 나오지 않게: 굴린 장비의 모든 능력치에 한글 이름이 있어야 함
	var w := _world()
	var missing := {}
	for sd in 160:
		var slot: String = Gear.SLOTS[sd % Gear.SLOTS.size()]
		var it := _item(w, 1 + sd % 4, slot, 100 + sd)
		for k: String in Gear.stats_of(it):
			var base_k := k.get_slice(":", 0)
			if base_k != "rank" and not ItemCard.STAT_NAMES.has(base_k):
				missing[base_k] = true
	check(missing.is_empty(), "이름 없는 능력치: %s" % str(missing.keys()))
