class_name WardenView
extends Node3D
## 마지막 수문장 싸움의 물건들(g1.3.738): 먼저 간 동료들의 창걸이 다섯과 거기 하나씩 선 빛나는 창, 가슴에 매달린 이름돌 셋.
##  빌린 창은 걸이에서 뽑혀 그의 손으로 날아가고, 돌려놓으면 제자리에 다시 선다. 그동안 빈 자리는 숨 쉬듯 깜빡여 그가 어디로 갈지 알려 준다.
## 규칙은 정하지 않는다(BossRules, balance boss.rules.gate_warden).

const RACK := preload("res://assets/env/gw_rack.glb")
const SPEAR := preload("res://assets/env/gw_spear.glb")
const K := 1.55                             ## 뼈대 m로 지은 물건을 그의 몸 크기에 맞춘다
const GOLD := Color(1.0, 0.82, 0.48)
const FOOT := 0.42                          ## 걸이 받침 위, 창 꽁무니의 높이(m)
const LONG := 2.9                           ## 창의 길이(뼈대 m)

var view: EnemyView
var world: World
var _vfx: VfxKit
var _racks: Array[Node3D] = []
var _spears: Array[Node3D] = []
var _lights: Array[OmniLight3D] = []
var _fly := -1                              ## 날아가는 창
var _fly_t := 0.0
var _fly_time := 0.7
var _hand := -1
var _lit := 0.0
var _flare := 0.0
var _body: OmniLight3D


func setup(v: EnemyView, w: World, vfx: VfxKit) -> void:
	view = v
	world = w
	_vfx = vfx
	_hand = v.model.skeleton.find_bone("hand_r")
	_body = _light(Color(0.88, 0.92, 1.0), 13.0)
	_body.light_energy = 1.9
	_body.light_cull_mask = CharacterModel.ACTOR_LAYER
	_place()


func _light(c: Color, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = reach
	l.light_energy = 0.0
	l.shadow_enabled = false
	l.light_volumetric_fog_energy = 0.0
	add_child(l)
	return l


## 쇠는 물건 재질, 이름패만 빛난다.
static func dress(n: Node) -> void:
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for k in mi.mesh.get_surface_count():
			mi.set_surface_override_material(k, skin(mi.mesh.surface_get_material(k).resource_name))


static func skin(nm: String) -> Material:
	return CharacterModel.pent_light(Color(1.0, 0.88, 0.58), Color(0.66, 0.38, 0.12)) if nm == "warden_tag" else CharacterModel.fixture_mat()


func _place() -> void:
	for n: Node in _racks + _spears:
		n.queue_free()
	for l in _lights:
		l.queue_free()
	_racks.clear()
	_spears.clear()
	_lights.clear()
	_fly = -1
	var r := world.rules
	for i in r.racks.size():
		var at := r.racks[i]
		var way := (r.hub - at).normalized()
		var n := RACK.instantiate() as Node3D
		dress(n)
		add_child(n)
		n.scale = Vector3.ONE * K
		n.position = Vector3(at.x, view.position.y, at.y)
		n.rotation.y = PI * 0.5 - way.angle()   # 이름패가 싸움 자리를 본다
		_racks.append(n)
		var s := SPEAR.instantiate() as Node3D
		dress(s)
		add_child(s)
		_spears.append(s)
		_stand(i)
		var l := _light(GOLD, 7.5)
		l.position = n.position + Vector3(way.x, 0.0, way.y) * 1.3 + Vector3.UP * 2.6
		_lights.append(l)


## 창을 걸이 한가운데에 세운다.
func _stand(i: int) -> void:
	var s := _spears[i]
	s.position = _racks[i].position + Vector3.UP * (FOOT + LONG * K)
	s.basis = (Basis(Vector3.UP, _racks[i].rotation.y) * Basis(Vector3.BACK, PI * 0.5)).scaled(Vector3.ONE * K)
	s.visible = world.rules.rack_full[i]


func on_event(e: Dictionary) -> void:
	match e["kind"]:
		&"rack_set", &"arena_reset":
			_place()
		&"rack_take":
			_fly = int(e["i"])
			_fly_t = 0.0
			_fly_time = float(e["t"])
			_spears[_fly].visible = true
			if _vfx != null:
				_vfx.sparks(_racks[_fly].position + Vector3.UP * 2.6, Vector3.UP, GOLD, 18, 4.0)
		&"rack_full":
			var i := int(e["i"])
			_fly = -1 if _fly == i else _fly
			_stand(i)
			if _vfx != null:
				_vfx.sparks(_racks[i].position + Vector3.UP * 2.4, Vector3.UP, GOLD, 22, 3.0)


func _process(delta: float) -> void:
	if not is_instance_valid(view):   # 지도를 떠났거나 몸이 치워졌다
		queue_free()
		return
	var e := view.enemy
	if e == null:
		return
	var now := Time.get_ticks_msec() * 0.001
	var asleep := e.state == Enemy.State.IDLE
	var dead := e.state == Enemy.State.DEAD
	_body.position = view.global_position + Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y) * 2.4 + Vector3(1.0, 6.4, 1.0)
	# 이름돌: 단계마다 하나씩 켜지고, 이름을 부르는 동안 크게 빛난다
	_lit = move_toward(_lit, 0.0 if asleep else 3.0 if dead else float(e.phase), delta * 1.1)
	var calling := e.state == Enemy.State.MOVE and str(e.move.get("id", "")) == "gw_names"
	_flare = move_toward(_flare, 1.0 if calling else 0.0, delta * 2.0)
	var stone := CharacterModel.ember_mat("warden_name")
	stone.set_shader_parameter(&"lit", _lit)
	stone.set_shader_parameter(&"flare", _flare)
	var r := world.rules
	for i in _lights.size():
		var want := 2.6 if r.rack_full[i] else 0.0
		if r.held == i:   # 그가 곧 돌아올 빈 자리
			want = 1.7 + 1.5 * sin(now * 5.0)
		_lights[i].light_energy = lerpf(_lights[i].light_energy, want, minf(delta * 5.0, 1.0))
	if _fly >= 0:
		_tick_fly(delta)


## 뽑힌 창: 곧게 솟았다가 촉을 앞세워 그의 손으로 날아든다.
func _tick_fly(delta: float) -> void:
	_fly_t += delta
	var s := _spears[_fly]
	var u := clampf(_fly_t / maxf(_fly_time, 0.05), 0.0, 1.0)
	if u >= 1.0:
		s.visible = false
		_fly = -1
		return
	var sk := view.model.skeleton
	var hand: Vector3 = sk.global_transform * sk.get_bone_global_pose(_hand).origin
	var from := _racks[_fly].position + Vector3.UP * (FOOT + LONG * K + 1.4 * minf(u / 0.3, 1.0))
	var go := smoothstep(0.25, 1.0, u)
	var way := (hand - from).normalized()
	var x := Vector3.UP.lerp(way, smoothstep(0.2, 0.5, u)).normalized()   # 긴 축
	var side := x.cross(Vector3.UP if absf(x.y) < 0.95 else Vector3.RIGHT).normalized()
	s.position = from.lerp(hand, go * go)
	s.basis = Basis(x, side.cross(x), side).orthonormalized().scaled(Vector3.ONE * K)
