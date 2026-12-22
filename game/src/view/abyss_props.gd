class_name AbyssProps
extends RefCounted
## [아직 화면에 안 놓였다] 메시가 지어지는 것만 확인했다(g1.3.230 뒤 작업분).
## 모래의 왕국 살림(기획서 20 「자리마다 하던 일」): 이름 하나 = 메시 몇 장(재질별). AbyssView가 자리 자료(abyss_district.py)대로 MultiMesh로 놓는다.
## 양식 = 둥근 평면·돌려 깎은 몸·빈 해 고리(시대 양식 기준서 2장). 앞(손님·걷는 쪽) = -z, 길이 = x.
## 돌려줌 = {재질 이름: ArrayMesh}. 재질: stone 돌 · clay 흙그릇 · cloth 굳은 천 · wood 나무 · alloy 바랜 합금 · dark 그을음·빈 속

var _b: Dictionary = {}


static func build(kind: String) -> Dictionary:
	var p := AbyssProps.new()
	if not p.has_method("_" + kind):
		push_error("AbyssProps: 모르는 물건 " + kind)
		return {}
	p.call("_" + kind)
	var out := {}
	for k: String in p._b:
		out[k] = (p._b[k] as AbyssMesh).done()
	return out


func m(mat: String) -> AbyssMesh:
	if not _b.has(mat):
		_b[mat] = AbyssMesh.new()
	return _b[mat]


func _box(mat: String, c: Vector3, size: Vector3, bev := 0.04) -> void:
	m(mat).box(c - size * 0.5, c + size * 0.5, bev)


func _turned(mat: String, at: Vector3, rot: Vector3, f: Callable) -> void:
	var b := m(mat)
	b.xf = Transform3D(Basis.from_euler(rot), at)
	f.call(b)
	b.xf = Transform3D.IDENTITY


func _ring(mat: String, c: Vector3, r: float, thick: float, axis: Vector3, seg := 36, flat := 1.0) -> void:
	var u := (Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).cross(axis).normalized()
	m(mat).tube(AbyssMesh.circle(c, r, u, axis.cross(u).normalized(), seg), thick, 8, axis, Color(0, 1, 0), -1, flat)


func _pot(at: Vector3, k: float, seg := 14) -> void:
	m("clay").lathe([Vector2(0.16, 0) * k, Vector2(0.30, 0.18) * k, Vector2(0.36, 0.44) * k, Vector2(0.30, 0.68) * k, Vector2(0.17, 0.80) * k, Vector2(0.17, 0.88) * k,
		Vector2(0.23, 0.95) * k, Vector2(0.18, 0.95) * k], seg, at)
	m("dark").lathe([Vector2(0.185 * k, 0.90 * k), Vector2(0, 0.86 * k)], seg, at)


func _bowl(at: Vector3, r: float) -> void:
	m("clay").lathe([Vector2(r * 0.4, 0), Vector2(r, r * 0.6), Vector2(r * 0.88, r * 0.6), Vector3(0, r * 0.25, 0.5)], 12, at)


func _loaf(mat: String, at: Vector3, r: float, h: float) -> void:
	m(mat).lathe([Vector2(r * 0.9, 0), Vector2(r, h * 0.4), Vector2(r * 0.72, h * 0.85), Vector2(0, h)], 10, at)


func _legs(mat: String, w: float, d: float, h: float, t := 0.09) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(mat, Vector3(sx * (w * 0.5 - t), h * 0.5, sz * (d * 0.5 - t)), Vector3(t, h, t), 0.015)


# ------------------------------------------------------------------ 기다리던 이들

func _bundle() -> void:
	# 보따리: 이불을 말아 묶은 짐과 그 위의 작은 상자
	_turned("cloth", Vector3(-0.62, 0.3, 0), Vector3(0, 0, -PI * 0.5), func(b: AbyssMesh) -> void:
		b.lathe([Vector2(0, 0), Vector2(0.24, 0.02), Vector2(0.30, 0.12), Vector2(0.27, 0.36), Vector2(0.31, 0.62), Vector2(0.27, 0.88), Vector2(0.30, 1.12), Vector2(0.24, 1.22), Vector2(0, 1.24)], 12))
	for x: float in [-0.26, 0.26]:
		_ring("wood", Vector3(x, 0.3, 0), 0.285, 0.025, Vector3.RIGHT, 16)
	_box("wood", Vector3(0.1, 0.72, 0.02), Vector3(0.62, 0.26, 0.42), 0.03)
	_box("cloth", Vector3(-0.1, 0.22, 0.52), Vector3(0.7, 0.44, 0.42), 0.14)


