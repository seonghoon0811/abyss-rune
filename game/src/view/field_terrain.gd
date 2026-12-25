class_name FieldTerrain
extends RefCounted
## 들판 지형 높낮이(g1.3.93, 성훈 님 12-20 19:23 「배경 컨셉과 아직 너무 부족」 ② 땅이 완전히 평평 —
## 시안 a08 깎아지른 절벽 · b01 절벽 끝 요새와 안개 바다 · b03 끝없이 내려가는 낭떠러지).
## 걷는 곳(nav)·소품·적 자리는 그대로 y = 0 — 걷는 곳 밖 땅만 높낮이를 준다(게임 규칙은 안 바뀜).
## 바깥 방향이 카메라 반대(화면 위, 북서)면 솟는 층 절벽, 카메라 쪽(화면 아래, 남동)이면 내려가는 낭떠러지 —
## 솟는 절벽이 주인공을 가리지 않고(디아블로·POE처럼 높은 땅은 화면 위에), 낭떠러지 위로는 땅안개가 떠 안개 바다가 된다.
## g1.3.99(6단계 월드 설계안 v2 · 성훈 님 12-21 「절벽 컨셉을 왜 바로 넣었나, 건물이 절벽보다 튀어나옴」): 들판(R1)엔 벼랑이 없다 —
## 솟는 쪽은 둔덕·언덕(2.5~7m), 카메라 쪽은 얕게 꺼진 땅(0.6~2.2m, 층 없이 완만), 야영지 둘레는 낮은 둔덕. 안개 바다 없음.
## (예전: 야영지 둘레 낭떠러지·카메라 쪽 10~26m 낭떠러지 + 안개 바다, 시안 b01 — 뒤집음)
## 높이는 거리장(MapView._dist, 2m 칸)과 같은 칸에 굽고, 칸마다 가장 가까운 걷는 곳(_src)에서 바깥 방향을 잰다.

const CELL := 2.0          ## MapView.DIST_CELL과 같아야 한다
const START := 1.6         ## 걷는 곳에서 이 거리(m)까지는 평지(가장자리 꾸밈 띠)
const RISE_LEN := 8.0      ## 평지 끝에서 이 거리 안에 다 솟는다
const DROP_LEN := 8.0      ## 평지 끝에서 이 거리 안에 다 떨어진다
const UP_MIN := 2.5
const UP_MAX := 7.0
const DOWN_MIN := 0.6
const DOWN_MAX := 2.2
const TERRACE := 0.45      ## 한 단 낮은 평지의 깊이(m)
const PIT_DEPTH := 46.0    ## 대심연 구덩이 바닥 깊이(m)
const PIT_RING := 4.2      ## 구덩이 고리 층 너비(m) — 벼랑 + 턱
const PIT_STEP := 9.0      ## 고리 층 하나가 꺼지는 높이(m)
const FLOOR_Y := -PIT_DEPTH - 6.0   ## 지형 격자 밖 먼 바닥 판 높이
const CAMP_K := 0.35       ## 야영지 둘레는 낮은 둔덕(성채 터 흙더미)
const DEEP_DROP := 6.0     ## 이보다 깊이 꺼지는 땅이 있을 때만 안개 바다를 깐다
const FOREST_K := 0.32     ## 숲은 높낮이를 낮게(언덕) — 나무가 서 있을 땅
const CAVE_K := 1.8        ## 지하 필드 벽(g1.3.126): 솟음 최대 7 × 1.8 ≈ 12.6m — 지층 벽 모델(11~12.5m)과 같은 키
const LEDGE := 2.8         ## 층 절벽 한 층 높이(m)
const CAM_DIR := Vector2(0.70710678, 0.70710678)   ## 땅에서 카메라 쪽(카메라 yaw 45 — 남동, +x+z)
const BASE_Y := -0.05      ## 평지 높이(걷는 곳 바닥 밑 — 예전 바깥 판 -0.04 자리)
## 걷는 곳에 둘러싸인 안쪽 빈 땅(길 사이 숲·바위 자리)은 낭떠러지·높은 절벽 대신 낮은 둔덕 —
## 길 사이에 안개 구멍이 뚫리거나 카메라 쪽 길을 높은 벽이 가리지 않게. 8방향 ENC_REACH m 안에 걷는 곳이 몇 방향인가로 잰다.
const ENC_REACH := 24.0
const JAG := 0.85          ## 가파른 면 꼭짓점을 옆으로 흔드는 폭(m)
const ENC_K := 0.25        ## 안쪽 둔덕 높이 배율(솟음 최대 12 × 0.25 = 3m, 한 층)

