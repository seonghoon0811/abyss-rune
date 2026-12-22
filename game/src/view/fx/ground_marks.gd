class_name GroundMarks
extends Node3D
## 누른 자리·고른 적의 표시(성훈 님 12-22 「우클릭했을 때 저 표시도 이 게임에 맞게」). 예전 노란 고리를 대신한다.
## 이동 = 누른 순간 룬 글자가 새겨졌다가 재로 흩어짐(0.62초). 누르고 끌 때는 찍지 않고, 오래 끌다 뗀 자리에 한 번만.
## 적 = 발밑을 물어 드는 네 획. 커서만 올리면 옅게 떨어져 있고, 치러 가면 바짝 물고 밝아진다.
## 처음에 만든 판 네 장만 돌려 쓴다.

const SHADER: Shader = preload("res://src/view/shaders/ground_cut.gdshader")
const POOL := 3
const SIZE := 1.05          ## 이동 표시 한 변(m)
const CUT := 0.1            ## 새기는 시간
const HOLD := 0.14          ## 머무는 시간
const ASH := 0.38           ## 흩어지는 시간
const DRAG_SEC := 0.35      ## 이보다 오래 누르면 끌기로 본다

var terrain_h: Callable = Callable()   ## 땅 높이(지도 그림이 넘김, 없으면 0)
var _quads: Array[MeshInstance3D] = []
var _mats: Array[ShaderMaterial] = []
var _age := PackedFloat32Array()
var _next := 0
var _held := 0.0
var _foe: MeshInstance3D
var _foe_mat: ShaderMaterial
var _foe_a := 0.0
var _foe_grip := 0.0


func _init() -> void:
	name = "GroundMarks"
	for i in POOL:
		var m := _mat(0)
		_mats.append(m)
		_quads.append(_quad(m))
		_age.append(9.0)
	_foe_mat = _mat(2)
	_foe = _quad(_foe_mat)


func _mat(mode: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.render_priority = 1
	m.set_shader_parameter(&"mode", mode)
	return m


func _quad(m: ShaderMaterial) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE
	var q := MeshInstance3D.new()
	q.mesh = pm
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.visible = false
	add_child(q)
	return q


## 걷는 바닥은 0, 그 밖의 비탈은 땅 높이.
func _h(p: Vector2) -> float:
	return maxf(float(terrain_h.call(p)), 0.0) if terrain_h.is_valid() else 0.0


## 판을 땅에 눕힌다: 둘레 네 곳의 높이로 기울기를 맞춘다.
func _lay(q: MeshInstance3D, p: Vector2, size: float) -> void:
	var e := size * 0.45
	var gx := (_h(p + Vector2(e, 0)) - _h(p - Vector2(e, 0))) / (2.0 * e)
	var gz := (_h(p + Vector2(0, e)) - _h(p - Vector2(0, e))) / (2.0 * e)
	var up := Vector3(-gx, 1.0, -gz).normalized()
	var right := Vector3(1.0, gx, 0.0).normalized()
	q.transform = Transform3D(Basis(right, up, right.cross(up)).scaled_local(Vector3(size, 1.0, size)), Vector3(p.x, _h(p) + 0.05, p.y))


## 누른 자리에 새긴다. blocked = 걸어갈 수 없는 곳(빛 없이 금 간 획).
func stamp(p: Vector2, blocked: bool) -> void:
	var i := _next
	_next = (_next + 1) % POOL
	_age[i] = 0.0
	var m := _mats[i]
	m.set_shader_parameter(&"mode", 1 if blocked else 0)
	m.set_shader_parameter(&"light", 0.0 if blocked else 1.0)
	m.set_shader_parameter(&"seed", float(randi() % 64))
	m.set_shader_parameter(&"cut", 0.0)
	m.set_shader_parameter(&"ash", 0.0)
	_lay(_quads[i], p, SIZE * (0.85 if blocked else 1.0))
	_quads[i].visible = true


## 이번 화면의 이동 단추. 새로 누름 → 바로 새김, 오래 끌다 뗌 → 멈출 자리에 한 번. 새겼으면 true.
func input(pressed: bool, held: bool, at: Vector2, blocked: bool, goal: Vector2, moving: bool, delta: float) -> bool:
	if pressed:
		_held = 0.0
		stamp(at, blocked)
		return true
	if held:
		_held += delta
		return false
	var dragged := _held >= DRAG_SEC
	_held = 0.0
	if dragged and moving:
		stamp(goal, false)
		return true
	return false


## foe = 표시할 적의 화면 자리(없으면 안 보임), radius = 몸 반지름, locked = 치러 가는 적.
func tick(delta: float, foe_on: bool, foe_at: Vector2, radius: float, locked: bool) -> void:
	for i in POOL:
		if not _quads[i].visible:
			continue
		_age[i] += delta
		var t := _age[i]
		if t >= CUT + HOLD + ASH:
			_quads[i].visible = false
			continue
		_mats[i].set_shader_parameter(&"cut", clampf(t / CUT, 0.0, 1.0))
		_mats[i].set_shader_parameter(&"ash", clampf((t - CUT - HOLD) / ASH, 0.0, 1.0))
	_foe_a = move_toward(_foe_a, 1.0 if foe_on else 0.0, delta * 9.0)
	_foe_grip = move_toward(_foe_grip, 1.0 if locked else 0.0, delta * 9.0)
	_foe.visible = _foe_a > 0.01
	if not _foe.visible:
		return
	if foe_on:
		_lay(_foe, foe_at, (radius + 0.3) * 2.9)
	_foe_mat.set_shader_parameter(&"cut", _foe_a if foe_on else 1.0)
	_foe_mat.set_shader_parameter(&"ash", 0.0 if foe_on else 1.0 - _foe_a)
	_foe_mat.set_shader_parameter(&"light", lerpf(0.4, 1.0, _foe_grip))
	_foe_mat.set_shader_parameter(&"grip", _foe_grip)


func clear_all() -> void:
	for q in _quads:
		q.visible = false
	_foe.visible = false
	_foe_a = 0.0
	_held = 0.0
