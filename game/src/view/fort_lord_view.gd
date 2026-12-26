class_name FortLordView
extends Node3D
## 얼굴 없는 영주 싸움의 물건들(g1.3.669): 안마당에 둘러 놓인 덮개 씌운 짐 아홉 · 던졌다 사슬로 되채는 창 · 몸에 달린 짐표 아홉 · 몸을 비추는 등.
##  하나를 셀 때마다 짐표 하나와 짐 하나의 봉인에 불이 든다 → 여덟이 켜지면 다음은 「아홉」이라는 것을 몸과 바닥 둘 다에서 읽는다.
##  밀려난 짐은 불이 꺼지고, 둘째 단계에 덮개가 벗겨지면 속의 빛이 샌다. 투구 틈도 그때부터 빛난다.
## 규칙은 정하지 않는다(BossRules, balance boss.rules.fort_lord).

const LOAD := preload("res://assets/env/fl_load.glb")
const SPEAR := preload("res://assets/env/fl_spear.glb")
const THROW := "lord_halt"
const FLY := [1.30, 1.55, 2.32, 2.62]      ## 손을 떠남 · 박힘 · 사슬이 당겨짐 · 손에 돌아옴
const FAR := 13.6                          ## 창이 박히는 거리(m)
const PIKES := "lord_pikes"
const RISE_AT := 1.22                      ## 창 세워 막기: 다섯 줄에서 날이 솟는 때(판정 1.25초)
const PER_LINE := 6                        ## 한 줄에 솟는 창끝 수(판정 길이 13 m)
const PIKE_K := 1.7                        ## 솟는 창의 크기(손에 든 창에 견준 배율)
const EYE := "foe_glow_lord_eye"

var view: EnemyView
var world: World
var _loads: Array[Node3D] = []
var _cover: Array[Node3D] = []
var _seal: Array[ShaderMaterial] = []
var _core: Array[ShaderMaterial] = []
var _seal_k: Array[float] = []
var _core_k: Array[float] = []
var _open: Array[bool] = []
var _off: Array[bool] = []
var _tags: Array[ShaderMaterial] = []
var _tag_k: Array[float] = []
var _eye_k := 0.0
var _n := 0                                ## 지금까지 센 수
var _flare := 0.0                          ## 「아홉」이 떨어진 뒤의 번쩍임
var _held: Node3D                          ## 손에 쥔 창(몸의 일부)
var _spear: Node3D
var _chain: MeshInstance3D
var _hand := -1
var _from := Vector3.ZERO
var _dir := Vector3.RIGHT
var _thrown := -1
var _lamp: OmniLight3D
var _glow: Array[OmniLight3D] = []
var _pikes: Array[MultiMeshInstance3D] = []
var _stand: Array[Transform3D] = []        ## 솟은 창끝마다 바닥 자리와 기운 각
var _pike_t := -1.0
var _piked := -1


