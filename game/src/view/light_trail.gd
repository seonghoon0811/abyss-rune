class_name LightTrail
extends MeshInstance3D
## 빛길(g1.3.218, 기획서 21): 할 일이 바뀐 자리에서 다음 자리 쪽으로, 땅에 묻힌 룬 홈을 따라 등불 빛이 24m쯤 흐르다 6초 뒤 스러진다.
## 화살표도 늘 떠 있는 안내선도 아니다 — 한 번 흐르고 사라진다. 언제 흐를지는 규칙(Quests)이 정한다.

const SHADER: Shader = preload("res://src/view/shaders/light_trail.gdshader")
const WIDTH := 1.1
const STEP := 0.5
var _t := -1.0
var _time := 6.0
var _mat := ShaderMaterial.new()


func _init() -> void:
	_mat.shader = SHADER
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func flow(path: PackedVector2Array, time: float, terrain: FieldTerrain) -> void:
	# 모서리를 두 번 깎아 부드럽게 → STEP마다 한 토막
	var pts := path
	for k in 3:
		var sm := PackedVector2Array([pts[0]])
		for i in pts.size() - 1:
			sm.append(pts[i].lerp(pts[i + 1], 0.25))
			sm.append(pts[i].lerp(pts[i + 1], 0.75))
		sm.append(pts[pts.size() - 1])
		pts = sm
	var even := PackedVector2Array([pts[0]])
	var left := STEP
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var d := a.distance_to(pts[i])
		while d >= left and d > 0.0:
			a = a.lerp(pts[i], left / d)
			d = a.distance_to(pts[i])
			even.append(a)
			left = STEP
		left -= d
	if even.size() < 3:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in even.size():
		var dir := (even[mini(i + 1, even.size() - 1)] - even[maxi(i - 1, 0)]).normalized().orthogonal() * WIDTH * 0.5
		for s: float in [-1.0, 1.0]:
			var p := even[i] + dir * s
			st.set_uv(Vector2(float(i) * STEP, s * 0.5 + 0.5))
			st.add_vertex(Vector3(p.x, (terrain.height_at(p) if terrain != null else 0.0) + 0.05, p.y))
	for i in even.size() - 1:
		for v: int in [0, 2, 1, 1, 2, 3]:
			st.add_index(i * 2 + v)
	mesh = st.commit()
	_mat.set_shader_parameter(&"len", float(even.size() - 1) * STEP)
	_time = time
	_t = 0.0
	visible = true
	tick(0.0)


func stop() -> void:
	_t = -1.0
	visible = false


func tick(dt: float) -> void:
	if _t < 0.0:
		return
	_t += dt
	_mat.set_shader_parameter(&"t", _t / _time)
	if _t >= _time:
		stop()
