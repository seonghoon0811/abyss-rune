class_name ContactShadows
extends MultiMeshInstance3D
## 발밑 그림자(g1.3.196, 성훈 님 12-22 「내 캐릭터 그림자도 엄청 어색하고」): 주인공·몬스터·사람이 모두 같은 규칙으로 바닥에 붙는다.
## 원인: 허리 등불 빛은 그림자가 없는데 발밑을 가장 밝게 비춰, 옅은 달그림자(0.6)가 어느 그래픽 단계에서도 묻혀 보이지 않았다.
## → 그래픽 단계와 상관없이 늘 그린다. 몸이 몇이든 판을 한 묶음으로 그려 그리기 호출 1번(진짜 그림자는 단계대로 그 위에 겹친다).

const SHADER: Shader = preload("res://src/view/shaders/contact_shadow.gdshader")
const REACH := 5.0        ## 셰이더의 REACH와 같은 값(판 반쪽 = 몸 반지름 × 이것)
const MAX := 160
const CONTACT := 0.78     ## 발밑 어둡기
const LIE := 0.62         ## 누운 그림자 어둡기
const FIRE_RANGE_K := 0.9 ## 불 범위의 이만큼 안에 든 몸만 그 불의 그림자를 가진다
const TURN := 0.25        ## 눕는 쪽이 바뀌는 데 걸리는 시간(초) — 불 사이를 지날 때 홱 돌지 않게

var _n := 0
var _dirs: Dictionary = {}   ## 몸 id → Vector2(눕는 쪽 × 길이 0~1)
var _seen: Dictionary = {}
var _fires: Array[OmniLight3D] = []
var _moon := Vector2.ZERO
var _k := 1.0


func _init() -> void:
	var q := PlaneMesh.new()
	q.size = Vector2(2.0, 2.0)
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.render_priority = -20   # 예고 장판·오라·룬 원보다 먼저(그 밑에) 깔린다
	q.material = m
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = q
	multimesh.instance_count = MAX
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-2000, -50, -2000), Vector3(4000, 100, 4000))


## 한 프레임 시작: moon = 달빛이 그림자를 눕히는 쪽(없으면 0), fires = 지금 켜진 불빛.
func begin(moon: Vector2, fires: Array[OmniLight3D], delta: float) -> void:
	_n = 0
	_moon = moon
	_k = 1.0 - exp(-delta / TURN)
	_seen.clear()
	_fires.clear()
	for l in fires:
		if l.is_visible_in_tree() and l.light_energy > 0.2:
			_fires.append(l)


## 몸 하나. at = 발 자리(세계), ground = 바닥 높이, r = 몸 반지름, fade = 1 보통 ~ 0 사라짐, along = 네발 몸의 앞뒤 길이(m, 0 = 두 발).
func add(id: int, at: Vector3, ground: float, r: float, fade := 1.0, along := Vector2.ZERO) -> void:
	if _n >= MAX or fade <= 0.01:
		return
	var want := _lie_dir(at)
	var dir: Vector2 = _dirs.get(id, want)
	dir = dir.lerp(want, _k)
	_seen[id] = dir
	var up := clampf(at.y - ground, 0.0, 6.0)
	fade /= 1.0 + up * 0.8        # 뜬 몸: 옅고 넓게
	r *= 1.0 + up * 0.15
	if along == Vector2.ZERO:
		_put(at, ground, r, dir, fade)
	else:
		_put(at + Vector3(along.x, 0.0, along.y), ground, r, dir, fade * 0.8)
		_put(at - Vector3(along.x, 0.0, along.y), ground, r, dir, fade * 0.8)


func finish() -> void:
	multimesh.visible_instance_count = _n
	var t := _dirs
	_dirs = _seen
	_seen = t


func _put(at: Vector3, ground: float, r: float, dir: Vector2, fade: float) -> void:
	if _n >= MAX:
		return
	var s := r * REACH
	multimesh.set_instance_transform(_n, Transform3D(Basis.from_scale(Vector3(s, 1.0, s)), Vector3(at.x, ground + 0.02, at.z)))
	multimesh.set_instance_custom_data(_n, Color(dir.x, dir.y, LIE * fade, CONTACT * fade))
	_n += 1


## 눕는 쪽: 달빛 + 가까운 불마다 '불 반대쪽'을 세기만큼 더한다(가장 센 빛 쪽이 이긴다). 길이 = 빛이 고를수록 짧다.
func _lie_dir(at: Vector3) -> Vector2:
	var sum := _moon
	for l in _fires:
		var d := Vector2(at.x - l.global_position.x, at.z - l.global_position.z)
		var far := l.omni_range * FIRE_RANGE_K
		var l2 := d.length_squared()
		if l2 >= far * far or l2 < 0.04:
			continue
		var ln := sqrt(l2)
		sum += d / ln * minf(l.light_energy, 4.0) * (1.0 - ln / far)
	return sum.limit_length(1.0)
