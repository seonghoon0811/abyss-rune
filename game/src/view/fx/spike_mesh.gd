class_name SpikeMesh
extends RefCounted
## 보스 기술과 예고 바닥에 돋는 가시 모양(g1.3.215). 예전엔 셋 다 같은 원뿔에 단색 발광이라 종이 고깔처럼 보였다.
##   wax     흘러내리다 굳은 촛농 기둥(g1.3.786)
##   bone    휘어진 뼈 창(밑이 굵고 마디가 있음) · crystal 각진 여섯 면 기둥 + 비스듬히 잘린 끝 · tendril 가늘게 말린 촉수
##   shade   땅에서 뻗어 앞을 움켜쥐는 그늘 손(g1.3.890) — PROFILE이 아니라 SHADE_LIMBS로 짓는다
##   leg     알과 균열에서 뚫고 나오는 마디진 거미 다리(g1.3.926) — LEG_LIMBS
## 크기 약속: 반지름 1, 높이 1(y -0.5 ~ 0.5) — 쓰는 쪽이 크기를 곱한다. 꼭짓점 색 = 밑은 흙에 물들어 어둡고 끝은 제 색.

const CRYSTAL_SHADER: Shader = preload("res://src/view/shaders/spike_crystal.gdshader")
const GOB_SHADER: Shader = preload("res://src/view/shaders/shade_gob.gdshader")
const LEG_GRAIN: Texture2D = preload("res://assets/textures/bark_diff.jpg")
const LEG_RIDGE: Texture2D = preload("res://assets/textures/bark_nor.jpg")
const NOISE: Texture2D = preload("res://assets/textures/noise_rg.png")

static var _mesh := {}
static var _mat := {}

## [y, 반지름, 앞으로 휨]. 밑동도 막는다: 거꾸로 떨어지면 속 빈 고깔이 들여다보였다(g1.3.874)
const PROFILE := {
	"bone": [[-0.60, 0.0, 0.0], [-0.57, 0.62, 0.0], [-0.5, 1.0, 0.0], [-0.30, 0.72, 0.05], [-0.22, 0.86, 0.10], [0.0, 0.60, 0.32], [0.22, 0.42, 0.75], [0.38, 0.24, 1.2], [0.5, 0.0, 1.7]],
	"crystal": [[-0.72, 0.0, -0.1], [-0.5, 0.64, 0.0], [0.20, 0.55, 0.06], [0.5, 0.0, 0.26]],
	"wax": [[-0.5, 1.5, 0.0], [-0.30, 1.0, 0.0], [0.0, 0.78, 0.04], [0.28, 0.62, 0.08], [0.42, 0.40, 0.08], [0.5, 0.0, 0.08]],
	"tendril": [[-0.56, 0.0, 0.0], [-0.5, 1.0, 0.0], [-0.25, 0.70, 0.35], [0.0, 0.52, 1.1], [0.2, 0.38, 1.7], [0.37, 0.24, 1.6], [0.5, 0.0, 0.9]],
}
## 결정은 한 뿌리에서 여럿이 벌어져 난다. 하나씩 서 있으면 땅에 놓인 달걀로 보였다(g1.3.908)
static var CLUMP: Array[Transform3D] = [
	Transform3D.IDENTITY,
	Transform3D(Vector3(0.55, 0.0, 0.12), Vector3(1.05, 0.62, 0.25), Vector3(-0.12, 0.0, 0.55), Vector3(0.78, -0.16, 0.16)),
	Transform3D(Vector3(0.42, 0.0, -0.10), Vector3(-0.85, 0.44, -0.75), Vector3(0.10, 0.0, 0.42), Vector3(-0.60, -0.24, -0.52)),
	Transform3D(Vector3(0.36, 0.0, 0.05), Vector3(-0.35, 0.36, 0.95), Vector3(-0.05, 0.0, 0.36), Vector3(-0.22, -0.28, 0.78)),
	Transform3D(Vector3(0.30, 0.0, -0.08), Vector3(1.25, 0.26, -1.10), Vector3(0.06, 0.0, 0.30), Vector3(0.62, -0.20, -0.72)),
	Transform3D(Vector3(0.26, 0.0, 0.06), Vector3(-1.45, 0.24, 0.55), Vector3(-0.05, 0.0, 0.26), Vector3(-0.86, -0.20, 0.30)),
]
const SEG := {"wax": 8, "bone": 8, "crystal": 6, "tendril": 6}


