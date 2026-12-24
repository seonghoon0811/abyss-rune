class_name MossSteps
extends MultiMeshInstance3D
## 밟은 이끼(빛 결정 숲): 발이 지난 자리가 LATE초 뒤에 켜졌다 스러진다. 숲이 사람을 늦게 알아보는 것처럼 — 뒤를 돌아보면 온 길이 보인다.
## 바닥 모양이 "wood"인 데서만. 판 한 장(MultiMesh)이라 그리기 한 번.

const SHADER: Shader = preload("res://src/view/shaders/moss_step.gdshader")
const MAX := 40        ## 한꺼번에 남아 있는 자국 수
const STRIDE := 1.0    ## 자국 사이(m)
const LATE := 3.0      ## 밟고 켜지기까지(초)
const RISE := 0.7
const FADE := 5.0
const SIZE := 1.7

var ground_at := Callable()   ## Vector2 → 땅 높이
var mossy := Callable()       ## Vector2 → 이끼 바닥인가
var _age := PackedFloat32Array()
var _next := 0
var _last := Vector2.INF


func _init() -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2(SIZE, SIZE)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"noise_rg", load("res://assets/textures/noise_rg.png"))
	quad.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = quad
	multimesh.instance_count = MAX
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-4000, -20, -4000), Vector3(8000, 60, 8000))
	_age.resize(MAX)
	clear()


func clear() -> void:
	_age.fill(-1.0)
	_last = Vector2.INF
	for i in MAX:
		multimesh.set_instance_color(i, Color(1, 1, 1, 0))
		multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	visible = false


## 켜진 정도 0~1(밟은 뒤 t초).
static func glow(t: float) -> float:
	if t < LATE:
		return 0.0
	t -= LATE
	return smoothstep(0.0, RISE, t) * (1.0 - smoothstep(RISE, RISE + FADE, t))


func tick(focus: Vector3, dt: float) -> void:
	var at := Vector2(focus.x, focus.z)
	if _last == Vector2.INF or at.distance_to(_last) >= STRIDE:
		var jump := _last != Vector2.INF and at.distance_to(_last) > 8.0
		_last = at
		if not jump and mossy.is_valid() and mossy.call(at):
			_age[_next] = 0.0
			var y: float = ground_at.call(at) if ground_at.is_valid() else 0.0
			var side := Vector2.from_angle(at.x * 3.7 + at.y * 5.1) * 0.22
			multimesh.set_instance_transform(_next, Transform3D(Basis(Vector3.UP, at.x + at.y), Vector3(at.x + side.x, y + 0.04, at.y + side.y)))
			multimesh.set_instance_color(_next, Color(1, 1, 1, 0))
			_next = (_next + 1) % MAX
	var any := false
	for i in MAX:
		if _age[i] < 0.0:
			continue
		_age[i] += dt
		if _age[i] > LATE + RISE + FADE:
			_age[i] = -1.0
		multimesh.set_instance_color(i, Color(1, 1, 1, glow(_age[i])))
		any = true
	visible = any
