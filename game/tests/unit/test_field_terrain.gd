extends TestCase
## 들판 지형 높낮이 시험(g1.3.93, 성훈 님 12-20 「배경 컨셉과 아직 너무 부족」 ② 땅이 완전히 평평 —
## 시안 a08 절벽 · b01 s202 절벽 끝 요새와 안개 바다): 걷는 곳은 그대로 평지(게임 규칙 안 바뀜),
## 걷는 곳 밖만 솟고 꺼지며, 높은 절벽은 카메라 반대쪽(화면 위)에만, 야영지 서쪽은 낭떠러지.


func _terrain_view(id: String) -> MapView:
	var mv := MapView.new()
	mv.map = default_data().map(id)
	mv._build_distance()
	mv.compute_terrain()
	return mv


func test_walkable_stays_flat() -> void:
	var mv := _terrain_view("field_01")
	check(mv.terrain != null, "들판은 높낮이를 굽는다")
	var tr := mv.terrain
	var bad := 0
	var walk := 0
	for i in mv._dist.size():
		if mv._dist[i] == 0.0:
			walk += 1
			if absf(tr.hgt[i]) > 0.001:
				bad += 1
	check(walk > 1000, "걷는 칸이 있다(%d)" % walk)
	check(bad == 0, "걷는 칸은 모두 높이 0(%d칸 어긋남)" % bad)
	for p: Vector2 in [Vector2(-9.6, -9.8), Vector2(-14.0, -12.0), Vector2(-6.0, -48.0), Vector2(84.0, -50.0), Vector2(130.0, -108.0)]:
		near(tr.height_at(p), 0.0, 0.01, "걷는 자리 %s 높이 0" % p)
	mv.free()


func test_relief_exists() -> void:
	var mv := _terrain_view("field_01")
	var tr := mv.terrain
	var lo := 0.0
	var hi := 0.0
	for v in tr.hgt:
		lo = minf(lo, v)
		hi = maxf(hi, v)
	check(lo < -10.0, "낭떠러지가 있다(가장 낮은 곳 %.1fm)" % lo)
	check(hi > 6.0, "솟은 절벽이 있다(가장 높은 곳 %.1fm)" % hi)
	check(tr.height_at(Vector2(-40.0, -12.0)) < -5.0, "야영지 서쪽 담 밖은 낭떠러지(시안 b01 s202)")
	# g1.3.94 대심연 구덩이(abyss_edge 표식, 반지름 18): 가운데는 깊고, 전망 자리(걷는 곳)는 평지
	check(tr.height_at(Vector2(201.8, -149.5)) < -30.0, "대심연 구덩이 가운데가 깊다(%.1fm)" % tr.height_at(Vector2(201.8, -149.5)))
	near(tr.height_at(Vector2(213.8, -135.5)), 0.0, 0.3, "대심연 전망 자리는 평지(옆 칸과 섞인 값 0.3m 안)")
	mv.free()


func test_tall_cliffs_away_from_camera() -> void:
	# 높은 절벽(4m 넘게)이 걷는 곳의 카메라 쪽(남동, 화면 아래)에 서면 주인공을 가린다 — 거의 없어야 한다.
	var mv := _terrain_view("field_01")
	var tr := mv.terrain
	var tall := 0
	var facing_cam := 0
	for y in tr.h:
		for x in tr.w:
			var i := y * tr.w + x
			if tr.hgt[i] < 4.0 or mv._src[i] < 0:
				continue
			tall += 1
			var s := mv._src[i]
			var out := Vector2(x - s % tr.w, y - s / tr.w).normalized()
			if out.dot(FieldTerrain.CAM_DIR) > 0.5:
				facing_cam += 1
	check(tall > 50, "높은 절벽 칸이 있다(%d)" % tall)
	check(float(facing_cam) / float(maxi(tall, 1)) < 0.05, "높은 절벽이 카메라 쪽에 선 칸이 5%% 미만(%d/%d)" % [facing_cam, tall])
	mv.free()


func test_edge_band_gentle() -> void:
	# 걷는 곳 바로 옆(거리장 2m 칸)은 한 층(2.8m) 넘게 꺼지거나 솟지 않는다 — 발밑이 바로 절벽이 되지 않게.
	var mv := _terrain_view("field_01")
	var tr := mv.terrain
	var worst := 0.0
	for i in mv._dist.size():
		if mv._dist[i] > 0.0 and mv._dist[i] <= 2.01:
			worst = maxf(worst, absf(tr.hgt[i]))
	check(worst <= FieldTerrain.LEDGE + 0.01, "걷는 곳 옆 칸 높이 차 최대 %.2fm ≤ 한 층" % worst)
	mv.free()


func test_height_continuous() -> void:
	var mv := _terrain_view("field_01")
	var tr := mv.terrain
	var prev := tr.height_at(Vector2(-20.0, -12.0))
	var jump := 0.0
	for i in 60:
		var h := tr.height_at(Vector2(-20.0 - i * 0.5, -12.0))
		jump = maxf(jump, absf(h - prev))
		prev = h
	check(jump < 3.0, "0.5m 걸음마다 높이가 이어진다(최대 %.2fm)" % jump)
	mv.free()


func test_no_relief_elsewhere() -> void:
	var mv := _terrain_view("dungeon_01")
	check(mv.terrain == null, "지하는 높낮이 없음")
	mv.free()
	MapView.relief = false
	var flat := _terrain_view("field_01")
	MapView.relief = true
	check(flat.terrain == null, "relief 끄면 예전 평지")
	flat.free()
