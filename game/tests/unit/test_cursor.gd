extends TestCase
## 마우스 커서(g1.3.218): 상태 고르기 · 그림이 상태마다 다르고 끝점이 실제 조각 끝에 있나 · 크기 · 누른 자리 표시가 끌 때 안 찍히나.


func test_state_order() -> void:
	eq(CursorArt.state_for(true, true, true, "npc", false), &"normal", "창 위 = 평소(밑에 있는 적·물건에 반응 안 함)")
	eq(CursorArt.state_for(false, true, true, "npc", true), &"enemy", "적이 먼저")
	eq(CursorArt.state_for(false, false, true, "door", true), &"pickup", "바닥 장비")
	eq(CursorArt.state_for(false, false, false, "npc", true), &"talk", "사람")
	eq(CursorArt.state_for(false, false, false, "door", false), &"open", "문은 못 걷는 자리에 있어도 열기")
	eq(CursorArt.state_for(false, false, false, "cache", true), &"open", "열어 보는 물건")
	eq(CursorArt.state_for(false, false, false, "herb", true), &"pickup", "약초")
	eq(CursorArt.state_for(false, false, false, "", true), &"normal", "빈 땅")
	eq(CursorArt.state_for(false, false, false, "", false), &"blocked", "못 가는 땅")


func test_sizes() -> void:
	eq(CursorArt.pixel_size(1080.0, 1), 50, "1080p 보통")
	check(CursorArt.pixel_size(2160.0, 1) == 100, "4K에서는 두 배(작아 보이지 않게)")
	for h: float in [480.0, 720.0, 1080.0, 1440.0, 2160.0, 4320.0]:
		var last := 0
		for i in CursorArt.SIZES.size():
			var px := CursorArt.pixel_size(h, i)
			check(px >= 24 and px <= 128 and px >= last, "크기 범위 %d(%d단계)" % [px, i])
			last = px


func test_art() -> void:
	var seen := {}
	for i in CursorArt.STATES.size():
		var img := CursorArt.image_of(i, 50)
		eq(img.get_size(), Vector2i(50, 50), "칸 크기")
		seen[hash(img.get_data())] = true
		var tip := Vector2i(CursorArt.TIP * 50.0)
		check(img.get_pixelv(tip + Vector2i.ONE).a > 0.6, "끝점 자리에 조각이 있음: %s" % CursorArt.STATES[i])
		check(img.get_pixel(0, 49).a < 0.2, "왼쪽 아래는 빈칸: %s" % CursorArt.STATES[i])
	eq(seen.size(), CursorArt.STATES.size(), "상태마다 다른 그림")


func test_marks_do_not_stamp_while_dragging() -> void:
	var m := GroundMarks.new()
	var goal := Vector2(4, 4)
	check(m.input(true, true, Vector2(1, 1), false, goal, true, 0.016), "누른 순간 새김")
	var n := 0
	for i in 60:
		n += int(m.input(false, true, Vector2(1 + i * 0.1, 1), false, goal, true, 0.016))
	eq(n, 0, "끌고 다니는 동안 안 찍힘")
	check(m.input(false, false, Vector2(7, 1), false, goal, true, 0.016), "오래 끌다 떼면 멈출 자리에 한 번")
	check(not m.input(false, false, Vector2(7, 1), false, goal, true, 0.016), "그 뒤로는 없음")
	m.input(true, true, Vector2(1, 1), false, goal, true, 0.016)
	check(not m.input(false, false, Vector2(1, 1), false, goal, true, 0.016), "짧게 누르면 처음 한 번뿐")
	for i in 60:
		m.tick(0.016, false, Vector2.ZERO, 0.0, false)
	for q in m._quads:
		check(not q.visible, "1초 안에 다 사라짐")
	m.free()


func test_marks_follow_slope() -> void:
	var m := GroundMarks.new()
	m.terrain_h = func(p: Vector2) -> float: return 2.0 + p.x * 0.5
	m.stamp(Vector2(2, 0), false)
	var b := m._quads[0].transform.basis
	check(b.y.normalized().dot(Vector3(-0.5, 1, 0).normalized()) > 0.999, "비탈에 붙음")
	near(m._quads[0].position.y, 3.05, 0.001, "비탈 높이")
	m.free()
