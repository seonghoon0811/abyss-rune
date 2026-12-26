class_name SwarmView
extends Node3D
## 탐식 군체의 어미 싸움의 것들(g1.3.706): 어미를 들어 나르는 떼 · 줄지어 지나가는 떼 · 금이 자라는 봉인 · 떨군 빛 · 배에 고인 빛.
##  떼는 벌레 하나하나가 정점 셰이더로 날아 장면 비용이 거의 없다. 어미가 봉인에 매달리면 떼가 흩어지고, 쓰러지면 모두 떠난다.
## 규칙은 정하지 않는다(BossRules, balance boss.rules.swarm_mother).

const BUGS := 460
const ROW_BUGS := 230
const RUN := 0.62                           ## 떼 한 줄이 지나가는 초
const LEAD := 0.30                          ## 맞는 때보다 이만큼 먼저 출발한다(사람이 선 가운데를 맞는 때 지난다)
const GOLD := Color(0.98, 0.84, 0.52)

var view: EnemyView
var world: World
var _vfx: VfxKit
var _cloud: MultiMeshInstance3D
var _cloud_mat: ShaderMaterial
var _rows: Array[Dictionary] = []           ## {node, mat, t(출발까지 초), hit}
var _seal: MeshInstance3D
var _seal_mat: ShaderMaterial
var _seal_light: OmniLight3D
var _drop: MeshInstance3D
var _drop_light: OmniLight3D
var _drop_t := 0.0
var _drop_from := Vector3.ZERO
var _body: OmniLight3D
var _belly: OmniLight3D
var _lv := 0.0
var _sip := 0.0                             ## 빠는 중(0~1)
var _fill := 0.30
var _amount := 0.0
var _bone := -1
static var _bug: ArrayMesh


func setup(v: EnemyView, w: World, vfx: VfxKit) -> void:
	view = v
	world = w
	_vfx = vfx
	_bone = v.model.skeleton.find_bone("abd_2")
	_cloud = _swarm(BUGS, 11)
	_cloud_mat = _cloud.material_override as ShaderMaterial
	add_child(_cloud)
	_body = _light(Color(0.94, 0.90, 0.82), 13.0)
	_body.light_energy = 2.4
	_body.light_cull_mask = CharacterModel.ACTOR_LAYER
	_belly = _light(GOLD, 6.5)
	_seal = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(6.4, 6.4)
	_seal.mesh = pm
	_seal_mat = ShaderMaterial.new()
	_seal_mat.shader = preload("res://src/view/shaders/swarm_seal.gdshader")
	_seal_mat.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
	_seal.material_override = _seal_mat
	_seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_seal)
	_seal_light = _light(GOLD, 7.0)
	_drop = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.20
	sm.height = 0.46
	sm.radial_segments = 16
	sm.rings = 8
	_drop.mesh = sm
	_drop.material_override = CharacterModel.pent_light(Color(1.0, 0.90, 0.62), Color(0.62, 0.36, 0.10))
	_drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drop.visible = false
	add_child(_drop)
	_drop_light = _light(GOLD, 5.5)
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


