extends TestCase
## 막힌 자리(돌무더기·담 틈)에 떨어진 장비도 곁에서 G를 누르면 줍는다(g1.3.305).


func test_drop_in_wall_can_be_picked() -> void:
	var w := World.new(default_data(), 1, "field_01")
	w.enemies.clear()
	var tried := 0
	for k in 400:
		var a := w.player.pos + Vector2.from_angle(k * 0.7) * (3.0 + k * 0.08)
		if w.nav.walkable(a):
			continue
		var near := w.nav.nearest_walkable(a, 3.0)
		if near == Vector2.INF or near.distance_to(a) < 1.4 or near.distance_to(a) > 2.6:
			continue
		tried += 1
		w.loot.drops.clear()
		w.loot.drops.append({"id": 900 + k, "pos": a, "t": 60.0, "item": {"name": "시험", "grade": 0, "slot": "ring"}})
		w.player.place(near)
		var cmd := PlayerCmd.new()
		cmd.cursor = a
		cmd.presses[&"interact"] = true
		for i in 60:
			w.step(cmd)
			cmd.clear_presses()
		check(w.loot.drops.is_empty(), "막힌 자리 %s 물건을 %.1fm 곁에서 주움" % [a, near.distance_to(a)])
		if tried >= 6:
			break
	check(tried >= 3, "막힌 자리 물건 %d개로 시험" % tried)


## 짐이 가득 찼을 때 발밑의 못 줍는 물건이 G를 가로채면, 곁의 주검·상자·종을 끝내 쓸 수 없었다(g1.3.327).
func test_full_bag_does_not_swallow_the_key() -> void:
	var w := World.new(default_data(), 1, "monastery_01")
	var it: Dictionary = w.inter.items[w.inter.index_of("m_tent_rem")]
	w.player.place(w.nav.nearest_walkable((it["pos"] as Vector2) + Vector2(1.2, 0.0), 2.0))
	var g := w.player.growth
	while g.bag_add({"name": "시험", "grade": 0, "slot": "ring"}):
		pass
	w.loot.drops.append({"id": 900, "pos": w.player.pos, "t": 600.0, "item": {"name": "시험", "grade": 0, "slot": "ring"}})
	var cmd := PlayerCmd.new()
	cmd.presses[&"interact"] = true
	for i in 240:
		w.step(cmd)
		cmd.clear_presses()
	check(w.inter.is_done(it), "짐이 차도 곁의 주검은 뒤진다")
	eq(w.loot.drops.size(), 1, "못 주운 물건은 그대로 있다")