var terraces := PackedInt32Array()   ## 카메라 쪽을 비탈 대신 한 단 낮은 평지로 두는 가장자리 번호(g1.3.664, 집터·너럭바위가 놓일 땅). compute 전에 적는다

var origin := Vector2.ZERO
var w := 0
var h := 0
var hgt := PackedFloat32Array()
var in_river := PackedFloat32Array()   ## 칸마다 강가에서 물 쪽으로 들어온 거리(m, 강 밖은 음수). 강이 없으면 빈 배열
var cover := PackedColorArray()   ## 칸마다 땅 덮개 무게(g1.3.98, MapView._cover_w — r 풀 · g 이끼 · b 자갈). 비면 덮개 없음


## dist·src·style = MapView 거리장(칸 가운데 값). flat = 높낮이를 주지 않을 둥근 자리(Vector3 x,z = 가운데, z = 반지름).
func compute(dist: PackedFloat32Array, src: PackedInt32Array, style: PackedByteArray, o: Vector2, gw: int, gh: int,
		camp_code: int, low_codes: PackedInt32Array, flat: Array[Vector3], reach: float, pits: Array[Vector3] = [], wall_codes := PackedInt32Array(), hall_code := -1, rivers: Array[Dictionary] = []) -> void:
	origin = o
	w = gw
	h = gh
	hgt = PackedFloat32Array()
	hgt.resize(w * h)
	# 1) 칸마다 '내려가는 쪽' 무게(0 솟음 ~ 1 낭떠러지)를 먼저 굽고 흐린다 — 보로노이 경계에서 솟음↔낭떠러지가 뚝 끊기지 않게.
	#    높이 자체는 흐리지 않는다(흐리면 층 절벽이 2m 칸 세 개에 걸친 완만한 비탈이 되어 바위 면이 안 선다).
	var downs := PackedFloat32Array()
	downs.resize(w * h)
	var ks := PackedFloat32Array()
	ks.resize(w * h)
	var enc := _enclosure(dist)
	for y in h:
		for x in w:
			var i := y * w + x
			var p := _pos(x, y)
			var s := src[i]
			var out := CAM_DIR
			if s >= 0:
				var q := _pos(s % w, s / w)
				out = (p - q).normalized() if p.distance_to(q) > 0.01 else CAM_DIR
			downs[i] = smoothstep(-0.3, 0.3, out.dot(CAM_DIR))
			ks[i] = 1.0
			if style[i] == camp_code:
				downs[i] = 0.0
				ks[i] = CAMP_K
			elif style[i] == hall_code:   # 건물 둘레(g1.3.178): 평지 — 언덕이 벽에 기대 솟지 않게
				ks[i] = 0.06
			elif low_codes.has(style[i]):   # 숲·성읍·농가(g1.3.129): 낮은 언덕 — 집·밭이 설 땅
				ks[i] = FOREST_K
			elif wall_codes.has(style[i]):
				# g1.3.126 지하 필드 · 사슬 황무지 벼랑: 먼 쪽은 동굴 벽(층 절벽이 높이 솟음), 카메라 쪽은 낮게 꺼짐(벽이 주인공을 가리지 않게)
				ks[i] = CAVE_K
				downs[i] = minf(1.0, downs[i] * 1.15)
			downs[i] *= 1.0 - enc[i]
			ks[i] *= lerpf(1.0, ENC_K, enc[i])
	for _pass in 2:
		downs = _blur_arr(downs)
		ks = _blur_arr(ks)
	for y in h:
		for x in w:
			var i := y * w + x
			var d := minf(dist[i], reach)
			if d < START:
				hgt[i] = 0.0
				continue
			var p := _pos(x, y)
			var down := downs[i]
			var k := ks[i]
			var n := _fbm(p / 26.0)
			var n2 := _fbm(p / 7.0 + Vector2(31.7, 11.3))
			var up_h := lerpf(UP_MIN, UP_MAX, n) * k * smoothstep(START, START + RISE_LEN, d)
			up_h += (n2 - 0.5) * 1.6 * k * smoothstep(START, START + 3.0, d)
			var dn_h := lerpf(DOWN_MIN, DOWN_MAX, n) * (k if k < 1.0 else 1.0) * smoothstep(START + 0.3, START + 0.3 + DROP_LEN, d)
			var terrace := terraces.has(style[i])
			if terrace:
				dn_h = TERRACE * smoothstep(START + 0.3, START + 2.6, d)
			hgt[i] = lerpf(_ledges(maxf(up_h, 0.0)), -dn_h, down)   # 꺼진 땅은 층 없이 완만하게(벼랑 아님)
			if wall_codes.has(style[i]):
				# 지하 필드: 카메라 쪽도 걷는 곳에서 10m 넘게 떨어지면 다시 바위 덩어리로 솟는다 — 구역 사이 빈 땅이 낮은 회색 판으로
				# 드러났다(Forward+ 캡처). 10m 밖이라 카메라 시선(그 자리 높이 약 15m)을 가리지 않는다
				hgt[i] = lerpf(hgt[i], _ledges(lerpf(UP_MIN, UP_MAX, n) * CAVE_K), smoothstep(16.0, 24.0, d) if terrace else smoothstep(10.0, 18.0, d))
	# 평지 띠·둥근 자리(탑·화로·심연 전망)는 다시 0으로(흐림이 걷는 곳으로 번지지 않게)
	for y in h:
		for x in w:
			var i := y * w + x
			var d := dist[i]
			var keep := smoothstep(START - 0.4, START + 1.2, d)
			var p := _pos(x, y)
			for f: Vector3 in flat:
				keep = minf(keep, smoothstep(f.z, f.z + 6.0, p.distance_to(Vector2(f.x, f.y))))
			hgt[i] *= keep
	for f: Vector3 in pits:
		_carve_pit(Vector2(f.x, f.y), f.z, dist)
	in_river = PackedFloat32Array()
	for rv: Dictionary in rivers:
		_carve_river(rv, dist)


