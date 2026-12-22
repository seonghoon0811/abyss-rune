extends TestCase
## 하늬재 망명 성채(g1.3.208): 사람 사는 나라답게 서 있고, 적이 없고, 사람과 물건 때문에 길이 막히지 않는다.


func _hold() -> World:
	return World.new(default_data(), 3, "hanui_hold")


func test_no_enemies_and_all_zones_reachable() -> void:
	var w := _hold()
	eq(w.enemies.size(), 0, "성채 안팎에 적이 없다")
	for c: Vector2 in [Vector2(0, -50), Vector2(0, -12), Vector2(-42, 0), Vector2(34, 2), Vector2(0, 40), Vector2(-23, 38), Vector2(23, 38), Vector2(-23, -44), Vector2(23, -44)]:
		var at := Vector2((c.x - c.y) * 0.70711, -(c.x + c.y) * 0.70711)
		var goal := w.nav.resolve_target(at, w.player.pos, 4.0)
		check(goal != Vector2.INF, "화면 자리 %s 곁에 걸을 곳이 있다" % c)
		if goal == Vector2.INF:
			continue
		var p := w.nav.find_path(w.player.pos, goal)
		check(not p.is_empty() and p[p.size() - 1].distance_to(goal) < 0.8, "성문 밖에서 %s 까지 걸어간다" % c)


func test_people_fit_a_kingdom() -> void:
	var w := _hold()
	var people := 0
	var talkers := {}
	for pr in w.map.props:
		if str(pr["m"]) != "npc":
			continue
		people += 1
		check(not str(pr["anim"]) in ["sit_idle", "sit_talk"], "의자에 앉아 둘러모인 사람이 없다")
		if pr.has("talk"):
			talkers[str(pr["talk"])] = MapDef.marker_pos(pr)
	check(people >= 40, "화면에 보이는 사람 40명 이상: %d" % people)
	for who: String in ["reine", "oda"]:
		check(talkers.has(who), "%s에게 말을 걸 수 있다" % who)
		if talkers.has(who):
			var goal := w.nav.resolve_target(talkers[who], w.player.pos, 4.0)
			check(goal != Vector2.INF and goal.distance_to(talkers[who]) < 2.5, "%s 곁까지 다가갈 수 있다" % who)


func test_settle_mark() -> void:
	var w := _hold()
	var mk := w.map.markers_of("settle")
	eq(mk.size(), 1, "거점 표식 하나")
	var home := Vector2(float(mk[0]["home"][0]), float(mk[0]["home"][1]))
	check(w.nav.walkable(home), "쓰러졌을 때 일어나는 자리가 걷는 곳이다")
	check(w.places.in_light(w.map.spawn) == false and w.places.in_light(home), "담 안은 안전하고 길 끝은 밖이다")