func _jar() -> void:
	_pot(Vector3.ZERO, 1.0)


func _bench() -> void:
	_box("stone", Vector3(0, 0.47, 0), Vector3(1.9, 0.17, 0.78), 0.05)
	for x: float in [-0.65, 0.65]:
		_box("stone", Vector3(x, 0.2, 0), Vector3(0.28, 0.42, 0.6), 0.04)


func _sunring() -> void:
	# 빈 해를 인 등대: 저녁마다 켜지던 거리의 등. 지금은 테만 남았다
	m("stone").lathe([Vector2(1.0, 0), Vector2(1.0, 0.32), Vector2(0.82, 0.38), Vector2(0.55, 0.42), Vector2(0.44, 1.2), Vector2(0.60, 1.32), Vector2(0.60, 1.48), Vector2(0, 1.5)], 24)
	_ring("stone", Vector3(0, 3.02, 0), 1.45, 0.20, Vector3.BACK, 44, 1.2)
	_ring("alloy", Vector3(0, 3.02, 0), 1.16, 0.05, Vector3.BACK, 40)
	_ring("alloy", Vector3(0, 3.02, 0), 0.5, 0.045, Vector3.BACK, 28)
	for a in 6:
		var d := Vector3(cos(TAU * a / 6.0), sin(TAU * a / 6.0), 0)
		m("alloy").rod(Vector3(0, 3.02, 0) + d * 0.5, Vector3(0, 3.02, 0) + d * 1.3, 0.025, 6)


func _post() -> void:
	m("stone").lathe([Vector2(0.24, 0), Vector2(0.18, 0.9), Vector2(0.26, 0.96), Vector2(0.26, 1.1), Vector2(0, 1.16)], 14)
	_ring("alloy", Vector3(0, 0.98, 0), 0.265, 0.03, Vector3.UP, 20)


# ------------------------------------------------------------------ 우물 광장

func _well() -> void:
	var s := m("stone")
	s.lathe([Vector2(4.4, 0), Vector2(4.4, 0.26), Vector2(4.3, 0.32), Vector2(3.7, 0.32), Vector2(3.6, 0.36), Vector2(3.55, 1.05), Vector2(3.45, 1.15), Vector2(2.8, 1.15), Vector2(2.7, 1.05), Vector3(2.7, 0.5, 0.35)], 56)
	s.lathe([Vector2(2.7, 0.52), Vector2(1.6, 0.60), Vector2(0, 0.74)], 40)
	# 물을 끌어 올리던 큰 고리: 우물에 걸터선 빈 해
	_ring("stone", Vector3(0, 3.1, 0), 3.15, 0.30, Vector3(0.7071, 0, 0.7071), 60, 1.25)
	_ring("alloy", Vector3(0, 3.1, 0), 2.72, 0.07, Vector3(0.7071, 0, 0.7071), 56)
	m("wood").rod(Vector3(0, 6.0, 0), Vector3(0, 1.7, 0), 0.035, 6)
	m("alloy").lathe([Vector2(0.26, 1.2), Vector2(0.34, 1.7), Vector2(0.28, 1.7), Vector3(0.2, 1.3, 0.4)], 16)
	for a in 24:      # 물 긷는 줄에 닳은 자리마다 박은 합금 턱
		var t := TAU * a / 24.0
		_turned("alloy", Vector3(cos(t) * 3.12, 1.17, sin(t) * 3.12), Vector3(0, -t, 0), func(b: AbyssMesh) -> void: b.box(Vector3(-0.32, -0.03, -0.05), Vector3(0.32, 0.03, 0.05), 0.01))


func _runnel() -> void:
	for z: float in [-0.42, 0.42]:
		_box("stone", Vector3(0, 0.03, z), Vector3(11.6, 0.14, 0.16), 0.03)
	_box("dark", Vector3(0, 0.012, 0), Vector3(11.6, 0.02, 0.68), 0.004)


