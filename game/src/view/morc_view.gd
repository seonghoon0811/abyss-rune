class_name MorcView
extends Node3D
## 갱도의 감독관 모르크 싸움의 물건들(g1.3.243): 왼 손목의 쇠사슬 채찍 · 벗어 던지는 투구 · 그를 비추는 광산 등빛.
## 규칙은 하나도 정하지 않는다(판정은 balance boss.moves의 mr_*·mf_*, 벽의 일꾼은 BossRules.echo).

const THROW := 0.98             ## 투구가 손을 떠나는 때(mr_strip, 기술 시간)
const HELM := "res://assets/env/mr_helm.glb"

var view: EnemyView
var _helm: Node3D
var _helm_t := -1.0
var _helm_from := Vector3.ZERO
var _helm_v := Vector3.ZERO
var _lamp: OmniLight3D


func setup(v: EnemyView, w: World, kit: EnvKit) -> void:
	view = v
	var c := BossChain.new()
	add_child(c)
	c.setup(v, "l", 1.5)
	c.lash_move = "mr_chain"
	c.lash = _lash
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.86, 0.66)
	_lamp.light_energy = 4.6
	_lamp.light_volumetric_fog_energy = 0.0   # 등이 안개를 비추면 보스 앞에 뿌연 막이 낀다(g1.3.639)
	_lamp.omni_range = 12.0
	_lamp.omni_attenuation = 1.1
	_lamp.shadow_enabled = false
	add_child(_lamp)
	for p in w.rules.veins:   # 일꾼이 캐는 광맥 기둥: 갱도 바위에 박힌 잿불 호박 광석
		var at := Vector3(p.x, 0.0, p.y)
		var yaw := p.x * 1.7
		# 바위 하나를 세워 묻고, 작은 것 셋을 밑동에 기대 묻는다(바닥이 열린 모델이라 아래가 보이면 안 된다)
		for q: Array in [[0.0, 0.0, 0.95, 11.5, 0.0], [0.75, 0.5, 0.35, 7.0, 0.35], [-0.6, 0.75, 0.25, 6.0, -0.4], [0.35, -0.8, 0.4, 7.0, 0.3]]:
			_vein(kit, "rock_dark_b", at + Vector3(q[0], q[2], q[1]), Basis(Vector3.UP, yaw + float(q[3])) * Basis(Vector3.RIGHT, PI * 0.5 + float(q[4])), q[3], false)
		for k in 3:
			var d := Vector3.FORWARD.rotated(Vector3.UP, yaw + k * 2.1)
			_vein(kit, "crystal_cluster_b", at + d * 0.62 + Vector3.UP * (0.35 + 0.5 * k), Basis(Vector3.UP, yaw + k) * Basis(d.cross(Vector3.UP), -0.9), 0.8, true)
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.62, 0.28)
		glow.light_energy = 2.2
		glow.omni_range = 5.0
		glow.shadow_enabled = false
		glow.position = at + Vector3.UP * 2.6 + Vector3(1.4, 0.0, 1.4)
		add_child(glow)


func _vein(kit: EnvKit, what: String, at: Vector3, turn: Basis, size: float, ore: bool) -> void:
	for mesh: Mesh in kit.meshes(what):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		if ore:
			mi.material_override = CharacterModel._gk_mat("gk_amber")
		mi.transform = Transform3D(turn.scaled(Vector3.ONE * size), at)
		add_child(mi)


func on_event(e: Dictionary) -> void:
	if e["kind"] == &"arena_reset":
		if _helm != null:
			_helm.queue_free()
			_helm = null
		_helm_t = -1.0
		if is_instance_valid(view) and view.model.helm != null:
			view.model.helm.visible = true


func _process(delta: float) -> void:
	if not is_instance_valid(view) or view.enemy == null:
		return
	var f := Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y)
	_lamp.position = view.global_position + Vector3(1.2, 5.2, 1.2) + f * 2.2
	var e := view.enemy
	if _helm == null and view.model.helm != null and e.state == Enemy.State.MOVE and str(e.move.get("id", "")) == "mr_strip" and e.state_t / maxf(e.tempo, 0.01) >= THROW:
		_helm = CharacterModel.gk_model(HELM, "mine")
		_helm.scale = Vector3.ONE * view.scale_k
		add_child(_helm)
		var sk := view.model.skeleton
		_helm_from = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand_l")).origin
		_helm_v = f.rotated(Vector3.UP, -0.5) * 5.0 + Vector3.UP * 1.5
		_helm_t = 0.0
		view.model.helm.visible = false
	if _helm_t >= 0.0:   # 바닥에 튕기고 굴러 멈춘다
		_helm_t += delta
		var fall := (_helm_v.y + sqrt(_helm_v.y * _helm_v.y + 44.0 * maxf(_helm_from.y - 0.1, 0.0))) / 22.0
		var t := minf(_helm_t, fall)
		var roll := clampf(_helm_t - fall, 0.0, 1.1)
		var way := t + 0.45 * (roll - roll * roll / 2.2)
		var p := _helm_from + Vector3(_helm_v.x, 0.0, _helm_v.z) * way
		p.y = _helm_from.y + _helm_v.y * t - 11.0 * t * t if _helm_t < fall else 0.16 + 0.5 * absf(sin(roll * 5.7)) * exp(-roll * 4.5)
		_helm.position = p
		_helm.basis = (Basis(Vector3(_helm_v.z, 0.0, -_helm_v.x).normalized(), way * 7.0)).scaled(Vector3.ONE * view.scale_k)


## 채찍의 줄(mr_chain: 머리 위로 두 바퀴 돌리고 1.05초에 내리친다).
func _lash(t: float) -> Array:
	if t < 0.34:
		return [1.6, 0.0, 0.4, 0.0]
	if t < 0.9:
		var a := (t - 0.34) / 0.56
		return [2.6 + 1.6 * a, 720.0 * a, 5.6, 0.9]
	if t < 1.05:
		var u := (t - 0.9) / 0.15
		return [lerpf(4.4, 10.0, u), 0.0, 5.6 * (1.0 - u * u), 1.0]
	if t < 1.6:
		return [10.0, 0.0, 0.08, 1.0]
	return [lerpf(10.0, 1.6, smoothstep(1.6, 2.1, t)), 0.0, 0.1, 1.0 - smoothstep(1.8, 2.15, t)]
