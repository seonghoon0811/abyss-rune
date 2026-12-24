class_name AmbushView
extends Node3D
## 징발군이 지나간 두 자리(서쪽 길): 역참의 잠자리(룬을 뽑혀 죽은 둘, 그대로 남은 짐과 돈, 줄 맞춘 발자국)와 수레를 세워 두고 지키는 자리.
## 물건 하나로 말하지 않고 흔적 여럿으로 한눈에 읽히게(성훈 님 12-23 「왜 하나의 사물에만 꽂혀서 만드냐」).

const MARK := preload("res://src/view/shaders/ground_mark.gdshader")
const RUT := Color(0.035, 0.028, 0.022)
const DIRT := Color(0.24, 0.19, 0.14)
const TREAD := Color(0.035, 0.027, 0.022)
const COLD := Color(0.05, 0.05, 0.052)
const BROTH := Color(0.2, 0.14, 0.07)
const PALE_SKIN := [1.25, 1.27, 1.3]
## 죽은 사람(몸·옷은 MapView.dress와 같은 칸)
const DEAD := [
	{"body": "npc_m4", "at": [-506.4, -63.4], "face": 250.0, "tint": [0.8, 0.74, 0.62], "look": PALE_SKIN + [0.3, 0.28, 0.26]},
	{"body": "npc_f2", "at": [-503.2, -61.8], "face": 205.0, "clip": "death_b", "tint": [0.66, 0.62, 0.58], "look": PALE_SKIN + [0.24, 0.2, 0.18]},
]
## 떨어진 것 [모델, x, y, 긴 쪽 길이(m), 돌림(도), 서 있나]
const THINGS := [
	["res://assets/env/traveler_pack.glb", -508.4, -61.6, 2.3, 30.0, true],
	["res://assets/env/traveler_pack.glb", -500.6, -60.2, 2.3, 200.0, true],
	["res://assets/env/cauldron.glb", -504.9, -59.9, 1.3, 10.0, true],
	["res://assets/env/sacks.glb", -501.9, -58.2, 1.5, 70.0, true],
	["res://assets/env/firewood.glb", -507.2, -58.4, 1.5, 120.0, true],
	["res://assets/env/lantern.glb", -502.6, -63.9, 0.5, 10.0, false],
	["res://assets/env/mr_pick.glb", -508.9, -64.0, 1.1, 25.0, false],
	["res://assets/env/mr_pick.glb", -293.0, 15.8, 1.1, 60.0, false],
]
## 땅의 흔적 [종류, 색, x, y, 너비, 길이, 돌림(도)]
const MARKS := [
	[0, COLD, -504.9, -59.9, 1.7, 1.6, 0.0], [2, BROTH, -503.9, -60.6, 0.9, 0.7, 40.0],
	[3, RUT, -504.0, -67.8, 2.2, 15.0, 68.5],   # 빼앗긴 수레가 역참을 떠난 자국
	[1, DIRT, -305.6, 26.6, 1.6, 9.0, -30.0], [1, DIRT, -304.2, 27.2, 1.2, 8.0, -24.0],
]
## 줄 맞춘 발자국 [시작 x, y, 끝 x, y]: 두 줄, 보폭이 같다
const TREADS := [[-509.0, -67.6, -491.0, -60.4], [-312.0, 10.0, -304.6, 14.6]]

## 징발군이 세워 둔 횃불 [x, y, 돌림(도), 불 크기, 빛 닿는 거리(m), 꽂아 세웠나]
const TORCHES := [
	[-304.4, 17.8, 0.0, 1.0, 12.0, true],
	[-295.0, 20.2, 0.0, 0.9, 11.0, true],
	[-300.4, 29.2, 0.0, 0.8, 9.0, true],
	[-500.8, -63.0, 35.0, 0.7, 10.0, false],   # 역참 잠자리 곁에 떨어뜨리고 간 것
	[-341.0, 3.5, 20.0, 0.8, 11.0, false],     # 수레로 가는 어두운 길 가운데
]
const TORCH_COLOR := Color(1.0, 0.62, 0.34)
const TORCH_E := 2.0

const RUSTY: Array[String] = ["mr_pick.glb", "greatsword.glb", "bw_shield.glb"]
const SHEEN: Array[Vector2] = [Vector2(-505, -61.5), Vector2(-297, 23), Vector2(-303, 20)]
const SHEEN_E := 2.0

