class_name MotionRig
extends SkeletonModifier3D
## 대검 동작 틀(g1.3.50): 가져온 동작에는 대검 두 손 동작이 없다(UAL·Mesh2Motion은 한손 검·장창) → 대검 자세·기술을
## **열쇠 자세**(data/motions.json)로 직접 짜고, 그 사이를 매끄럽게 이어 뼈에 입힌다(손으로 만든 동작 — 성훈 님 12-15
## 「없는 동작은 직접 제작」).
##   골반: 위치·회전   등뼈 세 마디: 비틀기·숙이기·옆 기울기   목: 몸 비튼 만큼 되돌려 앞을 봄
##   다리: 발 자리(땅 위 x·z·들림·발끝 각)로 두 뼈 IK — 무릎은 발끝 쪽으로   오른손: 손잡이 자리·칼끝 자리·날 방향으로 두 뼈 IK
##   왼손: 뒤의 GripIK가 오른손 아래 손잡이를 쥔다(열쇠 two_hand로 떼기도 함)
##   몸 전체: spin(제자리 돌기)·lift(뛰어오름)는 CharacterModel이 모델 노드에 준다(뼈가 아니라 몸째).
##   spin_rate(°/초) = 계속 도는 기술(회오리) — 되풀이 시간과 상관없이 쌓인다. glow(0~1) = 대검 룬 빛 세기(룬 해방 모으기)
## 좌표 = 뼈대 공간: 위 +Y, 앞 +Z, 캐릭터 왼쪽 +X. 각도는 도(°): 비틀기 + = 왼쪽으로, 숙이기 + = 앞으로, 옆 + = 오른쪽으로.
## follow(0~1) = 손잡이 목표를 가슴 움직임에 실을 비율(서기·달리기는 숨쉬기·들썩임을 따라감, 기술은 0 = 열쇠 그대로).
## weight로 가져온 동작과 섞는다(CharacterModel이 0.08~0.15초에 걸쳐 올리고 내림).

const SPINE_SHARE := [0.4, 0.33, 0.27]
const ANKLE_H := 0.086           ## 발목 뼈 높이(쉬는 자세)
const FIELDS_VEC := ["hips", "hips_rot", "spine", "grip", "tip", "edge", "elbow", "foot_l", "foot_r"]
const FIELDS_NUM := ["spin", "lift", "two_hand", "follow", "legs", "head", "spin_rate", "glow"]

var weight := 0.0
var time := 0.0
var motion: Dictionary = {}      ## MotionLib.get_motion() 결과(keys 정리됨)
var pose: Dictionary = {}        ## 마지막으로 뽑은 자세(CharacterModel이 spin·lift·two_hand를 읽음)
var reach_err := 0.0             ## 손목이 목표에 못 미친 거리(m) — 열쇠를 팔 길이 안에 두었는지 시험·낱장이 본다
## 동작 바꿈 섞기(g1.3.107): 동작이 바뀌는 순간의 자세에서 새 동작으로 xf_len초에 걸쳐 넘어간다.
## 옛 판은 열쇠 자세가 켜진 채 동작을 바꾸면 새 동작 첫 열쇠로 한 프레임에 튀었다(평타 1→2→3타, 스킬 → 평타).
var xf_from: Dictionary = {}
var xf_t := 0.0
var xf_len := 0.0

var _pelvis := -1
var _spine := PackedInt32Array()
var _neck := -1
var _upper := -1
var _lower := -1
var _hand := -1
var _legs: Array[PackedInt32Array] = []     ## [thigh, calf, foot] 왼·오
var _foot_rest: Array[Basis] = []
var _pelvis_rest := Transform3D()
var _spine_rest := Transform3D()
var _r_blade := Vector3.UP
var _r_width := Vector3.FORWARD
var _r_palm := Vector3.ZERO


