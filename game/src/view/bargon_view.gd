class_name BargonView
extends Node3D
## 묘지의 군주 바르곤 싸움의 관 여섯과 머리맡의 등 여섯(g1.3.681).
## 뚜껑은 관의 발치에 세워져 있다. 밀면 관 위로 덮이고, 왕이 부르면 안쪽 바닥으로 넘어졌다가 다시 선다.
## 규칙은 정하지 않는다(BossRules, balance boss.rules.bargon).

const COFFIN: PackedScene = preload("res://assets/env/bg_coffin.glb")
const LID: PackedScene = preload("res://assets/env/bg_lid.glb")
const LONG := 2.92                     ## 관 모델의 길이(m)
const RIM_H := 0.70                    ## 관 테두리 높이(모델)
const UP := -1.42                      ## 세워 둔 뚜껑의 각(라디안, 0 = 덮임, -PI = 안쪽 바닥에 엎어짐)
const DOWN := -PI
const LAMP_C := Color(1.0, 0.80, 0.52)
const KING_K := 2.05

var view: EnemyView
var world: World
var _vfx: VfxKit
var _box: Array[Node3D] = []
var _hinge: Array[Node3D] = []
var _ang: Array[float] = []
var _lamp: Array[OmniLight3D] = []
var _wick: Array[ShaderMaterial] = []
static var _bowl: ArrayMesh
var _body: OmniLight3D
var _falls := {}                       ## 관 번호 → 뚜껑이 닿을 때까지 남은 초
var _down := {}                        ## 관 번호 → 엎어져 있는 남은 초
var _rattle := -1
var _rattle_t := 0.0
var _push := -1
var _push_t := 0.0
var _push_len := 1.0
var _fade := 1.0
var _king: Node3D
var _king_hinge: Node3D
var _king_u := 0.0
var _clock := 0.0


func setup(v: EnemyView, w: World, vfx: VfxKit) -> void:
	view = v
	world = w
	_vfx = vfx
	_body = OmniLight3D.new()
	_body.light_color = Color(0.96, 0.97, 0.90)
	_body.omni_range = 12.0
	_body.light_energy = 2.8
	_body.shadow_enabled = false
	_body.light_volumetric_fog_energy = 0.0
	_body.light_cull_mask = CharacterModel.ACTOR_LAYER
	add_child(_body)
	_place()


static func dress(n: Node3D) -> void:
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for k in mi.mesh.get_surface_count():
			var tag := mi.mesh.surface_get_material(k).resource_name
			mi.set_surface_override_material(k, CharacterModel.groove_mat(tag) if tag.begins_with("foe_glow") else CharacterModel.fixture_mat())


## 관 하나: 발치(안쪽)에 돌쩌귀를 두고 뚜껑을 단다. 돌려줌 = [관, 돌쩌귀].
func _make(at: Vector3, out: Vector2, k: float) -> Array[Node3D]:
	var n := COFFIN.instantiate() as Node3D
	dress(n)
	n.scale = Vector3.ONE * k
	n.position = at
	n.rotation.y = atan2(out.x, out.y)   # 머리(+Z)가 바깥
	add_child(n)
	var h := Node3D.new()
	var lid := LID.instantiate() as Node3D
	dress(lid)
	lid.position = Vector3(0.0, 0.0, LONG * 0.5)
	h.add_child(lid)
	n.add_child(h)
	return [n, h]


