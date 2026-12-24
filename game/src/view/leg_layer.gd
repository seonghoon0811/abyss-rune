class_name LegLayer
extends SkeletonModifier3D
## 걸으며·달리며 쏘기 다리(g1.3.403): 기술을 쓰며 걸을 때(규칙 walk_k — 소나기 갈래·광휘의 비…)나 달리며 쏠 때, 윗몸은
## 기술 동작 그대로 겨누고 다리만 가는 쪽으로 달린다. 예전엔 기술 동작의 선 다리째 몸이 미끄러져 갔다.
##  · 앞·옆(앞에서 BACK_IN 안쪽): 직업 달리기(h_run·l_run·b_run)의 다리를 가는 쪽으로 통째로 돌림. 골반은 달리기 고리의 골반(자리·
##    회전)을 그 반만 돌려 쓰고(PELVIS_SHARE, 나머지는 엉덩관절), 등뼈 두 마디가 골반이 바뀐 만큼을 나눠 되돌려 가슴(spine_03)부터
##    위는 기술 자세 그대로 — 어깨·무기는 기술이 겨눈 쪽을 그대로 본다(옆으로 뛰며 쏘는 궁수처럼 허리를 비튼다).
##  · 뒤(BACK_IN 넘게): 뒷걸음 달리기(lg_back, tools/assets/forge/legs_dir.py)를 가는 쪽의 반대로 돌려 — 발끝은 겨눈 쪽을 보고 뒤로 밟는다.
##    앞 ↔ 뒷걸음은 FLIP초에 걸쳐 바꾸고, 문턱을 둘(BACK_IN·BACK_OUT)로 두어 경계에서 깜박이지 않게 한다.
## 걸음 위상은 하나(0 = 왼발 앞볼이 땅에 닿음)를 두 고리가 같이 쓰고, 간 거리만큼 나아가 발이 미끄러지지 않는다(STRIDE).
## 기술 동작이 낮게 웅크린 자세여도 골반 높이는 달리기 높이로(웅크린 채 달릴 수는 없음). 값은 CharacterModel이 프레임마다 정한다.
## 뼈대 좌표: 위 +Y, 앞 +Z, 캐릭터의 왼쪽 +X.

const PATH := "Armature/Skeleton3D:"
const SIDES := ["l", "r"]
const LEG := ["thigh", "calf", "foot", "ball"]
## 고리마다 왼발 앞볼이 땅에 막 닿는 위상(legs_dir.py contact_phase — 멈춤 동작 STOPS와 같은 값)
const PHASE_L := {"h_run": 0.056, "l_run": 0.095, "b_run": 0.909, "lg_back": 0.778, "hx_run": 0.059, "hv_run": 0.059}
const BACK := "lg_back"
const BACK_IN := deg_to_rad(118.0)
const BACK_OUT := deg_to_rad(100.0)
const PELVIS_SHARE := 0.5
const FLIP := 0.14
const SPINE_KEEP := [0.4, 0.75, 1.0]   ## 등뼈 마디마다 기술 자세로 되돌리는 몫(가슴 spine_03 = 1 = 기술 그대로)

var weight := 0.0      ## 0~1
var angle := 0.0       ## 몸 기준 가는 쪽(라디안, 0 = 앞, +면 왼쪽)
var phase := 0.0       ## 걸음 위상(0~1)
var back_k := 0.0      ## 0 = 앞으로 달림, 1 = 뒷걸음

var _fwd: Animation
var _fwd_name := ""
var _back: Animation
var _pelvis := -1
var _pelvis_par := -1
var _spine := PackedInt32Array()
var _bones := {}        ## "thigh_l" → 뼈 번호
var _tracks := {}       ## 동작 이름 → {뼈 이름: [회전 트랙, 자리 트랙]}


func setup(skel: Skeleton3D) -> bool:
	_pelvis = skel.find_bone("pelvis")
	if _pelvis < 0:
		return false
	_pelvis_par = skel.get_bone_parent(_pelvis)
	for n: String in ["spine_01", "spine_02", "spine_03"]:
		var b := skel.find_bone(n)
		if b < 0:
			return false
		_spine.append(b)
	for s: String in SIDES:
		for p: String in LEG:
			var b := skel.find_bone("%s_%s" % [p, s])
			if b < 0:
				return false
			_bones["%s_%s" % [p, s]] = b
	return true


## 앞으로 달리는 고리(직업 달리기)와 뒷걸음 고리.
func set_cycles(fwd_name: String, fwd: Animation, back: Animation) -> void:
	_fwd_name = fwd_name
	_fwd = fwd
	_back = back
	for pair: Array in [[fwd_name, fwd], [BACK, back]]:
		var a: Animation = pair[1]
		if a == null or _tracks.has(pair[0]):
			continue
		var t := {}
		for bn: String in ["pelvis"] + _bones.keys():
			t[bn] = [a.find_track(NodePath(PATH + bn), Animation.TYPE_ROTATION_3D), a.find_track(NodePath(PATH + bn), Animation.TYPE_POSITION_3D)]
		_tracks[pair[0]] = t


func ready_for(fwd_name: String) -> bool:
	return _fwd != null and _back != null and _fwd_name == fwd_name


