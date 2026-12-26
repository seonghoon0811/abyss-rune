class_name PredatorView
extends Node3D
## 결정 포식자 싸움의 물건들(g1.3.246): 둥지에 선 결정 기둥(먹히거나 들이받혀 깨짐) · 먹은 만큼 등에 돋는 껍질 결정 · 방의 빛.
## 규칙은 정하지 않는다(BossRules cfg.eat).

const PILLAR := "res://assets/env/cp_pillar.glb"
const SHARD := "res://assets/env/cp_shard.glb"
const ICE := Color(0.62, 0.82, 1.0)
## 껍질 한 겹 = 뼈 둘에 돋는 결정들: [뼈, 쉬는 자세에서의 자리, 기운 각(옆), 크기]
const LAYERS := [
	[["spine_2", Vector3(0.24, 1.42, 0.1), -50.0, 1.0], ["spine_2", Vector3(-0.24, 1.42, 0.1), 50.0, 1.0], ["spine_1", Vector3(0.0, 1.46, -0.25), 0.0, 1.2]],
	[["spine_3", Vector3(0.3, 1.4, 0.45), -58.0, 1.15], ["spine_3", Vector3(-0.3, 1.4, 0.45), 58.0, 1.15], ["hips", Vector3(0.0, 1.4, -0.6), 0.0, 1.1]],
	[["spine_1", Vector3(0.34, 1.25, -0.2), -80.0, 1.25], ["spine_1", Vector3(-0.34, 1.25, -0.2), 80.0, 1.25], ["spine_4", Vector3(0.0, 1.6, 0.7), 0.0, 1.1]],
]

var view: EnemyView
var _world: World
var _fx: Node3D
var _vfx: Node3D
var _pillars: Array[Node3D] = []
var _goal: Array[float] = []
var _shell: Array[Array] = []
var _n := 0
var _lamp: OmniLight3D


func setup(v: EnemyView, w: World, fx: Node3D, vfx: Node3D) -> void:
	view = v
	_world = w
	_fx = fx
	_vfx = vfx
	for i in w.rules.veins.size():
		var p := w.rules.veins[i]
		var m := CharacterModel.gk_model(PILLAR)
		m.position = Vector3(p.x, 0.0, p.y)
		m.rotation.y = p.x * 2.3
		var glow := OmniLight3D.new()
		glow.light_color = ICE
		glow.light_energy = 1.6
		glow.omni_range = 4.5
		glow.shadow_enabled = false
		glow.position.y = 1.9
		m.add_child(glow)
		add_child(m)
		_pillars.append(m)
		_goal.append(1.0 if w.rules.vein_up[i] else 0.0)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(0.86, 0.93, 1.0)
	_lamp.light_energy = 4.4
	_lamp.light_volumetric_fog_energy = 0.0   # 등이 안개를 비추면 보스 앞에 뿌연 막이 낀다(g1.3.639)
	_lamp.omni_range = 13.0
	_lamp.shadow_enabled = false
	add_child(_lamp)
	var sk := v.model.skeleton
	for layer: Array in LAYERS:
		var made: Array = []
		for q: Array in layer:
			var b := sk.find_bone(str(q[0]))
			var att := BoneAttachment3D.new()
			att.bone_name = str(q[0])
			sk.add_child(att)
			var s := CharacterModel.gk_model(SHARD)
			s.transform = sk.get_bone_global_rest(b).affine_inverse() * Transform3D(Basis(Vector3.BACK, deg_to_rad(float(q[2]))).scaled(Vector3.ONE * float(q[3])), q[1])
			att.add_child(s)
			att.visible = false
			made.append(att)
		_shell.append(made)


func on_event(e: Dictionary) -> void:
	match e["kind"]:
		&"vein_down":
			var i := int(e["i"])
			var p: Vector2 = e["pos"]
			_goal[i] = 0.0
			_burst(Vector3(p.x, 1.2, p.y), 26 if str(e["why"]) == "crash" else 14)
		&"boss_shell":
			if view.enemy != null and int(e["id"]) == view.enemy.id:
				_n = int(e["n"])
				if _n < int(e["was"]):
					_burst(view.global_position + Vector3.UP * 2.4, 24)
				for k in _shell.size():
					for a: Node3D in _shell[k]:
						a.visible = k < _n
		&"arena_reset":
			for i in _goal.size():
				_goal[i] = 1.0
			_n = 0
			for k in _shell.size():
				for a: Node3D in _shell[k]:
					a.visible = false


func _burst(at: Vector3, n: int) -> void:
	_vfx.call("sparks", at, Vector3.UP, ICE, n, 7.0, 70.0, 0.7, 0.5, 12.0)
	_fx.call("shock", Vector3(at.x, 0.1, at.z), 3.0, 0.4, ICE)


func _process(delta: float) -> void:
	if not is_instance_valid(view) or view.enemy == null:
		return
	var f := Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y)
	_lamp.position = view.global_position + f * 2.4 + Vector3(1.4, 5.2, 1.4)
	for i in _pillars.size():
		var s := move_toward(_pillars[i].scale.y, maxf(_goal[i], 0.12), delta * 5.0)   # 깨진 뒤에는 밑동만 남는다
		_pillars[i].scale = Vector3(lerpf(0.8, 1.0, s), s, lerpf(0.8, 1.0, s))
