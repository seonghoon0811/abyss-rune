extends TestCase
## 지도 균형 자동 점검(지도 기준서 F2·F5, 컨셉 대조표 F-9).
##  - 열린 곳 크기: 막힌 곳(벽·바위·지도 밖)에서 가장 먼 걷는 곳까지 거리 ≤ 20m(지름 40m 상한)
##  - 빈손 걷기: 어느 걷는 곳에서든 가장 가까운 볼거리(랜드마크·표식·소품·폐허 벽)까지 ≤ 16m
##    (볼거리 사이 간격 32m = 6.4m/s로 5초 → 그 절반)
##  - 등불: 켠 룬 등불 기둥 3개 이상, 꺼진 등불(다음 판의 귀환 지점) 2개 이상
##  - 귀환 간격: 등불을 다 밝혔을 때 어느 걷는 곳이든 가장 가까운 귀환 지점까지 걷는 길이 ≤ 80m
## 거리는 걷기 격자(0.5m 칸) 위 3-4 챔퍼 거리 변환 두 번으로 구한다(칸 수에 비례, 칸마다 이웃 4개).

const OPEN_RADIUS_MAX := 20.0
const POI_GAP_MAX := 16.0
const RETURN_WALK_WIDE := 125.0   ## 12-22 여덟 배 넓힌 들판(한 장 845×420m): 걸어서 20초 안
const RETURN_WALK_MAX := 82.0   ## 어디서 죽어도 가장 가까운 귀환 지점(시작점·등불)에서 걸어서 약 12초 안(6.4m/s) · g1.3.100 걷기 격자 0.5→0.25m로 좁은 틈이 열려 재는 값이 0.7m 늘어 80 → 82


## 다른 들판도 같은 잣대로: run_tests … -- --only=test_map_balance --map=ash_01
func _field_id() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			return a.substr(6)
	return "field_01"


func _field() -> World:
	return World.new(default_data(), 1, _field_id())


## 두 번 훑는 3-4 챔퍼 거리 변환: seed가 1인 칸에서의 거리(m, 유클리드 근사 ±8%).
func _chamfer(seed: PackedByteArray, w: int, h: int, cell: float) -> PackedFloat32Array:
	var big := 1.0e9
	var d := PackedFloat32Array()
	d.resize(w * h)
	for i in w * h:
		d[i] = 0.0 if seed[i] == 1 else big
	for y in h:
		for x in w:
			var i := y * w + x
			var v := d[i]
			if x > 0:
				v = minf(v, d[i - 1] + 3.0)
			if y > 0:
				v = minf(v, d[i - w] + 3.0)
				if x > 0:
					v = minf(v, d[i - w - 1] + 4.0)
				if x < w - 1:
					v = minf(v, d[i - w + 1] + 4.0)
			d[i] = v
	for y in range(h - 1, -1, -1):
		for x in range(w - 1, -1, -1):
			var i := y * w + x
			var v := d[i]
			if x < w - 1:
				v = minf(v, d[i + 1] + 3.0)
			if y < h - 1:
				v = minf(v, d[i + w] + 3.0)
				if x < w - 1:
					v = minf(v, d[i + w + 1] + 4.0)
				if x > 0:
					v = minf(v, d[i + w - 1] + 4.0)
			d[i] = v
	for i in w * h:
		d[i] = d[i] / 3.0 * cell
	return d


func test_open_area_limit() -> void:
	var nav := _field().nav
	var blocked := PackedByteArray()
	blocked.resize(nav.w * nav.h)
	for i in nav.w * nav.h:
		blocked[i] = 1 - nav.raw[i]
	var d := _chamfer(blocked, nav.w, nav.h, nav.cell)
	var best := 0.0
	var at := Vector2.ZERO
	for i in nav.w * nav.h:
		if d[i] > best:
			best = d[i]
			at = nav.center_of(Vector2i(i % nav.w, i / nav.w))
	print("  열린 곳 가장 큰 반지름 %.1fm (%.0f, %.0f)" % [best, at.x, at.y])
	check(best <= OPEN_RADIUS_MAX, "열린 곳 반지름 %.1fm ≤ %.0fm (%.0f, %.0f)" % [best, OPEN_RADIUS_MAX, at.x, at.y])


func test_points_of_interest_spacing() -> void:
	var w := _field()
	var nav := w.nav
	var m := w.map
	var pts: Array[Vector2] = []
	for lm in m.landmarks:
		pts.append(Vector2(float(lm["at"][0]), float(lm["at"][1])))
	for mk in m.markers:
		pts.append(MapDef.marker_pos(mk))
	for pr in m.props:
		pts.append(Vector2(float(pr["at"][0]), float(pr["at"][1])))
	for b in m.blocks:
		if b.look in ["ruin", "rampart"]:
			pts.append(b.bbox.get_center())
	var seed := PackedByteArray()
	seed.resize(nav.w * nav.h)
	for p in pts:
		var c := nav.cell_of(p)
		if nav.in_grid(c):
			seed[c.y * nav.w + c.x] = 1
	var d := _chamfer(seed, nav.w, nav.h, nav.cell)
	var worst := 0.0
	var at := Vector2.ZERO
	for i in nav.w * nav.h:
		if nav.walk[i] == 1 and d[i] > worst:
			worst = d[i]
			at = nav.center_of(Vector2i(i % nav.w, i / nav.w))
	print("  볼거리 %d곳 · 가장 먼 걷는 곳 %.1fm (%.0f, %.0f)" % [pts.size(), worst, at.x, at.y])
	check(worst <= POI_GAP_MAX, "빈손 걷기: 볼거리까지 %.1fm ≤ %.0fm (%.0f, %.0f)" % [worst, POI_GAP_MAX, at.x, at.y])


