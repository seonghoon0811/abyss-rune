class_name CarryView
extends Node3D
## 깨어난 거상 마흔하나 싸움의 물건들(g1.3.673): 바닥에 버려진 덜 만든 손 셋 · 쇳물 도랑 넷 · 손에 들린 부품 · 빈 가슴의 빛.
##  부품은 집히면 그의 손을 따라가다 가슴 안으로 사라진다. 도랑은 식은 껍질에서 쇳물로 차오르고, 그가 밟으면 식는다.
## 규칙은 정하지 않는다(BossRules, balance boss.rules.colossus_41).

const PART := preload("res://assets/env/cp_part.glb")
const POOL := preload("res://assets/env/cp_pool.glb")
const GLOW := "foe_glow_melt"
const HOT := Color(1.0, 0.76, 0.40)
const PART_K := 1.35
const STOW := 0.84                          ## 들여다보는 동안의 이 몫에서 가슴에 넣는다
const PICK := 0.10

var view: EnemyView
var world: World
var _vfx: VfxKit
var _parts: Array[Node3D] = []
var _pools: Array[Node3D] = []
var _mat: Array[ShaderMaterial] = []
var _light_of: Array[OmniLight3D] = []
var _k: Array[float] = []
var _held := -1
var _held_t := 0.0
var _held_time := 4.0
var _core := 0.8
var _chest: OmniLight3D
var _body: OmniLight3D
var _hand := -1
var _heart := -1


func setup(v: EnemyView, w: World, vfx: VfxKit) -> void:
	view = v
	world = w
	_vfx = vfx
	_hand = v.model.skeleton.find_bone("hand_r")
	_heart = v.model.skeleton.find_bone("chest")
	_chest = _light(CharacterModel.CORE, 7.0)
	_body = _light(Color(0.90, 0.95, 1.0), 14.0)
	_body.light_energy = 3.2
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


## 물건의 겉면: 빛나는 자리는 glow, 나머지는 쇠. 던지는 물건(TossFx)도 같이 쓴다.
static func melt_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/view/shaders/melt.gdshader")
	m.set_shader_parameter(&"noise_tex", RelicLook.NOISE)
	return m


func _dress(n: Node3D, glow: ShaderMaterial) -> void:
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for k in mi.mesh.get_surface_count():
			var lit := mi.mesh.surface_get_material(k).resource_name == GLOW
			mi.set_surface_override_material(k, glow if lit else CharacterModel.fixture_mat())
			if lit:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _place() -> void:
	for n: Node3D in _parts + _pools:
		n.queue_free()
	for l in _light_of:
		l.queue_free()
	_parts.clear()
	_pools.clear()
	_mat.clear()
	_light_of.clear()
	_k.clear()
	_held = -1
	var r := world.rules
	var y := view.position.y
	for i in r.parts.size():
		var n := PART.instantiate() as Node3D
		_dress(n, null)
		add_child(n)
		n.scale = Vector3.ONE * PART_K
		n.position = Vector3(r.parts[i].x, y, r.parts[i].y)
		n.rotation.y = 0.9 + i * 2.2
		n.visible = r.part_on[i]
		_parts.append(n)
	for i in r.pools.size():
		var n := POOL.instantiate() as Node3D
		var m := melt_mat()
		_dress(n, m)
		add_child(n)
		n.position = Vector3(r.pools[i].x, y, r.pools[i].y)
		n.rotation.y = i * 1.1
		_pools.append(n)
		_mat.append(m)
		var l := _light(HOT, 7.5)
		l.position = n.position + Vector3.UP * 1.3
		_light_of.append(l)
		_k.append(1.0 if r.pool_wait[i] <= 0.0 else 0.0)