func _place() -> void:
	for n in _box:
		n.queue_free()
	for l in _lamp:
		l.queue_free()
	_box.clear()
	_hinge.clear()
	_ang.clear()
	_lamp.clear()
	_wick.clear()
	_falls.clear()
	_down.clear()
	_rattle = -1
	_push = -1
	_fade = 1.0
	if is_instance_valid(_king):
		_king.queue_free()
	_king = null
	var r := world.rules
	var cfg: Dictionary = (world.data.section("boss")["rules"] as Dictionary)[view.enemy.kind]["coffins"]
	var y := view.position.y
	for i in r.coffins.size():
		var out := (r.coffins[i] - r.hub).normalized()
		var got := _make(Vector3(r.coffins[i].x, y, r.coffins[i].y), out, float(cfg["l"]) / LONG)
		_box.append(got[0])
		_hinge.append(got[1])
		_ang.append(UP if r.coffin_open[i] else 0.0)
		var head := Vector3(r.coffins[i].x + out.x * 2.3, y, r.coffins[i].y + out.y * 2.3)
		var bowl := MeshInstance3D.new()   # 머리맡에 놓인 납작한 등
		bowl.mesh = _dish()
		bowl.material_override = CharacterModel.hide_mat("boss_tablet")
		got[0].add_child(bowl)
		bowl.global_position = head
		var flame := RelicLook.wick(0.34, float(i))
		bowl.add_child(flame)
		flame.position = Vector3.UP * 0.12
		_wick.append(flame.material_override as ShaderMaterial)
		var l := OmniLight3D.new()
		l.light_color = LAMP_C
		l.omni_range = 6.5
		l.omni_attenuation = 1.3
		l.shadow_enabled = false
		l.light_volumetric_fog_energy = 0.0
		add_child(l)
		l.position = head + Vector3.UP * 0.9 - Vector3(out.x, 0.0, out.y) * 0.4
		_lamp.append(l)


## 돌을 우묵하게 파낸 등잔. 속까지 감아 올린 회전면이라 위에서 보면 테와 기름 고인 바닥이 갈린다.
static func _dish() -> ArrayMesh:
	if _bowl != null:
		return _bowl
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.15, 0.0), Vector2(0.13, 0.04), Vector2(0.22, 0.13), Vector2(0.25, 0.19),
		Vector2(0.21, 0.20), Vector2(0.17, 0.14), Vector2(0.10, 0.11), Vector2(0.0, 0.11)]
	const N := 14
	for i in side.size() - 1:
		for k in N:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var p := side[i + c.x]
				var w := TAU * float(k + c.y) / N
				var chipped := 1.0 + 0.07 * sin(w * 3.0 + 1.0) * sin(w * 5.0)      # 손으로 판 돌이라 테가 고르지 않다
				st.set_uv(Vector2(float(k + c.y) / N, p.y * 4.0 + p.x))
				st.set_smooth_group(i)
				st.add_vertex(Vector3(cos(w) * p.x * chipped, p.y, sin(w) * p.x * chipped))
	st.generate_normals()
	_bowl = st.commit()
	return _bowl


func on_event(e: Dictionary) -> void:
	match e["kind"]:
		&"graves_set", &"arena_reset":
			_place()
		&"grave_push":
			_push = int(e["i"])
			_push_t = 0.0
			_push_len = float(e["time"])
		&"grave_shut":
			_push = -1
			_dust(int(e["i"]), 0.8, 14)
		&"grave_open":
			_dust(int(e["i"]), 0.8, 18)
		&"grave_lids":
			_falls = (e["falls"] as Dictionary).duplicate()
		&"grave_bed":
			_rattle = int(e["i"])
			_rattle_t = float(e["t"])
		&"king_shut":
			_king_u = 0.0


func _dust(i: int, h: float, n: int) -> void:
	if _vfx != null and i >= 0 and i < _box.size():
		_vfx.sparks(_box[i].position + Vector3.UP * h, Vector3.UP, CharacterModel.GRAVE, n, 3.2, 70.0, 0.6, 0.6, 9.0)


func _process(delta: float) -> void:
	if not is_instance_valid(view):   # 지도를 떠났거나 몸이 치워졌다
		queue_free()
		return
	if view.enemy == null:
		return
	_clock += delta
	var e := view.enemy
	var fwd := Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y)
	_body.position = view.global_position + fwd * 2.2 + Vector3(1.0, 5.4, 1.0)
	_body.visible = not e.gone
	_fade = move_toward(_fade, 0.0 if e.phase >= 2 else 1.0, delta * 0.55)
	for i in _lamp.size():   # 둘째 단계: 등이 하나씩 꺼진다
		var on := clampf(_fade * 6.0 - float(i), 0.0, 1.0)
		var flick := 1.0 + 0.10 * sin(_clock * (7.0 + i) + i * 2.1) + 0.06 * sin(_clock * 17.0 + i)
		_lamp[i].light_energy = 1.5 * on * flick
		_lamp[i].visible = on > 0.0
		_wick[i].set_shader_parameter(&"power", on)
	_move_lids(delta, e)
	_bury(delta, e)


