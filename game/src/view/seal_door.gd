extends Node3D
## 봉인된 하강로의 누운 문(7막): 반쪽 돌문 둘이 가운데를 덮고 있다가, 왼쪽 빗장을 밀면 양옆으로 미끄러져 문 너머의 깊은 도시가 보인다.
## 문틀은 sl_seal 모델, 문 너머는 deep_view.gdshader(원판 하나).

const R := 3.2          ## 문 반지름(m) — 문틀의 안쪽 고리(3.3)보다 조금 작다
const SIT := 0.46       ## 문이 얹힌 높이: 문틀의 도드라진 고리 위
const SLIDE := 3.35     ## 한쪽이 미끄러지는 거리
const TIME := 4.2
const VIEW_SHADER: Shader = preload("res://src/view/shaders/deep_view.gdshader")
## 문 윗면의 결: 가운데에서 잰 거리와 높이
const ROWS: Array[Vector2] = [Vector2(0, 0.30), Vector2(1.05, 0.30), Vector2(1.12, 0.23), Vector2(1.95, 0.23), Vector2(2.03, 0.33), Vector2(2.95, 0.33), Vector2(3.12, 0.26), Vector2(3.2, 0.14), Vector2(3.2, 0.0)]

var _leaves: Array[Node3D] = []
var _view: MeshInstance3D
var _open := false
var _told := false


func setup(env: EnvKit) -> void:
	for side: float in [-1.0, 1.0]:
		var leaf := Node3D.new()
		leaf.position.y = SIT
		leaf.set_meta("side", side)
		var stone := MeshInstance3D.new()
		stone.mesh = _half(side)
		stone.material_override = env.named("sl_stone")
		leaf.add_child(stone)
		for r: float in [1.54, 2.5]:
			var line := MeshInstance3D.new()
			line.mesh = _arc(side, r, 0.05, (0.23 if r < 2.0 else 0.33) + 0.012)
			line.material_override = env.named("rune_groove_glow")
			leaf.add_child(line)
		add_child(leaf)
		_leaves.append(leaf)
	_view = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = R - 0.05
	disc.bottom_radius = R - 0.05
	disc.height = 0.01
	disc.radial_segments = 48
	disc.rings = 0
	_view.mesh = disc
	_view.position.y = 0.14
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = VIEW_SHADER
	m.set_shader_parameter(&"throat_r", R - 0.02)
	_view.material_override = m
	_view.visible = false
	add_child(_view)


## 지도에 들어설 때 이미 열려 있으면 열린 채로, 보는 앞에서 빗장을 밀었으면 천천히 연다.
func set_open(on: bool) -> void:
	var first := not _told
	_told = true
	if on == _open:
		return
	_open = on
	_view.visible = on
	for leaf in _leaves:
		var to := float(leaf.get_meta("side")) * SLIDE if on else 0.0
		if first or not is_inside_tree() or not on:
			leaf.position.x = to
		else:
			create_tween().tween_property(leaf, "position:x", to, TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


static func _dir(side: float, k: float) -> Vector3:
	var a := lerpf(-PI * 0.5, PI * 0.5, k)
	return Vector3(cos(a) * side, 0, sin(a))


## 반쪽 문: 결을 반 바퀴 돌리고 맞닿는 면을 막는다.
static func _half(side: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 28
	for i in ROWS.size() - 1:
		var a := ROWS[i]
		var b := ROWS[i + 1]
		for j in N:
			var d0 := _dir(side, float(j) / N)
			var d1 := _dir(side, float(j + 1) / N)
			_quad(st, d0 * a.x + Vector3.UP * a.y, d1 * a.x + Vector3.UP * a.y, d1 * b.x + Vector3.UP * b.y, d0 * b.x + Vector3.UP * b.y, Vector3.UP + (d0 + d1) * (0.0 if b.y >= a.y else 1.0))
		for z: float in [-1.0, 1.0]:   # 맞닿는 면
			var p := Vector3(0, 0, z)
			_quad(st, p * a.x + Vector3.UP * a.y, p * b.x + Vector3.UP * b.y, p * b.x, p * a.x, Vector3(-side, 0, 0))
	st.generate_tangents()
	return st.commit()


static func _arc(side: float, r: float, w: float, y: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 28:
		var d0 := _dir(side, float(j) / 28.0)
		var d1 := _dir(side, float(j + 1) / 28.0)
		var up := Vector3.UP * y
		_quad(st, d0 * (r - w) + up, d1 * (r - w) + up, d1 * (r + w) + up, d0 * (r + w) + up, Vector3.UP)
	st.generate_tangents()
	return st.commit()


## 네모 하나. want = 바깥을 보는 쪽(감는 방향을 여기에 맞춘다).
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, want: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-9:
		n = (d - a).cross(c - a)
	if n.length_squared() < 1e-9:
		return
	n = n.normalized()
	var pts: Array[Vector3] = [a, b, c, a, c, d]
	if n.dot(want) < 0.0:
		n = -n
		pts = [a, c, b, a, d, c]
	for p in pts:
		st.set_color(Color.WHITE)
		st.set_normal(n)
		st.set_uv(Vector2(p.x + p.y * absf(n.x), p.z + p.y * absf(n.z)) * 0.3)
		st.add_vertex(p)