## 안개 바다가 필요한 깊은 낭떠러지가 있는가(대심연 구덩이는 따로 본다).
func deep_drops() -> bool:
	return DOWN_MAX > DEEP_DROP


const RIVER_BANK := 8.0      ## 강가에서 이만큼 들어가면 바닥 깊이에 닿는다(비탈 폭, m)
const RIVER_FLAT := 7.0      ## 강가 바깥 이만큼은 언덕을 눕힌다(강이 둔덕에 가리지 않게)

## 강: 꺾은선 pts 둘레 폭 w를 depth까지 완만한 비탈로 판다. 다리·건널목(걷는 곳)은 그대로 평지로 남는다.
func _carve_river(rv: Dictionary, dist: PackedFloat32Array) -> void:
	if in_river.is_empty():
		in_river.resize(w * h)
		in_river.fill(-99.0)
	var pts: PackedVector2Array = rv["pts"]
	var half := float(rv.get("w", 20.0)) * 0.5
	var depth := float(rv.get("depth", 4.0))
	var bank_w := float(rv.get("bank", RIVER_BANK))
	var spans: Array = rv.get("spans", [])   # 매단 다리 [x1, y1, x2, y2, 폭]: 다리 밑도 틈이다(다리 발판은 지도 물건)
	var reach := half + RIVER_FLAT
	for k in pts.size() - 1:
		var a := pts[k]
		var b := pts[k + 1]
		var lo := ((a.min(b) - origin) / CELL).floor() - Vector2.ONE * ceilf(reach / CELL)
		var hi := ((a.max(b) - origin) / CELL).ceil() + Vector2.ONE * ceilf(reach / CELL)
		for y in range(maxi(int(lo.y), 0), mini(int(hi.y), h - 1) + 1):
			for x in range(maxi(int(lo.x), 0), mini(int(hi.x), w - 1) + 1):
				var p := _pos(x, y)
				var into := half - p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
				if into > in_river[y * w + x]:
					in_river[y * w + x] = into
	for y in h:
		for x in w:
			var i := y * w + x
			var into := in_river[i]
			if into <= -RIVER_FLAT:
				continue
			hgt[i] *= 1.0 - smoothstep(-RIVER_FLAT, -1.0, into)
			if into > 0.0:
				var p := _pos(x, y)
				var bank := into + (_fbm(p / 6.0 + Vector2(3.1, 8.7)) - 0.5) * 3.0   # 강가 선이 자로 그은 듯하지 않게
				var firm := smoothstep(1.2, 3.0, dist[i])
				for sp: Array in spans:
					var on := Geometry2D.get_closest_point_to_segment(p, Vector2(sp[0], sp[1]), Vector2(sp[2], sp[3]))
					if p.distance_to(on) < float(sp[4]) * 0.5 + 3.0:
						firm = maxf(firm, smoothstep(0.0, 3.0, into))
				hgt[i] -= depth * smoothstep(0.0, bank_w, bank) * firm


