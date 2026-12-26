extends TestCase
## 적 공격이 닿는 길(g1.3.235): 밀려오는 벽은 빈틈으로 비킬 수 있고 한 번만 맞히며, 늦게 터지는 것은 그만큼 늦게 판정한다.

const WALL := {"shape": "wall", "center": Vector2.ZERO, "dir": Vector2.RIGHT, "length": 14.0, "width": 12.0, "thick": 0.8,
	"speed": 6.0, "gaps": [-3.0, 2.0], "gap_w": 2.6}


func test_wall_hits_front_only_and_spares_gaps() -> void:
	check(World.wall_hits(WALL, 5.0, 5.1, Vector2(5.0, 0.0), 0.4), "앞면이 닿은 자리")
	check(not World.wall_hits(WALL, 5.0, 5.1, Vector2(7.0, 0.0), 0.4), "아직 안 온 자리")
	check(not World.wall_hits(WALL, 5.0, 5.1, Vector2(3.0, 0.0), 0.4), "이미 지나간 자리")
	check(not World.wall_hits(WALL, 5.0, 5.1, Vector2(5.0, 2.0), 0.4), "빈틈 가운데")
	check(not World.wall_hits(WALL, 5.0, 5.1, Vector2(5.0, -3.9), 0.4), "빈틈 가장자리")
	check(not World.wall_hits(WALL, 5.0, 5.1, Vector2(5.0, 6.6), 0.4), "벽 끝 바깥")


func test_wall_parts_leave_the_gaps_open() -> void:
	var parts := TelegraphFx.wall_parts(WALL)
	eq(parts.size(), 3, "빈틈 둘 → 토막 셋")
	for p: Array in parts:
		for g: float in WALL["gaps"]:
			check(absf(float(p[0]) - g) >= float(p[1]) * 0.5 + 1.29, "토막이 빈틈을 침범하지 않음")


## 하늘로 뛰어 사라진 적은 떨어질 자리를 그림자로 알린다. 몸짓으로만 알리던 짐승도 몸이 안 보이는 동안은 그렇다(g1.3.841).
func test_falling_foes_cast_a_shadow() -> void:
	var nd := default_data().section("named")
	var f: Dictionary = (nd["foes"]["beast_cliff"] as Dictionary)
	var e := Enemy.new()
	e.setup("beast_alpha", (default_data().section("enemies")["beast_alpha"] as Dictionary).merged(f, true), Vector2.ZERO)
	var pl := Player.new(default_data())
	pl.pos = Vector2(4, 0)
	e.move = nd["moves"]["cv_sky"]
	var st: Array = e.move["strikes"]
	eq(e.call("_order", st[0], pl)["tell"], "fall", "떨어지는 판정")
	eq(e.call("_order", st[1], pl)["tell"], "", "뒤이어 튀는 돌")


func test_order_carries_the_reach() -> void:
	var e := Enemy.new()
	e.setup("husk", default_data().section("enemies")["husk"], Vector2.ZERO)
	var pl := Player.new(default_data())
	pl.pos = Vector2(4, 0)
	var o: Dictionary = e.call("_order", {"t": 1.0, "lead": 0.8, "fuse": 1.0, "shape": "circle", "on": "player", "r": 2.0}, pl)
	near(float(o["delay"]), float(o["land"]) + float(o["fuse"]), 0.001, "늦게 터짐 = 박히는 시간 + 심지")
	o = e.call("_order", {"t": 1.0, "lead": 1.1, "shape": "circle", "on": "player", "r": 2.0, "sky": {"what": "bone"}}, pl)
	eq(o["center"], pl.pos, "내 자리에 떨어짐")
	check(o.has("sky"), "화면에 하늘 길이 전해짐")
	var ring := {"t": 1.0, "lead": 0.8, "shape": "circle", "on": "pin", "at": 3.0, "r": 1.0}
	var a: Vector2 = e.call("_order", ring, pl)["center"]
	pl.pos += Vector2(2, 1)
	eq(e.call("_order", ring, pl)["center"], a, "가두는 고리는 처음 선 자리에 굳는다")


func test_body_tell_draws_nothing_on_the_ground() -> void:
	var f := TelegraphFx.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(f)
	f.order(1, {"shape": "circle", "center": Vector2.ZERO, "dir": Vector2.RIGHT, "r": 2.0, "fx": "slam", "tell": "body"}, 0.6)
	eq(f.active(), 0, "몸짓으로만 알림")
	f.free()


## 하늘에서 떨어지는 것은 그림자를 읽을 시간이 있어야 한다.
func test_sky_strikes_give_a_second() -> void:
	var moves: Dictionary = default_data().section("boss")["moves"]
	var n := 0
	for id: String in moves:
		for st: Dictionary in moves[id].get("strikes", []):
			if st.has("sky") or st.has("under"):
				n += 1
				check(float(st["lead"]) >= 1.0, "%s 예고 1초 이상" % id)
	check(n > 0, "하늘·땅속 기술이 있음")
