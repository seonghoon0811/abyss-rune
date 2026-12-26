class_name LampEaterView
extends Node3D
## 등불을 삼키는 자 싸움의 물건들(g1.3.672): 광장의 큰 등 셋 · 삼킨 등이 비치는 목주머니 · 게워 던진 등.
##  등을 켜면 그쪽이 밝아지고, 삼켜지면 어두워지면서 그 빛이 목을 타고 내려간다 → 다음에 무엇을 노리는지와 지금이 때릴 때인지를 빛에서 읽는다.
##  마지막 단계의 「불 꺼진 사냥」 동안에는 제 목의 불까지 삼켜 온몸이 어둡다.
## 규칙은 정하지 않는다(BossRules, balance boss.rules.lamp_eater).

const LAMP := preload("res://assets/env/le_lamp.glb")
const CAGE := preload("res://assets/env/le_cage.glb")
const GLOW := "foe_glow_wick"
const DEEP := Color(0.74, 0.20, 0.06)
const LIT_Y := 2.52                         ## 등롱의 높이(m)
const ARM := 0.68                           ## 등롱이 기둥에서 앞으로 나온 길이
const REST := 0.40                          ## 아무것도 안 삼킨 목의 밝기
const DARK := "lg_black"
const CAGE_K := 1.5

var view: EnemyView
var world: World
var _vfx: VfxKit
var _lamps: Array[Node3D] = []
var _mat: Array[ShaderMaterial] = []
var _light_of: Array[OmniLight3D] = []
var _on: Array[bool] = []
var _k: Array[float] = []
var _warm := -1
var _warm_t := 0.0
var _warm_time := 0.8
var _n := 0
var _gut := REST
var _flash := 0.0
var _pouch: OmniLight3D
var _body: OmniLight3D
var _bone := -1
var _cages: Array[Dictionary] = []          ## {node, mat, light, t 떨어질 때까지, end 터질 때까지}


func setup(v: EnemyView, w: World, vfx: VfxKit) -> void:
	view = v
	world = w
	_vfx = vfx
	_bone = v.model.skeleton.find_bone("gut")
	_pouch = _light(CharacterModel.WICK, 7.5)
	_body = _light(Color(1.0, 0.86, 0.68), 13.0)
	_body.light_energy = 2.8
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
	for c in _cages:
		(c["node"] as Node3D).queue_free()
		(c["light"] as Node3D).queue_free()
	_lamps.clear()
	_mat.clear()
	_light_of.clear()
	_on.clear()
	_k.clear()
	_cages.clear()
	_warm = -1
	_n = world.rules.fed
	var r := world.rules
	for i in r.altar.size():
		var n := LAMP.instantiate() as Node3D
		var m := CharacterModel.pent_light(CharacterModel.WICK, DEEP)
		_dress(n, m)
		add_child(n)
		var to_hub := (r.hub - r.altar[i]).normalized()
		n.position = Vector3(r.altar[i].x, view.position.y, r.altar[i].y)
		n.rotation.y = -to_hub.angle() - PI * 0.5   # 모델의 앞(-Y → +Z)이 싸움 자리를 본다
		_lamps.append(n)
		_mat.append(m)
		var l := _light(CharacterModel.WICK, 13.0)
		l.position = n.position + Vector3(to_hub.x * (ARM + 0.6), LIT_Y - 0.4, to_hub.y * (ARM + 0.6))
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
			if _on[i] and _vfx != null:
				_vfx.sparks(_light_of[i].position, Vector3.UP, CharacterModel.WICK, 18, 3.6)
		&"altar_warm":
			_warm = int(e["i"])
			_warm_t = 0.0
			_warm_time = float(e["time"])
		&"bait_fed":
			_n = int(e["n"])
			_flash = 1.0
		&"bait_choke":
			_n = 0
			if _vfx != null:
				_vfx.sparks(_pouch.position, Vector3.UP, CharacterModel.WICK, 40, 7.0)
		&"cages_set":
			var spots: Array = e["spots"]
			for i in spots.size():
				var n := CAGE.instantiate() as Node3D
				var m := cage_light()
				_dress(n, m)
				n.visible = false
				n.scale = Vector3.ONE * CAGE_K
				n.rotation = Vector3(0.5, i * 2.3, 0.35)
				var p: Vector2 = spots[i]
				n.position = Vector3(p.x, _floor() + 0.55, p.y)
				add_child(n)
				var l := _light(CharacterModel.WICK, 7.0)
				l.position = n.position + Vector3.UP * 0.9
				l.light_energy = 0.0
				_cages.append({"node": n, "mat": m, "light": l, "t": float(e["t0"]) + float(e["each"]) * i, "end": float(e["t1"]) + float(e["gap"]) * i})