## 이 자리가 강가에서 안쪽으로 몇 m인가(강 밖은 음수).
func river_in(p: Vector2) -> float:
	if in_river.is_empty():
		return -99.0
	var q := ((p - origin) / CELL).floor()
	if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h:
		return -99.0
	return in_river[int(q.y) * w + int(q.x)]


## 대심연 구덩이(g1.3.94, 시안 b03 「끝없이 내려가는 낭떠러지」 · 세계관 v0.7 「대륙이 지층째 무너진 대심연」):
## 가운데 c 반지름 r(가장자리는 각도 잡음으로 ±12% 들쭉날쭉) 안을 층 절벽으로 PIT_DEPTH까지 판다.
## 고리 층(PIT_RING m마다 PIT_STEP m 벼랑 + 턱)으로 내려간다 — 먼 쪽 벽이 카메라를 보고 서서 층진 벼랑이 보인다.
func _carve_pit(c: Vector2, r: float, dist: PackedFloat32Array) -> void:
	for y in h:
		for x in w:
			var p := _pos(x, y)
			var dc := p.distance_to(c)
			if dc > r * 1.2:
				continue
			var dir := (p - c) / maxf(dc, 0.001)
			var rj := r * (0.88 + 0.24 * _fbm(dir * 2.3 + Vector2(7.1, 3.3)))
			var inside := rj - dc
			if inside <= 0.0:
				continue
			# 고리 층: PIT_RING m 들어갈 때마다 PIT_STEP m 꺼지는 벼랑(앞 40%) + 평평한 턱(뒤 60%) — 턱은 빛을 받아 밝은 띠,
			# 벼랑 면은 어두운 띠가 번갈아 깊이가 읽힌다(층층이 무너져 내린 대륙). 바닥은 PIT_DEPTH.
			var t := inside / PIT_RING
			var k := floorf(t)
			var depth := (k + smoothstep(0.0, 0.4, t - k)) * PIT_STEP
			depth += (_fbm(p / 5.0 + Vector2(2.2, 8.8)) - 0.5) * 2.4 * smoothstep(0.0, 3.0, inside)
			var i := y * w + x
			depth *= smoothstep(2.0, 4.5, dist[i])   # 걷는 곳(전망 자리)과 그 옆 칸은 파지 않는다 — 발밑이 바로 벼랑이 되지 않게
			hgt[i] = minf(hgt[i], -clampf(depth, 0.0, PIT_DEPTH))


