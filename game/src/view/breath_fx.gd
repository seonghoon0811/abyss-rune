class_name BreathFx
extends Node3D
## 숨등 연출(g1.3.274): 쓰러진 적의 빛이 허리의 숨등으로 날아와 담기고, 1을 누르면 숨등이 가슴 앞에 떠올라
## 두 쪽 돌이 벌어지며 빛이 몸으로 쏟아진다. 병을 따서 마시는 동작은 없다(성훈 님 12-22 「HP포션처럼 생긴 것」).
## 빛 알갱이는 묶음(풀) 하나로 돌려 쓴다 — 큰 무리를 한 번에 쓸어도 그리기 수가 늘지 않게.

const LAMP: PackedScene = preload("res://assets/fx/breath_lamp.glb")
const GLOW_SHADER: Shader = preload("res://src/view/shaders/fx_glow.gdshader")
const N_WISP := 14
const N_TRAIL := 6                          ## 잔상 띠를 쓰는 알갱이 수(띠 묶음은 다른 기술과 같이 씀)
const WHITE := Color(1.0, 0.9, 0.68)        ## 생명의 빛(ActionBar.LIFE_CORE 계열) — 붉은 기 없음
const POUR := 0.75                          ## 떠올라 붓고 사라지는 시간

var vfx: VfxKit
var actor: ActorView
var arrived := 0                            ## 담긴 순간 수(행동 막대가 번쩍일 때를 앎)

var _wisps: MultiMeshInstance3D
var _w: Array[Dictionary] = []
var _lamp: Node3D
var _halves: Array[Node3D] = []
var _core: Node3D
var _ring: Node3D
var _t := -1.0
var _amount := 1.0
## 붓는 빛(g1.3.276 — 성훈 님 화면 지적 「레이저처럼 굵은 빛줄기」): 머리 위에서 발밑까지 곧은 띠 다섯을 한 번에 긋던 것을
## 버리고, 몸을 감아 내려오는 가는 빛 갈래 셋(머리가 움직이며 꼬리가 가늘어짐) + 천천히 떨어지는 빛 알갱이로 바꿈.
const N_DROP := 20
const STREAM_T := 0.46                      ## 갈래 하나가 머리 위에서 발밑까지 감아 내려오는 시간
var _drops: MultiMeshInstance3D
var _d: Array[Dictionary] = []
var _streams: Array[Dictionary] = []


func setup(v: VfxKit, a: ActorView) -> void:
	vfx = v
	actor = a


func _ready() -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := ShaderMaterial.new()
	m.shader = GLOW_SHADER
	q.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = q
	mm.instance_count = N_WISP
	mm.visible_instance_count = 0
	_wisps = MultiMeshInstance3D.new()
	_wisps.multimesh = mm
	_wisps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wisps.custom_aabb = AABB(Vector3(-500, -50, -500), Vector3(1000, 100, 1000))
	add_child(_wisps)
	var dm := MultiMesh.new()
	dm.transform_format = MultiMesh.TRANSFORM_3D
	dm.use_colors = true
	dm.mesh = q
	dm.instance_count = N_DROP
	dm.visible_instance_count = 0
	_drops = MultiMeshInstance3D.new()
	_drops.multimesh = dm
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.custom_aabb = _wisps.custom_aabb
	add_child(_drops)
	_lamp = LAMP.instantiate() as Node3D
	add_child(_lamp)
	for n: String in ["half_l", "half_r"]:
		_halves.append(_lamp.find_child(n) as Node3D)
	_core = _lamp.find_child("light") as Node3D
	_ring = _lamp.find_child("ring") as Node3D
	for mi: Node in _lamp.find_children("*", "MeshInstance3D"):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp.visible = false


## 셰이더 미리 그리기용 견본(ShaderWarmup).
func warm_nodes() -> Array[Node]:
	return [_wisps, _drops, _lamp]


func hide_warm() -> void:
	_lamp.visible = false
	_wisps.multimesh.visible_instance_count = 0
	_drops.multimesh.visible_instance_count = 0