func setup(skel: Skeleton3D) -> bool:
	_pelvis = skel.find_bone("pelvis")
	_spine.clear()
	for n: String in ["spine_01", "spine_02", "spine_03"]:
		_spine.append(skel.find_bone(n))
	_neck = skel.find_bone("neck_01")
	_upper = skel.find_bone("upperarm_r")
	_lower = skel.find_bone("lowerarm_r")
	_hand = skel.find_bone("hand_r")
	_legs.clear()
	_foot_rest.clear()
	for s: String in ["l", "r"]:
		var leg := PackedInt32Array([skel.find_bone("thigh_" + s), skel.find_bone("calf_" + s), skel.find_bone("foot_" + s)])
		_legs.append(leg)
		_foot_rest.append(skel.get_bone_global_rest(leg[2]).basis)
	for b: int in [_pelvis, _neck, _upper, _lower, _hand] + Array(_spine) + Array(_legs[0]) + Array(_legs[1]):
		if b < 0:
			return false
	_pelvis_rest = skel.get_bone_global_rest(_pelvis)
	_spine_rest = skel.get_bone_global_rest(_spine[2])
	var r := GripIK.grip_frame(skel, "r")
	_r_blade = r[0]
	_r_width = r[1]
	_r_palm = r[2]
	return true


## 동작을 바꾼다(from초부터). 이미 열쇠 자세가 걸려 있으면 지금 자세에서 blend초 동안 섞어 넘어간다.
func set_motion(m: Dictionary, from: float, blend: float) -> void:
	if not pose.is_empty() and weight > 0.5 and blend > 0.0:
		xf_from = pose.duplicate()
		xf_t = 0.0
		xf_len = blend
	else:
		xf_from = {}
	motion = m
	time = from


## 지금 시간의 자세를 뽑는다(열쇠 사이 = 앞뒤 열쇠까지 보는 캣멀롬 곡선 + 구간마다 가속·감속).
static func sample(m: Dictionary, t: float) -> Dictionary:
	var keys: Array = m["keys"]
	var n := keys.size()
	if n == 0:
		return {}
	if n == 1:
		return keys[0]
	var length := float(keys[n - 1]["t"])
	var loop := bool(m.get("loop", false))
	if loop and length > 0.0:
		t = fposmod(t, length)
	t = clampf(t, 0.0, length)
	var i := 0
	while i < n - 2 and float(keys[i + 1]["t"]) <= t:
		i += 1
	var k1: Dictionary = keys[i]
	var k2: Dictionary = keys[i + 1]
	var k0: Dictionary = keys[i - 1] if i > 0 else (keys[n - 2] if loop else k1)
	var k3: Dictionary = keys[i + 2] if i + 2 < n else (keys[1] if loop else k2)
	var span := maxf(float(k2["t"]) - float(k1["t"]), 1e-4)
	var u := _ease(clampf((t - float(k1["t"])) / span, 0.0, 1.0), str(k2.get("ease", "inout")))
	var out := {}
	for f: String in FIELDS_VEC:
		out[f] = _catmull(k0[f], k1[f], k2[f], k3[f], u)
	# 칼끝은 손잡이 기준 방향으로 이어야 원을 그린다(점끼리 곧게 이으면 칼이 짧아졌다 길어진다)
	var d0: Vector3 = (k0["tip"] - k0["grip"])
	var d1: Vector3 = (k1["tip"] - k1["grip"])
	var d2: Vector3 = (k2["tip"] - k2["grip"])
	var d3: Vector3 = (k3["tip"] - k3["grip"])
	var dir := _catmull(d0.normalized(), d1.normalized(), d2.normalized(), d3.normalized(), u)
	if dir.length_squared() < 1e-6:
		dir = d1.normalized().slerp(d2.normalized(), u)
	out["blade"] = dir.normalized()
	for f: String in FIELDS_NUM:
		out[f] = lerpf(float(k1[f]), float(k2[f]), u)
	out["spin"] = _catmull_f(float(k0["spin"]), float(k1["spin"]), float(k2["spin"]), float(k3["spin"]), u)
	out["lift"] = _catmull_f(float(k0["lift"]), float(k1["lift"]), float(k2["lift"]), float(k3["lift"]), u)
	return out


