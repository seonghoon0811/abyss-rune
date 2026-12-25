class_name RopeHand
extends Node3D
## 줄로 엮은 큰 손(g1.3.749): 마디마다 다섯 가닥을 꼬아 만든 다발이고 관절은 매듭이다. 원점 = 손바닥 한가운데, +z = 손끝, +y = 손등.
##  자세는 pose()로 매 프레임 준다(굽힘 0 = 폄 ~ 1 = 주먹). 어디로 갈지는 KinanView가 정한다.

const SHADER := preload("res://src/view/shaders/kinan_rope.gdshader")
const BONES := [0.84, 0.62, 0.46]           ## 손가락 마디 길이(m)
const ROOTS := [-0.56, -0.19, 0.19, 0.54]   ## 손가락 뿌리의 옆 자리
const LONG := [0.92, 1.06, 1.0, 0.80]       ## 손가락마다 길이

var side := 1.0                             ## 1 = 왼손(엄지가 -x쪽)
var mat: ShaderMaterial
var _joints: Array[Array] = []              ## 손가락마다 마디 셋
var _curl := PackedFloat32Array([0.2, 0.2, 0.2, 0.2, 0.2])
static var _bits: Dictionary = {}


func build(s: float) -> void:
	side = s
	mat = rope_mat()
	mat.set_shader_parameter(&"len", 1.0)
	_piece(self, _palm())
	for f in 4:
		var row: Array[Node3D] = []
		var at: Node3D = self
		for k in 3:
			var j := Node3D.new()
			j.position = Vector3(ROOTS[f], 0.0, 0.66 - 0.10 * absf(ROOTS[f])) if k == 0 else Vector3(0, 0, BONES[k - 1] * LONG[f])
			at.add_child(j)
			_piece(j, _bundle(BONES[k] * LONG[f], 0.128 - 0.016 * k, k == 2))
			row.append(j)
			at = j
		_joints.append(row)
	var row2: Array[Node3D] = []
	var hold: Node3D = self
	for k in 3:
		var j := Node3D.new()
		j.position = Vector3(-side * 0.62, -0.05, -0.30) if k == 0 else Vector3(0, 0, BONES[k - 1] * 0.86)
		hold.add_child(j)
		_piece(j, _bundle(BONES[k] * 0.86, 0.145 - 0.016 * k, k == 2))
		row2.append(j)
		hold = j
	_joints.append(row2)


func _piece(to: Node3D, mesh: Mesh) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	to.add_child(mi)


static func rope_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
	return m


## curl = 네 손가락의 굽힘, thumb = 엄지의 굽힘, spread = 손가락 사이가 벌어진 정도(-1 모음 ~ 1), k = 이번 프레임에 다가갈 몫.
func pose(curl: float, thumb: float, spread: float, k: float, now: float) -> void:
	for f in 5:
		var want := thumb if f == 4 else curl * (1.0 + 0.10 * sin(now * 1.7 + f * 1.3))
		_curl[f] = lerpf(_curl[f], want, k)
		var c := _curl[f]
		var row := _joints[f]
		if f == 4:
			(row[0] as Node3D).rotation = Vector3(0.25 + 0.7 * c, -side * (0.95 - 0.75 * c), 0.0)
			(row[1] as Node3D).rotation = Vector3(0.15 + 0.6 * c, side * 0.35 * c, 0.0)
			(row[2] as Node3D).rotation = Vector3(0.10 + 0.8 * c, 0.0, 0.0)
			continue
		(row[0] as Node3D).rotation = Vector3(c * 1.45, float(ROOTS[f]) * 0.55 * spread, 0.0)
		(row[1] as Node3D).rotation = Vector3(0.06 + c * 1.65, 0.0, 0.0)
		(row[2] as Node3D).rotation = Vector3(0.04 + c * 1.10, 0.0, 0.0)


# ------------------------------------------------------------------ 짓기

## 길을 따라가는 줄 한 가닥. UV = (둘레 0~1, 길이 m). wrap = 마디를 동여맨 어두운 줄(COLOR.r = 0).
static func strand(st: SurfaceTool, path: PackedVector3Array, r: float, seg := 5, wrap := false) -> void:
	var n := path.size()
	var rows: Array[PackedVector3Array] = []
	var nor: Array[PackedVector3Array] = []
	var far := PackedFloat32Array([0.0])
	for i in n:
		if i > 0:
			far.append(far[i - 1] + path[i].distance_to(path[i - 1]))
		var d := (path[mini(i + 1, n - 1)] - path[maxi(i - 1, 0)]).normalized()
		var u := d.cross(Vector3(0.31, 0.93, 0.17)).normalized()
		var w := d.cross(u)
		var ring := PackedVector3Array()
		var out := PackedVector3Array()
		for k in seg + 1:
			var o := u * cos(TAU * k / seg) + w * sin(TAU * k / seg)
			out.append(o)
			ring.append(path[i] + o * r * (0.35 if i == 0 or i == n - 1 else 1.0))
		rows.append(ring)
		nor.append(out)
	for i in n - 1:
		for k in seg:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				st.set_color(Color.BLACK if wrap else Color.WHITE)
				st.set_uv(Vector2(float(k + c.y) / seg, far[i + c.x]))
				st.set_normal(nor[i + c.x][k + c.y])
				st.add_vertex(rows[i + c.x][k + c.y])


