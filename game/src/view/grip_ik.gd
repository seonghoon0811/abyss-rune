class_name GripIK
extends SkeletonModifier3D
## 대검 두 손 쥐기(아트 규칙 8-3: "두 손을 모아 같은 손잡이를 쥠"): 동작이 끝난 뼈 자세 위에서 왼팔을 다시 굽혀
## 왼손을 오른손 바로 아래 손잡이에 붙인다. 참고작(POE·디아블로4)도 두손 무기는 오른손에 붙이고 왼손은 IK로 쥔다.
##  1) 오른손 뼈 자세 → 손잡이 축(칼날 방향)·주먹 방향을 구한다(쉬는 자세의 손가락 위치로 미리 계산)
##  2) 왼손 목표 = 오른손 손바닥에서 손잡이를 따라 SPACING m 아래, 방향은 두 손 주먹이 같은 쪽을 보게
##  3) 두 뼈 IK(위팔·아래팔, 코사인 법칙): 팔꿈치는 동작이 굽힌 쪽(극 방향)을 그대로 따른다 → 동작의 느낌 유지
##  4) 손가락: 왼손은 오른손 손가락 굽힘을 그대로 따라 쥔다(같은 뼈대의 좌우 축이 거울이라 지역 회전이 같으면 거울 자세)
## 영향(influence)은 CharacterModel이 동작마다 0~1로 섞는다(구르기·쓰러짐 같은 동작은 왼손을 놓음).
## 계산은 뼈 몇 개의 행렬 곱뿐이라 프레임마다 돌려도 가볍다.

const SPACING := 0.1   ## 두 손바닥 가운데 사이 거리(m) — 손 한 개 폭

var _upper := -1
var _lower := -1
var _hand_l := -1
var _hand_r := -1
var _fingers: Array[Vector2i] = []   ## (오른쪽 뼈, 왼쪽 뼈) 손가락 짝
## 오른손 지역 좌표의 손잡이 틀: 칼날 방향 · 주먹(손가락) 방향 · 손바닥 점
var _r_blade := Vector3.UP
var _r_width := Vector3.FORWARD
var _r_palm := Vector3.ZERO
## 왼손 지역 좌표의 같은 틀
var _l_blade := Vector3.UP
var _l_width := Vector3.FORWARD
var _l_palm := Vector3.ZERO


## 뼈 번호와 두 손의 쥐는 틀을 쉬는 자세에서 구한다. 실패하면 false(그 몸에는 붙이지 않음).
func setup(skel: Skeleton3D) -> bool:
	_upper = skel.find_bone("upperarm_l")
	_lower = skel.find_bone("lowerarm_l")
	_hand_l = skel.find_bone("hand_l")
	_hand_r = skel.find_bone("hand_r")
	if mini(mini(_upper, _lower), mini(_hand_l, _hand_r)) < 0:
		return false
	var r := grip_frame(skel, "r")
	_r_blade = r[0]
	_r_width = r[1]
	_r_palm = r[2]
	var l := grip_frame(skel, "l")
	_l_blade = l[0]
	_l_width = l[1]
	_l_palm = l[2]
	_fingers.clear()
	for f: String in ["index", "middle", "ring", "pinky", "thumb"]:
		for k in range(1, 4):
			var br := skel.find_bone("%s_%02d_r" % [f, k])
			var bl := skel.find_bone("%s_%02d_l" % [f, k])
			if br >= 0 and bl >= 0:
				_fingers.append(Vector2i(br, bl))
	return true


