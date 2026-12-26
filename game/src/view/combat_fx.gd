class_name CombatFx
extends Node3D
## 전투 연출(화면 쪽만): 칼 궤적·땅 충격 고리·타격 불꽃·피해 숫자·재 흩날림·적 공격 예고(네임드·보스).
## 규칙 세계를 바꾸지 않는다. WorldView가 소식(hit·swing·enemy_died …)을 받아 여기 함수를 부른다.
## 모든 연출은 미리 만든 묶음(풀)을 돌려 쓴다 — 싸우는 동안 노드·재질을 새로 만들지 않는다(끊김·셰이더 컴파일 없음).
## 셰이더 미리 그리기(ShaderWarmup)는 warm_nodes()가 돌려주는 견본으로 한다.

const SLASH_SHADER: Shader = preload("res://src/view/shaders/slash.gdshader")
const SMOKE_TRAIL_SHADER: Shader = preload("res://src/view/shaders/trail_smoke.gdshader")
const TRAIL_NOISE: Texture2D = preload("res://assets/fx/trail_noise.png")
const RING_SHADER: Shader = preload("res://src/view/shaders/shock_ring.gdshader")

## 타마다 칼 궤적 모양: [안쪽 반지름 비율, 기울기(도, +면 오른쪽이 높음), 휘두르는 방향(1 = 오른쪽→왼쪽), 높이(m),
##   칼끝이 다 지나가는 시간(초), 남는 시간(초)]
const SLASH_STYLE := [
	[0.42, 14.0, 1.0, 1.05, 0.075, 0.2, 1.0],   # 1타: 한 손으로 오른 어깨 위에서 왼쪽 아래로 비껴 베기(heavy_a)
	[0.36, 4.0, 1.0, 0.95, 0.11, 0.26, 1.0],    # 2타: 한 손으로 몸을 낮춰 넓게 휩쓸기(heavy_c, g1.3.111)
	[0.3, 80.0, 1.0, 0.95, 0.07, 0.24, 0.62],   # 3타: 제자리에서 두 손으로 머리 위에서 앞 땅으로 내려찍기(sword_attack_rm, g1.3.128) — 세운 호 + 땅 갈라짐
	[0.3, -6.0, -1.0, 1.0, 0.09, 0.3, 1.0],     # 처형 베기(W): 왼쪽에서 오른쪽으로 크게 300° 휩쓸기(g1.3.53) — 칼이 휘두르기 시작할 때(0.42초) 띄워 0.09초에 칼을 따라 돈다
]
## 칸: [안쪽 반지름 비율, 기울기°, 방향(±1), 높이 m, 휩쓰는 초, 남는 초, 반지름 배율(세운 호는 작게)]
const POOL_SLASH := 4
const SMOKE_HOLD := 0.4   ## 칼 궤적 연기 꼬리가 빛 겹보다 더 남는 초(g1.3.58)
const POOL_RING := 10   ## 스킬(대지 가르기 고리 줄·룬 폭발 겹고리)까지 넉넉히
const POOL_SPARK := 8
const POOL_ASH := 6
const POOL_NUM := 40
const POOL_STREAK := 4

var blade: Callable
var split: Callable   ## 땅에 가는 금(PathFx.split). 없으면 옛 빛줄
var swing: Callable   ## 평타 한 번의 궤적(RuneFx._blaze_swing). 없으면 옛 그림판
var impact: GroundImpact   ## 흙먼지 연기 묶음(SkillFx가 넣어 줌) — 적이 재로 부서질 때(g1.3.60)
var _slash: Array[MeshInstance3D] = []
var _slash_t: Array[float] = []
var _slash_style: Array[int] = []
var _slash_meshes: Dictionary = {}     ## "반지름|각도|기울기|비율" → ArrayMesh
var _ring: Array[MeshInstance3D] = []
var _ring_t: Array[float] = []
var _ring_life: Array[float] = []
var _ring_wait: Array[float] = []     ## 늦게 퍼지는 고리(스킬 연출)의 남은 기다림
var _sparks: Array[CPUParticles3D] = []
var _flares: Array[CPUParticles3D] = []
var _ash: Array[CPUParticles3D] = []
var _embers: Array[CPUParticles3D] = []
var _nums: Array[Label3D] = []
var _num_t: Array[float] = []
var _num_scale: Array[float] = []
var tele := TelegraphFx.new()          ## 적 공격 예고·남는 장판(g1.3.215: 기술 재질마다 다른 땅)
var _streak: Array[MeshInstance3D] = []
var _streak_t: Array[float] = []
var _streak_life: Array[float] = []
var _streak_glow: Array[float] = []
var _next := {}                        ## 풀 이름 → 다음 차례