static func _twist(st: SurfaceTool, a: Vector3, b: Vector3, big: float, thin: float, n: int, turns: float, steps: int, phase := 0.0, wrap := false) -> void:
	var d := (b - a).normalized()
	var u := d.cross(Vector3(0.1, 1.0, 0.05)).normalized()
	var w := d.cross(u)
	for s in n:
		var path := PackedVector3Array()
		for i in steps + 1:
			var t := float(i) / steps
			var ang := phase + TAU * (float(s) / n + turns * t)
			path.append(a.lerp(b, t) + (u * cos(ang) + w * sin(ang)) * big * (1.0 + 0.10 * sin(t * PI)))
		strand(st, path, thin, 5, wrap)


static func _done(st: SurfaceTool) -> ArrayMesh:
	st.generate_tangents()
	return st.commit()


## 손가락 한 마디: 꼰 다발과 뿌리의 매듭. 끝마디는 매듭으로 막는다(풀린 올을 늘어놓았더니 짐승 발톱처럼 보였다).
static func _bundle(length: float, r: float, tip: bool) -> ArrayMesh:
	var key := "%.3f_%.3f" % [length, r]
	if _bits.has(key):
		return _bits[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_twist(st, Vector3.ZERO, Vector3(0, 0, length), r * 0.62, r * 0.50, 5, 0.55, 7)
	_twist(st, Vector3(0, 0, -r * 0.55), Vector3(0, 0, r * 0.65), r * 1.16, r * 0.30, 1, 2.6, 26, 0.0, true)   # 매듭
	if tip:
		_twist(st, Vector3(0, 0, length - r * 0.9), Vector3(0, 0, length + r * 0.1), r * 1.05, r * 0.34, 1, 2.8, 26, 1.0, true)   # 손끝을 동여맨 매듭
		for i in 2:   # 매듭 끝에 남은 줄 두 가닥
			var o := Vector3(0.5 - i, 0.2, 0.0) * r
			strand(st, PackedVector3Array([Vector3(0, 0, length) + o * 0.4, Vector3(0, -0.02, length + 0.09) + o, Vector3(0, -0.07, length + 0.16 + 0.03 * i) + o * 1.6]), r * 0.26, 4)
	_bits[key] = _done(st)
	return _bits[key]


## 손바닥: 나란한 다발 여섯을 가로로 세 번 묶었다. 손목에서는 하나로 모인다.
static func _palm() -> ArrayMesh:
	if _bits.has("palm"):
		return _bits["palm"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var x := lerpf(-0.60, 0.60, i / 5.0)
		var mid := Vector3(x, 0.07 * (1.0 - x * x), 0.05)
		_twist(st, Vector3(x * 0.42, 0.02, -0.92), mid, 0.10, 0.085, 4, 0.5, 6, i * 0.7)
		_twist(st, mid, Vector3(x * 1.02, 0.0, 0.70), 0.10, 0.085, 4, 0.4, 5, i * 0.7 + PI)
	for z: float in [-0.62, -0.02, 0.46]:
		var w := 0.50 if z < -0.5 else 0.80
		for o: float in [-0.055, 0.055]:
			var path := PackedVector3Array()
			for k in 25:
				var ang := TAU * k / 24.0
				path.append(Vector3(cos(ang) * w, 0.03 + sin(ang) * 0.24, z + o + 0.03 * sin(ang * 2.0)))
			strand(st, path, 0.055, 5, true)
	_twist(st, Vector3(0, 0.02, -1.25), Vector3(0, 0.02, -0.80), 0.20, 0.12, 6, 0.5, 5)
	_bits["palm"] = _done(st)
	return _bits["palm"]


## 두 점 사이에 놓이는 줄(셰이더가 휜다): UV.y = 0~1.
static func span_mesh() -> ArrayMesh:
	if _bits.has("span"):
		return _bits["span"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 24:
		for k in 6:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var ang := TAU * (k + c.y) / 6.0
				st.set_color(Color.WHITE)
				st.set_uv(Vector2((k + c.y) / 6.0, (i + c.x) / 24.0))
				st.set_normal(Vector3(cos(ang), 0, sin(ang)))
				st.set_tangent(Plane(0, 1, 0, 1))
				st.add_vertex(Vector3(cos(ang), float(i + c.x) / 24.0, sin(ang)))
	_bits["span"] = st.commit()
	return _bits["span"]
