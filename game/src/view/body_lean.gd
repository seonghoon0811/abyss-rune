class_name BodyLean
extends SkeletonModifier3D
## 움직임의 무게감(보이는 것만 — 조작·규칙은 그대로):
##  1) 방향 바꿀 때 윗몸 먼저: 몸 방향(규칙)은 즉시 돌지만(디아블로·로아식 반응), 그림에서는 골반·다리를 옛 방향 쪽에
##     잠깐 남겨 두고(yaw_lag) 등뼈 세 마디가 그만큼 되돌려 가슴은 새 방향을 본다 → 윗몸이 먼저 돌고 다리가 따라온다.
##  2) 출발·멈춤 기울임(lean_fwd): 속도가 붙을 때 앞으로, 멈출 때 뒤로 잠깐.
##  3) 도는 동안 안쪽 기울임(lean_side): 달리며 꺾을 때 회전 안쪽으로(달리기 선수처럼).
## 값은 CharacterModel이 프레임마다 정한다. 계산은 뼈 4개의 회전 곱뿐이라 가볍다.
## 뼈대(스켈레톤) 좌표: 위 +Y, 앞 +Z, 캐릭터의 왼쪽 +X.

var yaw_lag := 0.0     ## 라디안. +면 다리가 아직 오른쪽(옛 방향)을 보고 있다
var lean_fwd := 0.0    ## 라디안. +면 앞으로
var lean_side := 0.0   ## 라디안. +면 왼쪽으로

var _pelvis := -1
var _spine := PackedInt32Array()
## 등뼈 마디별 나눔(합 1): 아래 마디가 더 많이 되돌린다
const SPINE_SHARE := [0.5, 0.3, 0.2]


func setup(skel: Skeleton3D) -> bool:
	_pelvis = skel.find_bone("pelvis")
	_spine.clear()
	for n: String in ["spine_01", "spine_02", "spine_03"]:
		var b := skel.find_bone(n)
		if b < 0:
			return false
		_spine.append(b)
	return _pelvis >= 0


func _process_modification() -> void:
	var skel := get_skeleton()
	if skel == null or _pelvis < 0:
		return
	if absf(yaw_lag) < 1e-4 and absf(lean_fwd) < 1e-4 and absf(lean_side) < 1e-4:
		return
	var gp := skel.get_bone_global_pose(_pelvis)
	var rp := Basis(Vector3.UP, -yaw_lag) * Basis(Vector3.BACK, -lean_side * 0.25)
	skel.set_bone_global_pose(_pelvis, Transform3D(rp * gp.basis, gp.origin))
	for i in _spine.size():
		var b := _spine[i]
		var share: float = SPINE_SHARE[i]
		var g := skel.get_bone_global_pose(b)
		var r := Basis(Vector3.UP, yaw_lag * share) * Basis(Vector3.RIGHT, lean_fwd * share) \
			* Basis(Vector3.BACK, -lean_side * 0.75 * share)
		skel.set_bone_global_pose(b, Transform3D(r * g.basis, g.origin))