func _ready() -> void:
	for i in POOL_SLASH:
		var mi := MeshInstance3D.new()
		mi.layers = CharacterModel.ACTOR_LAYER   # 불·연기 상자에 땅 자국(Decal)이 찍히지 않게
		var m := ShaderMaterial.new()
		m.shader = SLASH_SHADER
		m.set_shader_parameter(&"noise_tex", TRAIL_NOISE)
		m.render_priority = 1
		var sm := ShaderMaterial.new()   # 연기 꼬리 겹(g1.3.58): 같은 부채꼴을 한 번 더, 어두운 연기로
		sm.shader = SMOKE_TRAIL_SHADER
		sm.set_shader_parameter(&"noise_tex", TRAIL_NOISE)
		sm.set_shader_parameter(&"mode", 1)
		sm.render_priority = -1
		m.next_pass = sm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_slash.append(mi)
		_slash_t.append(-1.0)
		_slash_style.append(0)
	var disc := PlaneMesh.new()
	disc.size = Vector2(1, 1)
	for i in POOL_RING:
		var mi := MeshInstance3D.new()
		mi.layers = CharacterModel.ACTOR_LAYER
		mi.mesh = disc
		var m := ShaderMaterial.new()
		m.shader = RING_SHADER
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_ring.append(mi)
		_ring_t.append(-1.0)
		_ring_life.append(0.4)
		_ring_wait.append(0.0)
	for i in POOL_SPARK:
		_sparks.append(_make_sparks())
		_flares.append(_make_flare())
	for i in POOL_ASH:
		_ash.append(_make_ash())
		_embers.append(_make_embers())
	for i in POOL_NUM:
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.fixed_size = false
		l.pixel_size = 0.0055 * CameraRig.text_k
		l.font_size = 44
		l.outline_size = 12
		l.outline_modulate = Color(0.05, 0.04, 0.04, 0.9)
		l.render_priority = 10
		l.outline_render_priority = 9
		l.visible = false
		add_child(l)
		_nums.append(l)
		_num_t.append(-1.0)
		_num_key.append("")
		_num_sum.append(0.0)
		_num_born.append(0.0)
		_num_at.append(Vector3.ZERO)
		_num_crit.append(false)
		_num_scale.append(1.0)
	add_child(tele)
	var streak_mesh := QuadMesh.new()
	streak_mesh.size = Vector2(1, 1)
	for i in POOL_STREAK:
		var mi := MeshInstance3D.new()
		mi.layers = CharacterModel.ACTOR_LAYER
		mi.mesh = streak_mesh
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = false
		m.albedo_texture = _streak_texture()
		m.albedo_color = Color(1.0, 0.85, 0.65, 0.0)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_streak.append(mi)
		_streak_t.append(-1.0)
		_streak_life.append(0.28)
		_streak_glow.append(0.55)


## 셰이더 미리 그리기용 견본(풀의 첫 개체들). 보이게 켜서 돌려준다 — 미리 그리기가 끝나면 hide_warm()로 끈다.
func warm_nodes() -> Array[Node]:
	var out: Array[Node] = []
	var s := _slash[0]
	s.mesh = _sector_mesh(0.9, 3.0, 120.0, 4.0)
	s.visible = true
	_ring[0].visible = true
	_streak[0].visible = true
	_nums[0].text = "12"
	_nums[0].visible = true
	for n: Node3D in [s, _ring[0], _streak[0], _nums[0], _sparks[0], _flares[0], _ash[0], _embers[0]]:
		out.append(n)
	out.append_array(tele.warm_nodes())
	return out


func hide_warm() -> void:
	_slash[0].visible = false
	_ring[0].visible = false
	tele.hide_warm()
	_streak[0].visible = false
	_nums[0].visible = false


