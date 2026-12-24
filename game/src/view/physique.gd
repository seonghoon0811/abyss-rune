class_name Physique
extends SkeletonModifier3D
## 이름 있는 사람마다 다른 몸집과 버릇 든 자세(g1.3.487). 같은 몸 틀을 여럿이 나눠 써도 키·폭·배·어깨·머리·등 굽음이 저마다 달라
## 멀리서 윤곽만으로 갈린다. 값은 balance named.foes.*.build, 동작을 다 정한 뒤(BodyLean 다음, 발 붙이기 앞)에 얹는다.
## 뼈대 좌표: 위 +Y, 앞 +Z, 캐릭터의 왼쪽 +X.

const HOLD_IN_ATTACK := 0.35   ## 공격하는 동안 남는 자세 몫 — 다 남기면 공격 동작이 모두 굽은 등 하나로 보인다

var hunch := 0.0       ## 라디안. +면 등이 앞으로 굽는다
var side := 0.0        ## 라디안. +면 왼쪽으로 기운다
var chin := 0.0        ## 라디안. +면 고개를 떨군다(0이면 등이 굽어도 앞을 본다)
var cock := 0.0        ## 라디안. +면 고개를 왼쪽으로 꺾는다
var belly := 1.0       ## 배와 허리 굵기 배율
var chest := 1.0       ## 가슴 두께와 폭 배율
var shoulder := 0.0    ## 미터. 어깨를 밖으로(+) 또는 안으로(-)
var shrug := 0.0       ## 미터. 어깨를 위로(+) 또는 처지게(-)
var skull := 1.0       ## 머리 배율
var strike := 0.0      ## 0~1. 공격 중인 정도(BodyLean.strain)

var _spine := PackedInt32Array()
var _arm := PackedInt32Array()
var _neck := -1
var _head := -1
const SHARE := [0.3, 0.35, 0.35]


## 몸집 표 하나를 읽는다. 각은 도, 길이는 미터.
func setup(skel: Skeleton3D, build: Dictionary) -> bool:
	for n: String in ["spine_01", "spine_02", "spine_03"]:
		_spine.append(skel.find_bone(n))
	for n: String in ["clavicle_l", "clavicle_r"]:
		_arm.append(skel.find_bone(n))
	_neck = skel.find_bone("neck_01")
	_head = skel.find_bone("Head")
	hunch = deg_to_rad(float(build.get("hunch", 0.0)))
	side = deg_to_rad(float(build.get("side", 0.0)))
	chin = deg_to_rad(float(build.get("chin", 0.0)))
	cock = deg_to_rad(float(build.get("cock", 0.0)))
	belly = float(build.get("belly", 1.0))
	chest = float(build.get("chest", 1.0))
	shoulder = float(build.get("shoulder", 0.0))
	shrug = float(build.get("shrug", 0.0))
	skull = float(build.get("skull", 1.0))
	return not (-1 in _spine or -1 in _arm or _neck < 0 or _head < 0)


func _process_modification() -> void:
	var skel := get_skeleton()
	if skel == null:
		return
	var k := lerpf(1.0, HOLD_IN_ATTACK, strike)
	for i in _spine.size():
		var g := skel.get_bone_global_pose(_spine[i])
		var r := Basis(Vector3.RIGHT, hunch * k * SHARE[i]) * Basis(Vector3.BACK, -side * k * SHARE[i])
		skel.set_bone_global_pose(_spine[i], Transform3D(r * g.basis, g.origin))
	# 고개는 등과 거꾸로 들어 앞을 보고, 떨군 만큼만 숙인다
	var up := Basis(Vector3.BACK, side * k * 0.5 - cock * k * 0.5) * Basis(Vector3.RIGHT, (chin - hunch) * k * 0.5)
	for b: int in [_neck, _head]:
		var g := skel.get_bone_global_pose(b)
		skel.set_bone_global_pose(b, Transform3D(up * g.basis, g.origin))
	_thicken(skel)


## 굵기는 그 마디의 살만 키운다: 아래 마디의 자리와 크기는 도로 놓아 팔과 머리가 같이 부풀지 않는다.
func _thicken(skel: Skeleton3D) -> void:
	var arms := [skel.get_bone_global_pose(_arm[0]), skel.get_bone_global_pose(_arm[1])]
	var neck := skel.get_bone_global_pose(_neck)
	var s := [skel.get_bone_global_pose(_spine[0]), skel.get_bone_global_pose(_spine[1]), skel.get_bone_global_pose(_spine[2])]
	var fat := [belly, lerpf(belly, chest, 0.5), chest]
	for i in 3:
		var p: Transform3D = s[i]
		skel.set_bone_global_pose(_spine[i], Transform3D(_girth(p.basis, fat[i]), p.origin))
	var across: Vector3 = (arms[0].origin - arms[1].origin).normalized()
	for i in 2:
		var a: Transform3D = arms[i]
		a.origin += across * shoulder * (1.0 if i == 0 else -1.0) + Vector3.UP * shrug
		skel.set_bone_global_pose(_arm[i], a)
	skel.set_bone_global_pose(_neck, neck)
	if not is_equal_approx(skull, 1.0):
		skel.set_bone_pose_scale(_head, Vector3.ONE * skull)


## 등뼈 길이 쪽(뼈의 Y축)은 두고 둘레만 키운다.
static func _girth(b: Basis, k: float) -> Basis:
	return b * Basis.from_scale(Vector3(k, 1.0, k))