var _fires: Array[OmniLight3D] = []
var _time := 0.0
var _dead: Array[CharacterModel] = []
var _lain: Array = []              ## 놓인 물건 [자리, 반지름, 긴 쪽(Vector2)] — 발밑 그림자(ContactShadows)용
var _pick := 0.0
var cast := 0                      ## 진짜 그림자를 드리울 횃불 수(그래픽 단계, CrewView가 줌)
var eye := Vector3.ZERO            ## 주인공 자리: 가까운 횃불부터 그림자를 드리운다


func _ready() -> void:
	for d: Dictionary in DEAD:
		var cm := MapView.dress(d, self)
		cm.play(str(d.get("clip", "death_a")), 0.0, 30.0)   # 곧바로 쓰러진 끝 자세로(되풀이하지 않는 동작이라 거기 머문다)
		_dead.append(cm)
	for t: Array in THINGS:
		_lay(t)
	for i in MARKS.size():
		mark(MARKS[i], float(i) * 3.7)
	for t: Array in TREADS:
		_treads(Vector2(t[0], t[1]), Vector2(t[2], t[3]))
	for c: Node in find_children("*", "VisualInstance3D", true, false):
		(c as VisualInstance3D).layers |= CrewView.LAYER
	for t: Array in TORCHES:
		_torch(t)
	for at: Vector2 in SHEEN:   # 들판은 어두운 채로 흔적만 읽히게: 땅과 풀에는 닿지 않는 빛(길동무 몸 빛과 같은 방식)
		var l := OmniLight3D.new()
		l.light_cull_mask = CrewView.LAYER
		l.light_color = CrewView.FILL_COLOR
		l.light_energy = SHEEN_E * CrewView.gain()
		l.omni_range = 9.0
		l.omni_attenuation = 0.5
		l.light_specular = 0.05
		l.light_volumetric_fog_energy = 0.0
		l.shadow_enabled = false
		l.position = Vector3(at.x, 4.5, at.y)
		add_child(l)


func _process(dt: float) -> void:
	_time += dt
	for i in _fires.size():   # 바닥에서 타는 불: 고르지 않게 일렁인다
		var ph := float(i) * 2.7
		var n := sin(_time * 7.3 + ph) * 0.5 + sin(_time * 12.9 + ph * 1.7) * 0.3 + sin(_time * 21.1 + ph * 0.6) * 0.2
		_fires[i].light_energy = float(_fires[i].get_meta("base")) * (1.0 + 0.1 * n)
	_pick -= dt
	if _pick <= 0.0:
		_pick = 0.25
		var near := _fires.duplicate()
		near.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
			return a.global_position.distance_squared_to(eye) < b.global_position.distance_squared_to(eye))
		for i in near.size():
			(near[i] as OmniLight3D).shadow_enabled = i < cast


func fires() -> Array[OmniLight3D]:
	return _fires


## 쓰러진 몸과 떨어진 물건의 바닥 그림자(WorldView가 사람·적과 같은 묶음에 넣는다).
func shade(s: ContactShadows) -> void:
	for cm in _dead:
		CrewView.shade_lying(s, cm)
	for i in _lain.size():
		var q: Array = _lain[i]
		s.add(-20 - i, q[0], 0.0, float(q[1]), 0.55, q[2])


## 횃불 하나(TORCHES와 같은 칸): 눕거나 꽂아 세운 자루 + 천 머리 + 위로 타는 불 + 둘레 빛.
func _torch(t: Array) -> void:
	var root := Node3D.new()
	root.position = Vector3(float(t[0]), 0.0, float(t[1]))
	root.rotation.y = deg_to_rad(float(t[2]))
	add_child(root)
	var up := bool(t[5])
	var top := Vector3(0.0, 1.62, 0.0) if up else Vector3(0.06, 0.08, 0)
	if up:
		root.add_child(rod(0.035, 1.6, Vector3(0, 0.75, 0), Color(0.2, 0.13, 0.08), true))
		root.add_child(rod(0.065, 0.24, Vector3(0, 1.55, 0), Color(0.05, 0.035, 0.03), true))
		_lain.append([Vector3(float(t[0]), 0.0, float(t[1])), 0.2, Vector2.ZERO])
	else:
		root.add_child(rod(0.035, 0.95, Vector3(-0.5, 0.06, 0), Color(0.2, 0.13, 0.08)))
		root.add_child(rod(0.065, 0.24, Vector3(0.06, 0.08, 0), Color(0.05, 0.035, 0.03)))
	var k := float(t[3])
	root.add_child(FireFx.flame(top, 0.17 * k, 0.75 * k, "ember", "campfire", true))
	var l := OmniLight3D.new()
	l.light_color = TORCH_COLOR
	l.set_meta("base", TORCH_E * k * CrewView.gain())
	l.light_energy = float(l.get_meta("base"))
	l.omni_range = float(t[4])
	l.omni_attenuation = 1.1
	l.light_specular = 0.2
	l.shadow_enabled = false   # _process가 가까운 것만 켠다
	l.shadow_bias = 0.12
	l.shadow_normal_bias = 2.0
	l.shadow_blur = 1.5
	l.position = Vector3(0.06, 2.1 if up else 1.5, 0)
	root.add_child(l)
	_fires.append(l)