## 남은 연출을 모두 걷는다(예행 연습 뒤).
func clear_all() -> void:
	for pool: Array in [[_slash, _slash_t], [_ring, _ring_t], [_nums, _num_t], [_streak, _streak_t]]:
		var nodes: Array = pool[0]
		var times: Array = pool[1]
		for i in nodes.size():
			times[i] = -1.0
			(nodes[i] as Node3D).visible = false
	tele.clear_all()


## 칼 궤적: at = 주인공 발밑, dir = 휘두르는 쪽(땅 평면), combo = 타 번호, reach = 판정 거리(m), arc = 판정 각도(도).
## tint를 주면(알파 > 0) 그 색으로(룬 해방·잔영 베기의 금빛).
## 기술의 더운 호는 blade가 있으면 칼이 그은 속 찬 불로 바꿔 그린다(RuneFx._blaze_slash).
func slash(at: Vector3, dir: Vector2, combo: int, reach: float, arc: float, tint := Color(0, 0, 0, 0), tint_power := 1.9, body := 0.34) -> void:
	if tint.a > 0.0 and blade.is_valid() and bool(blade.call(at, dir, combo, reach, arc, tint, tint_power)):
		return
	if tint.a <= 0.0 and swing.is_valid() and bool(swing.call(at, dir, combo, reach, arc)):
		return
	var st: Array = SLASH_STYLE[clampi(combo, 0, SLASH_STYLE.size() - 1)]
	var i := _take("slash", POOL_SLASH)
	var mi := _slash[i]
	var r1 := reach * 0.92 * float(st[6])
	mi.mesh = _sector_mesh(r1 * float(st[0]), r1, arc + 20.0, float(st[1]))
	mi.position = at + Vector3(0, float(st[3]), 0)
	mi.rotation = Vector3(0, -dir.angle(), 0)
	mi.scale = Vector3(1, 1, float(st[2]))     # 방향 뒤집기 = 반대쪽에서 시작(UV.x는 늘 0→1이 휘두르는 순서)
	mi.visible = true
	_slash_t[i] = 0.0
	_slash_style[i] = clampi(combo, 0, SLASH_STYLE.size() - 1)
	_param(mi, &"head", 0.0)
	_param(mi, &"fade", 1.0)
	var mat := mi.material_override as ShaderMaterial
	mat.set_shader_parameter(&"body", body)
	if tint.a > 0.0:
		mat.set_shader_parameter(&"edge", tint)
		mat.set_shader_parameter(&"power", tint_power)
	elif combo >= 2:
		mat.set_shader_parameter(&"edge", Color(1.0, 0.48, 0.16))
		mat.set_shader_parameter(&"power", 1.9)
	else:
		mat.set_shader_parameter(&"edge", Color(1.0, 0.58, 0.26))
		mat.set_shader_parameter(&"power", 1.5)


## 땅 충격 고리(반지름 m). delay초 뒤에 퍼지기 시작(스킬의 잇단 고리).
func shock(at: Vector3, radius: float, life := 0.4, color := Color(1.0, 0.62, 0.3), delay := 0.0) -> void:
	var i := _take("ring", POOL_RING)
	var mi := _ring[i]
	mi.position = at + Vector3(0, 0.05, 0)
	mi.scale = Vector3(radius * 2.0, 1, radius * 2.0)
	mi.visible = delay <= 0.0
	(mi.material_override as ShaderMaterial).set_shader_parameter(&"color", color)
	(mi.material_override as ShaderMaterial).set_shader_parameter(&"rad", radius)
	_param(mi, &"t", 0.0)
	_ring_t[i] = 0.0
	_ring_life[i] = life
	_ring_wait[i] = delay


