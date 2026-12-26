class_name SkirtDrape
extends SkeletonModifier3D
## 드리운 천(치마·긴 외투·앞치마)을 움직이는 층(12-23). 뼈는 tools/assets/rig_cloth.py가 심는다(skirt_<줄>_1·2·end, 부모 pelvis).
## 예전엔 천이 종아리 뼈에 붙어 걸으면 자루처럼 뒤로 들리고, 꿇으면 다리 모양으로 말렸다.
##  1) 천은 아래로 드리운다(발걸음과 몸놀림에 조금 늦게 따라온다 — sway).
##  2) 다리가 천보다 바깥으로 나오면 그 다리가 천을 밀어낸다(앉으면 허벅지 위로 덮이고 무릎에서 다시 떨어진다).
##  3) 땅에 닿으면 바깥으로 눕는다.
## 뼈대 좌표: 위 +Y, 앞 +Z, 왼쪽 +X. 뼈의 +Y = 천이 내려가는 쪽.

const THIGH_R := 0.125    ## 다리 살 + 바지 두께(m)
const KNEE_R := 0.115
const ANKLE_R := 0.10
const CALF_R := 0.10      ## 땅에 누운 종아리 위로 천이 얹히는 높이
const BACK_R := 0.06      ## 뒷줄에 더하는 종아리 살 두께: 뼈 뒤로 불룩한 만큼(12-24, 걸을 때 외투 뒤로 장화가 비침)
const SEAT_UP := 0.035    ## 땅바닥에 앉을 때 몸을 드는 높이
const LYING_R := 0.085    ## 땅에 붙은 다리 위로 천이 지나는 높이
const FLOOR_Y := 0.035    ## 천 끝이 내려갈 수 있는 가장 낮은 높이
const RELEASE := 9.0      ## 다리가 빠진 뒤 천이 내려앉는 빠르기(1/초)
const SWAY_K := 60.0      ## 늦게 따라오기: 되돌리는 힘·잦아드는 힘
const SWAY_C := 9.0
const SWAY_MAX := 0.35

var _pelvis := -1
var _leg := PackedInt32Array()      ## thigh_l, calf_l, foot_l, thigh_r, calf_r, foot_r
var _b1 := PackedInt32Array()
var _b2 := PackedInt32Array()       ## 없으면 -1(짧은 천)
var _at := PackedVector3Array()     ## 골반 기준 첫 마디 자리
var _out := PackedVector3Array()    ## 골반 기준 바깥 방향
var _d1 := PackedVector3Array()     ## 골반 기준 쉬는 방향(1·2 마디)
var _d2 := PackedVector3Array()
var _r1: Array[Quaternion] = []     ## 골반 기준 쉬는 회전
var _r2: Array[Quaternion] = []
var _l1 := PackedFloat32Array()
var _l2 := PackedFloat32Array()
var _cut := PackedFloat32Array()    ## 줄마다 남은 자락 길이(1 = 그대로)
var _wl := PackedFloat32Array()     ## 왼다리 몫(1 = 왼쪽 줄)
var _m := PackedFloat32Array()      ## 밀림 기억: 줄마다 [왼1, 오른1, 왼2, 오른2]
var _sway := Vector3.ZERO
var _sway_v := Vector3.ZERO
var _last := Vector3.INF
var _last_yaw := 0.0
var _rest_pelvis_q := Quaternion.IDENTITY