## 쓰러진 자리(보스는 맞은 자리)에서 빛이 떠올라 숨등으로 온다. 강한 적일수록 여러 갈래.
func gain(pos: Vector2, rank: String) -> void:
	var n: int = {"elite": 2, "named": 4, "boss": 4}.get(rank, 1)
	for i in n:
		if _w.size() >= N_WISP:
			return
		var a := randf() * TAU
		var side := Vector3(cos(a), 0, sin(a)) * randf_range(0.5, 1.5)
		var rib := -1
		if vfx != null and vfx.quality > 0 and _trails() < N_TRAIL:
			rib = vfx.ribbon_begin(Color(WHITE.r, WHITE.g, WHITE.b, 1.1), 0.07, 0.22)
		_w.append({"from": Vector3(pos.x, 0.7, pos.y), "side": side, "t": -0.05 * i, "d": randf_range(0.5, 0.66), "rib": rib})


## 붓는 순간. amount = 한 번 가득 부은 양 대비(0~1).
func pour(amount: float) -> void:
	_amount = clampf(amount, 0.25, 1.0)
	_t = 0.0
	_lamp.visible = true


func clear_all() -> void:
	for w in _w:
		if int(w["rib"]) >= 0:
			vfx.ribbon_end(int(w["rib"]))
	_w.clear()
	for st in _streams:
		vfx.ribbon_end(int(st["rib"]))
	_streams.clear()
	_d.clear()
	_t = -1.0
	hide_warm()


func _trails() -> int:
	var n := 0
	for w in _w:
		n += 1 if int(w["rib"]) >= 0 else 0
	return n


func _waist() -> Vector3:
	return actor.global_position + Vector3(0, 1.0, 0)


func _process(delta: float) -> void:
	if actor == null:
		return
	_tick_wisps(delta)
	if _t >= 0.0:
		_tick_pour(delta)
	if not _streams.is_empty() or not _d.is_empty():
		_tick_spill(delta)


func _tick_wisps(delta: float) -> void:
	var mm := _wisps.multimesh
	var to := _waist()
	for i in range(_w.size() - 1, -1, -1):
		var w := _w[i]
		w["t"] = float(w["t"]) + delta
		if float(w["t"]) < float(w["d"]):
			continue
		if int(w["rib"]) >= 0:
			vfx.ribbon_end(int(w["rib"]))
		arrived += 1
		_w.remove_at(i)
	mm.visible_instance_count = _w.size()
	for i in _w.size():
		var w := _w[i]
		var f := clampf(float(w["t"]) / float(w["d"]), 0.0, 1.0)
		var e := f * f * (2.2 - 1.2 * f)   # 잠깐 떠 있다가 빨려 든다
		var p := (w["from"] as Vector3).lerp(to, e) + (w["side"] as Vector3) * sin(PI * f) * 0.8 + Vector3(0, sin(PI * minf(f * 1.3, 1.0)) * 0.9, 0)
		var s := lerpf(0.42, 0.24, f) * smoothstep(0.0, 0.12, f)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * maxf(s, 0.001)), p))
		mm.set_instance_color(i, Color(WHITE.r * 1.6, WHITE.g * 1.6, WHITE.b * 1.6, 1.0))
		if int(w["rib"]) >= 0 and f > 0.0:
			vfx.ribbon_add(int(w["rib"]), p)


func _tick_pour(delta: float) -> void:
	var was := _t
	_t += delta
	var k := _t / POUR
	if k >= 1.0:
		_t = -1.0
		_lamp.visible = false
		return
	var cam := get_viewport().get_camera_3d()
	var rise := ease(clampf(k / 0.22, 0.0, 1.0), 0.35)
	var out := smoothstep(0.78, 1.0, k)
	# 허리에서 머리 앞으로 떠오름. 카메라를 마주 봐서 모양이 늘 읽힌다
	var at := _waist() + Vector3(0, 1.45 * rise, 0)
	_lamp.global_position = at
	if cam != null:
		_lamp.global_basis = cam.global_basis
	_lamp.scale = Vector3.ONE * lerpf(0.12, 0.42, rise) * (1.0 - out)
	var open := smoothstep(0.16, 0.36, k) * (1.0 - smoothstep(0.7, 0.9, k))
	_halves[0].position.x = -0.42 * open
	_halves[1].position.x = 0.42 * open
	_core.scale = Vector3.ONE * maxf(1.0 - smoothstep(0.24, 0.7, k), 0.02)
	_ring.rotation.y = _t * 9.0
	if vfx == null:
		return
	# 벌어지는 순간: 빛이 몸으로 쏟아지고 발밑이 밝아진다
	if was < POUR * 0.22 and _t >= POUR * 0.22:
		vfx.star(at, WHITE, 1.0 * _amount + 0.35, 0.18, 2.6)
		vfx.light(actor.global_position + Vector3(0, 1.4, 0), WHITE, 3.2 * _amount, 6.0, 0.7)
		_spill(at)
		vfx.sparks(actor.global_position + Vector3(0, 0.25, 0), Vector3.UP, WHITE, int(10 * _amount) + 2, 1.8, 40.0, 0.18, 0.5, -1.0)