## 들판 하나를 이루는 장 모두: 걸어서 이어지는(표식 walk) 지도를 따라가 모은다. 이어진 장이 없으면 그 지도 하나.
## 「들판에 이런 것이 몇 이상」은 들판 전체로 세고, 거리로 재는 검사는 장마다 따로 잰다.
func _whole_field() -> Array[MapDef]:
	var d := default_data()
	var out: Array[MapDef] = [d.map(_field_id())]
	var seen := {_field_id(): true}
	var i := 0
	while i < out.size():
		for mk in out[i].markers_of("walk"):
			if not seen.has(str(mk["to"])):
				seen[str(mk["to"])] = true
				out.append(d.map(str(mk["to"])))
		i += 1
	return out


func test_rune_lamps() -> void:
	var props: Array = []
	for m in _whole_field():
		props.append_array(m.props)
	var lit := 0
	var dead := 0
	for pr: Dictionary in props:
		if str(pr["m"]) == "rune_lamp":
			if bool(pr.get("lit", false)):
				lit += 1
			else:
				dead += 1
	check(lit >= 3, "켠 룬 등불 기둥 3개 이상(%d)" % lit)
	check(dead >= 2, "꺼진 등불(귀환 지점 자리) 2개 이상(%d)" % dead)


func test_edges_and_props_parse() -> void:
	var styles := {}
	var ruins := 0
	for m in _whole_field():
		for a in m.areas:
			if a.edge != "":
				styles[a.edge] = true
		for b in m.blocks:
			if b.look == "ruin":
				ruins += 1
		check(m.props.size() >= 30, "%s 소품 30개 이상(%d)" % [m.id, m.props.size()])
	check(styles.size() >= 4, "가장자리 꾸밈 4종(숲·폐허·절벽·돌무더기): %s" % [styles.keys()])
	check(ruins >= 12, "무너진 돌벽 12곳 이상(%d)" % ruins)


## 걷는 칸만 지나는 최단 거리(m): 3-4 가중치 다익스트라를 칸 통(버킷 큐, 다이얼 방식)으로 — 가중치가 작은 정수라
## 힙 없이 O(칸 수 + 최대 거리). 여러 출발점에서 동시에 퍼진다. 못 가는 칸은 INF.
func _walk_dist(nav: NavGrid, sources: Array[Vector2]) -> PackedFloat32Array:
	var n := nav.w * nav.h
	var d := PackedInt32Array()
	d.resize(n)
	d.fill(0x3FFFFFFF)
	var buckets: Array[PackedInt32Array] = [PackedInt32Array()]
	for p in sources:
		var c := nav.cell_of(nav.nearest_walkable(p, 4.0))
		if nav.walkable_cell(c):
			var i := c.y * nav.w + c.x
			d[i] = 0
			buckets[0].append(i)
	var steps := [Vector3i(1, 0, 3), Vector3i(-1, 0, 3), Vector3i(0, 1, 3), Vector3i(0, -1, 3),
		Vector3i(1, 1, 4), Vector3i(-1, 1, 4), Vector3i(1, -1, 4), Vector3i(-1, -1, 4)]
	var k := 0
	while k < buckets.size():
		var b := buckets[k]
		var j := 0
		while j < b.size():
			var i := b[j]
			j += 1
			if d[i] != k:
				continue
			var x := i % nav.w
			var y := i / nav.w
			for s: Vector3i in steps:
				var nx := x + s.x
				var ny := y + s.y
				if nx < 0 or ny < 0 or nx >= nav.w or ny >= nav.h or nav.walk[ny * nav.w + nx] == 0:
					continue
				# 대각선은 양 옆 칸이 모두 걸을 수 있을 때만(모서리 뚫기 금지)
				if s.z == 4 and (nav.walk[y * nav.w + nx] == 0 or nav.walk[ny * nav.w + x] == 0):
					continue
				var ni := ny * nav.w + nx
				var nd := k + s.z
				if nd < d[ni]:
					d[ni] = nd
					while buckets.size() <= nd:
						buckets.append(PackedInt32Array())
					buckets[nd].append(ni)
		buckets[k] = PackedInt32Array()
		k += 1
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = INF if d[i] >= 0x3FFFFFFF else float(d[i]) / 3.0 * nav.cell
	return out


func test_return_point_spacing() -> void:
	var w := _field()
	var nav := w.nav
	var src: Array[Vector2] = [w.map.spawn]
	for mk in w.map.markers_of("lamp"):
		src.append(MapDef.marker_pos(mk))
	for mk in w.map.markers_of("settle"):
		if mk.has("home"):
			src.append(Vector2(float(mk["home"][0]), float(mk["home"][1])))   # 들른 마을에서도 일어난다(g1.3.202)
	var t0 := Time.get_ticks_msec()
	var d := _walk_dist(nav, src)
	var worst := 0.0
	var at := Vector2.ZERO
	var unreached := 0
	for i in nav.w * nav.h:
		if nav.walk[i] == 0:
			continue
		if d[i] == INF:
			unreached += 1
		elif d[i] > worst:
			worst = d[i]
			at = nav.center_of(Vector2i(i % nav.w, i / nav.w))
	print("  귀환 지점 %d곳 · 가장 먼 걷는 곳 %.1fm (%.0f, %.0f) · 계산 %d ms" % [src.size(), worst, at.x, at.y,
		Time.get_ticks_msec() - t0])
	eq(unreached, 0, "모든 걷는 곳이 귀환 지점과 이어짐")
	var lim := RETURN_WALK_MAX if w.map.bounds.size.x < 400.0 else RETURN_WALK_WIDE
	check(worst <= lim, "귀환 간격: 가장 먼 곳 %.1fm ≤ %.0fm (%.0f, %.0f)" % [worst, lim, at.x, at.y])
