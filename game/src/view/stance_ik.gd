class_name StanceIK
extends SkeletonModifier3D
## 대검 자세 층(아트 규칙 8-3 「서기 = 대검을 몸 앞에 세워 두 손으로 쥔 자세, 변형 = 어깨에 멘 자세」, 대조표 C-6·G-9).
## 가져온 동작(UAL·Mesh2Motion)에는 대검 서기·어깨에 메고 달리기가 없다 → 동작은 다리·몸통·숨쉬기만 쓰고,
## 오른손(대검이 붙은 손)을 가슴 기준 목표 자리로 옮겨 오른팔을 두 뼈 IK로 다시 굽힌다. 왼손은 뒤의 GripIK가 따라 쥔다.
##  - 서기(shoulder = 0): 배꼽 앞에서 두 손으로 손잡이를 쥐고 칼끝이 앞 위(약 30°)로 선 「가운데 겨눔」
##  - 걷기·달리기(shoulder = 1): 오른손이 오른쪽 가슴 앞, 칼날이 오른 어깨에 얹혀 뒤 위로 — 왼손은 놓고 흔든다
##  - weight: 0 = 동작 그대로(베기·구르기), 1 = 자세 층. CharacterModel이 동작마다 0.12초에 걸쳐 섞는다.
## 목표 자리는 쉬는 자세(뼈대 공간: 위 +Y, 앞 +Z, 캐릭터 왼쪽 +X) 기준으로 적고, 가슴 뼈(spine_03)가 동작으로 움직인
## 만큼(회전 GUARD_FOLLOW 비율 + 위치) 따라 옮긴다 → 숨쉬기·달리기 들썩임·몸 기울임(BodyLean)이 손에도 실린다.
## 계산은 뼈 몇 개의 행렬 곱뿐(프레임마다 GripIK와 같은 비용).

## 서기: 오른 손바닥 자리, 칼날 방향, 주먹(손가락) 방향, 팔꿈치 쪽
const UP_PALM := Vector3(-0.06, 1.06, 0.3)
const UP_BLADE := Vector3(-0.2, 0.76, 0.62)
const UP_FIST := Vector3(0.75, 0.0, 0.65)
const UP_POLE := Vector3(-0.7, -1.0, -0.15)
## 어깨에 멤
const SH_PALM := Vector3(-0.17, 1.42, 0.2)
const SH_BLADE := Vector3(-0.08, 0.42, -0.9)
const SH_FIST := Vector3(0.6, 0.55, 0.55)
const SH_POLE := Vector3(-0.35, -1.0, 0.1)
## 가슴 회전을 손 목표에 실을 비율(1이면 동작의 가슴 비틀림을 그대로 — 장병기 서기는 몸이 옆으로 틀려 있어 덜 싣는다)
const GUARD_FOLLOW := 0.55
const SHOULDER_FOLLOW := 0.85

var weight := 0.0
var shoulder := 0.0

var _spine := -1
var _upper := -1
var _lower := -1
var _hand := -1
var _spine_rest := Transform3D()
var _r_blade := Vector3.UP
var _r_width := Vector3.FORWARD
var _r_palm := Vector3.ZERO


func setup(skel: Skeleton3D) -> bool:
	_spine = skel.find_bone("spine_03")
	_upper = skel.find_bone("upperarm_r")
	_lower = skel.find_bone("lowerarm_r")
	_hand = skel.find_bone("hand_r")
	if mini(mini(_spine, _upper), mini(_lower, _hand)) < 0:
		return false
	_spine_rest = skel.get_bone_global_rest(_spine)
	var r := GripIK.grip_frame(skel, "r")
	_r_blade = r[0]
	_r_width = r[1]
	_r_palm = r[2]
	return true


func _process_modification() -> void:
	var skel := get_skeleton()
	if skel == null or _spine < 0 or weight < 0.001:
		return
	var s := clampf(shoulder, 0.0, 1.0)
	var sp := skel.get_bone_global_pose(_spine)
	var chest_rot := Quaternion(sp.basis.orthonormalized() * _spine_rest.basis.orthonormalized().inverse())
	var follow := lerpf(GUARD_FOLLOW, SHOULDER_FOLLOW, s)
	var rot := Basis(Quaternion.IDENTITY.slerp(chest_rot, follow))
	# 서기 → 멤 사이는 손 자리를 곡선으로(앞으로 조금 내밀었다가 어깨로) — 칼이 얼굴을 지나지 않게
	var palm_rest := UP_PALM.lerp(SH_PALM, s) + Vector3(-0.08, 0.0, 0.08) * sin(s * PI)
	var blade_rest := _slerp_dir(UP_BLADE.normalized(), SH_BLADE.normalized(), s)
	var fist_rest := UP_FIST.normalized().slerp(SH_FIST.normalized(), s)
	var pole_rest := UP_POLE.normalized().slerp(SH_POLE.normalized(), s)
	var palm := sp.origin + rot * (palm_rest - _spine_rest.origin)
	var blade := (rot * blade_rest).normalized()
	var fist := rot * fist_rest
	fist = (fist - blade * fist.dot(blade)).normalized()
	var flat := fist.cross(blade)
	var hand_basis := (Basis(fist, blade, flat) * Basis(_r_width, _r_blade, _r_width.cross(_r_blade)).inverse()).orthonormalized()
	var wrist := palm - hand_basis * _r_palm
	# 동작의 손 자세와 섞는다(weight)
	var gh := skel.get_bone_global_pose(_hand)
	var w := clampf(weight, 0.0, 1.0)
	var t_pos := gh.origin.lerp(wrist, w)
	var t_rot := Quaternion(gh.basis.orthonormalized()).slerp(Quaternion(hand_basis), w)
	_solve_arm(skel, t_pos, Basis(t_rot), (rot * pole_rest).normalized(), w)


## 큰 각도도 위로 돌아가게(칼끝이 몸 앞을 지나 위로 → 어깨 뒤로) 위 방향을 거쳐 보간한다.
static func _slerp_dir(a: Vector3, b: Vector3, t: float) -> Vector3:
	if t < 0.5:
		return a.slerp(Vector3.UP, t * 2.0).normalized()
	return Vector3.UP.slerp(b, (t - 0.5) * 2.0).normalized()


## 두 뼈 IK(GripIK와 같은 풀이) — 팔꿈치 쪽은 동작이 굽힌 쪽과 자세 쪽(pole)을 weight만큼 섞는다.
func _solve_arm(skel: Skeleton3D, target: Vector3, hand_basis: Basis, pole_hint: Vector3, w: float) -> void:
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