## 벌어진 숨등에서 빛이 쏟아짐: 몸을 감아 내려오는 갈래 셋(낮은 단계는 띠 없이 알갱이만) + 떨어지는 알갱이.
func _spill(at: Vector3) -> void:
	var a0 := randf() * TAU
	var spin := 1.0 if randf() < 0.5 else -1.0
	if vfx.quality > 0:
		for i in 3:
			var rib := vfx.ribbon_begin(Color(WHITE.r, WHITE.g, WHITE.b, 0.95), 0.045 + 0.03 * _amount, 0.2)
			_streams.append({"rib": rib, "t": -0.05 * i, "a": a0 + TAU * i / 3.0, "spin": spin, "from": at})
	var n := int(lerpf(8.0, float(N_DROP), _amount))
	for i in n:
		var a := randf() * TAU
		_d.append({"p": at + Vector3(cos(a), 0, sin(a)) * randf_range(0.0, 0.12), "v": Vector3(cos(a), 0, sin(a)) * randf_range(0.5, 1.2) + Vector3(0, randf_range(-0.2, 0.6), 0),
				"t": -randf_range(0.0, 0.18), "d": randf_range(0.55, 0.8), "s": randf_range(0.11, 0.18)})


func _tick_spill(delta: float) -> void:
	var base := actor.global_position
	for i in range(_streams.size() - 1, -1, -1):
		var st := _streams[i]
		st["t"] = float(st["t"]) + delta
		var f := clampf(float(st["t"]) / STREAM_T, 0.0, 1.0)
		if float(st["t"]) < 0.0:
			continue
		var e := f * f * (3.0 - 2.0 * f)
		var ang := float(st["a"]) + float(st["spin"]) * e * TAU * 1.15
		var r := lerpf(0.18, 0.58, sqrt(f))
		var top: Vector3 = st["from"]
		var p := Vector3(base.x + cos(ang) * r, lerpf(top.y, base.y + 0.12, e), base.z + sin(ang) * r)
		if f < 0.08:
			p = top.lerp(p, f / 0.08)
		vfx.ribbon_add(int(st["rib"]), p)
		if f >= 1.0:
			vfx.ribbon_end(int(st["rib"]))
			_streams.remove_at(i)
	var mm := _drops.multimesh
	for i in range(_d.size() - 1, -1, -1):
		var dr := _d[i]
		dr["t"] = float(dr["t"]) + delta
		if float(dr["t"]) >= float(dr["d"]):
			_d.remove_at(i)
			continue
		if float(dr["t"]) < 0.0:
			continue
		var v: Vector3 = dr["v"]
		v = v * exp(-delta * 2.6) + Vector3(0, -6.0 * delta, 0)   # 퍼지다 느려지며 가라앉는다(물방울보다 가볍게)
		dr["v"] = v
		var p: Vector3 = dr["p"] + v * delta
		p.y = maxf(p.y, base.y + 0.06)
		dr["p"] = p
	mm.visible_instance_count = _d.size()
	for i in _d.size():
		var dr := _d[i]
		var f := clampf(float(dr["t"]) / float(dr["d"]), 0.0, 1.0)
		var s := float(dr["s"]) * smoothstep(0.0, 0.1, f) * (1.0 - smoothstep(0.6, 1.0, f))
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * maxf(s, 0.001)), dr["p"]))
		mm.set_instance_color(i, Color(WHITE.r * 1.3, WHITE.g * 1.3, WHITE.b * 1.3, 1.0))
