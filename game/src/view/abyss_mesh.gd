class_name AbyssMesh
extends RefCounted
## 대심연 건축 메시 짓기: 모서리를 깎은 상자 · 돌려 깎은 몸(둥근 탑·반원) · 고리 · 원반 · 사슬 고리.
## 고대 양식(시대 양식 기준서 2장: 이음매 없는 검은 석재, 둥근 평면, 빈 해 원반)만 쓴다 — 뾰족 아치·총안·모난 창 없음.
## 꼭짓점 색: R = 창이 나는 면(도시 재질) 또는 모래가 쌓이는 구석(가까운 돌) · G = 가림(1 밝음) · B = 빛나는 홈.
## UV = 미터(둘레·높이) — 창 크기가 건물 크기와 상관없이 같다.

var st := SurfaceTool.new()
var n := 0
var xf := Transform3D.IDENTITY   ## 이 뒤로 넣는 점을 옮기고 돌린다(기울어진 토막·눕힌 바퀴)


func _init() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)


func done() -> ArrayMesh:
	return st.commit()


func _v(p: Vector3, nr: Vector3, uv: Vector2, c: Color) -> void:
	st.set_normal((xf.basis * nr).normalized())
	st.set_uv(uv)
	st.set_color(c)
	st.add_vertex(xf * p)
	n += 1


## 네모 면. a→b→c→d는 앞(법선 쪽)에서 보아 시계 방향.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Array, uv: Array, nr := Vector3.ZERO) -> void:
	var nn := nr if nr != Vector3.ZERO else (d - a).cross(b - a).normalized()
	for i: int in [0, 1, 2, 0, 2, 3]:
		_v([a, b, c, d][i], nn, uv[i], col[i])


## 모서리를 bev만큼 깎은 상자. low = 밑동 가림 색, sand = 위 가장자리 모래.
func box(mn: Vector3, mx: Vector3, bev := 0.08, col := Color(0, 1, 0), low := 1.0) -> void:
	bev = minf(bev, minf(minf(mx.x - mn.x, mx.y - mn.y), mx.z - mn.z) * 0.45)
	var c := (mn + mx) * 0.5
	var h := (mx - mn) * 0.5
	for ax in 3:
		for sg: float in [-1.0, 1.0]:
			var u := (ax + 1) % 3
			var v := (ax + 2) % 3
			var nr := Vector3.ZERO
			nr[ax] = sg
			var pts: Array = []
			var uvs: Array = []
			var cols: Array = []
			for k: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
				var p := Vector3.ZERO
				p[ax] = sg * h[ax]
				p[u] = k.x * (h[u] - bev)
				p[v] = k.y * (h[v] - bev)
				p += c
				pts.append(p)
				uvs.append(Vector2(p.x + p.z, p.y) if ax != 1 else Vector2(p.x, p.z))
				var g := lerpf(low, 1.0, clampf((p.y - mn.y) / 2.5, 0.0, 1.0))
				cols.append(Color(col.r, col.g * g, col.b))
			if sg < 0.0:
				pts.reverse()
				uvs.reverse()
				cols.reverse()
			_face(pts, uvs, cols, nr)
	# 깎은 모서리 열두 줄
	for ax in 3:
		var u := (ax + 1) % 3
		var v := (ax + 2) % 3
		for su: float in [-1.0, 1.0]:
			for sv: float in [-1.0, 1.0]:
				var nr := Vector3.ZERO
				nr[u] = su
				nr[v] = sv
				nr = nr.normalized()
				var pts: Array = []
				for k: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
					var p := Vector3.ZERO
					p[ax] = k.x * (h[ax] - bev)
					p[u] = su * (h[u] - (bev if k.y > 0.5 else 0.0))
					p[v] = sv * (h[v] - (0.0 if k.y > 0.5 else bev))
					pts.append(p + c)
				_face(pts, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [col, col, col, col], nr)


## 법선 쪽에서 앞면이 되게 돌림 방향을 맞춰 넣는다(Godot 앞면 = 시계 방향).
func _face(p: Array, uv: Array, c: Array, nr: Vector3) -> void:
	var g: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
	var ord := [0, 1, 2, 0, 2, 3] if g.dot(nr) < 0.0 else [0, 2, 1, 0, 3, 2]
	for i: int in ord:
		_v(p[i], nr, uv[i], c[i])