func _floor() -> float:
	return _lamps[0].position.y if not _lamps.is_empty() else view.position.y


func _process(delta: float) -> void:
	if not is_instance_valid(view):   # 지도를 떠났거나 몸이 치워졌다
		queue_free()
		return
	if view.enemy == null:
		return
	var e := view.enemy
	var fwd := Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y)
	_body.position = view.global_position + fwd * 2.4 + Vector3(1.0, 6.4, 1.0)
	_tick_lamps(delta)
	_tick_gut(e, fwd, delta)
	_tick_cages(delta)


func _tick_lamps(delta: float) -> void:
	_warm_t += delta
	var now := Time.get_ticks_msec() * 0.001
	for i in _lamps.size():
		var want := 1.0 if _on[i] else 0.0
		if i == _warm and not _on[i]:   # 심지에 불이 붙어 간다
			want = 0.45 * clampf(_warm_t / _warm_time, 0.0, 1.0)
		elif not _on[i] and world.rules.altar_wait[i] <= 0.0:   # 켤 수 있는 등은 심지에 잔불이 깜빡인다
			want = 0.10 + 0.05 * sin(now * 3.0 + i)
		_k[i] = lerpf(_k[i], want, 1.0 - exp(-delta * (7.0 if want > _k[i] else 9.0)))
		var live := _k[i] * (1.0 + 0.06 * sin(now * 8.0 + i * 2.0) + 0.04 * sin(now * 19.0 + i))
		_mat[i].set_shader_parameter(&"power", live * 1.4)
		_light_of[i].light_energy = live * 4.2


## 목의 밝기 = 삼킨 등 수. 삼킨 뒤 비치는 동안(glow_t)은 훤하고, 불 꺼진 사냥 동안은 캄캄하다. 쓰러지면 하나씩 게워 내며 꺼진다.
func _tick_gut(e: Enemy, fwd: Vector3, delta: float) -> void:
	_flash = maxf(_flash - delta * 0.9, 0.0)
	var want := REST + 0.16 * _n + (0.65 if world.rules.glow_t > 0.0 else 0.0) + _flash * 0.6
	if e.state == Enemy.State.MOVE and str(e.move.get("id", "")) == DARK and e.state_t > 0.5 * e.tempo and e.state_t < 4.2 * e.tempo:
		want = 0.02
	if e.state == Enemy.State.DEAD:
		want = maxf(1.5 - 0.55 * floorf(e.dead_t / 0.75), 0.0)
	_gut = lerpf(_gut, want, 1.0 - exp(-delta * 7.0))
	CharacterModel.gut_mat("lamp_gut").set_shader_parameter(&"power", _gut)
	var sk := view.model.skeleton
	_pouch.position = sk.global_transform * sk.get_bone_global_pose(_bone).origin + fwd * 0.9
	_pouch.light_energy = _gut * 2.6


func _tick_cages(delta: float) -> void:
	for i in range(_cages.size() - 1, -1, -1):
		var c := _cages[i]
		c["t"] = float(c["t"]) - delta
		c["end"] = float(c["end"]) - delta
		var n := c["node"] as Node3D
		n.visible = float(c["t"]) <= 0.0
		var near := clampf(1.0 - float(c["end"]) / 1.2, 0.0, 1.0)   # 터지기 앞서 달아오르며 떤다
		(c["mat"] as ShaderMaterial).set_shader_parameter(&"power", 0.7 + 1.6 * near * near)
		(c["light"] as OmniLight3D).light_energy = (1.0 + 4.0 * near) if n.visible else 0.0
		n.rotation.z = 0.35 + 0.05 * near * sin(float(c["end"]) * 70.0)
		if float(c["end"]) <= 0.0:
			n.queue_free()
			(c["light"] as Node3D).queue_free()
			_cages.remove_at(i)


func _exit_tree() -> void:
	CharacterModel.gut_mat("lamp_gut").set_shader_parameter(&"power", REST)


## 게워 낸 등의 그을린 유리: 속에 둥근 불 하나.
static func cage_light() -> ShaderMaterial:
	var m := CharacterModel.pent_light(CharacterModel.WICK, DEEP)
	m.set_shader_parameter(&"barrel", 1.0)
	return m