## 땅을 가르는 빛 줄(대지 가르기): from → to를 따라 바닥에 붙은 줄 + 잇단 작은 충격 고리.
func fissure(from: Vector3, to: Vector3, width: float, hot := true) -> void:
	var d := to - from
	var len := Vector2(d.x, d.z).length()
	if len < 0.3:
		return
	if split.is_valid():
		split.call(from, to, width, hot)
		return
	var i := _take("streak", POOL_STREAK)
	var mi := _streak[i]
	mi.position = (from + to) * 0.5 + Vector3(0, 0.06, 0)
	mi.rotation = Vector3(-PI * 0.5, -atan2(d.z, d.x), 0)
	mi.scale = Vector3(len + 0.6, width * 0.32, 1.0)
	mi.visible = true
	(mi.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.52, 0.18, 0.0) if hot else Color(0.42, 0.34, 0.27, 0.0)
	_streak_t[i] = 0.0
	_streak_life[i] = 0.6
	_streak_glow[i] = 1.0
	var n := clampi(int(len / 1.6), 2, 6)
	for k in n:
		var f := (float(k) + 0.5) / float(n)
		shock(from + d * f, width * 0.55 + 0.25 * f, 0.36, Color(1.0, 0.56, 0.24) if hot else Color(0.5, 0.42, 0.34), f * 0.09)


## 타격 불꽃: at = 맞은 자리(가슴 높이), dir = 베는 방향(불꽃이 튀는 쪽), big = 치명타·마지막 타.
func spark(at: Vector3, dir: Vector2, big: bool) -> void:
	var i := _take("spark", POOL_SPARK)
	var p := _sparks[i]
	p.position = at
	p.direction = Vector3(dir.x, 0.35, dir.y).normalized()
	p.amount = 22 if big else 14
	p.initial_velocity_max = 9.0 if big else 7.0
	p.restart()
	var f := _flares[i]
	f.position = at
	f.scale_amount_min = 1.6 if big else 1.0
	f.scale_amount_max = f.scale_amount_min
	f.restart()


## 재로 부서짐: 몸 높이(height m)만큼 잿가루 + 불씨.
func ash_burst(at: Vector3, height: float, scale_k: float) -> void:
	var i := _take("ash", POOL_ASH)
	var a := _ash[i]
	a.position = at + Vector3(0, height * 0.55, 0)
	a.emission_box_extents = Vector3(0.28, height * 0.4, 0.28) * scale_k
	a.restart()
	var e := _embers[i]
	e.position = a.position
	e.emission_box_extents = a.emission_box_extents
	e.restart()
	if impact != null:   # 굳은 몸이 무너지며 발밑에 낮은 재 먼지(g1.3.60 적 이펙트 시범)
		impact.dust(at + Vector3(0, 0.15, 0), 4, 0.3 * scale_k, 1.1, 1.1 * scale_k, 0.32)


## 피해 숫자. crit = 치명타(금빛·크게), to_player = 내가 맞은 피해(어두운 붉은 잿빛, 작게).
## auto = 자동 스킬 숫자(작고 옅은 금빛 — 평타·스킬 숫자를 가리지 않게).
## who = 맞은 적 id: 같은 적이 아주 짧은 사이에 거듭 맞으면 새 숫자를 띄우지 않고 떠 있는 숫자에 더한다(g1.3.568).
## 자리 = 다른 숫자와 겹치지 않는 가장 가까운 곳. 모든 숫자가 같은 만큼만 떠오른다.
const NUM_MERGE := 0.25      ## 마지막 타격에서 이만큼 안에 또 맞으면 더함(초)
const NUM_MERGE_MAX := 0.7   ## 처음 뜬 뒤 이만큼 지나면 새 숫자로(계속 도는 기술이 숫자 하나에 끝없이 쌓이지 않게)
const NUM_RISE := 0.6        ## 떠오르는 높이(m)
const PLATE_ROOM := 0.14     ## 이름 둘레에 더 비우는 틈(m): 적이 움직이면 이름도 따라 움직인다
const PLATE_WEIGHT := 4.0    ## 빈 데가 없으면 이름보다는 다른 숫자에 겹친다
const PLATE_BAR := 0.3       ## 이름 아래 생명 막대까지(m)
## 숫자가 앉을 칸을 찾는 차례(옆으로 몇 칸, 위로 몇 줄)
const NUM_CELLS: Array[Vector2] = [Vector2(1, 0), Vector2(1, -1), Vector2(1, -2), Vector2(2.1, 0), Vector2(2.1, -1), Vector2(1, 1), Vector2(2.1, 1),
	Vector2(3.2, 0), Vector2(3.2, -1), Vector2(3.2, 1), Vector2(2.1, -2), Vector2(3.2, -2), Vector2(1, 2), Vector2(2.1, 2), Vector2(3.2, 2),
	Vector2(1, 3), Vector2(2.1, 3), Vector2(3.2, 3), Vector2(1, 4), Vector2(2.1, 4), Vector2(3.2, 4), Vector2(1, 5), Vector2(2.1, 5), Vector2(3.2, 5)]
