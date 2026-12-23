class_name AmbushView
extends Node3D
## 약탈단이 덮친 수레 자리(서쪽 길 pro_cart): 싸우다 죽은 둘, 떨어진 무기, 터진 짐, 피, 끌고 간 자국.
## 물건 하나로 말하지 않고 한눈에 습격당한 자리로 읽히게(성훈 님 12-23 「왜 하나의 사물에만 꽂혀서 만드냐」).

const MARK := preload("res://src/view/shaders/ground_mark.gdshader")
const BLOOD := Color(0.13, 0.012, 0.01)
const DIRT := Color(0.24, 0.19, 0.14)
const GRAIN := Color(0.42, 0.33, 0.16)
## 죽은 사람(몸·옷은 MapView.dress와 같은 칸)
const DEAD := [
	{"body": "npc_m4", "at": [-300.3, 17.0], "face": 235.0, "tint": [0.8, 0.74, 0.62], "look": [0.7, 0.68, 0.66, 0.3, 0.28, 0.26]},
	{"body": "raider_mh", "at": [-306.8, 18.6], "face": 140.0, "clip": "death_b"},
]
## 떨어진 것 [모델, x, y, 긴 쪽 길이(m), 돌림(도)]
const THINGS := [
	["res://assets/env/mr_pick.glb", -301.9, 19.0, 1.1, 25.0],
	["res://assets/env/mr_pick.glb", -301.6, 15.6, 1.1, 110.0],
	["res://assets/weapons/greatsword.glb", -304.6, 20.4, 1.25, -35.0],
	["res://assets/env/bw_shield.glb", -307.6, 21.4, 0.8, 70.0],
	["res://assets/env/lantern.glb", -300.6, 28.6, 0.5, 10.0],
	["res://assets/env/crate.glb", -296.4, 16.4, 0.8, 38.0],
	["res://assets/env/barrel.glb", -292.0, 24.4, 0.9, 65.0],
]
## 땅의 흔적 [종류, 색, x, y, 너비, 길이, 돌림(도)]
const MARKS := [
	[0, BLOOD, -299.8, 17.7, 2.6, 2.2, 20.0], [0, BLOOD, -307.5, 19.4, 2.2, 1.9, 70.0], [0, BLOOD, -303.0, 23.0, 1.5, 1.3, 0.0],
	[2, GRAIN, -293.6, 22.4, 3.0, 2.2, 15.0], [2, GRAIN, -303.6, 28.6, 2.4, 2.0, 60.0],
	[1, DIRT, -306.6, 27.0, 2.0, 13.0, -14.0], [1, DIRT, -304.0, 28.0, 1.4, 11.0, -20.0],
]

## 약탈단이 떨어뜨린 횃불 [x, y, 돌림(도), 불 크기, 빛 닿는 거리(m)]: 싸움이 난 수레 앞, 짐을 뒤지던 뒤쪽, 페일이 끌려간 풀숲 어귀, 오는 길(성훈 님 12-23)
const TORCHES := [
	[-302.6, 20.6, 65.0, 1.0, 12.0],
	[-295.2, 24.6, -40.0, 0.8, 9.0],
	[-311.0, 23.5, 75.0, 0.75, 9.0],
	[-341.0, 3.5, 20.0, 0.8, 11.0],   # 수레로 가는 어두운 길 가운데
]
const TORCH_COLOR := Color(1.0, 0.62, 0.34)
const TORCH_E := 2.0

const RUSTY: Array[String] = ["mr_pick.glb", "greatsword.glb", "bw_shield.glb"]
const SHEEN: Array[Vector2] = [Vector2(-296, 22), Vector2(-304, 22), Vector2(-302, 31)]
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


## 땅에 떨어져 타는 횃불 하나(TORCHES와 같은 칸): 누운 자루 + 천 머리 + 위로 타는 불 + 둘레 빛.
func _torch(t: Array) -> void:
	var root := Node3D.new()
	root.position = Vector3(float(t[0]), 0.0, float(t[1]))
	root.rotation.y = deg_to_rad(float(t[2]))
	add_child(root)
	root.add_child(_rod(0.035, 0.95, Vector3(-0.5, 0.06, 0), Color(0.2, 0.13, 0.08)))
	root.add_child(_rod(0.065, 0.24, Vector3(0.06, 0.08, 0), Color(0.05, 0.035, 0.03)))
	var k := float(t[3])
	root.add_child(FireFx.flame(Vector3(0.06, 0.08, 0), 0.17 * k, 0.75 * k, "ember", "campfire", true))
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
	l.position = Vector3(0.06, 1.5, 0)
	root.add_child(l)
	_fires.append(l)


func _rod(r: float, len_: float, at: Vector3, col: Color) -> MeshInstance3D:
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
	mi.rotation.z = -PI * 0.5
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
	if box.size.y >= maxf(box.size.x, box.size.z) * 0.98:   # 서 있던 것은 얇은 쪽이 위로 오게 눕힌다
		if box.size.z < box.size.x:
			hold.basis = hold.basis * Basis(Vector3.RIGHT, -PI * 0.5)
			flat = Vector3(box.size.x, box.size.z, box.size.y)
		else:
			hold.basis = hold.basis * Basis(Vector3.BACK, PI * 0.5)
			flat = Vector3(box.size.y, box.size.x, box.size.z)
	hold.scale = Vector3.ONE * k
	hold.position = Vector3(float(t[1]), flat.y * k * 0.5 + 0.07, float(t[2]))   # 돌길 포장이 땅보다 조금 높다
	var long := maxf(flat.x, flat.z) * k
	var thin := minf(flat.x, flat.z) * k
	var ax := Basis(Vector3.UP, deg_to_rad(float(t[4]))) * (Vector3.RIGHT if flat.x >= flat.z else Vector3.BACK)
	_lain.append([Vector3(float(t[1]), 0.0, float(t[2])), clampf(thin * 0.5, 0.2, 0.45), Vector2(ax.x, ax.z) * long * 0.17])


## 땅의 흔적 한 장(MARKS와 같은 칸). 페일이 끌려간 자리에도 쓴다(CrewView).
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