## 돌려 깎은 몸: prof = [반지름, 높이] 점들(아래 → 위). wins = 창이 나는 토막 번호들(아래 점 번호).
func lathe(prof: Array, seg: int, at := Vector3.ZERO, wins: Array = [], a0 := 0.0, a1 := TAU, inward := false, glow: Array = []) -> void:
	for i in prof.size() - 1:
		var v0: Variant = prof[i]
		var v1: Variant = prof[i + 1]
		var g0: float = v0.z if v0 is Vector3 else 1.0   # 셋째 값 = 가림(오목한 지붕·처마 밑)
		var g1: float = v1.z if v1 is Vector3 else 1.0
		var p0 := Vector2(v0.x, v0.y)
		var p1 := Vector2(v1.x, v1.y)
		var d := p1 - p0
		if d.length() < 0.001:
			continue
		var nr2 := Vector2(d.y, -d.x).normalized()   # 바깥 · 위
		if inward:
			nr2 = -nr2
		var win := i in wins
		var col := Color(1.0 if win else 0.0, 1.0, 1.0 if i in glow else 0.0)
		for s in seg:
			var t0 := lerpf(a0, a1, float(s) / seg)
			var t1 := lerpf(a0, a1, float(s + 1) / seg)
			var c0 := Vector3(cos(t0), 0, sin(t0))
			var c1 := Vector3(cos(t1), 0, sin(t1))
			var q := [c0 * p0.x + Vector3(0, p0.y, 0) + at, c1 * p0.x + Vector3(0, p0.y, 0) + at,
				c1 * p1.x + Vector3(0, p1.y, 0) + at, c0 * p1.x + Vector3(0, p1.y, 0) + at]
			var ns := [c0 * nr2.x + Vector3(0, nr2.y, 0), c1 * nr2.x + Vector3(0, nr2.y, 0)]
			var rr := maxf(p0.x, p1.x)
			var uv := [Vector2(t0 * rr, p0.y), Vector2(t1 * rr, p0.y), Vector2(t1 * rr, p1.y), Vector2(t0 * rr, p1.y)]
			var lo := Color(col.r, 0.45 if i == 0 and absf(d.y) > 1.0 else g0, col.b)
			var hi := Color(col.r, g1, col.b)
			var cs := [lo, lo, hi, hi]
			var g: Vector3 = (q[1] - q[0]).cross(q[2] - q[0])
			var fn: Vector3 = ns[0] + ns[1]
			var ord := [0, 1, 2, 0, 2, 3] if g.dot(fn) < 0.0 else [0, 2, 1, 0, 3, 2]
			if g.length() < 0.0001:
				ord = [0, 2, 3] if (q[2] - q[0]).cross(q[3] - q[0]).dot(fn) < 0.0 else [0, 3, 2]
			for k: int in ord:
				_v(q[k], ns[0] if k == 0 or k == 3 else ns[1], uv[k], cs[k])


## 고리: 닫힌 길 path를 따라 반지름 r 관. axis = 고리 면의 법선.
func tube(path: PackedVector3Array, r: float, sides: int, axis: Vector3, col := Color(0, 1, 0), glow_side := -1, flat := 1.0) -> void:
	var m := path.size()
	var ring: Array = []
	for i in m:
		var t := (path[(i + 1) % m] - path[(i + m - 1) % m]).normalized()
		var o := t.cross(axis).normalized()
		var row: Array = []
		for s in sides:
			var a := TAU * (s + 0.5) / sides
			var dir := o * cos(a) + axis * sin(a) * flat
			row.append([path[i] + dir * r, (o * cos(a) + axis * sin(a)).normalized()])
		ring.append(row)
	for i in m:
		for s in sides:
			var a: Array = ring[i][s]
			var b: Array = ring[(i + 1) % m][s]
			var c: Array = ring[(i + 1) % m][(s + 1) % sides]
			var d: Array = ring[i][(s + 1) % sides]
			var fn: Vector3 = (a[1] + b[1] + c[1] + d[1]).normalized()
			var cc := Color(col.r, col.g, 1.0) if s == glow_side else col
			var q := [a, b, c, d]
			var g: Vector3 = (b[0] - a[0]).cross(c[0] - a[0])
			for k: int in ([0, 1, 2, 0, 2, 3] if g.dot(fn) < 0.0 else [0, 2, 1, 0, 3, 2]):
				_v(q[k][0], q[k][1], Vector2.ZERO, cc)