const SCREEN_X := Vector3(0.7071, 0.0, -0.7071)   ## 화면 오른쪽(카메라 yaw 45°)
const SCREEN_Y := Vector3(-0.5, 0.7071, -0.5)     ## 화면 위(내려다보는 각 45°)
var _num_side := 1.0
var _num_key: Array[String] = []
var _num_sum: Array[float] = []
var _num_born: Array[float] = []      ## 처음 뜬 뒤 지난 시간
var _num_crit: Array[bool] = []
var _num_at: Array[Vector3] = []      ## 처음 자리


func number(at: Vector3, value: float, crit: bool, to_player := false, auto := false, who := -1) -> void:
	if not Settings.show_number(crit, to_player):   # 설정 「피해 숫자」(g1.3.131)
		return
	var key := "%d|%s|%s" % [who, to_player, auto] if who >= 0 or to_player else ""
	var i := -1
	if key != "":
		for j in POOL_NUM:
			if _num_t[j] >= 0.0 and _num_key[j] == key and _num_t[j] < NUM_MERGE and _num_born[j] < NUM_MERGE_MAX:
				i = j
				break
	var fresh := i < 0
	if fresh:
		i = _take("num", POOL_NUM)
		_num_sum[i] = 0.0
		_num_born[i] = 0.0
		_num_key[i] = key
	_num_sum[i] += value
	var l := _nums[i]
	l.text = str(roundi(_num_sum[i]))
	var big := crit or (not fresh and _num_crit[i])   # 더해진 숫자에 치명타가 있었으면 금빛 그대로
	_num_crit[i] = big
	if to_player:
		l.modulate = Color(0.78, 0.4, 0.36)
		_num_scale[i] = 0.8
	elif auto:
		l.modulate = Color(0.95, 0.8, 0.52, 0.85)
		_num_scale[i] = 1.0 if big else 0.7
	elif big:
		l.modulate = Color(1.0, 0.76, 0.28)
		_num_scale[i] = 1.45
	else:
		l.modulate = Color(0.94, 0.9, 0.82)
		_num_scale[i] = 1.0
	_num_t[i] = 0.0
	if fresh:
		_num_at[i] = _num_spot(i, at)
		l.position = _num_at[i]
	l.visible = true


## 숫자의 화면 크기(m): 글자 수와 배율로.
func _num_size(i: int) -> Vector2:
	var k := 0.0055 * CameraRig.text_k * _num_scale[i]
	return Vector2(26.0 * _nums[i].text.length() + 14.0, 44.0) * k


static func _on_screen(p: Vector3) -> Vector2:
	return Vector2(p.dot(SCREEN_X), p.dot(SCREEN_Y))


## 강한 적의 머리 위 이름과 생명 막대(EnemyView가 &"name_plate"에 넣는다)가 화면에서 차지하는 자리.
func _plates() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for n in get_tree().get_nodes_in_group(&"name_plate"):
		var l := n as Label3D
		if not l.is_visible_in_tree():
			continue
		var s := l.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size) * l.pixel_size
		var r := Rect2(_on_screen(l.global_position) - s * 0.5, s)
		r.position.y -= PLATE_BAR * CameraRig.text_k   # 이름 밑 막대까지
		r.size.y += PLATE_BAR * CameraRig.text_k
		out.append(r.grow(PLATE_ROOM))
	return out


