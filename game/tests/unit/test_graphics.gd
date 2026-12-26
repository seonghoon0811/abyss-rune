extends TestCase
## 그래픽 단계(g1.3.197 '최하' 추가): 저장된 번호는 그대로, 순서·자동 낮춤·발밑 그림자 규칙.


func test_order_and_lower() -> void:
	var g := Graphics.new()
	g.level = 2
	g.chosen = false
	var seen: Array[int] = []
	for i in 4:
		seen.append(g.level)
		g.lower()
	eq(seen, [2, 1, 0, Graphics.LOWEST], "상 → 중 → 하 → 최하")
	eq(g.level, Graphics.LOWEST, "맨 밑에서는 그대로")
	eq(g.stepped(1), 0, "최하 다음은 하")
	eq(g.stepped(-1), 2, "최하 앞은 상으로 돌아감")


func test_tables_cover_all_levels() -> void:
	for t: Array in [Graphics.PRESETS, Graphics.PRESETS_FP, Graphics.FP_NORMAL_BIAS, Graphics.LOD_PX]:
		eq(t.size(), Graphics.LEVELS.size(), "단계 수만큼 값이 있음")
	eq(Graphics.ORDER.size(), Graphics.LEVELS.size(), "순서에 모든 단계")


func test_squeeze_only_at_lowest() -> void:
	var g := Graphics.new()
	g.level = 0
	check(not g.squeeze_more(10.0), "하에서는 해상도를 더 줄이지 않는다")
	g.level = Graphics.LOWEST
	var full := g.render_scale(Vector2i(1920, 1080))
	check(not g.squeeze_more(55.0), "잘 돌면 그대로")
	check(g.squeeze_more(20.0) and g.squeeze_more(20.0), "느리면 두 번까지 줄인다")
	check(not g.squeeze_more(20.0), "그 뒤로는 그대로")
	check(g.render_scale(Vector2i(1920, 1080)) < full, "3D 해상도가 줄어 있다")
