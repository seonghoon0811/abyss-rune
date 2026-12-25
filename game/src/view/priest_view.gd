class_name PriestView
extends Node3D
## 교단 사제장 싸움의 물건들(g1.3.671): 성소의 등 넷 · 그의 발밑에서 등의 반대쪽으로 눕는 그림자 · 바닥에 박는 관 셋 · 마지막에 삼킨 가슴의 등.
##  등이 꺼지면 그쪽이 어두워지고 그림자가 돌아눕는다 → 어디가 안전한지를 등과 바닥 둘 다에서 읽는다.
## 규칙은 정하지 않는다(BossRules, balance boss.rules.shrine_priest).

const LAMP := preload("res://assets/env/sp_lamp.glb")
const PIPE := preload("res://assets/env/sp_pipe.glb")
const GLOW := "foe_glow_shrine"             ## 등피 속의 빛
const CORE := "foe_glow_priest"             ## 가슴의 유리 통
const FLAME_Y := 1.85                       ## 등피의 높이(m)
const SHADE_R := 24.0
const WARM := Color(1.0, 0.90, 0.72)
const DEEP := Color(0.72, 0.46, 0.20)
const INDIGO := Color(0.42, 0.38, 0.80)
const DROP := 0.22                          ## 관이 떨어져 박히는 초

var view: EnemyView
var world: World
var _vfx: VfxKit
var _lamps: Array[Node3D] = []
var _mat: Array[ShaderMaterial] = []
var _light_of: Array[OmniLight3D] = []
var _on: Array[bool] = []
var _k: Array[float] = []
var _warm := -1                             ## 사람이 켜는 중인 등
var _warm_t := 0.0
var _warm_time := 0.6
var _shade: MeshInstance3D
var _dark: ShaderMaterial
var _half := 1.0
var _show := 0.0                            ## 그림자가 드러난 정도(깨어나면 1, 쓰러지면 0)
var _core := CharacterModel.pent_light(WARM, DEEP)
var _core_k := 0.0
var _chest: OmniLight3D
var _body: OmniLight3D
var _bone := -1
var _stakes: Array[Dictionary] = []         ## {node, t 박히는 때까지, end 뽑히는 때까지}


func setup(v: EnemyView, w: World, vfx: VfxKit) -> void:
	view = v
	world = w
	_vfx = vfx
	_bone = v.model.skeleton.find_bone("spine_03")
	for c: Node in v.model.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null:
			continue
		for k in mi.mesh.get_surface_count():
			var m := mi.get_active_material(k)
			if m != null and m.resource_name == CORE:
				mi.set_surface_override_material(k, _core)
	_core.set_shader_parameter(&"power", 0.0)
	_dark = ShaderMaterial.new()
	_dark.shader = preload("res://src/view/shaders/shade_wedge.gdshader")
	_dark.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
	_dark.render_priority = -1               # 공격 예고보다 아래
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * SHADE_R * 2.0
	_shade = MeshInstance3D.new()
	_shade.mesh = q
	_shade.material_override = _dark
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shade)
	_chest = _light(WARM, 11.0)
	_body = _light(Color(0.92, 0.94, 1.0), 12.0)
	_body.light_energy = 4.6
	_body.light_cull_mask = CharacterModel.ACTOR_LAYER
	_place()


func _light(c: Color, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = reach
	l.shadow_enabled = false
	l.light_volumetric_fog_energy = 0.0
	add_child(l)
	return l


func _dress(n: Node3D, glow: ShaderMaterial) -> void:
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for k in mi.mesh.get_surface_count():
			var lit := mi.mesh.surface_get_material(k).resource_name == GLOW
			mi.set_surface_override_material(k, glow if lit else CharacterModel.fixture_mat())
			if lit:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _place() -> void:
	for n in _lamps:
		n.queue_free()
	for l in _light_of:
		l.queue_free()
	for s in _stakes:
		(s["node"] as Node3D).queue_free()
	_lamps.clear()
	_mat.clear()
	_light_of.clear()
	_on.clear()
	_k.clear()
	_stakes.clear()
	_warm = -1
	var r := world.rules
	for i in r.altar.size():
		var n := LAMP.instantiate() as Node3D
		var m := CharacterModel.pent_light(WARM, DEEP)
		_dress(n, m)
		n.scale = Vector3.ONE * 1.25
		add_child(n)
		var to_hub := (r.hub - r.altar[i]).normalized()
		n.position = Vector3(r.altar[i].x, view.position.y, r.altar[i].y)
		n.rotation.y = -to_hub.angle() + PI * 0.5
		_lamps.append(n)
		_mat.append(m)
		var l := _light(WARM, 13.0)
		l.position = n.position + Vector3(to_hub.x * 0.9, FLAME_Y * 1.25 + 0.7, to_hub.y * 0.9)
		_light_of.append(l)
		_on.append(r.altar_on[i])
		_k.append(1.0 if r.altar_on[i] else 0.0)


func on_event(e: Dictionary) -> void:
	match e["kind"]:
		&"altar_set", &"arena_reset":
			_place()
		&"altar_lamp":
			var i := int(e["i"])
			if i >= _on.size():
				return
			_on[i] = bool(e["on"])
			if _on[i] and str(e["why"]) == "relight" and _vfx != null:
				_vfx.sparks(_flame_at(i), Vector3.UP, WARM, 16, 3.4)
		&"altar_warm":
			_warm = int(e["i"])
			_warm_t = 0.0
			_warm_time = float(e["time"])
		&"stakes_set":
			var spots: Array = e["spots"]
			for i in spots.size():
				var n := PIPE.instantiate() as Node3D
				_dress(n, _core)
				n.visible = false
				n.scale = Vector3.ONE * 1.35
				n.rotation = Vector3(0.10 * (i - 1), i * 2.1, 0.08)
				var p: Vector2 = spots[i]
				n.position = Vector3(p.x, view.position.y, p.y)
				add_child(n)
				_stakes.append({"node": n, "t": float(e["t0"]) + float(e["each"]) * i, "end": float(e["t1"]) + 0.55})


func _flame_at(i: int) -> Vector3:
	return _lamps[i].position + Vector3.UP * FLAME_Y * 1.25


func _process(delta: float) -> void:
	if not is_instance_valid(view):   # 지도를 떠났거나 몸이 치워졌다
		queue_free()
		return
	if view.enemy == null:
		return
	var e := view.enemy
	var fwd := Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y)
	_body.position = view.global_position + fwd * 2.0 + Vector3(1.0, 4.4, 1.0)
	_tick_lamps(delta)
	_tick_shade(e, delta)
	_tick_core(e, fwd, delta)
	_tick_stakes(delta)


