extends TestCase
## 외성 보루의 교대 나팔(g1.3.328, Watch): 울림 · 교대 문 · 자리 바꿈 · 사람이 분 나팔 · 엉킴 · 엎드림 · 떨어짐 · 봉화 · 끝.


func _world(id: String) -> World:
	World.spawn_default = true
	var w := World.new(default_data(), 5, id)
	World.spawn_default = false
	w.auto_on = false
	w.player.set_level(17, 0.0)
	w.player.hp_max = 1e7
	w.player.hp = 1e7
	return w


func _run(w: World, sec: float) -> void:
	var cmd := PlayerCmd.new()
	for i in roundi(sec / w.dt):
		w.step(cmd)


func _guards(w: World, near: Vector2, r: float) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for e in w.enemies:
		if e.faction == Watch.GUARD and e.state != Enemy.State.DEAD and e.pos.distance_to(near) < r:
			out.append(e)
	return out


func test_horn_opens_doors_and_moves_the_guard() -> void:
	var w := _world("bulwark_02")
	var at := MapDef.marker_pos(w.map.markers_of("muster")[0])
	w.player.place(w.nav.nearest_walkable(at + Vector2(0, 14), 6.0))
	_run(w, 0.2)
	var dr := w.door_by_id("w_muster")
	check(not w.door_open(dr), "나팔이 울리기 전에는 교대 문이 닫혀 있다")
	check(w.door_blocked_by(dr, w.player.pos) != "", "손으로는 못 연다")
	w.watch.left = 0.05
	_run(w, 0.3)
	check(w.door_open(dr), "나팔이 울리면 교대 문이 열린다")
	var marching := 0
	for e in w.active:
		if e.faction == Watch.GUARD and e.rank in ["normal", "elite"]:
			check(e.stowed, "행진하는 동안은 방패를 들지 않는다")
			marching += 1 if e.duty == "march" else 0
	check(marching >= 6, "가까운 근무조가 움직인다(%d명)" % marching)
	_run(w, w.watch.march_time(w) + 0.5)
	for e in w.enemies:
		if e.faction == Watch.GUARD and e.duty == "march":
			check(false, "행진이 끝나면 새 자리를 지킨다")
			break
	near(w.watch.left, 60.0 - w.watch.march_time(w) - 0.7, 0.6, "다음 교대는 60초 뒤")


func test_blowing_the_horn_brings_the_next_shift() -> void:
	var w := _world("bulwark_02")
	var h := w.inter.items[w.inter.index_of("horn_yard")]
	w.player.place(w.nav.nearest_walkable((h["pos"] as Vector2) + Vector2(1.6, 0), 4.0))
	_run(w, 0.1)
	var n := w.enemies.size()
	check(w.watch.blocked(w, "horn_yard") == "", "나팔을 불 수 있다")
	w.watch.blow(w, "horn_yard", h["pos"])
	check(w.enemies.size() > n, "막사에서 다음 조가 나온다")
	check(w.watch.blocked(w, "horn_yard") != "", "같은 나팔은 울림이 남은 동안 못 분다")
	var n2 := w.enemies.size()
	w.watch.blow(w, "horn_br_w", h["pos"])
	check(w.enemies.size() == n2, "두 나팔이 엇갈리면 새 조가 나오지 않는다")
	var stuck := 0
	for e in w.active:
		stuck += 1 if e.duty == "stand" else 0
	check(stuck > 0, "행렬이 엉켜 선다")


func test_raiders_cower_and_named_do_not() -> void:
	var w := _world("bulwark_01")
	w.player.place(w.nav.nearest_walkable(MapDef.marker_pos(_mk(w, "n_bw_rok")) + Vector2(0, 12), 5.0))
	_run(w, 0.1)
	w.watch._sound(w, false, Vector2.INF)
	var low := 0
	for e in w.active:
		if e.faction == Watch.RAID:
			low += 1 if e.duty == "cower" else 0
			check(e.rank != "named" or e.duty == "", "이름 있는 적은 엎드리지 않는다")
	check(low > 3, "약탈단이 엎드린다(%d명)" % low)
	_run(w, 3.5)
	for e in w.enemies:
		check(e.duty != "cower", "3초 뒤에는 다시 일어선다")