## 그늘 손: 마디마다 [앞(+x), 위, 옆, 굵기]. 굵기 1 = 반지름 하나. 팔 하나, 손바닥, 손가락 넷, 엄지.
const SHADE_TALL := 12.5   ## 높이 1에 드는 반지름 수: 쓰는 쪽이 높이를 반지름의 12.5배로 넘기면 비율이 맞는다
const SHADE_LIMBS := [
	[[0.0, -6.2, 0.0, 0.95], [0.0, 0.0, 0.0, 0.85], [0.15, 1.5, 0.05, 0.56], [0.45, 2.6, 0.0, 0.50], [0.85, 3.4, 0.0, 0.74], [1.35, 4.1, 0.0, 0.66], [1.6, 4.4, 0.0, 0.0]],
	[[0.9, 3.6, -0.50, 0.30], [1.6, 4.7, -0.95, 0.30], [2.5, 5.2, -1.35, 0.22], [3.3, 4.8, -1.50, 0.16], [3.7, 4.0, -1.45, 0.0]],
	[[1.0, 3.8, -0.18, 0.32], [1.8, 5.1, -0.32, 0.32], [2.9, 5.6, -0.45, 0.24], [3.8, 5.1, -0.50, 0.17], [4.2, 4.2, -0.48, 0.0]],
	[[1.0, 3.8, 0.18, 0.32], [1.9, 4.9, 0.34, 0.31], [3.0, 5.2, 0.50, 0.23], [3.8, 4.6, 0.55, 0.17], [4.1, 3.7, 0.52, 0.0]],
	[[0.9, 3.5, 0.50, 0.28], [1.7, 4.4, 1.00, 0.27], [2.5, 4.7, 1.35, 0.20], [3.2, 4.2, 1.50, 0.15], [3.5, 3.5, 1.45, 0.0]],
	[[0.7, 3.0, -0.45, 0.32], [1.2, 3.3, -1.35, 0.28], [2.0, 3.3, -1.85, 0.20], [2.7, 2.9, -1.90, 0.0]],
]

## 마디진 다리: 곧게 솟다가 무릎에서 꺾여 앞을 찍는다. 무릎은 불거지고 겉에 가시털이 있다.
const LEG_TALL := 11.0
const LEG_LIMBS := [
	[[-0.6, -6.0, 0.0, 0.95], [0.0, 0.0, 0.0, 0.85], [0.25, 2.6, 0.0, 0.62], [0.35, 4.4, 0.05, 0.50], [0.40, 4.9, 0.05, 0.80], [0.60, 5.4, 0.05, 0.72], [1.3, 7.0, 0.0, 0.46], [2.2, 8.9, 0.0, 0.40],
		[2.5, 9.4, 0.0, 0.64], [3.0, 9.7, 0.0, 0.58], [4.4, 9.2, 0.0, 0.34], [5.8, 7.6, 0.0, 0.22], [6.7, 5.4, 0.0, 0.0]],
	[[1.0, 6.9, 0.0, 0.24], [0.2, 7.9, 0.0, 0.0]], [[1.7, 8.2, 0.0, 0.22], [0.9, 9.3, 0.0, 0.0]], [[0.2, 2.8, 0.0, 0.26], [-0.9, 3.7, 0.0, 0.0]],
	[[3.9, 9.4, 0.0, 0.20], [4.5, 10.5, 0.0, 0.0]], [[5.0, 8.7, 0.0, 0.16], [5.8, 9.5, 0.0, 0.0]],
]