func _tick_lamps(delta: float) -> void:
	_warm_t += delta
	var now := Time.get_ticks_msec() * 0.001
	for i in _lamps.size():
		var want := 1.0 if _on[i] else 0.0
		if i == _warm and not _on[i]:   # 심지에 불이 붙어 간다
			want = 0.45 * clampf(_warm_t / _warm_time, 0.0, 1.0)
		_k[i] = lerpf(_k[i], want, 1.0 - exp(-delta * (9.0 if want > _k[i] else 5.0)))
		var live := _k[i] * (1.0 + 0.05 * sin(now * 7.0 + i * 2.0) + 0.03 * sin(now * 17.0 + i))
		_mat[i].set_shader_parameter(&"power", live * 1.35)
		_light_of[i].light_energy = live * 3.2


func _tick_shade(e: Enemy, delta: float) -> void:
	var r := world.rules
	var up := r.boss != null and e.state != Enemy.State.DEAD and r.cfg.has("shade")
	_show = move_toward(_show, 1.0 if up else 0.0, delta * 1.6)
	_shade.visible = _show > 0.01
	if not _shade.visible:
		return
	var want := PI if up and r.all_dark() else (deg_to_rad(float(r.cfg["shade"]["half"])) if up else _half)
	_half = lerpf(_half, want, 1.0 - exp(-delta * 5.0))
	_dark.set_shader_parameter(&"half_a", _half)
	_dark.set_shader_parameter(&"dark", 0.80 * _show)
	_shade.position = Vector3(view.position.x, _floor() + 0.045, view.position.z)
	_shade.rotation.y = -r.shade_a


## 땅속으로 꺼진 동안에도 그림자는 바닥에 남는다(그림자 걸음).
func _floor() -> float:
	return _lamps[0].position.y if not _lamps.is_empty() else view.position.y


func _tick_core(e: Enemy, fwd: Vector3, delta: float) -> void:
	var want := 0.0
	if world.rules.swallowed:
		want = 1.0
	if e.state == Enemy.State.DEAD:   # 두 손으로 감싼 채 잦아든다
		want = 0.55 * (1.0 - smoothstep(3.0, 6.0, e.dead_t)) if world.rules.swallowed else 0.0
	_core_k = lerpf(_core_k, want, 1.0 - exp(-delta * 4.0))
	_core.set_shader_parameter(&"power", _core_k * 1.7)
	var sk := view.model.skeleton
	_chest.position = sk.global_transform * sk.get_bone_global_pose(_bone).origin + fwd * 0.8
	_chest.light_energy = _core_k * 3.6


func _tick_stakes(delta: float) -> void:
	for i in range(_stakes.size() - 1, -1, -1):
		var s := _stakes[i]
		var n := s["node"] as Node3D
		var was := float(s["t"])
		s["t"] = was - delta
		s["end"] = float(s["end"]) - delta
		var left := float(s["t"])
		n.visible = left < DROP
		n.position.y = _floor() + maxf(left, 0.0) / DROP * 9.0 - maxf(0.4 - float(s["end"]), 0.0) * 6.0
		if was > 0.0 and left <= 0.0 and _vfx != null:
			_vfx.sparks(n.position + Vector3.UP * 0.1, Vector3.UP, INDIGO, 12, 4.0)
		if float(s["end"]) <= 0.0:
			n.queue_free()
			_stakes.remove_at(i)
