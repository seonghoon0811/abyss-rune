class_name WeaponTrail
extends MeshInstance3D
## 이름 있는 적의 손에 쥔 무기가 지나간 자국(g1.3.545): 게임 거리에서는 몸이 작아 무엇을 휘둘렀는지 안 보였다.
## 자루 끝과 목 사이를 잇는 띠를 프레임마다 이어 붙인다. 빠르게 움직일 때만 짙어지고 LIFE 안에 사라진다. 판정과는 상관없다.

const LIFE := 0.2            ## 자국이 남는 시간(초)
const SLOW := 5.0            ## 끝이 이보다 느리면(m/초) 자국이 없다
const FAST := 15.0           ## 이보다 빠르면 가장 짙다
const NECK := 0.5            ## 띠의 안쪽 가장자리: 쥔 데서 끝까지의 몫
const CUT := 0.22            ## 한 번에 이만큼 넘게 돌면(초당이 아니라 한 프레임, m) 사이를 메워 각지지 않게
const FINE := 6
const TINT := Color(0.95, 0.86, 0.7, 0.62)

var _pole: Node3D
var _reach := 1.0
var _log: Array[Dictionary] = []   ## {a: 끝, b: 목, k: 짙기, age: 나이}
var _im := ImmediateMesh.new()
static var _mat: ShaderMaterial


func setup(pole: Node3D, reach: float) -> void:
	_pole = pole
	_reach = reach
	mesh = _im
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = Shader.new()
		_mat.shader.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;\nvoid fragment() {\n\tfloat rim = smoothstep(0.0, 0.85, UV.y);\n\tALBEDO = COLOR.rgb * (0.7 + 0.6 * smoothstep(0.8, 1.0, UV.y));\n\tALPHA = COLOR.a * rim * rim;\n}\n"
	material_override = _mat


## on = 기술을 쓰는 동안. 몸이 멈칫할 때(맞는 순간)는 자국도 그 자리에 머문다.
func tick(delta: float, on: bool) -> void:
	for d in _log:
		d["age"] = float(d["age"]) + delta
	while not _log.is_empty() and float(_log[0]["age"]) > LIFE:
		_log.pop_front()
	var g := _pole.global_transform
	var tip := g * Vector3(0.0, _reach, 0.0)
	var neck := g * Vector3(0.0, _reach * NECK, 0.0)
	if on and delta > 0.0:
		var speed := 0.0 if _log.is_empty() else tip.distance_to(_log[-1]["a"]) / delta
		_log.append({"a": tip, "b": neck, "k": smoothstep(SLOW, FAST, speed), "age": 0.0})
	elif _log.is_empty() and not visible:
		return
	_draw()


func _draw() -> void:
	_im.clear_surfaces()
	var top := 0.0
	for d in _log:
		top = maxf(top, float(d["k"]))
	visible = _log.size() > 2 and top > 0.02
	if not visible:
		return
	global_transform = Transform3D.IDENTITY
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _log.size() - 1:
		var p: Dictionary = _log[maxi(i - 1, 0)]
		var q: Dictionary = _log[i]
		var r: Dictionary = _log[i + 1]
		var s: Dictionary = _log[mini(i + 2, _log.size() - 1)]
		var n := clampi(ceili((q["a"] as Vector3).distance_to(r["a"]) / CUT), 1, FINE)
		for j in n:
			var u := float(j) / n
			_edge((q["a"] as Vector3).cubic_interpolate(r["a"], p["a"], s["a"], u), (q["b"] as Vector3).cubic_interpolate(r["b"], p["b"], s["b"], u),
				lerpf(q["k"], r["k"], u), lerpf(q["age"], r["age"], u))
	var z: Dictionary = _log[-1]
	_edge(z["a"], z["b"], z["k"], z["age"])
	_im.surface_end()


func _edge(tip: Vector3, neck: Vector3, k: float, age: float) -> void:
	var left := 1.0 - clampf(age / LIFE, 0.0, 1.0)
	_im.surface_set_color(Color(TINT, TINT.a * k * left))
	_im.surface_set_uv(Vector2(left, 0.0))
	_im.surface_add_vertex(neck)
	_im.surface_set_color(Color(TINT, TINT.a * k * left))
	_im.surface_set_uv(Vector2(left, 1.0))
	_im.surface_add_vertex(tip)