static func _limbs(limbs: Array, tall: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	const N := 10
	for limb: Array in limbs:
		var rings: Array[PackedVector3Array] = []
		for j in limb.size():
			var a: Array = limb[maxi(j - 1, 0)]
			var b: Array = limb[mini(j + 1, limb.size() - 1)]
			var way := Vector3(b[0] - a[0], b[1] - a[1], b[2] - a[2]).normalized()
			var u := way.cross(Vector3.BACK).normalized()
			var w := way.cross(u)
			var ring := PackedVector3Array()
			for i in N:
				var ang := TAU * float(i) / float(N)
				var p := Vector3(limb[j][0], limb[j][1], limb[j][2]) + (u * cos(ang) + w * sin(ang)) * float(limb[j][3])
				ring.append(Vector3(p.x, p.y / tall, p.z))
			rings.append(ring)
		for j in rings.size() - 1:
			for i in N:
				var q := [rings[j][i], rings[j][(i + 1) % N], rings[j + 1][(i + 1) % N], rings[j + 1][i]]
				for k: int in [0, 2, 1, 0, 3, 2]:
					st.set_color(Color.WHITE * clampf(lerpf(0.35, 1.0, float(j if k < 2 else j + 1) / float(maxi(rings.size() - 1, 1))), 0.0, 1.0))
					st.add_vertex(q[k])
	st.index()
	st.generate_normals()
	return st.commit()


static func mesh(name: String) -> ArrayMesh:
	return _build(name, "crystal" if name == "splinter" else name)   # splinter = 튀는 조각 하나(무리 지어 돋은 것이 아님)


static func _build(slot: String, kind: String) -> ArrayMesh:
	if _mesh.has(slot):
		return _mesh[slot]
	if kind == "shade" or kind == "leg":
		_mesh[slot] = _limbs(SHADE_LIMBS, SHADE_TALL) if kind == "shade" else _limbs(LEG_LIMBS, LEG_TALL)
		return _mesh[slot]
	var rows: Array = PROFILE[kind]
	var n := int(SEG[kind])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1 if kind == "crystal" else 0)
	for way: Transform3D in (CLUMP if slot == "crystal" else [Transform3D.IDENTITY]):
		for j in rows.size() - 1:
			for i in n:
				var q := [_pt(kind, rows[j], i, n), _pt(kind, rows[j], i + 1, n), _pt(kind, rows[j + 1], i + 1, n), _pt(kind, rows[j + 1], i, n)]
				var ca := _shade(float(rows[j][0]))
				var cb := _shade(float(rows[j + 1][0]))
				for k: int in [0, 1, 2, 0, 2, 3]:
					st.set_color(ca if k < 2 else cb)
					st.set_uv(Vector2(0.0 if k == 0 or k == 3 else 1.0, 0.0 if k < 2 else 1.0))
					st.add_vertex(way * (q[k] as Vector3))
	st.generate_normals()
	var m := st.commit()
	_mesh[slot] = m
	return m


static func _pt(kind: String, row: Array, i: int, n: int) -> Vector3:
	var a := TAU * float(i % n) / float(n)
	var r := float(row[1])
	if kind == "crystal":      # 면 너비가 고르지 않게
		r *= [1.0, 0.82, 1.05, 0.9, 1.1, 0.78][i % n]
	return Vector3(cos(a) * r + float(row[2]), float(row[0]), sin(a) * r)


static func _shade(y: float) -> Color:
	var k := clampf(y + 0.5, 0.0, 1.0)
	return Color.WHITE * lerpf(0.28, 1.0, smoothstep(0.0, 0.7, k)) + Color(0, 0, 0, 1)


static func material(kind: String) -> Material:
	if _mat.has(kind):
		return _mat[kind]
	if kind == "crystal":   # 돌 섞인 밑동에서 맑아지는 결정(g1.3.908)
		var c := ShaderMaterial.new()
		c.shader = CRYSTAL_SHADER
		c.set_shader_parameter(&"noise_tex", NOISE)
		_mat[kind] = c
		return c
	if kind == "shade":   # 사제장이 퍼내 던지는 그늘과 같은 젖은 진액
		var s := ShaderMaterial.new()
		s.shader = GOB_SHADER
		s.set_shader_parameter(&"noise_tex", NOISE)
		s.set_shader_parameter(&"wet", 0.25)
		_mat[kind] = s
		return s
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.rim_enabled = true
	m.emission_enabled = true
	match kind:
		"bone":
			m.albedo_color = Color(0.66, 0.61, 0.50)
			m.roughness = 0.62
			m.rim = 0.25
			m.emission = Color(0.20, 0.30, 0.24)
			m.emission_energy_multiplier = 0.08
		"wax":
			m.albedo_color = Color(0.70, 0.58, 0.38)
			m.roughness = 0.34
			m.rim = 0.3
			m.emission = Color(0.30, 0.12, 0.03)
			m.emission_energy_multiplier = 0.10
		"leg":   # 어미의 다리와 같은 잿빛 보라 껍질. 결은 잡음으로 울퉁불퉁하게
			m.albedo_color = Color(0.62, 0.50, 0.66)
			m.roughness = 0.42
			m.rim_enabled = true
			m.rim = 0.35
			m.rim_tint = 0.6
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.35
			m.albedo_texture = LEG_GRAIN
			m.normal_enabled = true
			m.normal_texture = LEG_RIDGE
		"tendril":
			m.albedo_color = Color(0.07, 0.035, 0.085)
			m.roughness = 0.22
			m.rim = 1.0
			m.rim_tint = 0.2
			m.emission = Color(0.45, 0.20, 0.62)
			m.emission_energy_multiplier = 0.06
	_mat[kind] = m
	return m