func _basin() -> void:
	m("stone").lathe([Vector2(0.95, 0), Vector2(1.0, 0.2), Vector2(1.45, 0.62), Vector2(1.45, 0.78), Vector2(1.22, 0.78), Vector3(1.0, 0.5, 0.45), Vector3(0, 0.44, 0.7)], 28)
	_ring("alloy", Vector3(0, 0.79, 0), 1.33, 0.035, Vector3.UP, 32)


func _column() -> void:
	m("stone").lathe([Vector2(0.95, 0), Vector2(0.95, 0.35), Vector2(0.72, 0.5), Vector2(0.60, 0.8), Vector2(0.50, 5.6), Vector2(0.72, 5.8), Vector2(0.72, 6.1), Vector2(0, 6.15)], 22)
	_ring("stone", Vector3(0, 7.15, 0), 0.92, 0.17, Vector3.RIGHT, 32, 1.2)
	_ring("alloy", Vector3(0, 0.62, 0), 0.68, 0.05, Vector3.UP, 28)


func _rack() -> void:
	for x: float in [-1.5, 1.5]:
		m("wood").rod(Vector3(x, 0, 0), Vector3(x, 2.0, 0), 0.055)
	m("wood").rod(Vector3(-1.65, 1.95, 0), Vector3(1.65, 1.95, 0), 0.04)
	# 널어 둔 채 굳은 천 석 장: 아랫단이 바람에 밀린 모양 그대로다
	var i := 0
	for q: Array in [[-1.35, 0.85, 1.35], [-0.38, 0.75, 0.95], [0.5, 0.9, 1.2]]:
		_cloth(Vector3(q[0], 1.96, 0), q[1], q[2], 0.35, i * 1.7)
		i += 1


func _cloth(top: Vector3, w: float, h: float, blow: float, ph: float) -> void:
	var b := m("cloth")
	var f := func(i: int, j: int) -> Vector3:
		var u := i / 6.0
		var v := j / 5.0
		return top + Vector3(u * w, -v * h, blow * v * v + sin(u * 7.0 + ph + v * 2.0) * 0.07 * (0.3 + v))
	for i in 6:
		for j in 5:
			var q := [f.call(i, j), f.call(i + 1, j), f.call(i + 1, j + 1), f.call(i, j + 1)]
			var nr: Vector3 = (q[1] - q[0]).cross(q[3] - q[0]).normalized()
			for s: float in [-1.0, 1.0]:
				b._face(q, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [Color(0, 1, 0), Color(0, 1, 0), Color(0, 1, 0), Color(0, 1, 0)], nr * s)


# ------------------------------------------------------------------ 집과 거리

func _table() -> void:
	_box("wood", Vector3(0, 0.70, 0), Vector3(3.6, 0.10, 1.2), 0.04)
	for x: float in [-1.3, 1.3]:
		_box("wood", Vector3(x, 0.34, 0), Vector3(0.16, 0.66, 0.9), 0.03)
	var n := 0
	for x: float in [-1.35, -0.45, 0.45, 1.35]:
		for s: float in [-1.0, 1.0]:
			_bowl(Vector3(x, 0.75, s * 0.36), 0.15)
			n += 1
			var out := 1.05 if n != 5 else 1.75      # 의자 하나만 뒤로 밀려나 있다
			m("wood").lathe([Vector2(0.17, 0), Vector2(0.14, 0.4), Vector2(0.23, 0.42), Vector2(0.23, 0.48), Vector2(0, 0.49)], 12, Vector3(x + (0.25 if n == 5 else 0.0), 0, s * out))
	m("clay").lathe([Vector2(0.18, 0), Vector2(0.34, 0.14), Vector2(0.36, 0.22), Vector2(0.30, 0.22), Vector3(0, 0.12, 0.5)], 16, Vector3(0, 0.75, 0))
	_loaf("cloth", Vector3(0.92, 0.75, 0.02), 0.16, 0.12)
	_loaf("cloth", Vector3(-0.9, 0.75, 0.05), 0.15, 0.11)


func _hearth() -> void:
	m("stone").lathe([Vector2(0.9, 0), Vector2(0.9, 0.42), Vector2(0.78, 0.5), Vector2(0.6, 0.5), Vector3(0.55, 0.3, 0.5)], 24)
	m("dark").lathe([Vector2(0.56, 0.31), Vector2(0, 0.38)], 18)
	m("alloy").lathe([Vector2(0.2, 0.5), Vector2(0.34, 0.62), Vector2(0.34, 0.8), Vector2(0.28, 0.8), Vector3(0, 0.66, 0.5)], 18)