## 두 자세 섞기: 자리·각도는 곧게, 칼 방향은 둥글게, 몸째 돌기는 가까운 쪽으로(한 바퀴 거꾸로 돌지 않게).
static func _mix(a: Dictionary, b: Dictionary, u: float) -> Dictionary:
	var out := b.duplicate()
	for f: String in FIELDS_VEC:
		out[f] = (a[f] as Vector3).lerp(b[f], u)
	var ba := (a["blade"] as Vector3).normalized()
	var bb := (b["blade"] as Vector3).normalized()
	var bl := ba.slerp(bb, u) if absf(ba.dot(bb)) < 0.999 else bb
	out["blade"] = bl.normalized() if bl.length_squared() > 1e-6 else bb
	for f: String in FIELDS_NUM:
		out[f] = lerpf(float(a[f]), float(b[f]), u)
	var s1 := float(b["spin"])
	var s0 := s1 + wrapf(float(a["spin"]) - s1, -180.0, 180.0)
	out["spin"] = lerpf(s0, s1, u)
	out["spin_rate"] = 0.0
	return out


static func _ease(u: float, kind: String) -> float:
	match kind:
		"linear":
			return u
		"in":        # 천천히 출발해 빨라짐(내려치기 직전)
			return u * u * u
		"out":       # 빠르게 나가 천천히 멈춤(휘두른 뒤 따라감)
			return 1.0 - pow(1.0 - u, 3.0)
		"snap":      # 아주 빠른 휘두름(타격 구간) — 거의 곧장
			return 1.0 - pow(1.0 - u, 5.0)
		"hold":
			return 0.0 if u < 1.0 else 1.0
	return u * u * (3.0 - 2.0 * u)


static func _catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, u: float) -> Vector3:
	var u2 := u * u
	var u3 := u2 * u
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u3)


static func _catmull_f(p0: float, p1: float, p2: float, p3: float, u: float) -> float:
	var u2 := u * u
	var u3 := u2 * u
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u3)