## 한 프레임 나아감: 간 거리(speed·dt)만큼 위상을 돌리고 앞 ↔ 뒷걸음을 고른다.
## stride_f·stride_b = 그 고리를 1배로 틀 때 몸이 가는 빠르기(m/s, CharacterModel.STRIDE).
func tick(delta: float, speed: float, stride_f: float, stride_b: float) -> void:
	var a := absf(angle)
	var want_back := 1.0 if a > BACK_IN else (0.0 if a < BACK_OUT else (1.0 if back_k > 0.5 else 0.0))
	back_k = move_toward(back_k, want_back, delta / FLIP)
	if _fwd == null or _back == null:
		return
	var per_f := stride_f * _fwd.length     # 한 바퀴에 가는 거리(m)
	var per_b := stride_b * _back.length
	var per := lerpf(per_f, per_b, back_k)
	phase = fposmod(phase + speed * delta / maxf(per, 0.05), 1.0)


func _q(name: String, a: Animation, bone: String, t: float) -> Quaternion:
	var tr: int = (_tracks[name][bone] as Array)[0]
	return a.rotation_track_interpolate(tr, t) if tr >= 0 else Quaternion.IDENTITY


func _p(name: String, a: Animation, bone: String, t: float) -> Vector3:
	var tr: int = (_tracks[name][bone] as Array)[1]
	return a.position_track_interpolate(tr, t) if tr >= 0 else Vector3.ZERO


## 한 고리의 자세: 골반(뼈대 좌표, 가는 쪽으로 yaw만큼 돌린 회전·자리), 허벅지(뼈대 좌표), 아래 마디(제 마디 회전).
func _pose(name: String, a: Animation, yaw: float, par: Transform3D) -> Dictionary:
	var t := fposmod(phase + float(PHASE_L.get(name, 0.0)), 1.0) * a.length
	var turn := Basis(Vector3.UP, yaw)
	var pel_g := turn * par.basis * Basis(_q(name, a, "pelvis", t))
	var out := {"pel_q": pel_g.get_rotation_quaternion(), "pel": turn * (par * _p(name, a, "pelvis", t))}
	for s: String in SIDES:
		out["thigh_" + s] = (pel_g * Basis(_q(name, a, "thigh_" + s, t))).get_rotation_quaternion()
		for p: String in ["calf", "foot", "ball"]:
			out["%s_%s" % [p, s]] = _q(name, a, "%s_%s" % [p, s], t)
	return out


func _process_modification() -> void:
	var skel := get_skeleton()
	if skel == null or weight < 0.001 or _fwd == null or _back == null:
		return
	var w := clampf(weight, 0.0, 1.0)
	var par := skel.get_bone_global_pose(_pelvis_par) if _pelvis_par >= 0 else Transform3D.IDENTITY
	var yaw_f := clampf(angle, -BACK_IN, BACK_IN)
	var yaw_b := wrapf(angle - PI, -PI, PI)
	var f := _pose(_fwd_name, _fwd, yaw_f, par)
	var b := _pose(BACK, _back, yaw_b, par) if back_k > 0.001 else f
	# 기술 자세의 골반·등뼈(바꾸기 전) — 가슴(spine_03)은 끝까지 이 회전 그대로 둔다(겨눈 활·지팡이·칼이 그대로)
	var gp := skel.get_bone_global_pose(_pelvis)
	var p0 := gp.basis.get_rotation_quaternion()
	var sp0: Array[Basis] = []
	for bi: int in _spine:
		sp0.append(skel.get_bone_global_pose(bi).basis)
	# 골반 = 달리는 고리의 골반(자리·회전). 다리만 가는 쪽으로 다 돌고 골반은 그 PELVIS_SHARE만큼 — 나머지는 엉덩관절이 돈다
	var yaw_eff := lerpf(yaw_f, yaw_b, back_k)
	var cyc_q := (f["pel_q"] as Quaternion).slerp(b["pel_q"] as Quaternion, back_k)
	var cyc_q_half := Quaternion(Vector3.UP, -yaw_eff * (1.0 - PELVIS_SHARE)) * cyc_q
	var p1 := p0.slerp(cyc_q_half, w)
	var org := gp.origin.lerp((f["pel"] as Vector3).lerp(b["pel"] as Vector3, back_k), w)
	skel.set_bone_global_pose(_pelvis, Transform3D(Basis(p1), org))
	# 등뼈: 골반이 바뀐 만큼을 아래 마디부터 나눠 되돌려 가슴은 기술 자세 그대로
	var dq := p1 * p0.inverse()
	for i in _spine.size():
		var g := skel.get_bone_global_pose(_spine[i])
		var keep := dq.slerp(Quaternion.IDENTITY, SPINE_KEEP[i])
		skel.set_bone_global_pose(_spine[i], Transform3D(Basis(keep) * sp0[i], g.origin))
	var pinv := Basis(p1).inverse()
	for s: String in SIDES:
		var th := "thigh_" + s
		var want_g := (f[th] as Quaternion).slerp(b[th] as Quaternion, back_k)
		var want := (pinv * Basis(want_g)).get_rotation_quaternion()
		var bi: int = _bones[th]
		skel.set_bone_pose_rotation(bi, skel.get_bone_pose_rotation(bi).slerp(want, w))
		for p: String in ["calf", "foot", "ball"]:
			var bn := "%s_%s" % [p, s]
			var q := (f[bn] as Quaternion).slerp(b[bn] as Quaternion, back_k)
			var bj: int = _bones[bn]
			skel.set_bone_pose_rotation(bj, skel.get_bone_pose_rotation(bj).slerp(q, w))
