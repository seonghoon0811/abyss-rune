extends TestCase
## 땅 덮개 시험(g1.3.98, 성훈 님 12-20 「배경 컨셉과 아직 너무 부족」 ④ 땅 덮개 한 장 흙 —
## 시안 a01 누렇게 시든 풀 들판 · a02 이끼 숲 바닥 · a08 광산 자갈): 구역마다 덮개 무게가 맞게 굽히고(구역 경계는 흐림),
## 야영지 마당은 덮개 없이 다진 흙, 지하 바닥은 덮개를 안 쓰고, 바닥·지형 메시 꼭짓점 색에 무게가 실린다.


func _view(id: String) -> MapView:
	var mv := MapView.new()
	mv.map = default_data().map(id)
	mv._build_distance()
	return mv


func test_cover_by_region() -> void:
	var mv := _view("field_01")
	check(mv._cover_w.size() == mv._dist_w * mv._dist_h, "들판은 덮개 무게를 굽는다(%d칸)" % mv._cover_w.size())
	# [자리, 덮개 번호(0 풀 · 1 이끼 · 2 자갈 · -1 없음), 이름]
	var cases := [
		[Vector2(25.0, -24.0), 0, "무너진 초소 들판"],
		[Vector2(95.0, -72.0), 0, "성벽 북쪽 풀밭"],
		[Vector2(-11.0, -53.0), 0, "북쪽 밭둑"],   # g1.3.99: 빛 결정 숲은 R2로 — 북문 밖은 밭
		[Vector2(-8.0, -90.0), 0, "숲 어귀"],
		[Vector2(65.0, 49.0), 2, "광산 입구"],
		[Vector2(212.0, -90.0), 2, "고대 유적 발굴지"],
		[Vector2(-14.0, -12.0), -1, "야영지 마당"],
	]
	for c: Array in cases:
		var w := mv.cover_at(c[0])
		var ch := [w.r, w.g, w.b]
		if int(c[1]) < 0:
			check(w.r + w.g + w.b < 0.05, "%s는 덮개 없음(%s)" % [c[2], w])
		else:
			check(float(ch[int(c[1])]) > 0.9, "%s 덮개 %s 무게 > 0.9(%s)" % [c[2], MapView.COVERS[int(c[1]) + 1], w])
	# 구역 경계는 흐린다: 걷는 곳 밖 지형도 가장 가까운 구역 덮개를 받는다(광산 둘레 땅 = 자갈)
	var out := mv.cover_at(Vector2(72.0, 56.0))
	check(out.b > 0.5, "광산 입구 바깥 땅도 자갈(%s)" % out)
	var mixed := 0
	for w: Color in mv._cover_w:
		var s := w.r + w.g + w.b
		if s > 0.05 and maxf(w.r, maxf(w.g, w.b)) < 0.95:
			mixed += 1
	check(mixed > 50, "구역 경계에 섞인 칸이 있다(%d)" % mixed)
	mv.free()


func test_meshes_carry_cover() -> void:
	var mv := _view("field_01")
	mv.compute_terrain()
	mv.terrain.cover = mv._cover_w
	var mis := mv.terrain.build_meshes(24.0, StandardMaterial3D.new())
	check(mis.size() > 0, "지형 조각이 있다")
	var green := 0
	for mi in mis:
		var arr := (mi.mesh as ArrayMesh).surface_get_arrays(0)
		var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		check(cols.size() == (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), "지형 꼭짓점마다 덮개 색")
		for c in cols:
			if c.b > 0.5:
				green += 1
		mi.free()
	check(green > 100, "지형 꼭짓점에 자갈 무게가 실림(%d)" % green)
	# 바닥: 풀 구역 바닥 메시 꼭짓점 색 g(= 풀 무게)가 1 가까이, r는 모양 안쪽 정도 그대로
	mv._build_ground()
	var grass_v := 0
	for n in mv.get_children():
		var mi := n as MeshInstance3D
		if mi == null or not (mi.mesh is ArrayMesh):
			continue
		var cols: PackedColorArray = (mi.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		for c in cols:
			if c.g > 0.9 and c.r > 0.99:
				grass_v += 1
	check(grass_v > 1000, "들판 바닥 꼭짓점에 풀 무게(%d)" % grass_v)
	mv.free()


func test_materials() -> void:
	var kit := EnvKit.new()
	var g := kit.ground("grass", "solid")
	near(float(g.get_shader_parameter("cover")), float(EnvKit.GROUND["grass"]["cover"]), 0.001, "풀밭 바닥 덮는 양")
	check(g.get_shader_parameter("grass_alb") != null, "풀 덮개 질감이 들어감")
	var t := kit.ground("trail", "edge")
	check(float(t.get_shader_parameter("cover")) < 0.1 and float(t.get_shader_parameter("cover_rim")) > 0.5,
		"흙길은 가운데 맨흙·길섶만 풀")
	for look: String in ["crypt", "mine", "vault", "rift"]:
		var d := kit.ground(look, "solid_nc")
		check(d.get_shader_parameter("cover") == null or float(d.get_shader_parameter("cover")) == 0.0, "지하 바닥 %s는 덮개 없음" % look)
	near(float(kit.terrain_material().get_shader_parameter("cover")), EnvKit.COVER_TERRAIN, 0.001, "지형 평지 덮는 양")
	var st := EnvKit.albedo_stats()
	for k: String in EnvKit.COVER:
		var c: Dictionary = EnvKit.COVER[k]
		check(st.has(str(c["tex"])), "덮개 %s 질감 밝기가 albedo_stats.json에 있다" % k)
		between(float(c["alb"]), 60.0, 200.0, "덮개 %s 바탕색 목표(석탄 아님)" % k)