func _process_modification() -> void:
	var skel := get_skeleton()
	if skel == null or _pelvis < 0 or motion.is_empty() or weight < 0.001:
		pose = {}
		return
	pose = sample(motion, time)
	# 몸째 돌기는 '지금 각도' 하나로 접는다(되풀이 돌기 spin_rate까지) — 섞기·화면이 같은 값을 쓴다
	pose["spin"] = float(pose["spin"]) + float(pose["spin_rate"]) * time
	pose["spin_rate"] = 0.0
	if not xf_from.is_empty() and xf_t < xf_len:
		pose = _mix(xf_from, pose, smoothstep(0.0, 1.0, xf_t / maxf(xf_len, 1e-4)))
	elif not xf_from.is_empty():
		xf_from = {}
	var w := clampf(weight, 0.0, 1.0)
	var deg := PI / 180.0
	# 1) 골반: 위치(쉬는 자리 + 열쇠)·회전 — 가져온 동작의 골반과 weight만큼 섞음
	#    legs = 1(서서 하는 기술): 골반 = 쉬는 자세 + 열쇠(절대). legs = 0(걷기·달리기 위에 얹는 상체 동작): 가져온 동작 골반 + 열쇠(덧붙임).
	var gp := skel.get_bone_global_pose(_pelvis)
	var hr: Vector3 = pose["hips_rot"] * deg    # (비틀기, 숙이기, 옆) — 등뼈와 같은 약속
	var hb := Basis.from_euler(Vector3(hr.y, hr.x, -hr.z), EULER_ORDER_YXZ)
	var legs := clampf(float(pose["legs"]), 0.0, 1.0)
	var t_abs := Transform3D(hb * _pelvis_rest.basis, _pelvis_rest.origin + (pose["hips"] as Vector3))
	var t_rel := Transform3D(hb * gp.basis, gp.origin + (pose["hips"] as Vector3))
	var tq := Quaternion(t_rel.basis.orthonormalized()).slerp(Quaternion(t_abs.basis.orthonormalized()), legs)
	var pq := Quaternion(gp.basis.orthonormalized()).slerp(tq, w)
	var po := gp.origin.lerp(t_rel.origin.lerp(t_abs.origin, legs), w)
	skel.set_bone_global_pose(_pelvis, Transform3D(Basis(pq).scaled_local(gp.basis.get_scale()), po))
	# 2) 등뼈: 비틀기·숙이기·옆(마디마다 나눠서, 그 마디 자리를 축으로)
	var sp: Vector3 = pose["spine"] * deg * w
	for i in 3:
		var s := float(SPINE_SHARE[i])
		var g := skel.get_bone_global_pose(_spine[i])
		var d := Basis.from_euler(Vector3(sp.y * s, sp.x * s, -sp.z * s), EULER_ORDER_YXZ)
		skel.set_bone_global_pose(_spine[i], Transform3D(d * g.basis, g.origin))
	# 3) 목: 몸을 비튼·숙인 만큼 되돌려 눈은 앞(head = 되돌림 비율)
	var hk := float(pose["head"])
	if hk > 0.0:
		var gn := skel.get_bone_global_pose(_neck)
		var twist := sp.x + hr.x * w
		var bend := sp.y + hr.y * w
		var lean := sp.z + hr.z * w
		var back := Basis.from_euler(Vector3(-bend * hk * 0.6, -twist * hk, lean * hk * 0.5), EULER_ORDER_YXZ)
		skel.set_bone_global_pose(_neck, Transform3D(back * gn.basis, gn.origin))
	# 4) 다리: 발 자리로 두 뼈 IK(legs = 0이면 가져온 동작 다리 그대로 — 달리며 쓰는 기술)
	var lw := float(pose["legs"]) * w
	if lw > 0.001:
		for side in 2:
			var key := "foot_l" if side == 0 else "foot_r"
			var f: Vector3 = pose[key]    # x, 들림, z
			_leg_ik(skel, side, Vector3(f.x, ANKLE_H + f.y, f.z), lw)
	# 5) 오른손: 손잡이 자리 + 칼날 방향 + 날 방향 → 손목 자리·손 회전 → 두 뼈 IK
	# follow = 가슴이 열쇠 자리(쉬는 자세 + 골반 옮김)에서 벗어난 만큼만 손을 옮긴다(숨쉬기·들썩임). 회전은 열쇠가 정한다
	# (가져온 동작의 가슴 기울기까지 따라가면 칼 각도가 동작마다 달라진다 — g1.3.50 첫 낱장에서 칼이 30° 눕음).
	var follow := float(pose["follow"])
	var shift := Vector3.ZERO
	if follow > 0.0:
		var sg := skel.get_bone_global_pose(_spine[2])
		shift = (sg.origin - (_spine_rest.origin + (pose["hips"] as Vector3) * legs)) * follow
	var palm: Vector3 = (pose["grip"] as Vector3) + shift
	var blade := (pose["blade"] as Vector3).normalized()
	var edge: Vector3 = pose["edge"]
	edge = edge - blade * edge.dot(blade)
	if edge.length_squared() < 1e-6:
		edge = Vector3.FORWARD.cross(blade)
	edge = edge.normalized()
	var flat := edge.cross(blade)
	var hand_basis := (Basis(edge, blade, flat) * Basis(_r_width, _r_blade, _r_width.cross(_r_blade)).inverse()).orthonormalized()
	var wrist := palm - hand_basis * _r_palm
	var gh := skel.get_bone_global_pose(_hand)
	var t_pos := gh.origin.lerp(wrist, w)
	var t_rot := Quaternion(gh.basis.orthonormalized()).slerp(Quaternion(hand_basis), w)
	_arm_ik(skel, t_pos, Basis(t_rot), (pose["elbow"] as Vector3).normalized(), w)
	reach_err = skel.get_bone_global_pose(_hand).origin.distance_to(t_pos)


