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
	# g1.3.99(6단계 월드 설계안 v2): 들판엔 벼랑·낭떠러지·대심연 구덩이가 없다 — 둔덕·언덕과 얕게 꺼진 땅만.
	var mv := _terrain_view("field_01")
	var tr := mv.terrain
	var lo := 0.0
	var hi := 0.0
	var sinks: Array[Vector3] = []   # g1.3.126 꺼진 구멍(지하 필드로 내려가는 곳)은 일부러 판 구덩이 — 빼고 잰다
	for l: Dictionary in mv.map.landmarks:
		if str(l.get("look", "")) == "sinkhole":
			sinks.append(Vector3(float(l["at"][0]), float(l["at"][1]), float(l["r"]) * 1.3 + 2.0))
	for i in tr.hgt.size():
		var v := tr.hgt[i]
		var p := tr.origin + (Vector2(i % tr.w, i / tr.w) + Vector2(0.5, 0.5)) * FieldTerrain.CELL
		var in_sink := false
		for sk: Vector3 in sinks:
			if p.distance_to(Vector2(sk.x, sk.y)) < sk.z:
				in_sink = true
		if in_sink:
			continue
		lo = minf(lo, v)
		hi = maxf(hi, v)
	check(sinks.size() == 2, "꺼진 구멍 둘 — 가라앉은 마을·발굴 갱(g1.3.163 광산은 갱구로)(%d)" % sinks.size())
	check(lo > -3.0, "낭떠러지가 없다(가장 낮은 곳 %.1fm)" % lo)
	check(lo < -0.3, "얕게 꺼진 땅은 있다(%.1fm)" % lo)
	check(hi > 4.0, "솟은 언덕이 있다(가장 높은 곳 %.1fm)" % hi)
	check(hi < 9.0, "높은 절벽은 없다(가장 높은 곳 %.1fm)" % hi)
	check(tr.height_at(Vector2(-40.0, -12.0)) > -1.0, "야영지 서쪽 담 밖은 낭떠러지가 아님(%.1fm)" % tr.height_at(Vector2(-40.0, -12.0)))
	check(not tr.deep_drops(), "안개 바다를 깔 깊은 낭떠러지 없음")
	for l: Dictionary in mv.map.landmarks:
		check(str(l.get("look", "")) != "abyss_edge", "지상에 대심연 가장자리 없음")
	mv.free()


func test_tall_cliffs_away_from_camera() -> void:
	# 높은 언덕(3m 넘게, g1.3.99 전엔 절벽 4m)이 걷는 곳의 카메라 쪽(남동, 화면 아래)에 서면 주인공을 가린다 — 거의 없어야 한다.
	var mv := _terrain_view("field_01")
	var tr := mv.terrain
	var tall := 0
	var facing_cam := 0
	for y in tr.h:
		for x in tr.w:
			var i := y * tr.w + x
			if tr.hgt[i] < 3.0 or mv._src[i] < 0:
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
	for q: Vector2 in [Vector2(62.0, 20.0), Vector2(58.0, 8.0), Vector2(62.5, 33.0), Vector2(60.0, 47.0)]:
		check(mv.map.walkable_exact(q), "광산 길 %s 그대로 걷는다" % q)
	check(mv._in_keep(c, 0.0) and not mv._in_keep(Vector2(65.0, 49.0), 2.5), "절벽 둘레 판정(광산 마당은 아님)")
	var kit := EnvKit.new()
	check(kit.aabb("ore_cliff").size.y > 30.0, "기둥 무더기 높이(밑 -8m 포함) %.1f" % kit.aabb("ore_cliff").size.y)
	mv.free()


func test_no_forest_in_field() -> void:
	# g1.3.99(6단계 월드 설계안 v2 · 성훈 님 12-21 「야영지 위가 바로 숲 — 이상함」): 빛 결정 숲·거목·봉인된 균열은 들판(R1)에서 빠지고
	# 북문 밖은 버려진 밭 → 숲 어귀(막힌 관문). 길·빈터 모양은 그대로 걷는다.
	var mv := _terrain_view("field_01")
	for l: Dictionary in mv.map.landmarks:
		check(str(l.get("look", "")) != "giant_tree", "들판에 거목 없음(빛 결정 숲으로 옮김) %s" % l.get("id"))
	var names: Array[String] = []
	for z: Dictionary in mv.map.zones:
		names.append(str(z.get("name", "")))
		check(str(z.get("faction", "")) != "rift", "지상 구역에 뒤틀린 것(작은 심연) 세력 없음 %s" % z.get("name"))
	check(not names.has("빛 결정 숲") and not names.has("봉인된 균열") and not names.has("대심연 가장자리"), "들판 구역 이름 %s" % [names])
	check(names.has("북쪽 밭둑") and names.has("숲 어귀"), "북문 밖 구역 = 북쪽 밭둑 · 숲 어귀")
	check(mv.map.walkable_exact(Vector2(-12.0, -54.0)), "밭 가운데는 그대로 걷는다")
	check(mv.map.walkable_exact(Vector2(-4.6, -35.0)), "북문 길은 그대로 걷는다")
	check(not mv.map.walkable_exact(Vector2(-9.0, -108.0)), "숲 어귀 관문 너머는 아직 못 간다")
	mv.free()


## 물·얼음은 높낮이 땅과 따로 깔린다(g1.3.661): 던전에서 통째로 빠져 있던 것이 되풀이되지 않게.
func test_floods_are_laid_in_dungeons() -> void:
	for id: String in ["aqueduct_01", "cistern_01", "dungeon_01"]:
		var mv := MapView.new()
		var steps := mv.build_steps(default_data().map(id), null)
		check(steps.has(Callable(mv, "_build_floods")), id + ": 짓는 차례에 물·얼음 깔기가 있다")
		check(not mv.map.floods.is_empty(), id + ": 지도에 고인 것이 적혀 있다")
		mv._build_floods()
		check(mv.find_children("*", "MeshInstance3D", true, false).size() > 0, id + ": 물·얼음 판이 놓인다")
		mv.free()
