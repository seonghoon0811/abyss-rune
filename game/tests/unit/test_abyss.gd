extends TestCase
## 대심연 모래의 왕국 시험 구간(기획서 20): 길이 이어지는가 · 창을 끄면 그 거리의 40%가 잠드는가.


func _world() -> World:
	var w := World.new(default_data(), 1, "abyss_01")
	w.spawn_enabled = false
	w.enemies.clear()
	return w


func _night(w: World) -> int:
	for i in 10:
		w.add_enemy("husk", Vector2(17.0 + i * 1.6, 14.0))
	return AbyssRule.window_off(w, "alley")


func test_road_door_to_ledge() -> void:
	var w := _world()
	for id: String in ["w_first"]:
		check(w.inter.index_of(id) >= 0, "창이 지도에 있다")
	var stops := [Vector2(41.5, 40), Vector2(52, 28), Vector2(50, 14), Vector2(33.6, 13.2), Vector2(9.5, 17.8), Vector2(6, -10), Vector2(2, -31)]
	for i in stops.size() - 1:
		check(not w.nav.find_path(stops[i], stops[i + 1]).is_empty(), "길이 이어진다 %d → %d" % [i, i + 1])


func test_quiet_until_the_street() -> void:
	var w := _world()
	for p: Vector2 in [Vector2(43, 40), Vector2(52, 28), Vector2(50, 14), Vector2(2, -31)]:
		var z := w.map.zone_at(p)
		check(z.is_empty() or bool(z.get("camp", false)), "고요한 자리에는 적이 나지 않는다 %s" % p)


func test_window_sleeps_two_of_five() -> void:
	var w := _world()
	check(_night(w) == 4, "열 가운데 넷이 잠든다")
	for e in w.enemies:
		check(e.aggro <= AbyssRule.NIGHT_AGGRO, "밤에는 가까이 와야 알아챈다")
		if e.asleep:
			check(e.exp_value == 0, "잠든 적은 아무것도 남기지 않는다")


func test_sleeper_wakes_only_when_hit() -> void:
	var w := _world()
	_night(w)
	var s: Enemy
	for e in w.enemies:
		if e.asleep:
			s = e
			break
	w.player.place(s.pos + Vector2(0, 2.0))
	for i in 120:
		w.step(PlayerCmd.new())
	check(s.asleep and s.state == Enemy.State.IDLE, "곁에 서 있어도 자고 있다")
	s.take_hit(1.0, Vector2.DOWN, 0.0)
	check(not s.asleep, "맞으면 깬다")
