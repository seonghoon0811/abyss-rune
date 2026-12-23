class_name GlyphKit
extends RefCounted
## 점등사가 쓰는 글자의 몸: 원과 쐐기로 지은 우리 글자(해·심지·물결·달을 본뜸)를 두께 있는 획으로 깎는다.
## 획 = 가운데가 깊게 팬 둑. 붓처럼 머리는 굵고 꼬리는 가늘다. 셰이더 = fx_letter.

const SHADER: Shader = preload("res://src/view/shaders/fx_letter.gdshader")
## 획: [굵기, 점들…] 또는 [굵기, "arc", 가운데 x, y, 반지름, 시작 각, 끝 각]
const FORMS := [
	[[0.19, "arc", 0.0, 0.36, 0.44, 40.0, 335.0], [0.2, -0.84, -0.26, 0.0, -0.32, 0.84, -0.24], [0.19, -0.34, -0.44, -0.4, -0.94], [0.19, 0.34, -0.44, 0.3, -0.9]],   # 뜬 해와 두 다리
	[[0.2, "arc", 0.0, 0.0, 0.8, 100.0, 340.0], [0.18, "arc", 0.1, -0.02, 0.42, 340.0, 130.0], [0.2, 0.34, 0.92, 0.3, 0.5]],   # 말려 든 바람
	[[0.19, "arc", 0.0, 0.16, 0.6, 180.0, 0.0], [0.2, -0.62, 0.1, -0.6, -0.3, -0.7, -0.9], [0.2, 0.62, 0.1, 0.6, -0.3, 0.7, -0.9], [0.18, -0.95, -0.98, 0.0, -0.94, 0.95, -1.0]],   # 문
	[[0.21, -0.7, 0.85, -0.62, 0.0, -0.76, -0.85], [0.18, "arc", 0.22, 0.32, 0.44, 210.0, -100.0], [0.19, -0.3, -0.56, 0.3, -0.6, 0.86, -0.7]],   # 등대와 달
	[[0.2, "arc", -0.86, 0.0, 0.72, 62.0, -62.0], [0.2, "arc", 0.86, 0.0, 0.72, 118.0, 242.0], [0.18, -0.6, 0.02, 0.0, 0.05, 0.62, -0.02]],   # 등진 두 달
	[[0.17, -0.84, 0.6, -0.2, 0.38, 0.3, 0.7, 0.86, 0.5], [0.17, -0.84, 0.06, -0.2, -0.16, 0.3, 0.16, 0.86, -0.04], [0.17, -0.84, -0.48, -0.2, -0.7, 0.3, -0.38, 0.86, -0.58]],   # 물결
	[[0.19, "arc", 0.0, -0.16, 0.54, 180.0, 0.0], [0.2, -0.88, -0.36, 0.0, -0.4, 0.88, -0.34], [0.17, 0.0, 0.94, 0.0, 0.56], [0.17, -0.8, 0.74, -0.52, 0.42], [0.17, 0.8, 0.74, 0.52, 0.42], [0.17, -0.5, -0.72, 0.5, -0.76]],   # 돋는 해
	[[0.2, -0.74, 0.74, 0.0, 0.8, 0.74, 0.7], [0.19, 0.0, 0.72, 0.06, 0.2, -0.06, -0.2], [0.19, "arc", 0.0, -0.5, 0.4, 100.0, 430.0]],   # 매단 등
]
static var _made: Array[ArrayMesh] = []


static func mesh(i: int) -> ArrayMesh:
	if _made.is_empty():
		for f: Array in FORMS:
			_made.append(_build(f))
	return _made[posmod(i, _made.size())]


static func _path(s: Array) -> PackedVector2Array:
	var raw := PackedVector2Array()
	if s[1] is String:
		var n := 14
		for j in n + 1:
			var a := deg_to_rad(lerpf(float(s[5]), float(s[6]), float(j) / n))
			raw.append(Vector2(float(s[2]) + cos(a) * float(s[4]), float(s[3]) + sin(a) * float(s[4])))
		return raw
	var p := PackedVector2Array()
	for j in range(1, s.size(), 2):
		p.append(Vector2(float(s[j]), float(s[j + 1])))
	for j in p.size() - 1:   # 붓으로 그은 듯 살짝 휜 획
		var a := p[maxi(j - 1, 0)]
		var d := p[mini(j + 2, p.size() - 1)]
		for k in 5:
			raw.append(p[j].cubic_interpolate(p[j + 1], a, d, k / 5.0))
	raw.append(p[p.size() - 1])
	return raw


## 눕힌 글자(XZ 평면, 위 = +Y, 글자의 위쪽 = -Z). 크기 1 = 반지름 1쯤.
static func _build(form: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var xs := [-1.0, -0.8, -0.55, 0.0, 0.55, 0.8, 1.0]
	var hs := [-0.12, 0.8, 1.0, 0.3, 1.0, 0.8, -0.12]
	var hot := [0.0, 0.0, 0.45, 1.0, 0.45, 0.0, 0.0]
	var total := 0.0
	var paths: Array[PackedVector2Array] = []
	for s: Array in form:
		var p := _path(s)
		paths.append(p)
		for j in p.size() - 1:
			total += p[j].distance_to(p[j + 1])
	var run := 0.0
	for i in paths.size():
		var p := paths[i]
		var w0 := float((form[i] as Array)[0])
		var rows: Array = []
		for j in p.size():
			var u := float(j) / float(p.size() - 1)
			var t := (p[mini(j + 1, p.size() - 1)] - p[maxi(j - 1, 0)]).normalized()
			var side := Vector2(-t.y, t.x)
			# 머리는 쐐기처럼 굵고 끝은 빠진다. 가장자리는 깎아 낸 듯 고르지 않다
			var w := w0 * (0.35 + 0.65 * smoothstep(0.0, 0.1, u)) * lerpf(1.12, 0.3, pow(u, 1.7)) * (0.93 + 0.14 * absf(sin(float(j) * 2.7 + i)))
			var row: Array = []
			for k in 7:
				var q := p[j] + side * float(xs[k]) * w
				row.append([Vector3(q.x, float(hs[k]) * 0.2 * (0.55 + 0.45 * w / w0), -q.y), Vector2(float(xs[k]) * 0.5 + 0.5, run / total), float(hot[k]) * smoothstep(0.0, 0.08, u) * smoothstep(1.0, 0.9, u)])
			rows.append(row)
			if j < p.size() - 1:
				run += p[j].distance_to(p[j + 1])
		for j in rows.size() - 1:
			for k in 6:
				for v: Array in [rows[j][k], rows[j + 1][k + 1], rows[j + 1][k], rows[j][k], rows[j][k + 1], rows[j + 1][k + 1]]:
					st.set_color(Color(float(v[2]), 0, 0))
					st.set_uv(v[1])
					st.add_vertex(v[0])
	st.generate_normals()
	return st.commit()