## 칸마다 '걷는 곳에 둘러싸인 정도'(0 바깥 ~ 1 안쪽): 8방향으로 ENC_REACH m 안에 걷는 칸(dist 0)을 만나는 방향 수.
func _enclosure(dist: PackedFloat32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(w * h)
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1),
		Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]
	var steps := int(ENC_REACH / CELL)
	for y in h:
		for x in w:
			var d0 := dist[y * w + x]
			if d0 <= 0.0 or d0 > ENC_REACH:
				continue   # 걷는 칸, 또는 ENC_REACH 안에 걷는 칸이 하나도 없는 바깥(= 0)
			var hits := 0
			for dv: Vector2i in dirs:
				var n := steps if (dv.x == 0 or dv.y == 0) else int(steps * 0.7071)
				var step := 1
				while step <= n:
					var xx := x + dv.x * step
					var yy := y + dv.y * step
					if xx < 0 or yy < 0 or xx >= w or yy >= h:
						break
					if dist[yy * w + xx] <= 0.0:
						hits += 1
						break
					step += 1
			out[y * w + x] = smoothstep(4.5, 6.5, float(hits))
	return out


## 층 절벽: 높이를 LEDGE 층으로 계단 지게(층마다 가파른 면 + 평평한 턱) — 시안 a08·b03의 층진 바위.
func _ledges(v: float) -> float:
	var t := v / LEDGE
	return (floorf(t) + smoothstep(0.3, 0.7, t - floorf(t))) * LEDGE


func _pos(x: int, y: int) -> Vector2:
	return origin + Vector2(x + 0.5, y + 0.5) * CELL


func _blur_arr(v: PackedFloat32Array) -> PackedFloat32Array:
	var tmp := v.duplicate()
	for y in h:
		for x in w:
			var acc := 0.0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					acc += v[clampi(y + dy, 0, h - 1) * w + clampi(x + dx, 0, w - 1)]
			tmp[y * w + x] = acc / 9.0
	return tmp


## 값 잡음(0~1, 칸 해시 + 부드러운 보간) 세 겹.
func _fbm(p: Vector2) -> float:
	return _vnoise(p) * 0.55 + _vnoise(p * 2.03 + Vector2(5.2, 1.3)) * 0.3 + _vnoise(p * 4.1 + Vector2(1.7, 9.2)) * 0.15


func _vnoise(p: Vector2) -> float:
	var i := p.floor()
	var f := p - i
	var u := f * f * (Vector2(3, 3) - 2.0 * f)
	var a := _hash(i)
	var b := _hash(i + Vector2(1, 0))
	var c := _hash(i + Vector2(0, 1))
	var d := _hash(i + Vector2(1, 1))
	return lerpf(lerpf(a, b, u.x), lerpf(c, d, u.x), u.y)


func _hash(p: Vector2) -> float:
	var n := sin(p.x * 127.1 + p.y * 311.7) * 43758.5453
	return n - floorf(n)


## 세계 좌표 p의 땅 높이(칸 가운데 사이 이중선형). 격자 밖은 가장자리 값.
func height_at(p: Vector2) -> float:
	if hgt.is_empty():
		return 0.0
	var q := (p - origin) / CELL - Vector2(0.5, 0.5)
	var x := clampi(floori(q.x), 0, w - 2)
	var y := clampi(floori(q.y), 0, h - 2)
	var fx := clampf(q.x - x, 0.0, 1.0)
	var fy := clampf(q.y - y, 0.0, 1.0)
	var a := hgt[y * w + x]
	var b := hgt[y * w + x + 1]
	var c := hgt[(y + 1) * w + x]
	var d := hgt[(y + 1) * w + x + 1]
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


