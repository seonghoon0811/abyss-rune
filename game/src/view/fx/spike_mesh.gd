class_name SpikeMesh
extends RefCounted
## 보스 기술과 예고 바닥에 돋는 가시 모양(g1.3.215). 예전엔 셋 다 같은 원뿔에 단색 발광이라 종이 고깔처럼 보였다.
##   wax     흘러내리다 굳은 촛농 기둥(g1.3.786)
##   bone    휘어진 뼈 창(밑이 굵고 마디가 있음) · crystal 각진 여섯 면 기둥 + 비스듬히 잘린 끝 · tendril 가늘게 말린 촉수
## 크기 약속: 반지름 1, 높이 1(y -0.5 ~ 0.5) — 쓰는 쪽이 크기를 곱한다. 꼭짓점 색 = 밑은 흙에 물들어 어둡고 끝은 제 색.

const CRYSTAL_SHADER: Shader = preload("res://src/view/shaders/rune_crystal_body.gdshader")
const NOISE: Texture2D = preload("res://assets/textures/noise_rg.png")

static var _mesh := {}
static var _mat := {}

## [y, 반지름, 앞으로 휨]. 밑동도 막는다: 거꾸로 떨어지면 속 빈 고깔이 들여다보였다(g1.3.874)
const PROFILE := {
	"bone": [[-0.60, 0.0, 0.0], [-0.57, 0.62, 0.0], [-0.5, 1.0, 0.0], [-0.30, 0.72, 0.05], [-0.22, 0.86, 0.10], [0.0, 0.60, 0.32], [0.22, 0.42, 0.75], [0.38, 0.24, 1.2], [0.5, 0.0, 1.7]],
	"crystal": [[-0.72, 0.0, -0.2], [-0.5, 0.78, 0.0], [0.12, 1.0, 0.0], [0.5, 0.0, 0.35]],
	"wax": [[-0.5, 1.5, 0.0], [-0.30, 1.0, 0.0], [0.0, 0.78, 0.04], [0.28, 0.62, 0.08], [0.42, 0.40, 0.08], [0.5, 0.0, 0.08]],
	"tendril": [[-0.56, 0.0, 0.0], [-0.5, 1.0, 0.0], [-0.25, 0.70, 0.35], [0.0, 0.52, 1.1], [0.2, 0.38, 1.7], [0.37, 0.24, 1.6], [0.5, 0.0, 0.9]],
}
const SEG := {"wax": 8, "bone": 8, "crystal": 6, "tendril": 6}


static func mesh(kind: String) -> ArrayMesh:
	if _mesh.has(kind):
		return _mesh[kind]
	var rows: Array = PROFILE[kind]
	var n := int(SEG[kind])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1 if kind == "crystal" else 0)
	for j in rows.size() - 1:
		for i in n:
			var q := [_pt(kind, rows[j], i, n), _pt(kind, rows[j], i + 1, n), _pt(kind, rows[j + 1], i + 1, n), _pt(kind, rows[j + 1], i, n)]
			var ca := _shade(float(rows[j][0]))
			var cb := _shade(float(rows[j + 1][0]))
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(ca if k < 2 else cb)
				st.add_vertex(q[k])
	st.generate_normals()
	var m := st.commit()
	_mesh[kind] = m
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
	if kind == "crystal":   # 세계의 룬 결정과 같은 유리 몸(어두운 몸 + 모서리·안쪽 결 빛)
		var c := ShaderMaterial.new()
		c.shader = CRYSTAL_SHADER
		c.set_shader_parameter(&"body", Color(0.10, 0.19, 0.26))
		c.set_shader_parameter(&"glow", Color(0.40, 0.76, 1.0))
		c.set_shader_parameter(&"energy", 0.5)
		c.set_shader_parameter(&"noise_tex", NOISE)
		_mat[kind] = c
		return c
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
		"tendril":
			m.albedo_color = Color(0.07, 0.035, 0.085)
			m.roughness = 0.22
			m.rim = 1.0
			m.rim_tint = 0.2
			m.emission = Color(0.45, 0.20, 0.62)
			m.emission_energy_multiplier = 0.06
	_mat[kind] = m
	return m