## 다른 숫자나 적의 이름과 겹치지 않는 자리. 바로 옆(왼쪽·오른쪽 번갈아)과 그 아래위 줄부터, 다음 더 바깥. 빈 데가 없으면 가장 덜 겹치는 곳.
func _num_spot(i: int, at: Vector3) -> Vector3:
	_num_side = -_num_side
	var size := _num_size(i)
	size.x += 26.0 * 0.0055 * CameraRig.text_k * _num_scale[i]   # 이어 맞으면 한 자리가 는다
	var others: Array[Rect2] = []
	for j in POOL_NUM:
		if j == i or _num_t[j] < 0.0:
			continue
		var s := _num_size(j)
		# 새 숫자가 뒤따라 떠오르는 동안 앞 숫자는 상대적으로 지금 자리에서 처음 자리까지 내려온다 → 그 사이를 통째로 비운다
		others.append(Rect2(_on_screen(_num_at[j]) - s * 0.5, s).merge(Rect2(_on_screen(_nums[j].position) - s * 0.5, s)))
	var plates := _plates()
	var best := at
	var least := INF
	for cell: Vector2 in NUM_CELLS:
		for col: float in [cell.x, -cell.x]:
			var row := cell.y
			var spot := at + SCREEN_X * col * _num_side * (0.25 + size.x * 0.5) + SCREEN_Y * row * size.y * 1.05
			var mine := Rect2(_on_screen(spot) - size * 0.5, size)
			var over := 0.0
			for o in others:
				over += mine.intersection(o).get_area()
			var rising := mine.merge(Rect2(mine.position + Vector2(0, NUM_RISE), size))   # 이름은 서 있고 숫자가 떠오른다
			for o in plates:
				over += rising.intersection(o).get_area() * PLATE_WEIGHT
			if over <= 0.0:
				return spot
			if over < least:
				least = over
				best = spot
	return best


## 적 공격 예고(보통 공격·자폭): owner = 적 id(맞거나 죽으면 cancel_telegraph), reach·arc = 공격 범위, life = 준비 시간.
## matter = 재질(TelegraphFx.MATTER) — 비우면 부채꼴은 휘두름, 둘레 원은 터지는 땅.
func telegraph(owner: int, at: Vector3, dir: Vector2, reach: float, arc: float, life: float, matter := "") -> void:
	if matter == "":
		matter = "sweep" if arc < 359.0 else "char"
	tele.show_area(owner, at, dir, "cone", reach, 0.0, arc, 1.0, life, 0.0, matter)


## 보스·네임드 기술 예고(g1.3.110): 굳힌 공격 모양 그대로 땅에 — 원·고리(안쪽 안전)·부채꼴·돌진 띠. life초 뒤 판정.
func telegraph_order(owner: int, o: Dictionary, life: float) -> void:
	tele.order(owner, o, life)


func cancel_telegraph(owner: int) -> void:
	tele.cancel(owner)


## 대시 자국: from → to(땅 위 점) 사이를 잇는 빛 줄.
func dash_streak(from: Vector3, to: Vector3) -> void:
	var i := _take("streak", POOL_STREAK)
	var mi := _streak[i]
	var d := to - from
	var len := Vector2(d.x, d.z).length()
	if len < 0.3:
		return
	mi.position = (from + to) * 0.5 + Vector3(0, 0.9, 0)
	mi.rotation = Vector3(0, -atan2(d.z, d.x), 0)
	mi.scale = Vector3(len + 1.2, 1.3, 1.0)
	mi.visible = true
	(mi.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.85, 0.65, 0.0)
	_streak_t[i] = 0.0
	_streak_life[i] = 0.28
	_streak_glow[i] = 0.55