func test_tower_guards_fall_into_the_yard() -> void:
	var w := _world("bulwark_02")
	var d: Array = w.map.watch["drop"]
	var hole := Vector2(float(d[0]), float(d[1]))
	w.player.place(w.nav.nearest_walkable(hole + Vector2.from_angle(1.2) * 13.0, 6.0))
	for i in 5:
		w.add_enemy("garrison_husk", w.nav.nearest_walkable(hole + Vector2.from_angle(float(i)) * 9.0, 4.0)).faction = Watch.GUARD
	_run(w, 0.1)
	w.watch._sound(w, false, Vector2.INF)
	_run(w, 7.0)
	check(w.watch.fallen > 0, "망루의 병사가 없는 바닥으로 걸어 들어간다")
	var n := w.watch.fallen
	w.load_map("bulwark_01")
	var land: Array = w.map.watch["land"]
	check(_guards(w, Vector2(float(land[0]), float(land[1])), 8.0).size() >= mini(n, 3), "떨어진 병사는 아래 마당에 선다")
	check(w.watch.fallen == 0, "한 번만 센다")


func test_beacon_truce_and_the_end_of_the_watch() -> void:
	var w := _world("bulwark_02")
	w.set_flag("bulwark_beacon")
	_run(w, 0.1)
	check(w.watch.truce_t > 50.0, "봉화를 켜면 한동안 쉰다")
	var g: Enemy = null
	for e in w.enemies:
		if e.faction == Watch.GUARD and e.rank == "normal":
			g = e
			break
	check(w.watch.holds_back(g), "수비대가 먼저 덤비지 않는다")
	w.set_flag("bulwark_boss")
	_run(w, 0.1)
	for e in w.enemies:
		if e.faction == Watch.GUARD:
			check(not e.targetable(), "교대가 끝나면 무기를 내려놓고 떠난다")
			break


func test_every_way_is_open() -> void:
	# 문이 열리고 조건이 켜지면 표식까지 모두 걸어서 닿는다(문을 닫은 채로는 나팔·지름길 규칙이 막는다)
	for id: String in ["bulwark_01", "bulwark_02", "bulwark_03"]:
		var w := _world(id)
		check(w.map.errors.is_empty(), "%s 지도 오류 %s" % [id, w.map.errors])
		w.set_flag("bulwark_watch")
		var left := w.map.doors.duplicate()
		for turn in left.size():   # 빗장이 걸린 쪽에 걸어서 닿을 때만 그 문을 연다(나팔 문은 저절로)
			for dr: Dictionary in left.duplicate():
				var from := MapShape._vec(dr["from"], "", PackedStringArray()) if dr.has("from") else w.map.spawn
				if w.nav.path_length(w.map.spawn, w.nav.nearest_walkable(from, 2.0)) >= 0.0 or from == w.map.spawn:
					if dr.has("from"):
						check(w.door_blocked_by(dr, from) == "", "%s/%s: 빗장 쪽에서 손으로 연다" % [id, dr["id"]])
					w.open_door(str(dr["id"]))
					left.erase(dr)
		check(left.is_empty(), "%s: 못 여는 문 %s" % [id, left])
		for mk in w.map.markers:
			if str(mk["type"]) in ["horn", "muster", "exit", "lamp", "reward", "interact"]:
				var g := w.nav.nearest_walkable(MapDef.marker_pos(mk), 3.5)
				check(g != Vector2.INF and w.nav.path_length(w.map.spawn, g) >= 0.0, "%s: %s에 못 간다" % [id, mk["id"]])


func test_first_way_up_needs_one_horn() -> void:
	# 아래 지도: 교대 문을 하나도 안 열고도 마당 나팔까지는 가고, 병영은 문이 열려야 간다
	var w := _world("bulwark_01")
	var reach := func(id: String) -> bool:
		return w.nav.path_length(w.map.spawn, w.nav.nearest_walkable(MapDef.marker_pos(_mk(w, id)), 3.5)) >= 0.0
	check(reach.call("horn_court"), "마당 나팔까지 걸어서 간다")
	check(not reach.call("up_stair"), "병영 계단은 처음엔 막혀 있다")
	w.watch._sound(w, false, Vector2.INF)
	check(reach.call("up_stair"), "나팔이 울리면 병영 계단에 닿는다")


func _mk(w: World, id: String) -> Dictionary:
	for m in w.map.markers:
		if str(m.get("id", "")) == id:
			return m
	return {}


## 드랄을 이긴 뒤에는 나팔이 멎는다 — 그 전에 안 가 본 방도 교대 문이 열린 채라 들어갈 수 있어야 한다.
func test_doors_stay_open_after_the_watch_ends() -> void:
	var w := World.new(default_data(), 3, "bulwark_01")
	w.set_flag("bulwark_boss")
	for id: String in ["bulwark_01", "bulwark_02", "bulwark_03"]:
		w.load_map(id)
		for dr in w.map.doors:
			if str(dr["kind"]) == "watch":
				check(w.door_open(dr), "%s: %s 열려 있음" % [id, dr["id"]])