func setup(v: EnemyView, w: World) -> void:
	view = v
	world = w
	_held = v.model.find_child("Lord_Spear", true, false) as Node3D
	_hand = v.model.skeleton.find_bone("hand_r")
	for k in BossRules.LOADS:
		_tags.append(CharacterModel.groove_mat("foe_glow_lord_%d" % k))
		_tag_k.append(0.0)
	_spear = SPEAR.instantiate() as Node3D
	_dress(_spear)
	_spear.visible = false
	add_child(_spear)
	var rod := CylinderMesh.new()
	rod.top_radius = 0.022
	rod.bottom_radius = 0.022
	rod.height = 1.0
	rod.radial_segments = 6
	rod.rings = 1
	_chain = MeshInstance3D.new()
	_chain.mesh = rod
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.42, 0.40, 0.38)
	iron.metallic = 0.7
	iron.roughness = 0.5
	_chain.material_override = iron
	_chain.visible = false
	add_child(_chain)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(0.92, 0.97, 0.94)
	_lamp.light_energy = 5.0
	_lamp.light_cull_mask = CharacterModel.ACTOR_LAYER
	_lamp.light_volumetric_fog_energy = 0.0
	_lamp.omni_range = 11.0
	_lamp.shadow_enabled = false
	add_child(_lamp)
	var steel := StandardMaterial3D.new()   # 눕혀 둔 창의 재질은 발치의 진흙이 온통 묻어 새까맣다
	steel.albedo_color = Color(0.60, 0.58, 0.52)
	steel.metallic = 0.25
	steel.roughness = 0.42
	steel.emission_enabled = true
	steel.emission = CharacterModel.JADE
	steel.emission_energy_multiplier = 0.10
	for c: Node in _spear.find_children("*", "MeshInstance3D", true, false):   # 같은 창을 여럿 꽂는다
		var src := c as MeshInstance3D
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = src.mesh
		mm.instance_count = PER_LINE * 5
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = steel if src.name != "Spear_Light" else src.get_surface_override_material(0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_pikes.append(mi)
	_place_loads()


## 물건의 재질을 게임 것으로. own = 이 물건만의 홈 재질(불을 따로 켜고 끈다).
func _dress(n: Node3D, own := {}) -> void:
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for k in mi.mesh.get_surface_count():
			var nm := mi.mesh.surface_get_material(k).resource_name
			if not nm.begins_with("foe_glow_"):
				mi.set_surface_override_material(k, CharacterModel.hide_mat(nm))
				continue
			if not own.has(nm):
				own[nm] = CharacterModel.groove_mat(nm).duplicate()
			mi.set_surface_override_material(k, own[nm])


func _place_loads() -> void:
	for n in _loads:
		n.queue_free()
	for l in _glow:
		l.queue_free()
	_loads.clear()
	_cover.clear()
	_seal.clear()
	_core.clear()
	_seal_k.clear()
	_core_k.clear()
	_open.clear()
	_off.clear()
	_glow.clear()
	_n = 0
	var r := world.rules
	for i in r.loads.size():
		var n := LOAD.instantiate() as Node3D
		var own := {}
		_dress(n, own)
		add_child(n)
		n.position = Vector3(r.loads[i].x, view.position.y, r.loads[i].y)
		n.rotation.y = -(r.loads[i] - r.hub).angle() - PI * 0.5 + 0.13 * sin(float(i) * 5.1)
		_loads.append(n)
		_cover.append(n.find_child("Load_Cover", true, false) as Node3D)
		_seal.append(own["foe_glow_lord"])
		_core.append(own[EYE])
		_seal_k.append(0.0)
		_core_k.append(0.0)
		_open.append(false)
		_off.append(r.load_off[i])
		var l := OmniLight3D.new()
		l.light_color = CharacterModel.JADE.lerp(Color.WHITE, 0.72)
		l.omni_range = 5.0
		l.shadow_enabled = false
		l.light_volumetric_fog_energy = 0.0
		n.add_child(l)
		l.position = Vector3(0, 2.3, 1.5)   # 싸움 자리 쪽 위: 사람이 보는 면이 밝다
		_glow.append(l)
		if r.load_open[i]:
			_uncover(i, true)


func on_event(e: Dictionary) -> void:
	match e["kind"]:
		&"loads_set", &"arena_reset":
			_place_loads()
		&"load_count":
			_n = int(e["n"])
			if str(e["why"]) == "nine":   # 다 세었다: 한꺼번에 번쩍이고 모두 꺼진다
				_n = 0
				_flare = 1.0
		&"load_push":
			_push(int(e["i"]), e["from"], e["pos"], e["dir"])
		&"load_open":
			_uncover(int(e["i"]), false)


## 썰매가 밀려난다: 한 번 들썩이고 기울었다가 앉는다.
func _push(i: int, from: Vector2, to: Vector2, dir: Vector2) -> void:
	if i >= _loads.size():
		return
	_off[i] = true
	var n := _loads[i]
	n.position = Vector3(from.x, view.position.y, from.y)
	var tilt := Vector3(dir.y, 0.0, -dir.x) * -0.16
	var base := n.basis
	var tw := create_tween().set_parallel(true)
	tw.tween_property(n, "position", Vector3(to.x, view.position.y, to.y), 0.42).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(k: float) -> void: n.basis = Basis(tilt.normalized(), tilt.length() * sin(k * PI) * (1.0 - k * 0.4)) * base, 0.0, 1.0, 0.5)


