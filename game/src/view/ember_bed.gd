class_name EmberBed
extends RefCounted
## 불구덩이 속 숯불 바닥(g1.3.99): 작은 화덕(fire_pit)·지하 화로·쉼터 화로·지붕 없는 집 모닥불이 함께 쓴다.
## 예전 _pit_bed = 납작한 공 하나(고른 주황 발광) + 상자 장작 셋 → 위에서 보면 '납작한 주황 원판'(12-21 성훈 님 지적).
## 지금 = 재 둔덕(가운데가 달아올라 숯 사이로 빛남) + 모난 숯 조각 무더기 + 안쪽 끝이 타 들어간 통나무 셋.
## 메시는 숯불 한가운데를 원점으로 폭 1.45m(구덩이 안쪽 지름 ≈ 1m) 기준으로 짓고 노드 크기로 늘린다 —
## ember_bed 셰이더가 원점에서 거리로 뜨거운 정도를 재므로 화로가 커도 같은 모양으로 읽힌다.

const UNIT := 1.45          ## 이 폭(구덩이 바깥 지름)일 때 크기 1
const BED_R := 0.49         ## 재 둔덕 반지름(구덩이 안쪽 벽까지 — 모자라면 벽 밑 그늘이 검은 초승달로 보임)
const BED_H := 0.055        ## 재 둔덕 가운데 높이
const PHI := 1.618034

static var _ico_v: PackedVector3Array
static var _ico_f: PackedInt32Array


