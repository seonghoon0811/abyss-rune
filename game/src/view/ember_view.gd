class_name EmberView
extends Node3D
## 잿불을 삼킨 것 싸움의 물건들(g1.3.705): 불 꺼진 빈 집 셋 · 몸에서 떨어진 불 켜진 창 한 장 · 그의 몸에 켜진 창과 속 불.
##  몸의 창은 남은 생명만큼만 켜져 있다. 맞아서 꺼질 때마다 한 장이 떨어지고, 빈 집에 돌려놓으면 그 집의 창이 차례로 켜지며 문 앞이 밝아진다.
##  밝아진 문 앞은 그의 불이 닿지 않는 자리다. 불빛이 하나둘 제 집으로 가므로, 그가 쓰러질 무렵 싸움 자리는 다시 저녁 골목처럼 보인다.
## 규칙은 정하지 않는다(BossRules, balance boss.rules.ember_eater).

const HOME := preload("res://assets/env/ee_home.glb")
const PANE := preload("res://assets/env/ee_pane.glb")
const HOME_K := 4.1                         ## 집은 뼈대 m로 지었다
const PANE_K := 2.9
const LAMP := Color(1.0, 0.66, 0.30)
const COAL := Color(1.0, 0.44, 0.14)
const HANG := 1.05                          ## 떨어진 창이 떠 있는 높이(m)

var view: EnemyView
var world: World
var _vfx: VfxKit
var _homes: Array[Node3D] = []
var _mat: Array[ShaderMaterial] = []
var _light_of: Array[OmniLight3D] = []
var _k: Array[float] = []
var _pane: Node3D
var _pane_mat: ShaderMaterial
var _pane_light: OmniLight3D
var _pane_t := 0.0                          ## 떨어진 뒤 흐른 초
var _pane_time := 10.0                      ## 도로 삼켜질 때까지
var _from := Vector3.ZERO
var _away := -1.0                           ## 0 이상 = 사라지는 중(1에서 끝)
var _to := Vector3.ZERO
var _lit := 1.0
var _flare := 0.0
var _mouth: OmniLight3D
var _body: OmniLight3D
var _bone := -1


func setup(v: EnemyView, w: World, vfx: VfxKit) -> void:
	view = v
	world = w
	_vfx = vfx
	_bone = v.model.skeleton.find_bone("hearth")
	_mouth = _light(COAL, 9.0)
	_body = _light(Color(1.0, 0.86, 0.68), 13.0)
	_body.light_energy = 2.6
	_body.light_cull_mask = CharacterModel.ACTOR_LAYER
	_pane = PANE.instantiate() as Node3D
	_pane.scale = Vector3.ONE * PANE_K
	_pane_mat = _dress(_pane)
	_pane.visible = false
	add_child(_pane)
	_pane_light = _light(LAMP, 6.5)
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


## 유리만 제 재질을 갖는다(집마다 따로 켜고 끈다). 돌려줌 = 그 유리.
func _dress(n: Node3D) -> ShaderMaterial:
	var glass := CharacterModel.ember_mat("ember_pane").duplicate() as ShaderMaterial
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for k in mi.mesh.get_surface_count():
			var pane := mi.mesh.surface_get_material(k).resource_name == "ember_pane"
			mi.set_surface_override_material(k, glass if pane else CharacterModel.fixture_mat())
			if pane:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return glass


func _place() -> void:
	for n in _homes:
		n.queue_free()
	for l in _light_of:
		l.queue_free()
	_homes.clear()
	_mat.clear()
	_light_of.clear()
	_k.clear()
	_pane.visible = false
	_away = -1.0
	var r := world.rules
	for i in r.homes.size():
		var n := HOME.instantiate() as Node3D
		var glass := _dress(n)
		add_child(n)
		var way := (r.hub - r.homes[i]).normalized()
		n.scale = Vector3.ONE * HOME_K * ([1.0, 0.93, 1.06] as Array)[i]
		n.position = Vector3(r.homes[i].x, view.position.y, r.homes[i].y)
		n.rotation.y = -way.angle() - PI * 0.5 + ([0.10, -0.14, 0.06] as Array)[i]   # 모델의 앞(-Y → +Z)이 싸움 자리를 본다
		_homes.append(n)
		_mat.append(glass)
		var door := r.home_door(i)
		var l := _light(LAMP, 9.5)
		l.position = Vector3(door.x, view.position.y + 2.3, door.y)
		_light_of.append(l)
		_k.append(1.0 if r.home_lit[i] else 0.0)


func on_event(e: Dictionary) -> void:
	match e["kind"]:
		&"homes_set", &"arena_reset":
			_place()
		&"spark_fall":
			var a: Vector2 = e["from"]
			_from = Vector3(a.x, view.position.y + 3.6, a.y)
			_pane.visible = true
			_pane_t = 0.0
			_pane_time = float(e["time"])
			_away = -1.0
			if _vfx != null:
				_vfx.sparks(_from, Vector3.UP, LAMP, 16, 4.0)
		&"spark_take":
			_pane_t = 1.0
			_pane_time = float(e["time"]) + 1.0
			if _vfx != null:
				_vfx.sparks(_pane.position, Vector3.UP, LAMP, 14, 3.0)
		&"spark_gone":
			_away = 0.0
			_from = _pane.position
			var b: Vector2 = e["to"]
			_to = Vector3(b.x, view.position.y + 2.2, b.y)
		&"home_lit":
			_away = 0.0
			_from = _pane.position
			var i := int(e["i"])
			_to = _homes[i].position + Vector3.UP * 3.0
			if _vfx != null:
				_vfx.sparks(_light_of[i].position, Vector3.UP, LAMP, 30, 5.0)