func _doorstep() -> void:
	_box("stone", Vector3(0, 0.05, 0), Vector3(2.8, 0.14, 1.5), 0.03)
	_box("stone", Vector3(0, 0.16, 0.25), Vector3(2.2, 0.14, 0.95), 0.03)


func _stall() -> void:
	# 좌판: 돌 받침에 나무 판, 그릇과 천, 등 뒤 두 기둥에서 드리운 차양은 굳어 돌판 같다
	_box("wood", Vector3(0, 0.80, 0.1), Vector3(3.0, 0.09, 1.0), 0.03)
	for x: float in [-1.1, 1.1]:
		_box("stone", Vector3(x, 0.38, 0.1), Vector3(0.36, 0.76, 0.8), 0.05)
	for x: float in [-1.4, 1.4]:
		m("wood").rod(Vector3(x, 0, 0.75), Vector3(x, 2.5, 0.75), 0.06)
	var b := m("cloth")
	var f := func(i: int, j: int) -> Vector3:
		var u := i / 8.0
		var v := j / 4.0
		return Vector3(lerpf(-1.65, 1.65, u), 2.5 - 0.10 * v - sin(u * PI * 4.0) * 0.035 - 0.42 * v * v, lerpf(0.85, -0.75, v))
	for i in 8:
		for j in 4:
			var q := [f.call(i, j), f.call(i + 1, j), f.call(i + 1, j + 1), f.call(i, j + 1)]
			var nr: Vector3 = (q[1] - q[0]).cross(q[3] - q[0]).normalized()
			for s: float in [-1.0, 1.0]:
				b._face(q, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [Color(0.3, 1, 0), Color(0.3, 1, 0), Color(0.3, 1, 0), Color(0.3, 1, 0)], nr * s)
	for q: Array in [[-1.1, -0.1, 0.2], [-0.62, 0.0, 0.16], [-0.2, -0.15, 0.19]]:
		_bowl(Vector3(q[0], 0.845, q[1]), q[2])
	_box("cloth", Vector3(0.45, 0.91, 0.05), Vector3(0.5, 0.13, 0.42), 0.05)
	_box("cloth", Vector3(0.48, 1.02, 0.07), Vector3(0.44, 0.10, 0.38), 0.04)
	_pot(Vector3(1.05, 0.845, 0.1), 0.42, 10)


func _cart() -> void:
	_box("wood", Vector3(0, 0.78, 0), Vector3(2.4, 0.10, 1.2), 0.03)
	for z: float in [-0.58, 0.58]:
		_box("wood", Vector3(0, 0.96, z), Vector3(2.4, 0.26, 0.06), 0.02)
	for z: float in [-0.74, 0.74]:
		_ring("wood", Vector3(-0.15, 0.62, z), 0.56, 0.065, Vector3.BACK, 28)
		for a in 4:
			var d := Vector3(cos(PI * a / 4.0), sin(PI * a / 4.0), 0) * 0.54
			m("wood").rod(Vector3(-0.15, 0.62, z) - d, Vector3(-0.15, 0.62, z) + d, 0.03, 5)
	for z: float in [-0.42, 0.42]:
		m("wood").rod(Vector3(1.1, 0.78, z), Vector3(2.5, 0.16, z * 0.8), 0.045, 6)
	_loaf("cloth", Vector3(-0.7, 0.83, -0.15), 0.36, 0.46)
	_loaf("cloth", Vector3(-0.05, 0.83, 0.15), 0.38, 0.42)
	_pot(Vector3(0.65, 0.83, -0.2), 0.62, 12)