func _move_lids(delta: float, e: Enemy) -> void:
	var r := world.rules
	if _push >= 0:
		_push_t += delta
	if not _falls.is_empty() and not (e.state == Enemy.State.MOVE and str(e.move.get("coffin", "")) == "lids"):
		_falls.clear()   # 끊겼다: 남은 뚜껑은 넘어오지 않는다
	_rattle_t -= delta
	for i in _hinge.size():
		if i >= r.coffin_open.size():
			return
		var want := UP if r.coffin_open[i] else 0.0
		var pace := 2.4
		if i == _push:   # 미는 동안 뚜껑이 조금씩 넘어간다
			want = lerpf(UP, -0.35, clampf(_push_t / _push_len, 0.0, 1.0))
			pace = 6.0
		elif not r.coffin_open[i]:
			pace = 9.0
		if _falls.has(i):
			_falls[i] = float(_falls[i]) - delta
			var left := float(_falls[i])
			if left <= 0.0:
				_falls.erase(i)
				_down[i] = 1.5
				_ang[i] = DOWN
			elif left < 0.42:   # 기울다가 제 무게로 넘어진다
				var u := 1.0 - left / 0.42
				_ang[i] = lerpf(UP, DOWN, u * u)
				_turn_lid(i)
				continue
			elif left < 1.1:   # 넘어지기 전에 덜컹거린다
				_ang[i] = UP - 0.05 * absf(sin(left * 26.0))
				_turn_lid(i)
				continue
		if _down.has(i):
			_down[i] = float(_down[i]) - delta
			if float(_down[i]) > 0.0:
				_turn_lid(i)
				continue
			_down.erase(i)
		_ang[i] = move_toward(_ang[i], want, delta * pace)
		if i == _rattle and _rattle_t > 0.0:
			_box[i].rotation.z = 0.035 * sin(_clock * 41.0)
			_hinge[i].position.x = 0.03 * sin(_clock * 33.0)
		else:
			_box[i].rotation.z = 0.0
		_turn_lid(i)
	if _rattle_t <= 0.0:
		_rattle = -1


func _turn_lid(i: int) -> void:
	_hinge[i].rotation.x = _ang[i]
	_hinge[i].position.y = RIM_H * clampf(1.0 - _ang[i] / UP, 0.0, 1.0) + 0.02 if _ang[i] > UP else lerpf(0.02, 0.27, clampf((_ang[i] - UP) / (DOWN - UP), 0.0, 1.0))
	_hinge[i].position.z = -LONG * 0.5 - 0.06


## 끝: 왕이 뒤로 눕는 자리에 제 관이 올라오고, 곁에 선 사람이 뚜껑을 덮어 준다.
func _bury(delta: float, e: Enemy) -> void:
	if e.state != Enemy.State.DEAD:
		return
	if not is_instance_valid(_king):
		var back := -Vector2.from_angle(e.facing)
		var got := _make(Vector3(e.pos.x, view.position.y - 1.4, e.pos.y) + Vector3(back.x, 0.0, back.y) * 0.6, back, KING_K)
		_king = got[0]
		_king_hinge = got[1]
		_king_hinge.position = Vector3(0.0, 0.02, -LONG * 0.5 - 0.06)
		_king_hinge.rotation.x = UP
	_king.position.y = move_toward(_king.position.y, view.position.y - 0.25, delta * 0.8)
	if world.rules.king_shut:
		_king_u = minf(_king_u + delta * 0.8, 1.0)
		view.model.visible = _king_u < 1.0   # 다 덮이면 관 밖으로 삐져나온 돌 끝도 보이지 않게
		var a := lerpf(UP, 0.0, _king_u * _king_u)
		_king_hinge.rotation.x = a
		_king_hinge.position.y = RIM_H * clampf(1.0 - a / UP, 0.0, 1.0) + 0.02