func on_event(e: Dictionary) -> void:
	match e["kind"]:
		&"floor_set", &"arena_reset":
			_place()
		&"part_taken":
			_held = int(e["i"])
			_held_t = 0.0
			_held_time = float(e["time"])
		&"pool_set":
			var i := int(e["i"])
			if _vfx == null or i >= _pools.size():
				return
			if bool(e["on"]):
				_vfx.sparks(_pools[i].position + Vector3.UP * 0.2, Vector3.UP, HOT, 22, 4.2)
			else:   # 식어 굳는다: 김이 오른다
				_vfx.sparks(_pools[i].position + Vector3.UP * 0.3, Vector3.UP, Color(0.72, 0.76, 0.78), 34, 3.4, 40.0, 0.9, 0.9, 1.5)


func _process(delta: float) -> void:
	if not is_instance_valid(view):   # 지도를 떠났거나 몸이 치워졌다
		queue_free()
		return
	if view.enemy == null:
		return
	var e := view.enemy
	var fwd := Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y)
	_body.position = view.global_position + fwd * 2.6 + Vector3(1.2, 7.0, 1.2)
	_tick_pools(delta)
	_tick_held(e, delta)
	_tick_core(e, fwd, delta)


func _tick_pools(delta: float) -> void:
	var now := Time.get_ticks_msec() * 0.001
	for i in _pools.size():
		var wait := world.rules.pool_wait[i]
		var want := 1.0 if wait <= 0.0 else (0.0 if wait == INF else clampf(0.35 - wait * 0.08, 0.0, 0.35))   # 다시 차기 4초쯤 앞서 금이 밝아진다
		_k[i] = lerpf(_k[i], want, 1.0 - exp(-delta * (2.6 if want > _k[i] else 5.0)))
		_mat[i].set_shader_parameter(&"power", _k[i])
		_light_of[i].light_energy = _k[i] * (2.3 + 0.2 * sin(now * 2.3 + i * 1.9))


## 집힌 부품은 손바닥 위에 얹혀 있다가 가슴 안으로 들어가며 작아진다.
func _tick_held(e: Enemy, delta: float) -> void:
	if _held < 0 or _held >= _parts.size():
		return
	_held_t += delta
	var n := _parts[_held]
	var k := _held_t / _held_time
	if k >= STOW + 0.06 or e.state == Enemy.State.DEAD:
		n.visible = e.state == Enemy.State.DEAD and k < STOW   # 넣기 전에 쓰러지면 손에서 놓친다
		_held = -1
		return
	if k < PICK:
		return
	var sk := view.model.skeleton
	var hand := sk.global_transform * sk.get_bone_global_pose(_hand)
	var palm := hand * Vector3(0.0, 0.30, 0.0)
	var turn := hand.basis.orthonormalized()
	var pull := smoothstep(0.0, 0.10, k - PICK)
	n.global_position = n.global_position.lerp(palm + Vector3.UP * 0.25, pull)
	n.global_basis = Basis(n.global_basis.get_rotation_quaternion().slerp(turn.get_rotation_quaternion(), pull * 0.4)).scaled(Vector3.ONE * PART_K * (1.0 - smoothstep(STOW - 0.05, STOW + 0.06, k)))


## 가슴의 빛: 늘 옅고, 부품을 들여다보는 동안 밝다. 빈손으로 헛디딘 뒤에는 흐리다. 쓰러지면 천천히 꺼진다.
func _tick_core(e: Enemy, fwd: Vector3, delta: float) -> void:
	var want := 0.65 + 0.15 * e.phase
	if e.state == Enemy.State.GROGGY and e.daze_why == "gaze":
		want = 1.9
	elif e.state == Enemy.State.GROGGY and e.daze_why == "set":
		want = 0.35
	elif e.state == Enemy.State.DEAD:
		want = maxf(1.0 - e.dead_t * 0.24, 0.0)
	_core = lerpf(_core, want, 1.0 - exp(-delta * 4.0))
	CharacterModel.core_mat().set_shader_parameter(&"power", _core)
	var sk := view.model.skeleton
	_chest.position = sk.global_transform * sk.get_bone_global_pose(_heart).origin + fwd * 1.5 + Vector3.UP * 0.6
	_chest.light_energy = _core * 1.7


func _exit_tree() -> void:
	CharacterModel.core_mat().set_shader_parameter(&"power", 0.8)
