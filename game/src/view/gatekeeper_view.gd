class_name GatekeeperView
extends Node3D
## 묘역의 문지기 싸움의 물건들(g1.3.241): 두 손목의 끊긴 쇠사슬(몸을 따라 끌리고, 후려칠 때는 줄이 되어 뻗는다) · 떨어지는 묘문 ·
## 그가 지키는 문 · 싸움 자리의 빛. 규칙은 하나도 정하지 않는다(판정은 balance boss.moves의 gk_*).
## 사슬 = 점 N개를 거리로 묶은 줄(베를레) + MultiMesh 고리 하나씩 → 그리기 2번.

const N := 20
const REST := 2.1            ## 늘어뜨린 길이(m)
const LINK := 0.17
const GATE := "res://assets/env/gk_gate.glb"

var view: EnemyView
var world: World
var fx: CombatFx
var _ropes: Array[Dictionary] = []
var _slab: Node3D
var _slab_t := -1.0
var _slab_yaw := 0.0
var _gate: Node3D
var _lamp: OmniLight3D
var _acc := 0.0
static var _link: ArrayMesh


func setup(v: EnemyView, w: World, combat: CombatFx) -> void:
	view = v
	world = w
	fx = combat
	for side: String in ["l", "r"]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _link_mesh()
		mm.instance_count = 64
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = CharacterModel._gk_mat("gk_iron")
		mi.custom_aabb = AABB(Vector3(-12, -1, -12), Vector3(24, 9, 24))
		add_child(mi)
		_ropes.append({"bone": v.model.skeleton.find_bone("lowerarm_" + side), "hand": v.model.skeleton.find_bone("hand_" + side),
			"mi": mi, "p": PackedVector3Array(), "q": PackedVector3Array(), "len": REST})
	if v.enemy.manner != null and v.enemy.manner.post != Vector2.INF:
		var at := v.enemy.manner.post
		var out := (v.enemy.home - at).normalized()
		_gate = CharacterModel.gk_model(GATE)
		_gate.position = Vector3(at.x - out.x * 0.9, 0.0, at.y - out.y * 0.9)
		_gate.rotation.y = atan2(out.x, out.y)
		add_child(_gate)
		var moss := OmniLight3D.new()   # 문 앞을 적시는 식은 룬 빛: 멀리서도 문이 문으로 읽히게
		moss.light_color = Color(0.72, 0.86, 0.84)
		moss.light_energy = 3.0
		moss.omni_range = 8.5
		moss.shadow_enabled = false
		moss.position = Vector3(at.x + out.x * 3.4, 4.6, at.y + out.y * 3.4)
		add_child(moss)
	# 어두운 납골당에서 거인이 검은 덩어리로 묻혔다 → 머리 앞 위에서 비추는 식은 룬 빛 하나(그림자 없음)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(0.9, 0.94, 0.95)
	_lamp.light_energy = 8.0
	_lamp.omni_range = 13.0
	_lamp.omni_attenuation = 1.1
	_lamp.shadow_enabled = false
	add_child(_lamp)


static func _link_mesh() -> ArrayMesh:
	if _link == null:
		var t := TorusMesh.new()
		t.inner_radius = 0.05
		t.outer_radius = 0.1
		t.rings = 8
		t.ring_segments = 5
		var st := SurfaceTool.new()
		st.append_from(t, 0, Transform3D(Basis.IDENTITY.scaled(Vector3(1.45, 1.0, 1.0)), Vector3.ZERO))
		_link = st.commit()
	return _link


func on_event(e: Dictionary) -> void:
	match e["kind"]:
		&"slab_drop":
			var p: Vector2 = e["pos"]
			if view.model.relic != null:
				view.model.relic.visible = false
			if _slab == null:
				_slab = CharacterModel.gk_model(CharacterModel.GK_SLAB)
				_slab.scale = Vector3.ONE * view.scale_k
				add_child(_slab)
			_slab.position = Vector3(p.x, 0.0, p.y)
			_slab_yaw = -float(e["yaw"]) + PI * 0.5
			_slab_t = 0.0
		&"arena_reset":
			if _slab != null:
				_slab.queue_free()
				_slab = null
			if view.model.relic != null:
				view.model.relic.visible = true


func _process(delta: float) -> void:
	if not is_instance_valid(view) or view.enemy == null:
		return
	var p := view.global_position
	var f := Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y)
	_lamp.position = p + Vector3(0.0, 5.6, 0.0) + f * 2.4 + Vector3(1.2, 0.0, 1.2)
	if _slab != null and _slab_t >= 0.0:   # 등에서 미끄러져 뒤로 눕는다
		_slab_t += delta
		var u := clampf(_slab_t / 0.34, 0.0, 1.0)
		u = u * u
		var tilt := lerpf(0.25, -PI * 0.5, u) if _slab_t < 0.34 else -PI * 0.5 + 0.07 * exp(-(_slab_t - 0.34) * 9.0) * absf(sin((_slab_t - 0.34) * 22.0))
		_slab.basis = (Basis(Vector3.UP, _slab_yaw) * Basis(Vector3.RIGHT, tilt)).scaled(Vector3.ONE * view.scale_k)
		_slab.position.y = lerpf(1.9, 0.62, u)
	if not view.visible:
		return
	_acc = minf(_acc + delta, 0.1)
	while _acc >= 1.0 / 60.0:
		_acc -= 1.0 / 60.0
		for i in 2:
			_step(i, 1.0 / 60.0)
	for i in 2:
		_draw(i)