func _planter() -> void:
	# 마른 나무가 선 화분: 잎은 없고 가지만 해 있던 쪽으로 뻗었다
	m("stone").lathe([Vector2(0.8, 0), Vector2(0.95, 0.5), Vector2(1.0, 0.56), Vector2(1.0, 0.68), Vector2(0.84, 0.68), Vector3(0.8, 0.52, 0.5), Vector3(0, 0.6, 0.8)], 24)
	var t := m("wood")
	t.rod(Vector3(0, 0.5, 0), Vector3(-0.1, 1.6, -0.06), 0.11, 8, 0.075)
	for q: Array in [[-0.1, 1.6, -0.06, -0.75, 2.6, -0.5, 0.06], [-0.1, 1.55, -0.06, 0.35, 2.5, -0.35, 0.055], [-0.07, 1.25, -0.04, -0.5, 1.95, 0.45, 0.045],
			[-0.75, 2.6, -0.5, -1.25, 3.0, -0.9, 0.035], [-0.75, 2.6, -0.5, -0.6, 3.2, -0.85, 0.035], [0.35, 2.5, -0.35, 0.2, 3.1, -0.8, 0.032], [0.35, 2.5, -0.35, 0.8, 2.85, -0.45, 0.03]]:
		t.rod(Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], q[5]), q[6], 6, float(q[6]) * 0.5)


func _sacks() -> void:
	for q: Array in [[-0.42, 0.0, 0.05, 0.4], [0.35, 0.0, -0.15, 0.42], [0.1, 0.0, 0.5, 0.36], [0.0, 0.42, 0.08, 0.36]]:
		var r: float = q[3]
		m("cloth").lathe([Vector2(r * 0.7, 0), Vector2(r, r * 0.35), Vector2(r * 0.92, r * 0.9), Vector2(r * 0.4, r * 1.25), Vector2(r * 0.22, r * 1.35), Vector2(r * 0.34, r * 1.55), Vector2(0, r * 1.5)], 11, Vector3(q[0], q[1], q[2]))


func _slab() -> void:
	# 쓰러진 벽 토막: 층 띠가 그대로 붙어 있어 어느 벽에서 떨어졌는지 보인다
	_turned("stone", Vector3(0, 0.55, 0), Vector3(0.22, 0, -0.10), func(b: AbyssMesh) -> void:
		b.box(Vector3(-2.3, -0.8, -1.3), Vector3(2.1, 0.5, 1.2), 0.12)
		b.box(Vector3(-2.35, -0.85, 0.2), Vector3(2.0, 0.75, 0.62), 0.08))
	_turned("stone", Vector3(2.5, 0.25, 0.9), Vector3(0.4, 0.7, 0.3), func(b: AbyssMesh) -> void: b.box(Vector3(-0.6, -0.4, -0.5), Vector3(0.6, 0.4, 0.5), 0.12))
	_turned("stone", Vector3(-1.6, 0.18, 1.7), Vector3(-0.3, 0.3, 0.5), func(b: AbyssMesh) -> void: b.box(Vector3(-0.4, -0.3, -0.35), Vector3(0.45, 0.3, 0.35), 0.09))


func _rib() -> void:
	# 물길을 두른 갈비(길 방향 = x)
	var b := m("stone")
	b.xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	b.arch(Vector3(0, 2.7, 0), 2.0, 2.5, 0.34, 0.0, PI, 20)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(s * 2.25 - 0.36, -0.2, -0.42), Vector3(s * 2.25 + 0.36, 2.8, 0.42), 0.1)
	b.xf = Transform3D.IDENTITY


# ------------------------------------------------------------------ 계단 광장·해시계

func _dais() -> void:
	var s := m("stone")
	var pr: Array = []
	for i in 4:
		pr.append_array([Vector2(5.2 - i * 0.75, i * 0.26), Vector2(5.2 - i * 0.75, i * 0.26 + 0.26)])
	pr.append(Vector2(0, 1.08))
	s.lathe(pr, 56)
	_ring("stone", Vector3(0, 5.0, 0), 3.6, 0.42, Vector3(0.7071, 0, 0.7071), 72, 1.25)
	_ring("alloy", Vector3(0, 5.0, 0), 3.06, 0.08, Vector3(0.7071, 0, 0.7071), 64)
	_ring("alloy", Vector3(0, 5.0, 0), 1.3, 0.09, Vector3(0.7071, 0, 0.7071), 44)
	for a in 8:
		var t := TAU * (a + 0.5) / 8.0
		var d := Vector3(cos(t) * 0.7071, sin(t), -cos(t) * 0.7071)
		m("alloy").rod(Vector3(0, 5.0, 0) + d * 1.3, Vector3(0, 5.0, 0) + d * 3.3, 0.04, 6)