## 손(side = "r"/"l") 지역 좌표의 쥐는 틀 [칼날 방향, 주먹 방향, 손바닥 점].
## 칼날은 새끼 → 검지 쪽으로 나오고, 주먹(손가락) 방향은 칼날에 수직. CharacterModel의 대검 붙이기와 같은 계산.
static func grip_frame(skel: Skeleton3D, side: String) -> Array:
	var hand := skel.find_bone("hand_" + side)
	var inv := skel.get_bone_global_rest(hand).affine_inverse()
	var p_index := inv * skel.get_bone_global_rest(skel.find_bone("index_01_" + side)).origin
	var p_pinky := inv * skel.get_bone_global_rest(skel.find_bone("pinky_01_" + side)).origin
	var p_middle := inv * skel.get_bone_global_rest(skel.find_bone("middle_01_" + side)).origin
	var blade := (p_index - p_pinky).normalized()
	var finger := p_middle.normalized()
	var width := (finger - blade * finger.dot(blade)).normalized()
	var flat := width.cross(blade).normalized()
	var palm := p_middle * 0.62 - flat * 0.035
	return [blade, width, palm]


func _process_modification() -> void:
	var skel := get_skeleton()
	if skel == null or _upper < 0:
		return
	var r := skel.get_bone_global_pose(_hand_r)
	var w_blade := (r.basis * _r_blade).normalized()
	var w_width := (r.basis * _r_width).normalized()
	w_width = (w_width - w_blade * w_width.dot(w_blade)).normalized()
	var w_flat := w_width.cross(w_blade)
	var grip := r * _r_palm - w_blade * SPACING
	# 왼손 방향: 왼손 틀(주먹·칼날·손바닥 법선)을 세계 틀에 맞춘다. 왼손은 거울 손이라 손바닥이 반대쪽을 본다
	var l_flat := _l_width.cross(_l_blade)
	var hand_basis := Basis(w_width, w_blade, w_flat) * Basis(_l_width, _l_blade, l_flat).inverse()
	hand_basis = hand_basis.orthonormalized()
	var target := grip - hand_basis * _l_palm
	_solve_arm(skel, target, hand_basis)
	for pair: Vector2i in _fingers:
		skel.set_bone_pose_rotation(pair.y, skel.get_bone_pose_rotation(pair.x))


## 두 뼈 IK: 어깨(위팔 시작)는 그대로, 팔꿈치는 동작이 굽힌 평면 안에서 코사인 법칙으로, 손목은 목표 점에.
func _solve_arm(skel: Skeleton3D, target: Vector3, hand_basis: Basis) -> void:
	var ga := skel.get_bone_global_pose(_upper)
	var gb := skel.get_bone_global_pose(_lower)
	var gc := skel.get_bone_global_pose(_hand_l)
	var pa := ga.origin
	var pb := gb.origin
	var pc := gc.origin
	var lab := pa.distance_to(pb)
	var lbc := pb.distance_to(pc)
	var to_t := target - pa
	var d := clampf(to_t.length(), absf(lab - lbc) + 0.001, lab + lbc - 0.001)
	var dir := to_t.normalized()
	var t := pa + dir * d
	# 극 방향 = 지금 팔꿈치가 목표선에서 벗어난 쪽(동작의 팔 굽힘을 유지). 거의 펴져 있으면 아래·바깥쪽
	var pole := (pb - pa) - dir * (pb - pa).dot(dir)
	if pole.length_squared() < 1e-6:
		pole = Vector3(0.3, -1.0, 0.0) - dir * Vector3(0.3, -1.0, 0.0).dot(dir)
	pole = pole.normalized()
	var cos_a := clampf((lab * lab + d * d - lbc * lbc) / (2.0 * lab * d), -1.0, 1.0)
	var elbow := pa + dir * (cos_a * lab) + pole * (sqrt(1.0 - cos_a * cos_a) * lab)
	var rot_a := Quaternion((pb - pa).normalized(), (elbow - pa).normalized())
	skel.set_bone_global_pose(_upper, Transform3D(Basis(rot_a) * ga.basis, pa))
	var bc := Basis(rot_a) * (pc - pb)
	var rot_b := Quaternion(bc.normalized(), (t - elbow).normalized())
	skel.set_bone_global_pose(_lower, Transform3D(Basis(rot_b) * Basis(rot_a) * gb.basis, elbow))
	skel.set_bone_global_pose(_hand_l, Transform3D(hand_basis.scaled_local(gc.basis.get_scale()), t))
