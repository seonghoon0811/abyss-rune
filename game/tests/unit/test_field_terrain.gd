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


func test_giant_keep() -> void:
	# g1.3.95 무너진 성(시안 a05, giant_keep 표식): 발자국은 막히고 땅은 평평, 앞마당은 성 앞 1m 남짓까지 걷는 곳,
	# 성 둘레에는 바깥 숲·큰 바위가 서지 않는다(낮은 것만).
	var mv := _terrain_view("field_01")
	var lm: Dictionary = {}
	for l: Dictionary in mv.map.landmarks:
		if str(l.get("look", "")) == "giant_keep":
			lm = l
	check(not lm.is_empty(), "들판에 무너진 성 표식이 있다")
	var c := Vector2(float(lm["at"][0]), float(lm["at"][1]))
	var half := Vector2(float(lm["size"][0]), float(lm["size"][1])) * 0.5
	for k: Vector2 in [Vector2(0, 0), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-0.5, 0), Vector2(0.5, 0)]:
		var p := c + half * k * 0.95
		near(mv.terrain.height_at(p), 0.0, 0.05, "성 발자국 %s 땅 높이 0" % p)
		check(not mv.map.walkable_exact(p), "성 발자국 %s은 못 걷는다" % p)
	check(mv.map.walkable_exact(Vector2(92.0, -95.6)), "앞마당: 성 정면 앞까지 걷는다")
	check(mv.map.walkable_exact(Vector2(80.0, -96.0)), "앞마당 서쪽 끝(작은 탑 앞)")
	check(mv._in_keep(c, 0.0) and mv._in_keep(c + Vector2(half.x + 2.0, 0), 2.5), "성 둘레 판정")
	check(not mv._in_keep(Vector2(84.0, -50.0), 8.0), "성벽 문 마당은 성 둘레 아님")
	# 뒤(화면 위·북서)에 걷는 곳이 있으면 18m 탑이 주인공을 가린다 — 큰 탑 북서 14m 띠는 걷는 곳 없음
	var keep := c + Vector2(7.5, 0)
	var nw := Vector2(-0.7071, -0.7071)
	var side := Vector2(0.7071, -0.7071)
	var hit := 0
	for s in range(5, 15):
		for o in range(-4, 5):
			if mv.map.walkable_exact(keep + nw * float(s) + side * float(o)):
				hit += 1
	check(hit == 0, "큰 탑 뒤(북서) 가림 띠에 걷는 곳 없음(%d)" % hit)
	mv.free()


func test_ore_cliff() -> void:
	# g1.3.97 광맥 절벽(시안 a08, ore_cliff 표식): 두 광산 길 사이 솟은 땅의 바위 기둥 무더기. 발자국 안은 걷는 곳이 아니고,
	# 두 길은 그대로 걷는다. 벽이 화면 위(북서)로 뻗어 걷는 곳을 덮지 않게 — 발자국 북서 6m 띠(12m 벽의 그림자 몫)에 걷는 곳 없음.
	var mv := _terrain_view("field_01")
	var lm: Dictionary = {}
	for l: Dictionary in mv.map.landmarks:
		if str(l.get("look", "")) == "ore_cliff":
			lm = l
	check(not lm.is_empty(), "들판에 광맥 절벽 표식이 있다")
	var c := Vector2(float(lm["at"][0]), float(lm["at"][1]))
	var half := Vector2(float(lm["size"][0]), float(lm["size"][1])) * 0.5
	var inside := 0
	var shadow := 0
	var nw := Vector2(-0.7071, -0.7071)
	for ix in range(-3, 4):
		for iy in range(-6, 7):
			var p := c + Vector2(half.x * float(ix) / 3.0, half.y * float(iy) / 6.0) * 0.9
			if mv.map.walkable_exact(p):
				inside += 1
			for s in range(1, 7):
				if mv.map.walkable_exact(p + nw * float(s)):
					shadow += 1
	check(inside == 0, "절벽 발자국 안에 걷는 곳 없음(%d)" % inside)
	check(shadow == 0, "절벽 북서 6m 띠(화면 위로 뻗는 벽 몫)에 걷는 곳 없음(%d)" % shadow)
	for q: Vector2 in [Vector2(62.0, 20.0), Vector2(58.0, 8.0), Vector2(62.5, 33.0), Vector2(50.0, 42.0), Vector2(43.5, 38.5)]:
		check(mv.map.walkable_exact(q), "광산 길 %s 그대로 걷는다" % q)
	check(mv._in_keep(c, 0.0) and not mv._in_keep(Vector2(65.0, 49.0), 2.5), "절벽 둘레 판정(광산 마당은 아님)")
	var kit := EnvKit.new()
	check(kit.aabb("ore_cliff").size.y > 30.0, "기둥 무더기 높이(밑 -8m 포함) %.1f" % kit.aabb("ore_cliff").size.y)
	mv.free()


func test_giant_trees() -> void:
	# g1.3.96 이끼 낀 거목(시안 a02, giant_tree 표식): 빛 결정 숲에 여럿, 줄기는 막히고, 뿌리 끝까지 땅은 평평(뿌리가 뜨거나 묻히지 않게),
	# 숲길·빈터는 그대로 걷는다(뿌리 끝만 길가에 닿음).
	var mv := _terrain_view("field_01")
	var trees: Array[Dictionary] = []
	for l: Dictionary in mv.map.landmarks:
		if str(l.get("look", "")) == "giant_tree":
			trees.append(l)
	check(trees.size() >= 5, "빛 결정 숲에 거목이 다섯 넘게(%d)" % trees.size())
	for l in trees:
		var c := Vector2(float(l["at"][0]), float(l["at"][1]))
		check(str(l.get("model", "")).begins_with("giant_tree_"), "거목 모델 이름 %s" % l.get("id"))
		check(not mv.map.walkable_exact(c), "거목 줄기 %s는 못 걷는다" % c)
		for k in 8:
			var p := c + Vector2.from_angle(TAU * float(k) / 8.0) * (MapView.TREE_ROOTS - 0.5)
			near(mv.terrain.height_at(p), 0.0, 0.08, "거목 %s 뿌리 끝 %s 땅 높이 0" % [c, p])
		check(mv._in_tree(c + Vector2(MapView.TREE_ROOTS - 1.0, 0), 0.0), "뿌리 자리 판정")
	check(mv.map.walkable_exact(Vector2(-12.0, -54.0)), "빈터 가운데는 그대로 걷는다")
	check(mv.map.walkable_exact(Vector2(-4.6, -35.0)), "북문 숲길은 그대로 걷는다")
	check(not mv._in_tree(Vector2(-12.0, -54.0), 0.0), "빈터 가운데는 뿌리 자리 아님")
	mv.free()