func _tier() -> void:
	_box("stone", Vector3(0, 0.22, 0), Vector3(4.7, 0.50, 1.15), 0.07)
	_box("stone", Vector3(0, 0.40, -0.42), Vector3(4.5, 0.50, 0.28), 0.05)


func _gnomon() -> void:
	# 바늘이 섰던 자리: 밑동만 남고 부러진 자루가 비스듬히 얹혔다
	m("stone").lathe([Vector2(3.4, 0), Vector2(3.4, 0.3), Vector2(2.9, 0.36), Vector2(2.8, 0.8), Vector2(2.2, 0.9), Vector2(0, 0.95)], 48)
	_turned("stone", Vector3(0, 0.6, 0), Vector3(0, PI, 0.62), func(b: AbyssMesh) -> void:
		b.box(Vector3(-0.8, 0.0, -0.5), Vector3(8.6, 1.25, 0.5), 0.2)
		b.box(Vector3(8.4, 0.12, -0.36), Vector3(10.2, 0.98, 0.36), 0.3))
	_turned("alloy", Vector3(0, 0.6, 0), Vector3(0, PI, 0.62), func(b: AbyssMesh) -> void: b.box(Vector3(-0.4, 1.2, -0.12), Vector3(9.4, 1.31, 0.12), 0.03))
	_ring("alloy", Vector3(0, 0.38, 0), 3.12, 0.06, Vector3.UP, 56)


func _hour() -> void:
	m("stone").lathe([Vector2(0.95, 0), Vector2(0.95, 0.25), Vector2(0.72, 0.32), Vector2(0.62, 2.1), Vector2(0.52, 2.35), Vector2(0, 2.42)], 20)
	_ring("alloy", Vector3(0, 1.9, 0), 0.655, 0.045, Vector3.UP, 24)
	_ring("alloy", Vector3(-0.62, 1.25, 0), 0.26, 0.035, Vector3.RIGHT, 20)


func _tick() -> void:
	_box("alloy", Vector3(0, 0.02, 0), Vector3(2.4, 0.05, 0.22), 0.015)


func _lantern() -> void:
	m("stone").lathe([Vector2(0.9, 0), Vector2(0.9, 0.3), Vector2(0.4, 0.42), Vector2(0.26, 2.2), Vector2(0.55, 2.4), Vector2(0.55, 2.55), Vector2(0, 2.6)], 20)
	for a in 6:
		var t := TAU * a / 6.0
		m("alloy").rod(Vector3(cos(t) * 0.42, 2.55, sin(t) * 0.42), Vector3(cos(t) * 0.42, 3.4, sin(t) * 0.42), 0.03, 6)
	m("alloy").lathe([Vector2(0.55, 3.4), Vector2(0.5, 3.52), Vector2(0.12, 3.8), Vector2(0, 3.82)], 18)
	m("dark").lathe([Vector2(0.2, 2.6), Vector2(0.26, 2.8), Vector2(0, 3.1)], 12)


# ------------------------------------------------------------------ 옆길의 일터

func _silo() -> void:
	m("clay").lathe([Vector2(1.9, 0), Vector2(2.45, 0.9), Vector2(2.6, 2.2), Vector2(2.3, 3.6), Vector2(1.5, 4.6), Vector2(1.0, 4.85), Vector2(1.0, 5.2), Vector2(0.8, 5.2), Vector3(0.75, 4.9, 0.4), Vector3(0, 4.9, 0.4)], 30)
	for y: float in [1.2, 2.9]:
		_ring("wood", Vector3(0, y, 0), 2.52, 0.06, Vector3.UP, 40)
	_box("dark", Vector3(0, 0.75, -2.32), Vector3(0.7, 0.7, 0.16), 0.03)
	m("cloth").lathe([Vector2(1.15, 0), Vector2(0.7, 0.22), Vector2(0, 0.5)], 16, Vector3(0, 0, -2.75))


func _oven() -> void:
	m("clay").lathe([Vector2(1.25, 0), Vector2(1.25, 0.5), Vector2(1.15, 0.95), Vector2(0.8, 1.4), Vector2(0.34, 1.6), Vector2(0.3, 1.85), Vector2(0.2, 1.85), Vector3(0.18, 1.6, 0.3), Vector3(0, 1.6, 0.3)], 24)
	_turned("dark", Vector3(0, 0.62, -1.12), Vector3(PI * 0.5 - 0.12, 0, 0), func(b: AbyssMesh) -> void: b.lathe([Vector2(0.38, -0.12), Vector2(0.38, 0.1), Vector2(0, 0.1)], 18))
	_box("stone", Vector3(0, 0.24, -1.32), Vector3(1.0, 0.12, 0.5), 0.03)
	m("dark").lathe([Vector2(0.5, 0.006), Vector2(0.3, 0.05), Vector2(0, 0.08)], 12, Vector3(0.2, 0, -1.75))