func setup(skel: Skeleton3D) -> bool:
	_pelvis = skel.find_bone("pelvis")
	if _pelvis < 0 or skel.find_bone("skirt_0_1") < 0:
		return false
	for n: String in ["thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]:
		_leg.append(skel.find_bone(n))
	var pr := skel.get_bone_global_rest(_pelvis)
	var inv := pr.affine_inverse()
	_rest_pelvis_q = pr.basis.get_rotation_quaternion()
	var i := 0
	while skel.find_bone("skirt_%d_1" % i) >= 0:
		var a := skel.find_bone("skirt_%d_1" % i)
		var b := skel.find_bone("skirt_%d_2" % i)
		var ga := skel.get_bone_global_rest(a)
		var gb := skel.get_bone_global_rest(b) if b >= 0 else ga
		var ge := skel.get_bone_global_rest(skel.find_bone("skirt_%d_end" % i))
		var tail := gb.origin if b >= 0 else ge.origin
		_b1.append(a)
		_b2.append(b)
		_at.append(inv * ga.origin)
		var o := Vector3(ga.origin.x, 0.0, ga.origin.z - pr.origin.z)
		var flat := Vector3(tail.x, 0.0, tail.z - pr.origin.z).normalized()
		o = flat if o.length() < 0.02 else o.normalized()
		_out.append(o)
		_d1.append((tail - ga.origin).normalized())
		_d2.append((ge.origin - gb.origin).normalized())
		_l1.append((tail - ga.origin).length())
		_l2.append((ge.origin - gb.origin).length() if b >= 0 else 0.0)
		_r1.append(ga.basis.get_rotation_quaternion())
		_r2.append(gb.basis.get_rotation_quaternion())
		_wl.append(smoothstep(-0.75, 0.75, o.x))
		_cut.append(1.0)
		i += 1
	_m.resize(i * 4)
	return true


## 이름 있는 사람마다 다른 자락(g1.3.566, balance named.foes.*.build). 같은 옷을 여럿이 나눠 입으면 멀리서 다 같은 치마로 보였다.
##  hem = 쪽마다 남은 길이 [앞, 왼, 뒤, 오른](1 = 그대로), flare = 바깥으로 벌어진 각(도, -면 몸에 붙음).
func set_hem(hem: Array, flare: float) -> void:
	for i in _b1.size():
		var o := _out[i]
		var front := maxf(o.z, 0.0)
		var back := maxf(-o.z, 0.0)
		var left := maxf(o.x, 0.0)
		var right := maxf(-o.x, 0.0)
		_cut[i] = (float(hem[0]) * front * front + float(hem[1]) * left * left + float(hem[2]) * back * back + float(hem[3]) * right * right) / maxf(o.length_squared(), 0.001)
		_l1[i] *= _cut[i]
		_l2[i] *= _cut[i]
		var turn := Quaternion(Vector3.UP.cross(o).normalized(), -deg_to_rad(flare))   # 위아래 축에서 바깥 쪽으로
		_d1[i] = turn * _d1[i]
		_d2[i] = turn * _d2[i]
		_r1[i] = turn * _r1[i]
		_r2[i] = turn * _r2[i]


## 순간 이동 뒤에 흔들림을 지운다.
func still() -> void:
	_last = Vector3.INF
	_sway = Vector3.ZERO
	_sway_v = Vector3.ZERO


func _process_modification_with_delta(delta: float) -> void:
	var skel := get_skeleton()
	if skel == null or _pelvis < 0:
		return
	var gp := skel.get_bone_global_pose(_pelvis)
	var up := SEAT_UP * smoothstep(0.28, 0.16, gp.origin.y)
	if up > 0.0:      # 땅바닥에 앉으면 엉덩이 밑의 천이 땅속으로 들어가 구멍처럼 비쳤다
		var par := skel.get_bone_parent(_pelvis)
		var lift := (skel.get_bone_global_pose(par).basis if par >= 0 else Basis.IDENTITY).inverse() * Vector3(0.0, up, 0.0)
		skel.set_bone_pose_position(_pelvis, skel.get_bone_pose_position(_pelvis) + lift)
		gp = skel.get_bone_global_pose(_pelvis)
	var dt := clampf(delta, 0.0, 0.05)
	_tick_sway(skel, dt)
	var pq := gp.basis.get_rotation_quaternion() * _rest_pelvis_q.inverse()   # 쉬는 몸 → 지금 골반
	# 천이 드리우는 방향은 골반의 기울임을 따르지 않는다: 몸이 도는 만큼만(위아래 축)
	var fwd := pq * Vector3.BACK
	var yaw := Quaternion(Vector3.UP, atan2(fwd.x, fwd.z)) if Vector2(fwd.x, fwd.z).length() > 0.2 else Quaternion.IDENTITY
	var p := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	for k in 6:
		p[k] = skel.get_bone_global_pose(_leg[k]).origin
	# 다리가 기운 만큼 돌린 바깥 방향: 뒤로 접힌 종아리는 뒤가 아니라 위에서 천이 덮어야 한다
	var tilt: Array[Quaternion] = []
	for k: int in [0, 1, 3, 4]:
		tilt.append(_lean((p[k + 1] as Vector3) - p[k]))
	var keep := exp(-dt * RELEASE)
	var down := smoothstep(0.28, 0.16, gp.origin.y - up)      # 땅바닥에 앉은 만큼
	var gpq := gp.basis.get_rotation_quaternion()
	for i in _b1.size():
		var root := gp * _at[i]
		var n := yaw * _out[i]
		var hang := (yaw * _d1[i] + _sway * 0.7).normalized()
		var wl := _wl[i]
		var back := BACK_R if _out[i].z < -0.5 else 0.0
		var shin_r := ANKLE_R + back
		var far := 0.2 if _out[i].z < -0.5 else 0.5
		var bunch := lerpf(1.0, lerpf(0.5, 0.85, smoothstep(-0.2, 0.6, _out[i].z)), down)   # 깔고 앉은 뒷자락은 접혀 모인다(고무보트처럼 둥글게 퍼졌다)
		var l1 := _l1[i] * bunch
		var reach := minf(l1 / maxf((p[1] as Vector3).distance_to(p[0]), 0.1), 1.0)
		var r := lerpf(lerpf(THIGH_R, KNEE_R + back, reach), LYING_R, down)
		shin_r = lerpf(shin_r, LYING_R, down)
		var d1 := _push(i * 4, root, hang, n, l1, (p[0] as Vector3).lerp(p[1], reach) + tilt[0] * n * r,
				(p[3] as Vector3).lerp(p[4], reach) + tilt[2] * n * r, wl, keep, 1.0, far)
		d1 = _floor(root, d1, n, l1)
		d1 = _over(root, d1, n, l1, p[1], p[2], smoothstep(0.0, 0.5, wl))
		d1 = _over(root, d1, n, l1, p[4], p[5], smoothstep(0.0, 0.5, 1.0 - wl))
		var q1 := Quaternion(yaw * _d1[i], d1) * yaw * _r1[i]
		skel.set_bone_pose_rotation(_b1[i], gpq.inverse() * q1)
		skel.set_bone_pose_scale(_b1[i], Vector3(1.0, bunch * _cut[i], 1.0))
		if _b2[i] < 0:
			continue
		var knee := root + d1 * l1
		hang = (yaw * _d2[i] + _sway).normalized()
		var l2 := _l2[i]
		var d2 := _push(i * 4 + 2, knee, hang, n, l2, _shin(p[1], p[2], l2) + tilt[1] * n * shin_r,
				_shin(p[4], p[5], l2) + tilt[3] * n * shin_r, wl, keep, 1.0, far)
		# 앉은 자리 뒤처럼 천이 남으면: 조금 눕고, 그래도 남는 길이는 접힌다(뼈 길이를 줄임)
		var room := (knee.y - FLOOR_Y) / l2
		var fold := 1.0
		if -d2.y > room:
			d2 = (d2 + n * 0.35).normalized()
			fold = clampf(room / maxf(-d2.y, 0.05), 0.3, 1.0)
			# 땅바닥에 앉으면 첫 마디 끝이 이미 땅이다: 남은 자락은 바깥으로 눕는다(땅속으로 꺼져 엉덩이 뒤에 구멍 난 고리로 보였다)
			var lie := smoothstep(0.35, 0.1, room)
			if lie > 0.0:
				d2 = (d2 * (1.0 - lie) + Vector3(n.x, 0.03, n.z) * lie).normalized()
				fold = lerpf(fold, 0.45, lie)
		fold = lerpf(fold, minf(fold, 0.6), down) / bunch
		skel.set_bone_pose_scale(_b2[i], Vector3(1.0, fold, 1.0))
		var q2 := Quaternion(yaw * _d2[i], d2) * yaw * _r2[i]
		skel.set_bone_pose_rotation(_b2[i], q1.inverse() * q2)


static func _lean(bone: Vector3) -> Quaternion:
	var d := bone.normalized()
	return Quaternion.IDENTITY if d.y > 0.95 or d == Vector3.ZERO else Quaternion(Vector3.DOWN, d)


static func _shin(knee: Vector3, foot: Vector3, l: float) -> Vector3:
	return knee.lerp(foot, minf(l / maxf(knee.distance_to(foot), 0.1), 1.0))


## 드리운 방향 hang에서, 두 다리가 천 끝보다 바깥(n)으로 나온 만큼 그 다리 쪽으로 돌린다.
func _push(mi: int, root: Vector3, hang: Vector3, n: Vector3, l: float, sl: Vector3, sr: Vector3, wl: float, keep: float, k: float, far: float) -> Vector3:
	var tip := root + hang * l
	var ml := maxf(smoothstep(-0.02, 0.05, (sl - tip).dot(n)), _m[mi] * keep)
	var mr := maxf(smoothstep(-0.02, 0.05, (sr - tip).dot(n)), _m[mi + 1] * keep)
	_m[mi] = ml
	_m[mi + 1] = mr
	if ml + mr < 1e-3:
		return hang
	# 한가운데 줄(앞·뒤)은 나온 다리를 온전히 따른다(반만 따르면 뛸 때 뒤로 접힌 종아리가 천을 뚫고 나온다)
	# 뒷줄은 건너편 다리도 거의 다 따른다: 뒤로 뻗은 발은 몸 한가운데로 모여 두 뒷줄 사이로 장화가 비쳤다(12-24). far = 온전히 따르는 문턱
	ml *= smoothstep(0.0, far, wl) * k
	mr *= smoothstep(0.0, far, 1.0 - wl) * k
	var both := maxf(ml + mr, 1.0)
	ml /= both
	mr /= both
	return (hang * (1.0 - ml - mr) + (sl - root).normalized() * ml + (sr - root).normalized() * mr).normalized()


static func _floor(root: Vector3, d: Vector3, n: Vector3, l: float) -> Vector3:
	var low := FLOOR_Y + 0.045 * smoothstep(0.45, 0.2, root.y)      # 누운 천은 안쪽 면이 뼈보다 낮다
	if root.y + d.y * l >= low:
		return d
	var y := clampf((low - root.y) / l, -1.0, 1.0)
	var flat := Vector3(d.x, 0.0, d.z) + n * 0.3
	return flat.normalized() * sqrt(1.0 - y * y) + Vector3(0.0, y, 0.0)


## 꿇어서 땅에 누운 종아리: 그 위로 지나가는 줄은 첫 마디 끝을 종아리 위에 얹는다(12-24, 뒷자락이 종아리를 뚫고 내려가 끝만 발목에 떠 있었다).
static func _over(root: Vector3, d: Vector3, n: Vector3, l: float, knee: Vector3, foot: Vector3, w: float) -> Vector3:
	var shin := Vector3(foot.x - knee.x, 0.0, foot.z - knee.z)
	if w <= 0.0 or knee.y > 0.3 or shin.length() < 0.2:
		return d
	w *= smoothstep(0.1, 0.6, shin.normalized().dot(n)) * smoothstep(0.3, 0.2, knee.y)
	var tip := root + d * l
	var at := clampf((tip - knee).dot(shin) / shin.length_squared(), 0.0, 1.0)
	var top := lerpf(knee.y, foot.y, at) + CALF_R
	if w <= 0.0 or tip.y >= top:
		return d
	var y := clampf((lerpf(tip.y, top, w) - root.y) / l, -1.0, 1.0)
	var flat := Vector3(d.x, 0.0, d.z) + n * 0.3
	return flat.normalized() * sqrt(1.0 - y * y) + Vector3(0.0, y, 0.0)


## 몸이 움직인 만큼 천이 늦게 따라온다(용수철). 뼈대 좌표로 옮긴다.
func _tick_sway(skel: Skeleton3D, dt: float) -> void:
	var t := skel.global_transform
	if _last == Vector3.INF or dt <= 0.0 or _last.distance_to(t.origin) > 1.5:
		_last = t.origin
		_last_yaw = t.basis.get_euler().y
		return
	var v := (t.origin - _last) / dt
	_last = t.origin
	var goal := t.basis.inverse() * (-v * 0.045)
	goal = Vector3(goal.x, 0.0, goal.z).limit_length(SWAY_MAX)
	_sway_v += ((goal - _sway) * SWAY_K - _sway_v * SWAY_C) * dt
	_sway = (_sway + _sway_v * dt).limit_length(SWAY_MAX)