## 벌레 한 마리(g1.3.981): 머리·가슴·배가 잘록하게 나뉜 몸, 늘어뜨린 다리 넷, 날개 두 장.
## 전에는 마름모에 세모 두 장이라 떼가 구겨진 종잇조각으로 보였다. UV.x = 1이 날개, UV.y = 배 끝, UV2 = 날개 위의 자리(뿌리에서 끝, 앞에서 뒤).
static func _bug_mesh() -> ArrayMesh:
	if _bug != null:
		return _bug
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv2(Vector2.ZERO)
	# 앞에서 뒤로: 자리 x, 높이, 굵기
	var rings: Array[Vector3] = [Vector3(0.150, -0.012, 0.004), Vector3(0.125, -0.004, 0.026), Vector3(0.092, 0.004, 0.012), Vector3(0.045, 0.010, 0.038),
		Vector3(0.004, 0.004, 0.010), Vector3(-0.055, -0.006, 0.040), Vector3(-0.115, -0.024, 0.030), Vector3(-0.170, -0.048, 0.003)]
	const SIDES := 6
	for i in rings.size() - 1:
		for k in SIDES:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var ring := rings[i + c.x]
				var w := TAU * float(k + c.y) / SIDES
				var out := Vector3(0.0, cos(w), sin(w))
				st.set_normal(out)
				st.set_uv(Vector2(0.0, smoothstep(-0.05, -0.17, ring.x)))
				st.add_vertex(Vector3(ring.x, ring.y, 0.0) + out * ring.z)
	for s: float in [1.0, -1.0]:
		for x: float in [0.055, 0.020]:
			var hip := Vector3(x, -0.020, 0.018 * s)
			var toe := Vector3(x - 0.075, -0.085, 0.052 * s)
			for p: Vector3 in [hip, hip + Vector3(-0.012, 0.0, 0.0), toe]:
				st.set_normal(Vector3(0.0, 0.0, s))
				st.set_uv(Vector2.ZERO)
				st.add_vertex(p)
		var root_p := Vector3(0.050, 0.044, 0.010 * s)
		var tip := Vector3(-0.075, 0.056, 0.175 * s)
		var chord := Vector3(0.050, 0.0, 0.036 * s)
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(1.0, 0.0))
			st.set_uv2(c)
			st.add_vertex(root_p.lerp(tip, c.x) + chord * (0.5 - c.y) * 2.0)
	_bug = st.commit()
	return _bug


func _swarm(n: int, seed_value: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _bug_mesh()
	mm.instance_count = n
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in n:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-40, -4, -40), Vector3(80, 20, 80))   # 자리는 셰이더가 정한다
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/view/shaders/swarm_bugs.gdshader")
	node.material_override = m
	return node


func _place() -> void:
	for r in _rows:
		(r["node"] as Node3D).queue_free()
	_rows.clear()
	_drop.visible = false
	_lv = 0.0
	_sip = 0.0
	_fill = 0.30
	var hub := world.rules.hub
	_seal.visible = hub != Vector2.INF
	if _seal.visible:
		_seal.position = Vector3(hub.x, view.position.y + 0.035, hub.y)
		_seal_light.position = _seal.position + Vector3.UP * 0.9


func on_event(e: Dictionary) -> void:
	match e["kind"]:
		&"seal_set", &"arena_reset":
			_place()
		&"swarm_rows":
			var dir: Vector2 = e["dir"]
			for row: Dictionary in e["rows"]:
				var n := _swarm(ROW_BUGS, 100 + _rows.size())
				var from: Vector2 = row["from"]
				n.position = Vector3(from.x, view.position.y, from.y)
				n.rotation.y = -dir.angle()
				n.visible = false
				add_child(n)
				var m := n.material_override as ShaderMaterial
				m.set_shader_parameter(&"mode", 1)
				m.set_shader_parameter(&"span", float(e["length"]))
				_rows.append({"node": n, "mat": m, "t": float(row["t"]) - LEAD})
		&"seal_torn":
			var b: Vector2 = e["from"]
			_drop_from = Vector3(b.x, view.position.y + 2.2, b.y)
			_drop_t = 0.0
			_drop.visible = true
			_fill = 0.12
			if _vfx != null:
				_vfx.sparks(_drop_from, Vector3.UP, GOLD, 34, 6.0)
		&"seal_crack":
			if _vfx != null:
				_vfx.sparks(_seal.position, Vector3.UP, GOLD, 26, 5.0)
		&"seal_light":
			_drop.visible = false
			if _vfx != null:
				_vfx.sparks(_drop.position, Vector3.UP, GOLD, 22, 3.5)
		&"arena_done":
			_drop.visible = false