## 다리 두 뼈 IK: 발목을 목표에, 무릎은 앞(발끝 쪽) + 바깥으로. 발은 땅에 평평하게(쉬는 자세 발 회전 그대로 + 무릎 방향만큼 돌림).
func _leg_ik(skel: Skeleton3D, side: int, ankle_target: Vector3, w: float) -> void:
	var leg := _legs[side]
	var ga := skel.get_bone_global_pose(leg[0])
	var gb := skel.get_bone_global_pose(leg[1])
	var gc := skel.get_bone_global_pose(leg[2])
	var target := gc.origin.lerp(ankle_target, w)
	var pa := ga.origin
	var pb := gb.origin
	var pc := gc.origin
	var lab := pa.distance_to(pb)
	var lbc := pb.distance_to(pc)
	var to_t := target - pa
	var d := clampf(to_t.length(), absf(lab - lbc) + 0.001, lab + lbc - 0.001)
	var dir := to_t.normalized()
	var t := pa + dir * d
	# 무릎 = 골반 앞 방향 + 바깥(발이 몸 바깥에 있으면 그쪽으로)
	var gp := skel.get_bone_global_pose(_pelvis)
	var fwd := (gp.basis * (_pelvis_rest.basis.inverse() * Vector3(0, 0, 1))).normalized()
	var out := Vector3(1.0 if side == 0 else -1.0, 0.0, 0.0)
	var foot_fwd := Vector3(target.x - pa.x, 0.0, 0.0) * 0.6 + fwd + out * 0.25
	var pole := foot_fwd - dir * foot_fwd.dot(dir)
	if pole.length_squared() < 1e-6:
		pole = Vector3(0, 0, 1)
	pole = pole.normalized()
	var cos_a := clampf((lab * lab + d * d - lbc * lbc) / (2.0 * lab * d), -1.0, 1.0)
	var knee := pa + dir * (cos_a * lab) + pole * (sqrt(1.0 - cos_a * cos_a) * lab)
	var rot_a := Quaternion((pb - pa).normalized(), (knee - pa).normalized())
	skel.set_bone_global_pose(leg[0], Transform3D(Basis(rot_a) * ga.basis, pa))
	var bc := Basis(rot_a) * (pc - pb)
	var rot_b := Quaternion(bc.normalized(), (t - knee).normalized())
	skel.set_bone_global_pose(leg[1], Transform3D(Basis(rot_b) * Basis(rot_a) * gb.basis, knee))
	# 발: 땅에 평평 — 무릎이 향한 쪽(수평)만큼 쉬는 자세 발을 돌린다
	var kf := Vector3(pole.x, 0.0, pole.z)
	var yaw := atan2(kf.x, kf.z) if kf.length_squared() > 1e-6 else 0.0
	var fb := Basis(Vector3.UP, yaw) * _foot_rest[side]
	var cur := Quaternion(gc.basis.orthonormalized())
	var fq := cur.slerp(Quaternion(fb.orthonormalized()), w)
	skel.set_bone_global_pose(leg[2], Transform3D(Basis(fq).scaled_local(gc.basis.get_scale()), t))


## 오른팔 두 뼈 IK(StanceIK와 같은 풀이). 팔꿈치 쪽 = 열쇠 elbow와 동작이 굽힌 쪽을 weight만큼 섞음.
func _arm_ik(skel: Skeleton3D, target: Vector3, hand_basis: Basis, pole_hint: Vector3, w: float) -> void:
	var ga := skel.get_bone_global_pose(_upper)
	var gb := skel.get_bone_global_pose(_lower)
	var gc := skel.get_bone_global_pose(_hand)
	var pa := ga.origin
	var pb := gb.origin
	var pc := gc.origin
	var lab := pa.distance_to(pb)
	var lbc := pb.distance_to(pc)
	var to_t := target - pa
	var d := clampf(to_t.length(), absf(lab - lbc) + 0.001, lab + lbc - 0.001)
	var dir := to_t.normalized()
	var t := pa + dir * d
	var anim_pole := (pb - pa) - dir * (pb - pa).dot(dir)
	var hint := pole_hint - dir * pole_hint.dot(dir)
	var pole := anim_pole.normalized().lerp(hint.normalized(), w) if anim_pole.length_squared() > 1e-6 else hint
	if pole.length_squared() < 1e-6:
		pole = Vector3(-0.3, -1.0, 0.0)
	pole = (pole - dir * pole.dot(dir)).normalized()
	var cos_a := clampf((lab * lab + d * d - lbc * lbc) / (2.0 * lab * d), -1.0, 1.0)
	var elbow := pa + dir * (cos_a * lab) + pole * (sqrt(1.0 - cos_a * cos_a) * lab)
	var rot_a := Quaternion((pb - pa).normalized(), (elbow - pa).normalized())
	skel.set_bone_global_pose(_upper, Transform3D(Basis(rot_a) * ga.basis, pa))
	var bc := Basis(rot_a) * (pc - pb)
	var rot_b := Quaternion(bc.normalized(), (t - elbow).normalized())
	skel.set_bone_global_pose(_lower, Transform3D(Basis(rot_b) * Basis(rot_a) * gb.basis, elbow))
	skel.set_bone_global_pose(_hand, Transform3D(hand_basis.scaled_local(gc.basis.get_scale()), t))
