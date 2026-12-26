class_name BossChain
extends Node3D
## 보스 손목에서 끌리는 끊긴 쇠사슬 한 줄(g1.3.243, 묘역의 문지기 · 모르크). 몸을 따라 끌리고, 후려칠 때는 줄이 되어 뻗는다.
## 점 N개를 거리로 묶은 줄(베를레) + MultiMesh 고리 하나 → 그리기 1번. 판정은 정하지 않는다(balance boss.moves).

const N := 20
const LINK := 0.17

var view: EnemyView
var rest := 2.1                 ## 늘어뜨린 길이(m)
var lash_move := ""             ## 이 기술을 하는 동안 lash가 줄을 끈다
var lash: Callable              ## 기술 시간 → [몸에서 닿는 거리, 각(도, 앞 = 0), 끝 높이, 얼마나 끌고 가나(0~1)]
var _bone := -1
var _hand := -1
var _mi: MultiMeshInstance3D
var _p: PackedVector3Array
var _q: PackedVector3Array
var _len := 0.0
var _acc := 0.0
static var _link: ArrayMesh


func setup(v: EnemyView, side: String, length: float) -> void:
	view = v
	rest = length
	_len = length
	_bone = v.model.skeleton.find_bone("lowerarm_" + side)
	_hand = v.model.skeleton.find_bone("hand_" + side)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _link_mesh()
	mm.instance_count = 64
	mm.visible_instance_count = 0
	_mi = MultiMeshInstance3D.new()
	_mi.multimesh = mm
	_mi.material_override = CharacterModel._gk_mat("gk_iron")
	_mi.custom_aabb = AABB(Vector3(-12, -1, -12), Vector3(24, 9, 24))
	add_child(_mi)


func _process(delta: float) -> void:
	if not is_instance_valid(view) or view.enemy == null or not view.visible:
		return
	_acc = minf(_acc + delta, 0.1)
	while _acc >= 1.0 / 60.0:
		_acc -= 1.0 / 60.0
		_step(1.0 / 60.0)
	_place()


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


func _wrist() -> Vector3:
	var sk := view.model.skeleton
	var a := sk.global_transform * sk.get_bone_global_pose(_bone).origin
	var b := sk.global_transform * sk.get_bone_global_pose(_hand).origin
	return a.lerp(b, 0.86)


func _step(dt: float) -> void:
	var pts := _p
	var old := _q
	var top := _wrist()
	if pts.is_empty() or pts[0].distance_to(top) > 6.0:
		pts.resize(N)
		old.resize(N)
		for k in N:
			pts[k] = top + Vector3.DOWN * rest * k / (N - 1)
			old[k] = pts[k]
	var e := view.enemy
	var want := rest
	var pull := 0.0
	var tip := Vector3.ZERO
	var bulge := 0.0
	if lash.is_valid() and e.state == Enemy.State.MOVE and str(e.move.get("id", "")) == lash_move:
		var L: Array = lash.call(e.state_t / maxf(e.tempo, 0.01))
		want = maxf(float(L[0]), rest)
		pull = float(L[3])
		var d := Vector3.RIGHT.rotated(Vector3.UP, view.rotation.y - deg_to_rad(float(L[1])))
		tip = view.global_position + d * float(L[0]) + Vector3.UP * float(L[2])
		bulge = 1.6 * (float(L[2]) / 6.5)
	_len = lerpf(_len, want, 0.35)
	var seg := _len / (N - 1)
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
	_p = pts
	_q = old


func _place() -> void:
	var pts := _p
	if pts.is_empty():
		return
	_mi.position = view.global_position
	var mm := _mi.multimesh
	var n := mini(int(_len / LINK), mm.instance_count)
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
		mm.set_instance_transform(k, Transform3D(Basis(x, up, side), a.lerp(b, f - j) - _mi.position))
