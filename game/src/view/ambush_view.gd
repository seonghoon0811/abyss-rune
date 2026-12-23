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

const RUSTY: Array[String] = ["mr_pick.glb", "greatsword.glb", "bw_shield.glb"]
const SHEEN: Array[Vector2] = [Vector2(-296, 22), Vector2(-304, 22), Vector2(-302, 31)]
const SHEEN_E := 2.0


func _ready() -> void:
	for d: Dictionary in DEAD:
		var cm := MapView.dress(d, self)
		cm.play(str(d.get("clip", "death_a")), 0.0, 30.0)   # 곧바로 쓰러진 끝 자세로(되풀이하지 않는 동작이라 거기 머문다)
	for t: Array in THINGS:
		_lay(t)
	for i in MARKS.size():
		mark(MARKS[i], float(i) * 3.7)
	for c: Node in find_children("*", "VisualInstance3D", true, false):
		(c as VisualInstance3D).layers |= CrewView.LAYER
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
		mat.albedo_color = Color(0.5, 0.45, 0.4)
		mat.metallic = 0.0
		mat.roughness = 0.75
		for c: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			c.material_override = mat
	hold.basis = Basis(Vector3.UP, deg_to_rad(float(t[4])))
	var flat := box.size
	if box.size.y >= maxf(box.size.x, box.size.z) * 0.98:   # 서 있던 것은 눕힌다
		hold.basis = hold.basis * Basis(Vector3.BACK, PI * 0.5)
		flat = Vector3(box.size.y, box.size.x, box.size.z)
	hold.scale = Vector3.ONE * k
	hold.position = Vector3(float(t[1]), flat.y * k * 0.5, float(t[2]))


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
