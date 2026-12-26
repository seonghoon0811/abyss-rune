class_name GatekeeperView
extends Node3D
## 묘역의 문지기 싸움의 물건들(g1.3.241): 두 손목의 끊긴 쇠사슬(몸을 따라 끌리고, 후려칠 때는 줄이 되어 뻗는다) · 떨어지는 묘문 ·
## 그가 지키는 문 · 싸움 자리의 빛. 규칙은 하나도 정하지 않는다(판정은 balance boss.moves의 gk_*).

const REST := 2.1            ## 늘어뜨린 길이(m)
const GATE := "res://assets/env/gk_gate.glb"

var view: EnemyView
var world: World
var fx: CombatFx
var _slab: Node3D
var _slab_t := -1.0
var _slab_yaw := 0.0
var _gate: Node3D
var _lamp: OmniLight3D


func setup(v: EnemyView, w: World, combat: CombatFx) -> void:
	view = v
	world = w
	fx = combat
	for side: String in ["l", "r"]:
		var c := BossChain.new()
		add_child(c)
		c.setup(v, side, REST if side == "r" else REST * 0.8)
		if side == "r":
			c.lash_move = "gk_chain"
			c.lash = _lash
	if v.enemy.manner != null and v.enemy.manner.post != Vector2.INF:
		var at := v.enemy.manner.post
		var out := (v.enemy.home - at).normalized()
		_gate = CharacterModel.gk_model(GATE)
		_gate.position = Vector3(at.x - out.x * 0.9, 0.0, at.y - out.y * 0.9)
		_gate.rotation.y = atan2(out.x, out.y)
		add_child(_gate)
		var moss := OmniLight3D.new()   # 문 앞을 적시는 식은 룬 빛: 멀리서도 문이 문으로 읽히게
		moss.light_color = Color(0.72, 0.86, 0.84)
		moss.light_energy = 3.0
		moss.omni_range = 8.5
		moss.shadow_enabled = false
		moss.position = Vector3(at.x + out.x * 3.4, 4.6, at.y + out.y * 3.4)
		add_child(moss)
	# 어두운 납골당에서 거인이 검은 덩어리로 묻혔다 → 머리 앞 위에서 비추는 식은 룬 빛 하나(그림자 없음)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(0.70, 0.86, 0.80)   # 8.0에 흰빛이던 때는 PC판 화질에서 온몸이 허연 찰흙이 됐다(g1.3.566)
	_lamp.light_energy = 2.6
	_lamp.light_volumetric_fog_energy = 0.0   # 등이 안개를 비추면 보스 앞에 뿌연 막이 낀다(g1.3.639)
	_lamp.omni_range = 13.0
	_lamp.omni_attenuation = 1.1
	_lamp.shadow_enabled = false
	add_child(_lamp)


func on_event(e: Dictionary) -> void:
	match e["kind"]:
		&"slab_drop":
			var p: Vector2 = e["pos"]
			if is_instance_valid(view) and view.model.relic != null:
				view.model.relic.visible = false
			if _slab == null:
				_slab = CharacterModel.gk_model(CharacterModel.GK_SLAB, "tomb")
				_slab.scale = Vector3.ONE * view.scale_k
				add_child(_slab)
			_slab.position = Vector3(p.x, 0.0, p.y)
			_slab_yaw = -float(e["yaw"]) + PI * 0.5
			_slab_t = 0.0
		&"arena_reset":
			if _slab != null:
				_slab.queue_free()
				_slab = null
			if is_instance_valid(view) and view.model.relic != null:
				view.model.relic.visible = true


func _process(delta: float) -> void:
	if not is_instance_valid(view) or view.enemy == null:
		return
	var p := view.global_position
	var f := Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y)
	_lamp.position = p + Vector3(0.0, 5.6, 0.0) + f * 2.4 + Vector3(1.2, 0.0, 1.2)
	if _slab != null and _slab_t >= 0.0:   # 등에서 미끄러져 뒤로 눕는다
		_slab_t += delta
		var u := clampf(_slab_t / 0.34, 0.0, 1.0)
		u = u * u
		var tilt := lerpf(0.25, -PI * 0.5, u) if _slab_t < 0.34 else -PI * 0.5 + 0.07 * exp(-(_slab_t - 0.34) * 9.0) * absf(sin((_slab_t - 0.34) * 22.0))
		_slab.basis = (Basis(Vector3.UP, _slab_yaw) * Basis(Vector3.RIGHT, tilt)).scaled(Vector3.ONE * view.scale_k)
		_slab.position.y = lerpf(1.9, 0.62, u)


## 후려치기의 줄: [몸에서 닿는 거리, 각(도, 앞 = 0), 끝 높이, 얼마나 끌고 가나(0~1)]. t = 기술 시간.
func _lash(t: float) -> Array:
	if t < 1.12:
		return [2.6 + 0.8 * smoothstep(0.3, 0.8, t), 0.0, 0.0, 0.0]
	if t < 1.36:
		var u := (t - 1.12) / 0.24
		return [lerpf(4.5, 9.0, u), 0.0, 6.5 * (1.0 - u * u), smoothstep(0.0, 0.5, u)]
	if t < 1.9:
		return [9.0, 0.0, 0.08, 1.0]
	if t < 2.28:
		var u := smoothstep(1.9, 2.28, t)
		return [lerpf(9.0, 6.0, u), 62.0 * u, 0.1 + 0.5 * u, 1.0]
	if t < 2.78:
		return [6.0, lerpf(62.0, -66.0, smoothstep(2.3, 2.74, t)), 0.6, 1.0]
	return [lerpf(6.0, 2.4, smoothstep(2.78, 3.3, t)), -66.0, 0.2, 1.0 - smoothstep(2.78, 3.2, t)]