func _board() -> void:
	_box("wood", Vector3(0, 0.78, 0), Vector3(2.1, 0.08, 0.8), 0.025)
	_legs("wood", 2.0, 0.7, 0.76)
	for q: Array in [[-0.75, 0.1], [-0.4, -0.12], [-0.05, 0.08], [0.3, -0.1]]:
		_loaf("cloth", Vector3(q[0], 0.82, q[1]), 0.15, 0.11)
	_bowl(Vector3(0.75, 0.82, 0.05), 0.2)


func _clepsydra() -> void:
	# 물시계: 그릇 셋이 층층이, 위에서 듣는 물이 아래 눈금통을 채웠다
	_box("stone", Vector3(0, 1.5, 0.55), Vector3(1.0, 3.0, 0.45), 0.08)
	for i in 3:
		var y := 2.55 - i * 0.95
		m("clay").lathe([Vector2(0.18, y - 0.1), Vector2(0.5 + i * 0.08, y + 0.26), Vector2(0.44 + i * 0.08, y + 0.26), Vector3(0, y + 0.1, 0.5)], 20, Vector3(0, 0, -0.1 - i * 0.12))
		_box("stone", Vector3(0, y - 0.14, 0.15), Vector3(0.34, 0.12, 0.7), 0.03)
	m("alloy").lathe([Vector2(0.62, 0), Vector2(0.62, 0.42), Vector2(0.54, 0.42), Vector3(0, 0.25, 0.4)], 24, Vector3(0, 0, -0.5))


func _sphere() -> void:
	m("stone").lathe([Vector2(1.5, 0), Vector2(1.5, 0.3), Vector2(1.1, 0.4), Vector2(0.4, 0.6), Vector2(0.34, 1.1), Vector2(0, 1.1)], 28)
	var c := Vector3(0, 2.6, 0)
	_ring("alloy", c, 1.6, 0.09, Vector3.UP, 52)
	_ring("alloy", c, 1.5, 0.07, Vector3(0.5, 0.2, 0.84).normalized(), 52)
	_ring("alloy", c, 1.38, 0.06, Vector3(-0.75, 0.3, 0.6).normalized(), 48)
	m("clay").lathe([Vector2(0, -0.3), Vector2(0.22, -0.2), Vector2(0.3, 0), Vector2(0.22, 0.2), Vector2(0, 0.3)], 14, c)


func _winch() -> void:
	# 사슬 감는 얼레: 옆으로 누운 통에 사슬이 감긴 채 멎었다
	_turned("wood", Vector3(-1.5, 1.7, 0), Vector3(0, 0, -PI * 0.5), func(b: AbyssMesh) -> void: b.lathe([Vector2(0.95, 0), Vector2(0.95, 3.0)], 22))
	for i in 7:
		_ring("alloy", Vector3(-1.15 + i * 0.38, 1.7, 0), 1.05, 0.13, Vector3.RIGHT, 28)
	for x: float in [-1.75, 1.75]:
		_ring("stone", Vector3(x, 1.7, 0), 1.45, 0.17, Vector3.RIGHT, 36)
		_box("stone", Vector3(x, 0.85, 0), Vector3(0.42, 1.7, 1.1), 0.08)
		_box("stone", Vector3(x, 0.14, 0), Vector3(0.7, 0.28, 2.4), 0.06)
		for a in 4:
			var d := Vector3(0, cos(PI * a / 4.0), sin(PI * a / 4.0)) * 1.4
			m("wood").rod(Vector3(x, 1.7, 0) - d, Vector3(x, 1.7, 0) + d, 0.06, 6)


func _link() -> void:
	_turned("alloy", Vector3(0, 0.32, 0), Vector3(0.12, PI * 0.5, 0.05), func(b: AbyssMesh) -> void: b.chain_link(2.8, 1.8, 0.27))