static func rod(r: float, len_: float, at: Vector3, col: Color, up := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r * 0.8
	c.height = len_
	c.radial_segments = 8
	mi.mesh = c
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.9
	mi.material_override = mat
	mi.position = at
	mi.rotation.z = 0.0 if up else -PI * 0.5
	return mi


## 땅에 눕힌 물건: 가장 긴 쪽을 땅과 나란히.
func _lay(t: Array) -> void:
	var m := (load(str(t[0])) as PackedScene).instantiate() as Node3D
	var box := AABB()
	var first := true
	for c: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var up: Node = c
		while up != null and up != m:
			xf = (up as Node3D).transform * xf
			up = up.get_parent()
		var b := xf * c.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var k := float(t[3]) / maxf(0.01, box.get_longest_axis_size())
	var hold := Node3D.new()
	add_child(hold)
	hold.add_child(m)
	m.position = -box.get_center()
	if str(t[0]).get_file() in RUSTY:   # 맨 쇠 질감은 어둠 속에서 하얗게 뜬다
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.27, 0.235, 0.2)
		mat.metallic = 0.0
		mat.roughness = 0.75
		for c: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			c.material_override = mat
	hold.basis = Basis(Vector3.UP, deg_to_rad(float(t[4])))
	var flat := box.size
	if not bool(t[5]) and box.size.y >= maxf(box.size.x, box.size.z) * 0.98:   # 서 있던 것은 얇은 쪽이 위로 오게 눕힌다
		if box.size.z < box.size.x:
			hold.basis = hold.basis * Basis(Vector3.RIGHT, -PI * 0.5)
			flat = Vector3(box.size.x, box.size.z, box.size.y)
		else:
			hold.basis = hold.basis * Basis(Vector3.BACK, PI * 0.5)
			flat = Vector3(box.size.y, box.size.x, box.size.z)
	hold.scale = Vector3.ONE * k
	hold.position = Vector3(float(t[1]), flat.y * k * 0.5 + (0.0 if bool(t[5]) else 0.07), float(t[2]))   # 돌길 포장이 땅보다 조금 높다
	var long := maxf(flat.x, flat.z) * k
	var thin := minf(flat.x, flat.z) * k
	var ax := Basis(Vector3.UP, deg_to_rad(float(t[4]))) * (Vector3.RIGHT if flat.x >= flat.z else Vector3.BACK)
	_lain.append([Vector3(float(t[1]), 0.0, float(t[2])), clampf(thin * 0.5, 0.2, 0.45), Vector2(ax.x, ax.z) * long * 0.17])


## 두 줄로 발을 맞춰 간 신발 자국.
func _treads(a: Vector2, b: Vector2) -> void:
	var dir := (b - a).normalized()
	var turn := rad_to_deg(atan2(dir.x, dir.y))
	for i in int(a.distance_to(b) / 0.72):
		var foot := 0.13 if i % 2 == 0 else -0.13
		for file: float in [-0.62, 0.62]:
			var p := a + dir * (i * 0.72) + dir.orthogonal() * (file + foot)
			mark([0, TREAD, p.x, p.y, 0.24, 0.46, turn], float(i) * 1.3 + file)


## 땅의 흔적 한 장(MARKS와 같은 칸).
func mark(q: Array, seed_: float) -> void:
	var mi := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(float(q[4]), float(q[5]))
	mi.mesh = pl
	var mat := ShaderMaterial.new()
	mat.shader = MARK
	mat.set_shader_parameter("kind", int(q[0]))
	mat.set_shader_parameter("color", q[1])
	mat.set_shader_parameter("size", pl.size)
	mat.set_shader_parameter("seed", seed_)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(float(q[2]), 0.035, float(q[3]))
	mi.rotation.y = deg_to_rad(float(q[6]))
	mi.layers |= CrewView.LAYER
	add_child(mi)