## 기울기(높이 차 / m) — 가파른 절벽 면에 나무를 세우지 않게.
func slope_at(p: Vector2) -> float:
	var e := CELL * 0.75
	var gx := height_at(p + Vector2(e, 0)) - height_at(p - Vector2(e, 0))
	var gz := height_at(p + Vector2(0, e)) - height_at(p - Vector2(0, e))
	return Vector2(gx, gz).length() / (2.0 * e)


## 땅 메시: CHUNK m 조각마다 하나(화면 밖 조각은 그리지 않게). 걷는 곳도 덮는다 — 걷는 곳 바닥(look 판)은 잡음으로 잘린
## 가장자리 틈이 있어 그 밑을 이 흙(BASE_Y, 바닥보다 5cm 아래)이 받친다(예전 먼 바닥 판 -0.04 노릇).
func build_meshes(chunk: float, mat: Material) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var per := maxi(int(chunk / CELL), 4)
	var cy := 0
	while cy < h - 1:
		var cx := 0
		while cx < w - 1:
			var mi := _chunk(cx, cy, mini(cx + per, w - 1), mini(cy + per, h - 1), mat)
			if mi:
				out.append(mi)
			cx += per
		cy += per
	return out


func _chunk(x0: int, y0: int, x1: int, y1: int, mat: Material) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()   # 땅 덮개 무게(없으면 0 — 꼭짓점 색이 없으면 셰이더 COLOR가 흰색 = 덮개 셋 다가 된다)
	var has_cov := cover.size() == w * h
	var idx := PackedInt32Array()
	var vmap := {}
	for y in range(y0, y1):
		for x in range(x0, x1):
			var c := [Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x, y + 1), Vector2i(x + 1, y + 1)]
			var ids: Array[int] = []
			for g: Vector2i in c:
				var key := g.y * w + g.x
				if not vmap.has(key):
					vmap[key] = verts.size()
					var p := _pos(g.x, g.y)
					var nv := _normal(g.x, g.y)
					# 가파른 곳 꼭짓점은 옆으로 흔들어 2m 칸 직선 윤곽을 들쭉날쭉한 바위 끝으로(평지·걷는 곳은 그대로)
					var jag := smoothstep(0.25, 0.6, Vector2(nv.x, nv.z).length()) * JAG
					if jag > 0.0:
						p += Vector2(_vnoise(p * 0.61) - 0.5, _vnoise(p * 0.61 + Vector2(17.3, 5.1)) - 0.5) * 2.0 * jag
					verts.append(Vector3(p.x, BASE_Y + hgt[key], p.y))
					norms.append(nv)
					cols.append(cover[key] if has_cov else Color(0, 0, 0, 0))
				ids.append(int(vmap[key]))
			# 대각선은 높이 차가 작은 쪽으로(절벽 모서리가 톱니로 안 꺾이게)
			if absf(hgt[c[0].y * w + c[0].x] - hgt[c[3].y * w + c[3].x]) <= absf(hgt[c[1].y * w + c[1].x] - hgt[c[2].y * w + c[2].x]):
				idx.append_array([ids[0], ids[1], ids[3], ids[0], ids[3], ids[2]])
			else:
				idx.append_array([ids[0], ids[1], ids[2], ids[1], ids[3], ids[2]])
	if idx.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi


func _normal(x: int, y: int) -> Vector3:
	var l := hgt[y * w + maxi(x - 1, 0)]
	var r := hgt[y * w + mini(x + 1, w - 1)]
	var d := hgt[maxi(y - 1, 0) * w + x]
	var u := hgt[mini(y + 1, h - 1) * w + x]
	return Vector3(l - r, 2.0 * CELL, d - u).normalized()