func _wrist(r: Dictionary) -> Vector3:
	var sk := view.model.skeleton
	var a := sk.global_transform * sk.get_bone_global_pose(int(r["bone"])).origin
	var b := sk.global_transform * sk.get_bone_global_pose(int(r["hand"])).origin
	return a.lerp(b, 0.86)


## 후려치기의 줄: [몸에서 닿는 거리, 각(도, 앞 = 0), 끝 높이, 얼마나 끌고 가나(0~1)]. t = 기술 시간.
func _lash(t: float) -> Array:
	if t < 1.12:
		return [2.6 + 0.8 * smoothstep(0.3, 0.8, t), 0.0, 0.0, 0.0]
	if t < 1.36:
		var u := (t - 1.12) / 0.24
		return [lerpf(4.5, 9.0, u), 0.0, 6.5 * (1.0 - u * u), smoothstep(0.0, 0.5, u)]
	if t < 1.9:
		return [9.0, 0.0, 0.08, 1.0]
	if t < 2.28:
		var u := smoothstep(1.9, 2.28, t)
		return [lerpf(9.0, 6.0, u), 62.0 * u, 0.1 + 0.5 * u, 1.0]
	if t < 2.78:
		return [6.0, lerpf(62.0, -66.0, smoothstep(2.3, 2.74, t)), 0.6, 1.0]
	return [lerpf(6.0, 2.4, smoothstep(2.78, 3.3, t)), -66.0, 0.2, 1.0 - smoothstep(2.78, 3.2, t)]


func _step(i: int, dt: float) -> void:
	var r := _ropes[i]
	var pts: PackedVector3Array = r["p"]
	var old: PackedVector3Array = r["q"]
	var top := _wrist(r)
	if pts.is_empty() or pts[0].distance_to(top) > 6.0:
		pts.resize(N)
		old.resize(N)
		for k in N:
			pts[k] = top + Vector3.DOWN * REST * k / (N - 1)
			old[k] = pts[k]
	var e := view.enemy
	var want := REST if i == 1 else REST * 0.8
	var pull := 0.0
	var tip := Vector3.ZERO
	var bulge := 0.0
	if i == 1 and e.state == Enemy.State.MOVE and str(e.move.get("id", "")) == "gk_chain":
		var L := _lash(e.state_t / maxf(e.tempo, 0.01))
		want = maxf(float(L[0]), REST)
		pull = float(L[3])
		var d := Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y - deg_to_rad(float(L[1])))
		tip = view.global_position + d * float(L[0]) + Vector3.UP * float(L[2])
		bulge = 1.6 * (float(L[2]) / 6.5)
	r["len"] = lerpf(float(r["len"]), want, 0.35)
	var seg := float(r["len"]) / (N - 1)
	for k in range(1, N):
		var v := (pts[k] - old[k]) * 0.965
		old[k] = pts[k]
		pts[k] += v + Vector3.DOWN * 16.0 * dt * dt
	for it in 7:
		pts[0] = top
		for k in N - 1:
			var d := pts[k + 1] - pts[k]
			var l := maxf(d.length(), 1e-4)
			var c := d * ((l - seg) / l)
			if k == 0:
				pts[k + 1] -= c
			else:
				pts[k] += c * 0.5
				pts[k + 1] -= c * 0.5
	for k in range(1, N):
		if pull > 0.0:
			var u := float(k) / (N - 1)
			var g := top.lerp(tip, u)
			g.y = lerpf(top.y, tip.y, minf(u * 2.6, 1.0)) if bulge == 0.0 else g.y + sin(u * PI) * bulge
			pts[k] = pts[k].lerp(g, pull * 0.6)
		if pts[k].y < 0.07:
			pts[k].y = 0.07
			old[k] = old[k].lerp(pts[k], 0.35)   # 바닥에 끌림
	r["p"] = pts
	r["q"] = old


func _draw(i: int) -> void:
	var r := _ropes[i]
	var pts: PackedVector3Array = r["p"]
	if pts.is_empty():
		return
	var mi := r["mi"] as MultiMeshInstance3D
	mi.position = view.global_position
	var mm := mi.multimesh
	var n := mini(int(float(r["len"]) / LINK), mm.instance_count)
	mm.visible_instance_count = n
	for k in n:
		var f := (float(k) + 0.5) / float(n) * (N - 1)
		var j := mini(int(f), N - 2)
		var a := pts[j]
		var b := pts[j + 1]
		var x := (b - a).normalized() if a.distance_squared_to(b) > 1e-8 else Vector3.DOWN
		var side := x.cross(Vector3.UP if absf(x.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := side.cross(x)
		if k % 2 == 1:
			var s := side
			side = up
			up = -s
		mm.set_instance_transform(k, Transform3D(Basis(x, up, side), a.lerp(b, f - j) - mi.position))