func _process(delta: float) -> void:
	if not is_instance_valid(view):   # 지도를 떠났거나 몸이 치워졌다
		queue_free()
		return
	var e := view.enemy
	if e == null:
		return
	var now := Time.get_ticks_msec() * 0.001
	var dead := e.state == Enemy.State.DEAD
	var asleep := e.state == Enemy.State.IDLE
	var sipping := e.state == Enemy.State.MOVE and str(e.move.get("id", "")) == "hv_cling" and e.air < 0.5 and e.state_t > 1.5 * e.tempo
	_sip = move_toward(_sip, 1.0 if sipping else 0.0, delta * 2.4)
	_fill = clampf(_fill + delta * (0.12 if sipping else (-0.25 if dead else 0.0)), 0.0, 1.0)
	var sac := CharacterModel.ember_mat("swarm_sac")
	sac.set_shader_parameter(&"fill", _fill)
	sac.set_shader_parameter(&"flare", _sip * (0.35 + 0.30 * sin(now * 7.0)))
	CharacterModel.ember_mat("swarm_wing").set_shader_parameter(&"buzz", 0.0 if dead and e.dead_t > 1.2 else (0.15 if asleep else 1.0))
	# 어미를 나르는 떼: 잠든 동안엔 망토 속에 있고, 몸이 하늘로 솟으면 같이 간다
	var want := 0.10 if asleep else (0.0 if dead else (0.55 if sipping else 1.0))
	_amount = move_toward(_amount, want, delta * 0.8)
	var at := view.global_position
	_cloud.position = at   # 보이는 상자(custom_aabb)가 따라가야 카메라가 거르지 않는다
	_cloud_mat.set_shader_parameter(&"core", Vector3.UP * 2.6)
	_cloud_mat.set_shader_parameter(&"spread", 1.0 + (1.6 if dead else 0.0) * minf(e.dead_t, 2.0) + 0.5 * _sip)
	_cloud_mat.set_shader_parameter(&"amount", _amount)
	_cloud.visible = _amount > 0.01
	_body.position = at + Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y) * 2.4 + Vector3(1.0, 6.4, 1.0)
	var sk := view.model.skeleton
	_belly.position = sk.global_transform * sk.get_bone_global_pose(_bone).origin
	_belly.light_energy = 0.5 + 1.9 * _fill + 1.2 * _sip
	_lv = move_toward(_lv, float(world.rules.seal_lv), delta * 1.6)
	_seal_mat.set_shader_parameter(&"lv", _lv)
	_seal_mat.set_shader_parameter(&"sip", _sip)
	_seal_light.light_energy = 0.35 + 0.28 * _lv + _sip * (1.2 + 0.5 * sin(now * 11.0))
	_tick_rows(delta)
	_tick_drop(delta, now)


func _tick_rows(delta: float) -> void:
	for i in range(_rows.size() - 1, -1, -1):
		var r := _rows[i]
		r["t"] = float(r["t"]) - delta
		var node := r["node"] as MultiMeshInstance3D
		var u := -float(r["t"]) / RUN
		if u >= 1.0:
			node.queue_free()
			_rows.remove_at(i)
			continue
		node.visible = u > 0.0
		(r["mat"] as ShaderMaterial).set_shader_parameter(&"run", maxf(u, 0.0))


func _tick_drop(delta: float, now: float) -> void:
	if not _drop.visible:
		_drop_light.light_energy = 0.0
		return
	_drop_t += delta
	var to := world.rules.drop
	if to == Vector2.INF:
		_drop.visible = false
		return
	var u := clampf(_drop_t / 0.7, 0.0, 1.0)
	_drop.position = _drop_from.lerp(Vector3(to.x, view.position.y + 0.55 + 0.08 * sin(now * 2.4), to.y), u) + Vector3.UP * sin(PI * u) * 1.8
	_drop.scale = Vector3.ONE * (1.0 + 0.07 * sin(now * 5.0))
	_drop_light.position = _drop.position + Vector3.UP * 0.2
	_drop_light.light_energy = 2.6


func _exit_tree() -> void:
	CharacterModel.ember_mat("swarm_sac").set_shader_parameter(&"fill", 0.35)
	CharacterModel.ember_mat("swarm_sac").set_shader_parameter(&"flare", 0.0)
	CharacterModel.ember_mat("swarm_wing").set_shader_parameter(&"buzz", 1.0)
