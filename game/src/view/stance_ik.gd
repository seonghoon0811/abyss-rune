class_name StanceIK
extends SkeletonModifier3D
## 대검 자세 층(아트 규칙 8-3 「서기 = 대검을 몸 앞에 세워 두 손으로 쥔 자세, 변형 = 어깨에 멘 자세」, 대조표 C-6·G-9).
## 가져온 동작(UAL·Mesh2Motion)에는 대검 서기·어깨에 메고 달리기가 없다 → 동작은 다리·몸통·숨쉬기만 쓰고,
## 오른손(대검이 붙은 손)을 가슴 기준 목표 자리로 옮겨 오른팔을 두 뼈 IK로 다시 굽힌다. 왼손은 뒤의 GripIK가 따라 쥔다.
##  - 서기(carry = 0, g1.3.36): 배꼽 앞에서 두 손으로 손잡이를 쥐고 칼끝이 앞 오른쪽 아래(땅 위 약 10cm)로 내려간 「낮은 겨눔」
##    (g1.3.35까지의 「가운데 겨눔」은 쿼터뷰 위에서 보면 칼이 옆으로 누운 막대처럼 보였다)
##  - 걷기·달리기(carry = 1, g1.3.35): 오른손이 오른 엉덩이 옆에서 대검을 낮게 쥐고 칼끝이 뒤 아래(땅 위 15cm)로 끌리듯 따라옴
##    — 왼손은 놓고 흔든다. (g1.3.34까지의 어깨에 멤은 쿼터뷰에서 칼이 머리 위로 솟은 막대처럼 보였다)
##  - weight: 0 = 동작 그대로(베기·구르기), 1 = 자세 층. CharacterModel이 동작마다 0.12초에 걸쳐 섞는다.
## 목표 자리는 쉬는 자세(뼈대 공간: 위 +Y, 앞 +Z, 캐릭터 왼쪽 +X) 기준으로 적고, 가슴 뼈(spine_03)가 동작으로 움직인
## 만큼(회전 GUARD_FOLLOW 비율 + 위치) 따라 옮긴다 → 숨쉬기·달리기 들썩임·몸 기울임(BodyLean)이 손에도 실린다.
## 계산은 뼈 몇 개의 행렬 곱뿐(프레임마다 GripIK와 같은 비용).

## 서기(낮은 겨눔): 오른 손바닥 자리, 칼날 방향, 주먹(손가락) 방향, 팔꿈치 쪽
const UP_PALM := Vector3(-0.06, 0.98, 0.3)
const UP_BLADE := Vector3(-0.25, -0.5, 0.83)
const UP_FIST := Vector3(0.8, 0.35, 0.3)
const UP_POLE := Vector3(-0.7, -1.0, -0.15)
## 들고 달림(낮게 끌기): 손은 오른 엉덩이 옆 조금 뒤, 팔은 거의 늘어뜨림(가슴 기울임을 덜 따라감)
const CARRY_PALM := Vector3(-0.28, 0.9, -0.1)
const CARRY_BLADE := Vector3(-0.3, -0.6, -0.74)
const CARRY_FIST := Vector3(0.15, -1.0, 0.25)
const CARRY_POLE := Vector3(-0.6, 0.0, -0.8)
## 가슴 회전을 손 목표에 실을 비율(1이면 동작의 가슴 비틀림을 그대로 — 장병기 서기는 몸이 옆으로 틀려 있어 덜 싣고,
## 늘어뜨린 팔은 달리기의 앞 숙임을 덜 따라야 칼끝이 들리지 않는다)
const GUARD_FOLLOW := 0.55
const CARRY_FOLLOW := 0.4
## 들고 달릴 때 칼 든 팔 흔들기(g1.3.382): 달리는 내내 팔이 가슴에 묶여 대검이 막대처럼 굳어 있었다 → 왼발이 앞에 나가면
## 오른손이 앞으로(사람 팔은 반대 발과 함께 흔들린다). 두 발 앞뒤 거리(뼈대 공간 z)를 SWING_FEET로 나눠 −1~1.
const SWING_FEET := 0.8
const SWING_PALM := 0.13    ## 손이 앞뒤로 흔들리는 폭(m, 한쪽)
const SWING_TILT := 0.12    ## 칼날이 함께 끄덕이는 각(라디안, 약 7°): 손이 앞이면 칼끝이 뒤로 처져 들리고, 손이 뒤면 그 0.4만 숙임(칼끝이 땅에 닿지 않게)

var weight := 0.0
var carry := 0.0

var _spine := -1
var _upper := -1
var _lower := -1
var _hand := -1
var _foot_l := -1
var _foot_r := -1
var _spine_rest := Transform3D()
var _r_blade := Vector3.UP
var _r_width := Vector3.FORWARD
var _r_palm := Vector3.ZERO


func setup(skel: Skeleton3D) -> bool:
	_spine = skel.find_bone("spine_03")
	_upper = skel.find_bone("upperarm_r")
	_lower = skel.find_bone("lowerarm_r")
	_hand = skel.find_bone("hand_r")
	_foot_l = skel.find_bone("foot_l")
	_foot_r = skel.find_bone("foot_r")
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
	var s := clampf(carry, 0.0, 1.0)
	var sp := skel.get_bone_global_pose(_spine)
	var chest_rot := Quaternion(sp.basis.orthonormalized() * _spine_rest.basis.orthonormalized().inverse())
	var follow := lerpf(GUARD_FOLLOW, CARRY_FOLLOW, s)
	var rot := Basis(Quaternion.IDENTITY.slerp(chest_rot, follow))
	# 서기 ↔ 들고 달림 사이는 손 자리를 곡선으로(바깥 앞으로 조금 내밀었다가) — 칼이 다리를 지나지 않게
	var palm_rest := UP_PALM.lerp(CARRY_PALM, s) + Vector3(-0.08, 0.0, 0.08) * sin(s * PI)
	var blade_rest := _slerp_dir(UP_BLADE.normalized(), CARRY_BLADE.normalized(), s)
	var sw := swing(skel) * s
	if absf(sw) > 0.001:
		palm_rest += Vector3(0.0, 0.015 * absf(sw), SWING_PALM * sw)
		blade_rest = blade_rest.rotated(Vector3.RIGHT, SWING_TILT * (sw if sw > 0.0 else sw * 0.4))
	var fist_rest := UP_FIST.normalized().slerp(CARRY_FIST.normalized(), s)
	var pole_rest := UP_POLE.normalized().slerp(CARRY_POLE.normalized(), s)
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


## 팔 흔들기 위상(−1~1): 왼발이 오른발보다 앞이면 +(오른팔이 앞으로).
func swing(skel: Skeleton3D) -> float:
	if _foot_l < 0 or _foot_r < 0:
		return 0.0
	var dz := skel.get_bone_global_pose(_foot_l).origin.z - skel.get_bone_global_pose(_foot_r).origin.z
	return clampf(dz / SWING_FEET, -1.0, 1.0)


## 서기(칼끝 앞) ↔ 들고 달림(칼끝 뒤 아래)은 각이 커서, 오른 옆(SWING_MID)을 거쳐 시계추처럼 옮긴다
## (곧장 보간하면 칼이 몸통이나 머리 위를 지난다).
const SWING_MID := Vector3(-0.97, -0.25, 0.0)


static func _slerp_dir(a: Vector3, b: Vector3, t: float) -> Vector3:
	if t < 0.5:
		return a.slerp(SWING_MID.normalized(), t * 2.0).normalized()
	return SWING_MID.normalized().slerp(b, (t - 0.5) * 2.0).normalized()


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