func _process(delta: float) -> void:
	for i in POOL_SLASH:
		if _slash_t[i] < 0.0:
			continue
		_slash_t[i] += delta
		var st: Array = SLASH_STYLE[_slash_style[i]]
		var sweep := float(st[4])
		var hold := float(st[5])
		var t := _slash_t[i]
		_param(_slash[i], &"head", minf(t / sweep, 1.0) + maxf(t - sweep, 0.0) / hold * 0.7)
		var m := _slash[i].material_override as ShaderMaterial
		m.set_shader_parameter(&"fade", 1.0 - smoothstep(sweep, sweep + hold, t))
		# 연기 꼬리 겹(g1.3.58)은 빛이 꺼진 뒤 SMOKE_HOLD초 더 남았다 흩어진다
		(m.next_pass as ShaderMaterial).set_shader_parameter(&"fade", 1.0 - smoothstep(sweep + hold * 0.5, sweep + hold + SMOKE_HOLD, t))
		if t > sweep + hold + SMOKE_HOLD:
			_slash_t[i] = -1.0
			_slash[i].visible = false
	for i in POOL_RING:
		if _ring_t[i] < 0.0:
			continue
		if _ring_wait[i] > 0.0:
			_ring_wait[i] -= delta
			if _ring_wait[i] > 0.0:
				continue
			_ring[i].visible = true
		_ring_t[i] += delta
		var k := _ring_t[i] / _ring_life[i]
		_param(_ring[i], &"t", minf(k, 1.0))
		if k >= 1.0:
			_ring_t[i] = -1.0
			_ring[i].visible = false
	for i in POOL_NUM:
		if _num_t[i] < 0.0:
			continue
		_num_t[i] += delta
		var t := _num_t[i]
		var l := _nums[i]
		_num_born[i] += delta
		l.position = _num_at[i] + SCREEN_Y * NUM_RISE * (1.0 - exp(-5.0 * _num_born[i]))
		var pop := 1.0 + 0.6 * (1.0 - smoothstep(0.0, 0.12, t))
		l.scale = Vector3.ONE * _num_scale[i] * pop
		l.modulate.a = 1.0 - smoothstep(0.55, 0.85, t)
		l.outline_modulate.a = l.modulate.a * 0.9
		if t > 0.85:
			_num_t[i] = -1.0
			l.visible = false
	for i in POOL_STREAK:
		if _streak_t[i] < 0.0:
			continue
		_streak_t[i] += delta
		var m := _streak[i].material_override as StandardMaterial3D
		m.albedo_color.a = _streak_glow[i] * (1.0 - smoothstep(0.0, _streak_life[i], _streak_t[i]))
		if _streak_t[i] > _streak_life[i]:
			_streak_t[i] = -1.0
			_streak[i].visible = false


func _take(pool: String, size: int) -> int:
	var i := int(_next.get(pool, 0))
	_next[pool] = (i + 1) % size
	return i


func _param(mi: MeshInstance3D, param: StringName, value: Variant) -> void:
	var m := mi.material_override as ShaderMaterial
	m.set_shader_parameter(param, value)
	if m.next_pass != null:   # 칼 궤적 연기 겹도 같은 head·fade·tail로
		(m.next_pass as ShaderMaterial).set_shader_parameter(param, value)


## 칼 궤적 띠: 정면 +X 기준 ±arc/2, 기울기 tilt(도, 앞축 둘레로 돌림). UV.x = 오른쪽(+Z)에서 왼쪽으로 0→1.
func _sector_mesh(r0: float, r1: float, arc_deg: float, tilt_deg: float) -> ArrayMesh:
	var key := "%.2f|%.2f|%.0f|%.0f" % [r0, r1, arc_deg, tilt_deg]
	if _slash_meshes.has(key):
		return _slash_meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 28
	var half := deg_to_rad(arc_deg) * 0.5
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(tilt_deg))
	for s in segs:
		var u0 := float(s) / segs
		var u1 := float(s + 1) / segs
		var a0 := lerpf(half, -half, u0)
		var a1 := lerpf(half, -half, u1)
		var p00 := tilt * Vector3(cos(a0) * r0, 0, sin(a0) * r0)
		var p01 := tilt * Vector3(cos(a0) * r1, 0, sin(a0) * r1)
		var p10 := tilt * Vector3(cos(a1) * r0, 0, sin(a1) * r0)
		var p11 := tilt * Vector3(cos(a1) * r1, 0, sin(a1) * r1)
		for v: Array in [[p00, Vector2(u0, 0)], [p01, Vector2(u0, 1)], [p11, Vector2(u1, 1)],
				[p00, Vector2(u0, 0)], [p11, Vector2(u1, 1)], [p10, Vector2(u1, 0)]]:
			st.set_uv(v[1])
			st.add_vertex(v[0])
	var mesh := st.commit()
	_slash_meshes[key] = mesh
	return mesh


