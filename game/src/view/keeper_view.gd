class_name KeeperView
extends Node3D
## 마지막 등불지기 오르엔 싸움의 물건들(g1.3.247): 장대 끝에서 흔들리는 등불 · 등 틀에 거둔 불(끈 등 수만큼 커진다) · 내려놓은 틀 ·
## 다시 살아나는 등의 불씨 · 다음 순번의 등에 뜨는 고리 · 그를 비추는 빛.
## 규칙은 정하지 않는다(BossRules cfg.rounds).

const COLD := Color(0.5, 0.74, 1.0)
const LAMP_Y := 2.35

var view: EnemyView
var _world: World
var _halls: HallView
var _fx: Node3D
var _vfx: Node3D
var _fire: Node3D               ## 등 틀 속의 불
var _fire_k := 0.35
var _fire_l: OmniLight3D
var _down: Node3D               ## 내려놓은 틀
var _down_t := 0.0
var _warm: Node3D               ## 다시 켜지는 중인 등의 불씨
var _warm_v := 0.0
var _next: Node3D               ## 다음에 끌 등의 표시
var _lamp: OmniLight3D
var _swing := Vector2.ZERO      ## 등불이 처지는 방향(옆, 앞)에서 벗어난 만큼
var _swing_v := Vector2.ZERO
var _tip := Vector3.ZERO
var _tip_v := Vector3.ZERO


func setup(v: EnemyView, w: World, halls: HallView, fx: Node3D, vfx: Node3D) -> void:
	view = v
	_world = w
	_halls = halls
	_fx = fx
	_vfx = vfx
	_fire = _flame(0.16, 0.6)
	_fire.position = Vector3(0.0, 0.74, 0.0)
	v.model.frame.get_child(0).add_child(_fire)
	_fire_l = _glow(_fire, 1.4, 7.0)
	_fire_l.position = Vector3(0.0, 0.3, 0.0)
	var by := _glow(v.model.lantern, 0.7, 4.0)
	by.position = Vector3(0.0, -0.9, 0.0)
	by.light_cull_mask = 1   # 등불 껍데기는 뺀다: 불에 바로 붙은 놋쇠라 통째로 박하빛 한 덩이로 날아갔다
	for c: Node in v.model.lantern.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).layers = 2
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(0.72, 0.84, 1.0)
	_lamp.light_energy = 4.5
	_lamp.light_volumetric_fog_energy = 0.0   # 등이 안개를 비추면 보스 앞에 뿌연 막이 낀다(g1.3.639)
	_lamp.omni_range = 11.0
	_lamp.shadow_enabled = false
	add_child(_lamp)
	_next = Node3D.new()
	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.5
	t.outer_radius = 0.56
	t.rings = 40
	t.ring_segments = 6
	ring.mesh = t
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = COLD * 1.5
	ring.material_override = m
	_next.add_child(ring)
	_next.visible = false
	add_child(_next)


func _flame(r: float, h: float) -> Node3D:
	return FireFx.flame(Vector3.ZERO, r, h, "cold", "torch", true)