## wid = 구덩이 폭(m), pal = 불 색(ember·rune·twist), seed = 자리마다 다른 모양.
static func build(kit: EnvKit, wid: float, pal: String, seed: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var suf := "" if pal == "ember" or pal == "forge" else "_" + pal
	var root := Node3D.new()
	root.name = "EmberBed"
	var k := wid / UNIT
	root.scale = Vector3(k, k, k)
	root.add_child(_inst(_bed_mesh(rng), kit.named("ember_ash" + suf), false))
	var coal := SurfaceTool.new()
	coal.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 숯 조각: 가운데로 몰린 큰 것 + 둘레 재 위에 흩어진 작은 것(식어서 검음)
	for i in 14:
		var r := 0.2 * sqrt(rng.randf())
		var a := rng.randf() * TAU
		var s := rng.randf_range(0.042, 0.075) * (1.15 - r * 1.5)
		var p := Vector3(cos(a) * r, 0.0, sin(a) * r)
		p.y = bed_h(p.x, p.z) + s * 0.3
		_chunk(coal, rng, p, Vector3(s * rng.randf_range(0.9, 1.3), s * rng.randf_range(0.55, 0.8), s * rng.randf_range(0.8, 1.1)))
	for i in 9:
		var r2 := rng.randf_range(0.23, 0.42)
		var a2 := rng.randf() * TAU
		var s2 := rng.randf_range(0.018, 0.035)
		var p2 := Vector3(cos(a2) * r2, 0.0, sin(a2) * r2)
		p2.y = bed_h(p2.x, p2.z) + s2 * 0.2
		_chunk(coal, rng, p2, Vector3(s2 * 1.2, s2 * 0.6, s2))
	# 통나무 셋: 안쪽 끝은 숯 무더기 위에 걸쳐 타 들어감(가늘고 금 간 숯), 바깥은 그을린 나무껍질
	var a0 := rng.randf() * TAU
	for i in 3:
		var a3 := a0 + TAU * float(i) / 3.0 + rng.randf_range(-0.35, 0.35)
		var d := Vector3(cos(a3), 0.0, sin(a3))
		var side := Vector3(-d.z, 0.0, d.x) * rng.randf_range(-0.05, 0.05)
		var rad := rng.randf_range(0.045, 0.06)
		var tip := d * rng.randf_range(0.03, 0.08) + side + Vector3(0, 0.1 + rng.randf_range(0.0, 0.03), 0)
		var mid := d * rng.randf_range(0.2, 0.24) + side + Vector3(0, 0.0, 0)
		mid.y = bed_h(mid.x, mid.z) + rad * 1.1
		var tail := d * rng.randf_range(0.43, 0.47) + side * 1.4
		tail.y = bed_h(tail.x, tail.z) + rad * 0.9
		_tube(coal, rng, tip, mid, rad * 0.62, rad * 0.88, true, false)
		_tube(wood, rng, mid, tail, rad, rad, false, true)
	coal.index()
	root.add_child(_inst(coal.commit(), kit.named("ember_bed" + suf), true))
	root.add_child(_inst(wood.commit(), kit.named("ruin_wood"), true))
	return root


## 재 둔덕 높이(원점 = 숯불 가운데, 크기 1 기준)
static func bed_h(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z) / BED_R
	return BED_H * maxf(0.0, 1.0 - r * r) + 0.004 * sin(x * 31.0 + z * 17.0) * sin(z * 23.0 - x * 11.0)


static func _inst(m: Mesh, mat: Material, shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## 재 둔덕: 가운데 점 + 고리 넷(가장자리는 들쭉날쭉). 법선은 높이 함수를 미분해 매끈하게.
static func _bed_mesh(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEG := 20
	var rings: Array[float] = [0.0, 0.12, 0.24, 0.35, 1.0]
	var jag: Array[float] = []
	for j in SEG:
		jag.append(rng.randf_range(0.96, 1.04))
	var pts: Array[PackedVector3Array] = []
	for ri in rings.size():
		var ring := PackedVector3Array()
		for j in SEG:
			var a := TAU * float(j) / float(SEG)
			var r := rings[ri] * BED_R if ri < rings.size() - 1 else BED_R * jag[j]
			var x := cos(a) * r
			var z := sin(a) * r
			ring.append(Vector3(x, bed_h(x, z) - (0.012 if ri == rings.size() - 1 else 0.0), z))
		pts.append(ring)
	for ri in rings.size() - 1:
		for j in SEG:
			var j2 := (j + 1) % SEG
			var a := pts[ri][j]
			var b := pts[ri][j2]
			var c := pts[ri + 1][j]
			var d := pts[ri + 1][j2]
			_tri_up(st, a, b, c)
			_tri_up(st, b, d, c)
	return st.commit()


## 위를 보는 삼각형(둔덕): 법선은 높이 함수 미분
static func _tri_up(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.y < 0.0:
		var t := b
		b = c
		c = t
	for p: Vector3 in [a, c, b]:   # Godot 앞면 = 시계 방향
		var e := 0.004
		var nx := (bed_h(p.x + e, p.z) - bed_h(p.x - e, p.z)) / (2.0 * e)
		var nz := (bed_h(p.x, p.z + e) - bed_h(p.x, p.z - e)) / (2.0 * e)
		st.set_normal(Vector3(-nx, 1.0, -nz).normalized())
		st.add_vertex(p)


## 모난 숯 조각: 꼭짓점을 흔든 정이십면체(면마다 꺾인 그늘)
static func _chunk(st: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, size: Vector3) -> void:
	if _ico_v.is_empty():
		_build_ico()
	var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3))
	var vs := PackedVector3Array()
	for v in _ico_v:
		var jit := rng.randf_range(0.72, 1.12)
		vs.append(at + b * (v * jit * size))
	for f in range(0, _ico_f.size(), 3):
		var p0 := vs[_ico_f[f]]
		var p1 := vs[_ico_f[f + 1]]
		var p2 := vs[_ico_f[f + 2]]
		var n := (p1 - p0).cross(p2 - p0)
		if n.dot((p0 + p1 + p2) / 3.0 - at) < 0.0:
			n = -n
			var t := p1
			p1 = p2
			p2 = t
		n = n.normalized()
		st.set_normal(n)
		st.add_vertex(p0)
		st.set_normal(n)
		st.add_vertex(p2)
		st.set_normal(n)
		st.add_vertex(p1)


static func _build_ico() -> void:
	var raw: Array[Vector3] = [
		Vector3(-1, PHI, 0), Vector3(1, PHI, 0), Vector3(-1, -PHI, 0), Vector3(1, -PHI, 0),
		Vector3(0, -1, PHI), Vector3(0, 1, PHI), Vector3(0, -1, -PHI), Vector3(0, 1, -PHI),
		Vector3(PHI, 0, -1), Vector3(PHI, 0, 1), Vector3(-PHI, 0, -1), Vector3(-PHI, 0, 1)]
	for v in raw:
		_ico_v.append(v.normalized())
	_ico_f = PackedInt32Array([0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1])


## 통나무 토막(일곱 모 관): p0 → p1, 반지름 r0 → r1. 숯 쪽(char)은 단면을 들쭉날쭉 깎고, 나무 쪽은 결 UV(1 = 1m)와
## 숯에 가까울수록 그을린 꼭짓점 색. cap = p1 끝 자른 면.
static func _tube(st: SurfaceTool, rng: RandomNumberGenerator, p0: Vector3, p1: Vector3, r0: float, r1: float,
		charred: bool, cap: bool) -> void:
	const SIDES := 7
	const RINGS := 4
	var ax := (p1 - p0).normalized()
	var u := ax.cross(Vector3.UP)
	if u.length() < 0.01:
		u = Vector3.RIGHT
	u = u.normalized()
	var w := u.cross(ax).normalized()
	var ln := p0.distance_to(p1)
	var off := rng.randf() * 5.0
	var rings: Array[PackedVector3Array] = []
	var nrms: Array[PackedVector3Array] = []
	for i in RINGS + 1:
		var t := float(i) / float(RINGS)
		var c := p0.lerp(p1, t)
		var r := lerpf(r0, r1, t)
		var ring := PackedVector3Array()
		var nr := PackedVector3Array()
		for j in SIDES:
			var a := TAU * float(j) / float(SIDES)
			var rad := r * (rng.randf_range(0.78, 1.05) if charred else rng.randf_range(0.95, 1.04))
			var dir := u * cos(a) + w * sin(a)
			ring.append(c + dir * rad)
			nr.append(dir)
		rings.append(ring)
		nrms.append(nr)
	for i in RINGS:
		var t0 := float(i) / float(RINGS)
		var t1 := float(i + 1) / float(RINGS)
		for j in SIDES:
			var j2 := (j + 1) % SIDES
			var q := [rings[i][j], rings[i][j2], rings[i + 1][j], rings[i + 1][j2]]
			var qn := [nrms[i][j], nrms[i][j2], nrms[i + 1][j], nrms[i + 1][j2]]
			var tt := [t0, t0, t1, t1]
			var aa := [float(j), float(j + 1), float(j), float(j + 1)]
			for idx: int in [0, 1, 2, 1, 3, 2]:   # 바깥에서 보아 시계 방향(Godot 앞면)
				_tube_v(st, q[idx], qn[idx], tt[idx], aa[idx], ln, r0, off, charred)
	if cap:
		var cc := p1
		for j in SIDES:
			var j2 := (j + 1) % SIDES
			for pv: Vector3 in [cc, rings[RINGS][j], rings[RINGS][j2]]:
				st.set_normal(ax)
				st.set_color(Color(0.36, 0.33, 0.3))
				var d := pv - cc
				st.set_uv(Vector2(d.dot(u), d.dot(w)) + Vector2(off, 0.3))
				st.add_vertex(pv)
	# 숯 끝(p0)은 막지 않는다 — 숯 무더기에 묻혀 보이지 않음


static func _tube_v(st: SurfaceTool, p: Vector3, n: Vector3, t: float, a: float, ln: float, r: float, off: float, charred: bool) -> void:
	st.set_normal(n)
	if charred:
		st.add_vertex(p)
		return
	var soot := lerpf(0.12, 0.42, smoothstep(0.0, 0.7, t))   # 불 곁 장작은 그을음 — 숯 쪽 끝일수록 검음
	st.set_color(Color(soot, soot * 0.97, soot * 0.95))
	st.set_uv(Vector2(a / 7.0 * TAU * r + off, t * ln))
	st.add_vertex(p)