func _particle_material(blend_add: bool, tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if blend_add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = tex
	return m


func _make_sparks() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.layers = CharacterModel.ACTOR_LAYER
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 14
	p.lifetime = 0.32
	p.local_coords = false
	p.spread = 55.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0, -12, 0)
	p.damping_min = 4.0
	p.damping_max = 8.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.1
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	q.material = _particle_material(true, _dot_texture())
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.95, 0.8, 1.0))
	g.set_color(1, Color(1.0, 0.35, 0.08, 0.0))
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


## 맞은 순간 번쩍(큰 빛 한 장, 0.1초).
func _make_flare() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.layers = CharacterModel.ACTOR_LAYER
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 1
	p.lifetime = 0.1
	p.local_coords = false
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.0
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	q.material = _particle_material(true, _dot_texture())
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.9, 0.7, 0.9))
	g.set_color(1, Color(1.0, 0.6, 0.3, 0.0))
	p.color_ramp = g
	var c := Curve.new()
	c.add_point(Vector2(0, 0.6))
	c.add_point(Vector2(1, 1.2))
	p.scale_amount_curve = c
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func _make_ash() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.layers = CharacterModel.ACTOR_LAYER
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.55
	p.amount = 46
	p.lifetime = 1.6
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.3, 0.7, 0.3)
	p.direction = Vector3(0, 1, 0)
	p.spread = 70.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.4
	p.gravity = Vector3(0, -1.6, 0)
	p.damping_min = 0.5
	p.damping_max = 1.5
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	var q := QuadMesh.new()
	q.size = Vector2(0.075, 0.034)   # 네모 판으로 읽히던 큰 조각을 얇은 재 비늘로
	q.material = _particle_material(false, _flake_texture())
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(0.25, 0.22, 0.2, 0.95))
	g.set_color(1, Color(0.16, 0.15, 0.15, 0.0))
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func _make_embers() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.layers = CharacterModel.ACTOR_LAYER
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.4
	p.amount = 20
	p.lifetime = 1.3
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.3, 0.7, 0.3)
	p.direction = Vector3(0, 1, 0)
	p.spread = 35.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0, 0.9, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.06)
	q.material = _particle_material(true, _dot_texture())
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.7, 0.3, 1.0))
	g.set_color(1, Color(1.0, 0.3, 0.05, 0.0))
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


static var _dot: Texture2D
static var _flake: Texture2D
static var _streak_tex: Texture2D


## 둥근 빛 점(가운데 밝고 바깥 0).
static func _dot_texture() -> Texture2D:
	if _dot == null:
		# 더하기 섞기 전용. Forward+는 선형 공간에서 더해 옅은 가장자리가 훨씬 넓게 번진다(맞을 때 흰 솜 덩어리,
		# g1.3.58 캡처) → 가장자리 곡선을 2.2제곱만큼 더 가파르게 해 웹(sRGB 더하기)과 같은 크기로 보이게(g1.3.57 add_space와 같은 생각)
		var fp := Graphics.is_forward_plus()
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
				var a := clampf(1.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, pow(a * a, 2.2) if fp else a * a))
		_dot = ImageTexture.create_from_image(img)
	return _dot


## 잿가루 조각(모난 얇은 조각).
static func _flake_texture() -> Texture2D:
	if _flake == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		var pts := [Vector2(4, 10), Vector2(20, 3), Vector2(29, 18), Vector2(12, 28)]
		for y in 32:
			for x in 32:
				var p := Vector2(x, y)
				var inside := Geometry2D.is_point_in_polygon(p, PackedVector2Array(pts))
				img.set_pixel(x, y, Color(1, 1, 1, 1.0 if inside else 0.0))
		_flake = ImageTexture.create_from_image(img)
	return _flake


## 대시 자국: 가로로 긴 빛 줄(가운데 밝고, 위아래·양끝으로 옅어짐).
static func _streak_texture() -> Texture2D:
	if _streak_tex == null:
		var img := Image.create(64, 16, false, Image.FORMAT_RGBA8)
		for y in 16:
			for x in 64:
				var v := 1.0 - absf(y - 7.5) / 7.5
				var u := float(x) / 63.0
				var a := v * v * smoothstep(0.0, 0.35, u) * smoothstep(1.0, 0.8, u)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_streak_tex = ImageTexture.create_from_image(img)
	return _streak_tex