## 네모 단면으로 휜 띠(굴을 두른 갈비·아치): xy 면에서 r0~r1, 두께 z0~z1, 각 a0~a1.
func arch(c: Vector3, r0: float, r1: float, half: float, a0: float, a1: float, seg: int) -> void:
	var w := Color(0, 1, 0)
	var u4 := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	for i in seg:
		var d0 := Vector3(cos(lerpf(a0, a1, float(i) / seg)), sin(lerpf(a0, a1, float(i) / seg)), 0)
		var d1 := Vector3(cos(lerpf(a0, a1, float(i + 1) / seg)), sin(lerpf(a0, a1, float(i + 1) / seg)), 0)
		var z := Vector3(0, 0, half)
		_face([c + d0 * r1 - z, c + d1 * r1 - z, c + d1 * r1 + z, c + d0 * r1 + z], u4, [w, w, w, w], (d0 + d1).normalized())
		_face([c + d0 * r0 - z, c + d1 * r0 - z, c + d1 * r0 + z, c + d0 * r0 + z], u4, [w, w, w, w], -(d0 + d1).normalized())
		for s: float in [-1.0, 1.0]:
			_face([c + d0 * r0 + z * s, c + d1 * r0 + z * s, c + d1 * r1 + z * s, c + d0 * r1 + z * s], u4, [w, w, w, w], Vector3(0, 0, s))


## 두 점을 잇는 곧은 길(난간 턱이 양쪽에 선다): 너비 w, 두께 h.
func beam(a: Vector3, b: Vector3, w: float, h: float) -> void:
	var f := (b - a).normalized()
	var s := f.cross(Vector3.UP).normalized()
	var u := s.cross(f).normalized()
	var u4 := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	for q: Array in [[-w * 0.5, w * 0.5, 0.0, -h, 0.0], [-w * 0.5, -w * 0.5 + 0.9, 1.3, 0.0, 1.0], [w * 0.5 - 0.9, w * 0.5, 1.3, 0.0, 1.0]]:
		var l := s * float(q[0])
		var r := s * float(q[1])
		var t := u * float(q[2])
		var d := u * float(q[3])
		var c := Color(0, 1, 0)
		var lo := Color(0, 0.35, 0)
		var tc := Color(0, 1, float(q[4]) * 0.5)
		_face([a + l + t, b + l + t, b + r + t, a + r + t], u4, [tc, tc, tc, tc], u)
		_face([a + l + t, b + l + t, b + l + d, a + l + d], u4, [c, c, lo, lo], -s)
		_face([a + r + t, b + r + t, b + r + d, a + r + d], u4, [c, c, lo, lo], s)


