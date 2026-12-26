class_name ColossusView
extends Node3D
## 공방의 파수 거상 싸움의 물건들(g1.3.244): 머리 위에 떠 있는 「다음 할 일」 판 넷 · 가슴 핵의 빛.
## 판은 등 고리와 같은 돌이고 할 일이 홈으로 파여 있다. 지금 하는 일 = 달아오름, 다음 = 불씨, 끝난 일 = 식음, 등 뒤를 쳐서 빠진 일 = 금 가고 식은 판. 규칙은 정하지 않는다(BossRules cfg.queue).

const PLATE := 1.02            ## 판 한 변(m)
const GAP := 0.12
const SHADER: Shader = preload("res://src/view/shaders/task_plate.gdshader")
const ROCK: Texture2D = preload("res://assets/textures/cliff_rock_diff.jpg")
const NOISE: Texture2D = preload("res://assets/textures/noise_rg.png")
const TASKS := ["", "disc", "ring", "fan", "cross", "dots", "bars"]   ## 셰이더의 task 번호: 기술이 바닥에 그리는 모양 그대로

var view: EnemyView
var _plates: Array[MeshInstance3D] = []
var _drop: Array[float] = []    ## 빠진 뒤 지난 시간(-1 = 안 빠짐)
var _shown := -1
var _heat: Array[float] = []
var _lamp: OmniLight3D


func setup(v: EnemyView) -> void:
	view = v
	for i in 4:
		var mi := plate(i)
		mi.visible = false
		add_child(mi)
		_plates.append(mi)
		_drop.append(-1.0)
		_heat.append(0.0)
	_lamp = OmniLight3D.new()
	# 몸에만 닿는 차고 밝은 빛(g1.3.639): 누런 빛이 바닥까지 비춰 돌 몸과 돌 바닥이 한 덩이로 보였다
	_lamp.light_color = Color(0.78, 0.88, 1.0)
	_lamp.light_energy = 11.0
	_lamp.light_cull_mask = CharacterModel.ACTOR_LAYER
	_lamp.light_volumetric_fog_energy = 0.0   # 등이 안개를 비춰 몸 앞에 뿌연 막이 한 겹 끼던 것
	_lamp.omni_range = 14.0
	_lamp.omni_attenuation = 1.0
	_lamp.shadow_enabled = false
	add_child(_lamp)


## 할 일 판 하나.
static func plate(i: int) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(PLATE, PLATE)
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"rock_tex", ROCK)
	m.set_shader_parameter(&"noise_tex", NOISE)
	m.set_shader_parameter(&"seed", 0.37 * float(i) + 0.11)
	m.render_priority = 3
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func on_event(e: Dictionary) -> void:
	if e["kind"] == &"plan_cut":
		_drop[int(e["slot"])] = 0.0


func _process(delta: float) -> void:
	if not is_instance_valid(view) or view.enemy == null:
		return
	var e := view.enemy
	var f := Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y)
	_lamp.position = view.global_position + f * 3.2 + Vector3(1.4, 6.2, 1.4)
	var on := e.plan.size() == 4 and e.state != Enemy.State.DEAD and e.state != Enemy.State.IDLE and e.state != Enemy.State.RETURN
	if e.plan_n != _shown:
		_shown = e.plan_n
		for i in 4:
			_drop[i] = -1.0
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var right := cam.global_basis.x
	var up := cam.global_basis.y
	var mid := _over_head(cam)
	mid = _clear_of_bark(cam, mid)
	var busy := e.state == Enemy.State.MOVE and str(e.move.get("id", "")) == (e.plan[e.plan_at()] if on else "")
	for i in 4:
		var p := _plates[i]
		p.visible = on
		if not on:
			continue
		var m := p.material_override as ShaderMaterial
		var cut := _drop[i] >= 0.0
		var done := i < e.plan_at()
		var now := i == e.plan_at()
		if not cut:
			m.set_shader_parameter(&"task", maxi(TASKS.find(str((e._move_def(e.plan[i]) as Dictionary).get("glyph", ""))), 0))
		m.set_shader_parameter(&"cut", 1.0 if cut else 0.0)
		m.set_shader_parameter(&"fade", 0.5 if done and not cut else 1.0)
		var size := 1.0
		var heat := 0.36
		if cut:
			_drop[i] += delta
			heat = 0.0
			size = 1.0 + 0.25 * exp(-_drop[i] * 7.0) * cos(_drop[i] * 40.0)
		elif done:
			heat = 0.0
			size = 0.8
		elif now:
			heat = 1.0 if busy else 0.8
			size = 1.25
		_heat[i] = lerpf(_heat[i], heat, minf(delta * 9.0, 1.0))
		m.set_shader_parameter(&"heat", _heat[i])
		p.scale = p.scale.lerp(Vector3.ONE * size, minf(delta * 9.0, 1.0))
		p.global_basis = cam.global_basis.scaled(p.scale)
		p.global_position = mid + right * ((i - 1.5) * (PLATE + GAP)) + up * (0.12 if now else 0.0)


## 판이 뜰 자리: 등 고리 바로 위. 화면 위쪽(보스 이름과 생명 줄, 그 아래 규칙 안내 한 줄)에 걸리면 그 아래까지만 올린다.
func _over_head(cam: Camera3D) -> Vector3:
	var at := view.global_position + Vector3.UP * 6.4
	var size := get_viewport().get_visible_rect().size
	var on := cam.unproject_position(at)
	var top := size.y * 0.262
	if on.y < top:
		return cam.project_position(Vector2(on.x, top), -(cam.global_transform.affine_inverse() * at).z)
	return at


## 말과 겹칠 때만 판이 옆으로 비켜선다(g1.3.639). 아래로 내리면 판 넷이 보스 몸통을 가렸다.
func _clear_of_bark(cam: Camera3D, mid: Vector3) -> Vector3:
	var box := view.bark_size()
	if box == Vector2.ZERO:
		return mid
	var right := cam.global_basis.x
	var off := mid - view.bark_foot()
	var half := (PLATE + GAP) * 2.0 + 0.2
	var dx := off.dot(right)
	var dy := off.dot(cam.global_basis.y)
	if absf(dx) > half + box.x * 0.5 or dy < -PLATE or dy > box.y + PLATE:
		return mid
	return mid + right * ((half + box.x * 0.5) * (1.0 if dx >= 0.0 else -1.0) - dx)
