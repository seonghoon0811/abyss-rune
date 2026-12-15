extends TestCase
## 지도 균형 자동 점검(지도 기준서 F2·F5, 컨셉 대조표 F-9).
##  - 열린 곳 크기: 막힌 곳(벽·바위·지도 밖)에서 가장 먼 걷는 곳까지 거리 ≤ 20m(지름 40m 상한)
##  - 빈손 걷기: 어느 걷는 곳에서든 가장 가까운 볼거리(랜드마크·표식·소품·폐허 벽)까지 ≤ 16m
##    (볼거리 사이 간격 32m = 6.4m/s로 5초 → 그 절반)
##  - 등불: 켠 룬 등불 기둥 3개 이상, 꺼진 등불(다음 판의 귀환 지점) 2개 이상
## 거리는 걷기 격자(0.5m 칸) 위 3-4 챔퍼 거리 변환 두 번으로 구한다(칸 수에 비례, 칸마다 이웃 4개).

const OPEN_RADIUS_MAX := 20.0
const POI_GAP_MAX := 16.0


func _field() -> World:
	return World.new(default_data(), 1, "field_01")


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


func test_rune_lamps() -> void:
	var m := _field().map
	var lit := 0
	var dead := 0
	for pr in m.props:
		if str(pr["m"]) == "rune_lamp":
			if bool(pr.get("lit", false)):
				lit += 1
			else:
				dead += 1
	check(lit >= 3, "켠 룬 등불 기둥 3개 이상(%d)" % lit)
	check(dead >= 2, "꺼진 등불(귀환 지점 자리) 2개 이상(%d)" % dead)


func test_edges_and_props_parse() -> void:
	var m := _field().map
	var styles := {}
	for a in m.areas:
		if a.edge != "":
			styles[a.edge] = true
	check(styles.size() >= 4, "가장자리 꾸밈 4종(숲·폐허·절벽·돌무더기): %s" % [styles.keys()])
	var ruins := 0
	for b in m.blocks:
		if b.look == "ruin":
			ruins += 1
	check(ruins >= 12, "무너진 돌벽 12곳 이상(%d)" % ruins)
	check(m.props.size() >= 30, "소품 30개 이상(%d)" % m.props.size())