func _process(delta: float) -> void:
	if not is_instance_valid(view):   # 지도를 떠났거나 몸이 치워졌다
		queue_free()
		return
	if view.enemy == null:
		return
	_tick_body(view.enemy, delta)
	_tick_homes(delta)
	_tick_pane(delta)


## 몸의 창 = 남은 생명. 잠든 동안에는 거의 꺼져 있다가 일어나며 차례로 켜지고, 쓰러지면 마지막 하나까지 꺼진다.
func _tick_body(e: Enemy, delta: float) -> void:
	var want := e.hp / maxf(e.hp_max, 1.0)
	var asleep := e.state == Enemy.State.IDLE
	if asleep:
		want = 0.10
	elif e.state == Enemy.State.DEAD:
		want = 0.034 if e.dead_t < 2.6 else 0.0   # 마지막 하나
	_lit = move_toward(_lit, want, delta * (0.42 if want > _lit else 0.9))
	var id := str(e.move.get("id", "")) if e.state == Enemy.State.MOVE else ""
	_flare = lerpf(_flare, 0.55 if id in ["ee_windows", "ee_supper", "ee_gather"] else 0.0, 1.0 - exp(-delta * 4.0))
	var glass := CharacterModel.ember_mat("ember_pane")
	glass.set_shader_parameter(&"lit", _lit)
	glass.set_shader_parameter(&"flare", _flare)
	var heat := 0.25 if asleep else (0.0 if e.state == Enemy.State.DEAD else 0.75 + 0.45 * (1.0 - want) + _flare * 0.6)
	CharacterModel.ember_mat("ember_crust").set_shader_parameter(&"heat", heat)
	var live := 1.0 + 0.10 * sin(Time.get_ticks_msec() * 0.009) + 0.06 * sin(Time.get_ticks_msec() * 0.023)
	CharacterModel.ember_mat("ember_hearth").set_shader_parameter(&"power", (0.30 + 0.75 * heat) * live)
	var fwd := Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y)
	var sk := view.model.skeleton
	_mouth.position = sk.global_transform * sk.get_bone_global_pose(_bone).origin + fwd * 1.6
	_mouth.light_energy = (0.8 + 2.4 * heat) * live
	_body.position = view.global_position + fwd * 2.4 + Vector3(1.0, 6.6, 1.0)


func _tick_homes(delta: float) -> void:
	var r := world.rules
	var now := Time.get_ticks_msec() * 0.001
	for i in _homes.size():
		_k[i] = move_toward(_k[i], 1.0 if r.home_lit[i] else 0.0, delta * 0.8)
		_mat[i].set_shader_parameter(&"lit", _k[i] * 0.45)   # 창 열두 장의 차례는 0~0.4
		var hint := 0.0
		if r.spark_held and not r.home_lit[i]:   # 들고 있는 동안 돌려놓을 수 있는 문 앞이 옅게 숨쉰다
			hint = 0.55 + 0.25 * sin(now * 4.0 + i)
		_light_of[i].light_energy = lerpf(_light_of[i].light_energy, _k[i] * 4.4 * (1.0 + 0.05 * sin(now * 9.0 + i)) + hint, 1.0 - exp(-delta * 6.0))


func _tick_pane(delta: float) -> void:
	if not _pane.visible:
		_pane_light.light_energy = 0.0
		return
	var now := Time.get_ticks_msec() * 0.001
	var r := world.rules
	if _away >= 0.0:
		_away += delta * 2.6
		_pane.position = _from.lerp(_to, _away) + Vector3.UP * sin(PI * minf(_away, 1.0)) * 1.2
		_pane.scale = Vector3.ONE * PANE_K * clampf(1.3 - _away, 0.1, 1.0)
		_pane_light.light_energy = 2.4 * (1.0 - _away)
		_pane_light.position = _pane.position
		if _away >= 1.0:
			_pane.visible = false
		return
	_pane_t += delta
	var at := Vector3(r.spark.x, view.position.y + HANG + 0.10 * sin(now * 2.2), r.spark.y)
	if r.spark_held:   # 어깨 뒤에 떠서 따라온다
		var back := Vector2.from_angle(world.player.facing + 2.4) * 0.75
		at += Vector3(back.x, 0.75, back.y)
		_pane.position = _pane.position.lerp(at, 1.0 - exp(-delta * 10.0))
	else:
		var u := clampf(_pane_t / 0.55, 0.0, 1.0)
		_pane.position = _from.lerp(at, u) + Vector3.UP * sin(PI * u) * 1.6
	_pane.scale = Vector3.ONE * PANE_K
	_pane.rotation = Vector3(0.10 * sin(now * 1.7), now * 0.9, 0.12 * sin(now * 1.3))
	var left := _pane_time - _pane_t
	var dim := 1.0 if left > 3.0 else 0.55 + 0.45 * sin(now * 14.0)   # 곧 도로 끌려간다
	_pane_mat.set_shader_parameter(&"lit", 1.0)
	_pane_mat.set_shader_parameter(&"flare", 0.35 * dim)
	_pane_light.position = _pane.position + Vector3.UP * 0.2
	_pane_light.light_energy = 3.0 * dim


func _exit_tree() -> void:
	CharacterModel.ember_mat("ember_pane").set_shader_parameter(&"lit", 1.0)
	CharacterModel.ember_mat("ember_pane").set_shader_parameter(&"flare", 0.0)
	CharacterModel.ember_mat("ember_crust").set_shader_parameter(&"heat", 0.75)