## 덮개가 뒤로 미끄러져 바닥에 구겨진다.
func _uncover(i: int, now: bool) -> void:
	if i >= _loads.size() or _open[i]:
		return
	_open[i] = true
	var c := _cover[i]
	var goal := Transform3D(Basis.from_euler(Vector3(-0.35, 0.4, 0.0)) * Basis.from_scale(Vector3(1.25, 0.16, 1.0)), Vector3(0.1, 0.02, -1.15))
	if now:
		c.transform = goal
		return
	var from := c.transform
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		var t := from.interpolate_with(goal, k)
		t.origin.y += sin(k * PI) * 0.55
		c.transform = t, 0.0, 1.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _process(delta: float) -> void:
	if not is_instance_valid(view):   # 지도를 떠났거나 몸이 치워졌다
		queue_free()
		return
	if view.enemy == null:
		return
	var e := view.enemy
	var dead := e.state == Enemy.State.DEAD
	var fwd := Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y)
	_lamp.position = view.global_position + fwd * 2.6 + Vector3(0.9, 4.2, 0.9)
	_flare = maxf(_flare - delta * 1.6, 0.0)
	_tick_lights(e, delta, dead)
	_tick_spear(e)
	_tick_pikes(e, delta)


func _tick_lights(e: Enemy, delta: float, dead: bool) -> void:
	var k := 1.0 - exp(-delta * 12.0)
	var lit := _n if not dead else BossRules.LOADS if e.dead_t > 1.6 else 0
	for i in _tags.size():
		var want := (1.1 if i < lit else 0.0) + _flare * 1.6
		_tag_k[i] = lerpf(_tag_k[i], want, k)
		_tags[i].set_shader_parameter(&"power", _tag_k[i])
	var gazing := str(e.move.get("id", "")) == "lord_gaze" and e.state == Enemy.State.MOVE
	_eye_k = lerpf(_eye_k, 0.0 if dead else (2.6 if gazing else 1.0) if e.phase >= 2 else 0.0, k)
	CharacterModel.groove_mat(EYE).set_shader_parameter(&"power", _eye_k)
	var leaking := str(e.move.get("id", "")) == "lord_leak" and e.state == Enemy.State.MOVE
	for i in _loads.size():
		var want := 0.0 if _off[i] or dead else (1.2 if i < _n else 0.12) + _flare * 1.6
		_seal_k[i] = lerpf(_seal_k[i], want, k)
		_seal[i].set_shader_parameter(&"power", _seal_k[i])
		var burn := 0.0 if not _open[i] else 0.25 if dead else 1.5 if leaking else 0.7
		_core_k[i] = lerpf(_core_k[i], burn, k * 0.5)
		_core[i].set_shader_parameter(&"power", _core_k[i])
		_glow[i].light_energy = (0.35 if _off[i] else 0.75) + _seal_k[i] * 1.3 + _core_k[i] * 1.6