func _glow(to: Node3D, energy: float, far: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = COLD
	l.light_energy = energy
	l.omni_range = far
	l.shadow_enabled = false
	to.add_child(l)
	return l


func on_event(e: Dictionary) -> void:
	if not is_instance_valid(view) and e["kind"] == &"frame_down":
		return
	match e["kind"]:
		&"lamp_set":
			var p: Vector2 = e["pos"]
			var at := Vector3(p.x, LAMP_Y, p.y)
			if _halls != null:
				_halls.dim(_world, p, not bool(e["on"]))
			_drop_warm()
			_fx.call("shock", Vector3(at.x, 0.1, at.z), 2.2, 0.4, COLD)
			_vfx.call("sparks", at, Vector3.UP, COLD, 14 if bool(e["on"]) else 22, 4.0, 60.0, 0.6, 0.4, 5.0)
		&"lamp_warm":
			_drop_warm()
			if float(e["k"]) > 0.0:
				var p: Vector2 = e["pos"]
				_warm = _flame(0.12, 0.5)
				_warm.position = Vector3(p.x, LAMP_Y, p.y)
				_warm.scale = Vector3.ONE * 0.05
				_warm_v = 0.95 / float(e["time"])
				add_child(_warm)
		&"frame_down":
			var p: Vector2 = e["pos"]
			_down = CharacterModel.gk_model("res://assets/env/lk_frame.glb", "sooty")
			_down.scale = Vector3.ONE * view.scale_k
			_down.position = Vector3(p.x, 1.4, p.y)
			_down.rotation.y = -float(e["yaw"]) + PI * 0.5
			var f := _flame(0.16, 0.7)
			f.position = Vector3(0.0, 0.74, 0.0)
			_down.add_child(f)
			_glow(f, 5.0, 9.0)
			add_child(_down)
			_down_t = 0.0
			view.model.frame.visible = false
			_next.visible = false
		&"arena_reset":
			if _halls != null:
				_halls.undim(_world)
			_drop_warm()
			if _down != null:
				_down.queue_free()
				_down = null
			if is_instance_valid(view):   # 다시 싸우기 전에 몸을 새로 세웠으면 옛 몸은 이미 없다
				view.model.frame.visible = true


func _drop_warm() -> void:
	if _warm != null:
		_warm.queue_free()
		_warm = null


func _process(delta: float) -> void:
	if not is_instance_valid(view) or view.enemy == null:
		return
	var e := view.enemy
	var f := Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y)
	_lamp.position = view.global_position + f * 2.4 + Vector3(1.2, 5.0, 1.2)
	_hang(delta)
	var r := _world.rules
	_fire_k = move_toward(_fire_k, 0.4 + 0.3 * r.light, delta * 0.8)
	_fire.scale = Vector3.ONE * _fire_k
	_fire_l.light_energy = 0.7 + 2.4 * _fire_k
	if _warm != null:
		_warm.scale = Vector3.ONE * minf(_warm.scale.x + _warm_v * delta, 1.0)
	if _down != null:   # 등에서 내려와 바닥에 선다
		_down_t += delta
		var u := minf(_down_t / 0.22, 1.0)
		_down.position.y = lerpf(1.4, 0.16 * view.scale_k, u * u)
		_down.rotation.x = 0.1 * exp(-_down_t * 5.0) * sin(_down_t * 16.0)
	var on := e.alive and r.boss == e and r.frame_at == Vector2.INF and e.state != Enemy.State.IDLE and r.lamp_on.count(true) > 0
	_next.visible = on
	if on:
		var i := r.lamp_next
		while not r.lamp_on[i]:
			i = (i + 1) % r.lamps.size()
		_next.position = Vector3(r.lamps[i].x, LAMP_Y + 0.35 + 0.06 * sin(Time.get_ticks_msec() * 0.003), r.lamps[i].y)
		_next.rotation.y += delta


## 등불은 장대가 어디로 가든 아래로 처지고, 장대가 움직인 반대로 쏠렸다 돌아온다(진자).
func _hang(delta: float) -> void:
	var lan := view.model.lantern
	var pole := lan.get_parent() as Node3D
	var tip := pole.global_transform * CharacterModel.CROOK_HOOK
	if delta <= 0.0 or not tip.is_finite():
		return
	var v := (tip - _tip) / delta if _tip != Vector3.ZERO else Vector3.ZERO
	var a := ((v - _tip_v) / delta).limit_length(90.0)
	_tip = tip
	_tip_v = v
	var dt := minf(delta, 0.034)
	_swing_v += (-Vector2(a.x, a.z) * 0.9 - _swing * 60.0 - _swing_v * 5.0) * dt
	_swing = (_swing + _swing_v * dt).limit_length(1.5)
	var down := Vector3(_swing.x, -1.0, _swing.y).normalized()
	var fwd := pole.global_basis.z
	fwd = (fwd - down * fwd.dot(down)).normalized() if absf(fwd.normalized().dot(down)) < 0.98 else down.cross(Vector3.RIGHT).normalized()
	var size := pole.global_basis.get_scale()
	lan.global_transform = Transform3D(Basis(fwd.cross(down).normalized(), -down, fwd).orthonormalized().scaled(size), tip)