static func circle(c: Vector3, r: float, u: Vector3, v: Vector3, seg: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in seg:
		var a := TAU * i / seg
		out.append(c + (u * cos(a) + v * sin(a)) * r)
	return out


## 원반(창): 가운데 c, 법선 nr. UV 0~1.
func disc(c: Vector3, r: float, nr: Vector3, seg := 40) -> void:
	var up := Vector3.UP if absf(nr.y) < 0.9 else Vector3.RIGHT
	var u := up.cross(nr).normalized()
	var v := nr.cross(u).normalized()
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := Vector2(cos(a0), sin(a0))
		var p1 := Vector2(cos(a1), sin(a1))
		var q := [c, c + (u * p0.x + v * p0.y) * r, c + (u * p1.x + v * p1.y) * r]
		var uv := [Vector2(0.5, 0.5), Vector2(0.5, 0.5) + p0 * 0.5, Vector2(0.5, 0.5) + p1 * 0.5]
		var g: Vector3 = (q[1] - q[0]).cross(q[2] - q[0])
		for k: int in ([0, 1, 2] if g.dot(nr) < 0.0 else [0, 2, 1]):
			_v(q[k], nr, uv[k], Color(1, 1, 1))


## 사슬 고리 한 개(가운데 원점, 길이 z 방향): 길이 len, 폭 wid, 굵기 r. 안쪽을 도는 홈 하나가 빛난다.
func chain_link(length: float, wid: float, r: float) -> void:
	var path := PackedVector3Array()
	var rr := wid * 0.5 - r
	var half := length * 0.5 - rr - r
	for i in 13:
		var a := PI * i / 12.0
		path.append(Vector3(cos(a) * rr, 0, sin(a) * rr + half))
	for i in 13:
		var a := PI + PI * i / 12.0
		path.append(Vector3(cos(a) * rr, 0, sin(a) * rr - half))
	tube(path, r, 14, Vector3.UP, Color(0, 1, 0), -1, 0.82)
	# 고리 등에 두른 띠: 만든 이들의 크기 눈금
	for z: float in [-half, 0.0, half]:
		for s: float in [-1.0, 1.0]:
			tube(circle(Vector3(rr * s, 0, z), r + 0.05, Vector3.RIGHT, Vector3.UP * 0.82, 20), 0.10, 5, Vector3.BACK, Color(0, 1, 0.07))


## 테두리로 세운 기둥(길가 집·난간·띠): rings = 바깥 테두리(시계 반대)와 구멍들 [x, z, x, z, …], tris = 윗면 삼각형.
## top_sand = 윗면에 쌓인 모래, foot = 밑동이 어두워지는 정도(1 = 안 어두움).
func prism(rings: Array, tris: Array, y0: float, y1: float, top_sand := 0.6, foot := 0.55) -> void:
	var cut := PackedFloat32Array([y0, y1])
	if y1 - y0 > 4.0 and y0 > -4.0:
		cut = PackedFloat32Array([y0, maxf(y0, 0.0) + 2.6, y1])
	for r: Array in rings:
		var m := r.size() / 2
		var run := 0.0
		for i in m:
			var j := (i + 1) % m
			var a := Vector3(r[i * 2], 0, r[i * 2 + 1])
			var b := Vector3(r[j * 2], 0, r[j * 2 + 1])
			var d := b - a
			var ln := d.length()
			if ln < 0.01:
				continue
			var nr := Vector3(d.z, 0, -d.x) / ln
			for k in cut.size() - 1:
				var g0 := foot if k == 0 else 1.0
				var c0 := Color(0, g0, 0)
				var c1 := Color(0, 1, 0)
				var lo := Vector3(0, cut[k], 0)
				var hi := Vector3(0, cut[k + 1], 0)
				_face([a + lo, b + lo, b + hi, a + hi], [Vector2(run, cut[k]), Vector2(run + ln, cut[k]), Vector2(run + ln, cut[k + 1]), Vector2(run, cut[k + 1])],
					[c0, c0, c1, c1], nr)
			run += ln
	flat(tris, y1, top_sand)


## 위를 본 삼각형들 [x, z, x, z, …]. sand = 숫자 하나 또는 꼭짓점마다의 목록.
func flat(tris: Array, y: float, sand: Variant) -> void:
	for i in range(0, tris.size() - 5, 6):
		var q := [Vector3(tris[i], y, tris[i + 1]), Vector3(tris[i + 2], y, tris[i + 3]), Vector3(tris[i + 4], y, tris[i + 5])]
		var g: Vector3 = (q[1] - q[0]).cross(q[2] - q[0])
		for k: int in ([0, 1, 2] if g.y < 0.0 else [0, 2, 1]):
			var s := float((sand as Array)[i / 2 + k]) if sand is Array else float(sand)
			_v(q[k], Vector3.UP, Vector2(q[k].x, q[k].z), Color(s, 1, 0))


## 두 점을 잇는 둥근 막대.
func rod(a: Vector3, b: Vector3, r: float, seg := 8, r1 := -1.0) -> void:
	var keep := xf
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	xf = keep * Transform3D(Basis(side, up, side.cross(up)), a)
	var h := a.distance_to(b)
	lathe([Vector2(r, 0), Vector2(r if r1 < 0.0 else r1, h), Vector2(0, h)], seg)
	xf = keep