## 던진 창: 줄을 따라 날아가 박히고, 사슬이 팽팽해지면 같은 줄로 끌려온다.
func _tick_spear(e: Enemy) -> void:
	var t := e.state_t / e.tempo if e.state == Enemy.State.MOVE and str(e.move.get("id", "")) == THROW else -1.0
	var out := t >= FLY[0] and t < FLY[3]
	if is_instance_valid(_held):
		_held.visible = not out
	_spear.visible = out
	_chain.visible = out
	if not out:
		return
	var sk := view.model.skeleton
	var hand := sk.global_transform * sk.get_bone_global_pose(_hand).origin
	if _thrown != e.move_n:
		_thrown = e.move_n
		_from = hand
		_dir = Vector3(e.attack_dir.x, 0.0, e.attack_dir.y)
	var goal := Vector3(view.global_position.x, view.position.y + 0.55, view.global_position.z) + _dir * FAR
	var at := goal
	var nose := (goal - _from).normalized()
	if t < FLY[1]:
		at = _from.lerp(goal, (t - FLY[0]) / (FLY[1] - FLY[0]))
	elif t > FLY[2]:
		var k := (t - FLY[2]) / (FLY[3] - FLY[2])
		at = goal.lerp(hand, k * k)
	else:   # 박힌 채 떤다
		nose = nose.rotated(Vector3.UP, sin(t * 60.0) * 0.04 * exp(-(t - FLY[1]) * 6.0))
	nose = (nose + Vector3.DOWN * 0.10).normalized()
	_spear.global_transform = Transform3D(Basis.looking_at(-nose, Vector3.UP), at)   # 날은 +Z
	var tail := at - nose * 1.6
	var line := tail - hand
	var len := maxf(line.length(), 0.05)
	var up := line / len
	var side := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	_chain.global_transform = Transform3D(Basis(side, up * len, side.cross(up)), hand + line * 0.5)


## 창 세워 막기: 판정이 떨어지는 다섯 줄에서 창끝이 앞쪽부터 차례로 솟았다가 다시 가라앉는다.
func _tick_pikes(e: Enemy, delta: float) -> void:
	if e.state == Enemy.State.MOVE and str(e.move.get("id", "")) == PIKES and _piked != e.move_n and e.state_t / e.tempo >= RISE_AT:
		_piked = e.move_n
		_pike_t = 0.0
		_stand.clear()
		var dir := e.attack_dir
		for st: Dictionary in e.move["strikes"]:
			for k in PER_LINE:
				var g := e.pos + dir.orthogonal() * float(st.get("side", 0.0)) + dir * (1.4 + k * float(st["length"]) / PER_LINE)
				var lean := Vector3(dir.x, 2.2 + 0.5 * sin(k * 3.7 + g.x), dir.y).normalized()   # 앞으로 조금 기운다
				_stand.append(Transform3D(Basis.looking_at(-lean, Vector3.RIGHT if absf(dir.x) < 0.7 else Vector3.BACK).scaled(Vector3.ONE * PIKE_K), Vector3(g.x, view.position.y, g.y)))
	if _pike_t < 0.0:
		return
	_pike_t += delta
	var on := _pike_t < 1.15
	for mi in _pikes:
		mi.visible = on
	if not on:
		_pike_t = -1.0
		return
	for i in mini(_stand.size(), PER_LINE * 5):
		var t := _pike_t - 0.018 * (i % PER_LINE)
		var up := clampf(t / 0.09, 0.0, 1.0) * (1.0 - smoothstep(0.65, 1.0, t))
		var at := _stand[i]
		at.origin += at.basis.z * lerpf(-2.9, -1.35, up)   # 날(2.7까지)이 창끝부터 나온다
		for mi in _pikes:
			mi.multimesh.set_instance_transform(i, at)


## 멈춘 그림(도감)에서는 짐표 몇 개에 불을 켜 둔다.
static func still() -> void:
	for k in 5:
		CharacterModel.groove_mat("foe_glow_lord_%d" % k).set_shader_parameter(&"power", 1.0)


func _exit_tree() -> void:
	for m in _tags:
		m.set_shader_parameter(&"power", 0.0)
	CharacterModel.groove_mat(EYE).set_shader_parameter(&"power", 0.0)
