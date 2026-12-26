class_name HoldHeave
extends SkeletonModifier3D
## 겨눈 채 버티는 몸(g1.3.979, 성훈 님 「보스가 패턴을 쓰는데 정작 보스는 가만히 서있는게 너무 이상한데」).
## 기술 694개를 재 보니 예순 남짓이 치기 전 0.8~2.5초를 한 자세로 굳어 있었고, 제 뼈대를 가진 큰 보스들은 버티는 숨(BodyLean.strain)도 없었다.
## 동작의 자세가 멈춘 동안에만 힘을 모으는 몸짓을 얹는다: 한 번씩 힘을 주어 뒤로 더 감기고, 무게를 좌우로 옮기며, 들어 올린 팔이 무게에 떨린다.
## 동작이 다시 움직이면 바로 풀려 그 치기에 실린다. 판정·예고의 때는 그대로다.
## 뼈대 좌표: 위 +Y, 앞 +Z, 왼쪽 +X.

const STILL := Vector2(0.10, 0.30)   ## 손·머리가 1초에 키의 이 몫보다 덜 가면 멈춘 것, 더 가면 움직이는 것
const TRAIL := 0.14                  ## 뒤따르는 평균과의 거리로 빠르기를 잰다: 제자리에서 떠는 것은 멈춘 것이다
const RISE := 3.2                    ## 얹는 빠르기(1/초)
const FALL := 9.0
const BEAT := 0.72                   ## 힘을 한 번 주는 박자(초, 몸 배율 1)
const LOW := 0.24                    ## 두 손이 키의 이 몫보다 낮으면 바닥을 짚은 것: 몸짓을 줄인다
const BACK := Vector3(0.05, 0.10, 0.085)   ## 뒤로 감기는 각(rad): 처음부터 · 오래 버틸수록 · 힘을 줄 때마다
const TURN := Vector2(0.09, 0.05)    ## 한쪽으로 틀리는 각: 오래 버틸수록 · 힘을 줄 때마다
const ROLL := 0.075                  ## 좌우로 옮겨 싣는 무게
const LIFT := 0.13                   ## 힘을 줄 때 팔이 들리는 각
const SHIVER := 0.014
const SWAY := 0.034                  ## 골반이 옆으로 옮겨 가는 거리(키의 몫)
const SINK := Vector2(0.018, 0.034)  ## 골반이 가라앉는 깊이: 오래 버틸수록 · 힘을 줄 때마다

var strain := 0.0                    ## 0~1. 공격 중인 정도(EnemyView)
var big := 1.0                       ## 몸 배율: 클수록 박자가 느리다
var seed_side := 1.0                 ## 어느 쪽으로 먼저 감기는가

var feet: FootPlant                  ## 발을 붙들어 주는 보정이 있으면 골반도 움직인다

var _hip := -1
var _spider := false
var _trunk := PackedInt32Array()
var _arms := PackedInt32Array()
var _hands := PackedInt32Array()
var _head := -1
var _watch := PackedInt32Array()
var _last := PackedVector3Array()
var _rate := 9.0
var _dt := 0.0
var _age := 0.0
var _w := 0.0
var _tall := 1.8


func setup(skel: Skeleton3D) -> bool:
	_trunk = _find(skel, ["spine_01", "spine_02", "spine_03"])
	if _trunk.is_empty():
		_trunk = _find(skel, ["spine_1", "spine_2", "chest"])
	if _trunk.size() < 2:   # 제 뼈대를 가진 보스: 다리가 달리지 않은 마디만 돌린다
		_trunk = PackedInt32Array()
		for n: String in ["body", "chest", "abdomen"]:
			var b := skel.find_bone(n)
			if b >= 0 and not _carries_leg(skel, b):
				_trunk.append(b)
	_arms = _find(skel, ["upperarm_l", "upperarm_r", "arm_l", "arm_r", "gab_l", "gab_r", "ua_l", "ua_r"])
	_hands = _find(skel, ["hand_l", "hand_r", "claw_l", "claw_r", "front_foot_l", "front_foot_r"])
	_spider = skel.find_bone("leg_0_a") >= 0
	for n: String in ["pelvis", "hips", "body"]:
		if _hip < 0:
			_hip = skel.find_bone(n)
	_head = skel.find_bone("neck_01")
	if _head < 0:
		_head = skel.find_bone("neck_0") if skel.find_bone("neck_0") >= 0 else skel.find_bone("head")
	if _trunk.has(_head):
		_head = -1
	_watch = _hands.duplicate()
	_watch.append_array(_find(skel, ["head", "lowerarm_l", "lowerarm_r", "fore_l", "fore_r", "fc_l", "fc_r", "ha_l", "ha_r", "calf_l", "calf_r", "shin_l", "shin_r"]))
	for b: int in _watch:
		_last.append(skel.get_bone_global_pose(b).origin)
	for b in skel.get_bone_count():
		_tall = maxf(_tall, skel.get_bone_global_rest(b).origin.y)
	return not _trunk.is_empty() or not _arms.is_empty()


static func _find(skel: Skeleton3D, names: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for n: String in names:
		var b := skel.find_bone(n)
		if b >= 0:
			out.append(b)
	return out


static func _carries_leg(skel: Skeleton3D, bone: int) -> bool:
	for c: int in skel.get_bone_children(bone):
		var n := skel.get_bone_name(c)
		if n.begins_with("thigh") or n.begins_with("leg_") or n in ["ba_l", "la_l", "rump"] or _carries_leg(skel, c):
			return true
	return false


## 한 장의 시간. 손맛 멈춤 동안은 0을 준다(멈춘 화면을 굳은 자세로 세지 않게).
func tick(delta: float) -> void:
	_dt += delta


func _process_modification() -> void:
	if _dt <= 0.0 and _w < 0.01:
		return
	var skel := get_skeleton()
	if skel == null:
		return
	var dt := _dt
	_dt = 0.0
	if strain < 0.01 and _w < 0.01:
		_age = 0.0
		_rate = 9.0
		return
	if dt > 0.0:
		var fast := 0.0
		for i in _watch.size():
			var p := skel.get_bone_global_pose(_watch[i]).origin
			fast = maxf(fast, p.distance_to(_last[i]) / _tall)
			_last[i] = _last[i].lerp(p, 1.0 - exp(-dt / TRAIL))
		_rate = lerpf(_rate, fast / TRAIL, 1.0 - exp(-dt / 0.06))
		var goal := (1.0 - smoothstep(STILL.x, STILL.y, _rate)) * strain
		_w = move_toward(_w, goal, dt * (RISE if goal > _w else FALL))
		_age = _age + dt if goal > 0.05 else maxf(_age - dt * 6.0, 0.0)
	if feet != null:
		feet.stir = _w > 0.0
	if _w < 0.01:
		return
	var beat := BEAT * sqrt(maxf(big, 1.0))
	var u := _age / beat
	var f := fposmod(u, 1.0)
	var push := smoothstep(0.0, 0.28, f) * (1.0 - 0.8 * smoothstep(0.40, 1.0, f))
	var deep := 1.0 - exp(-_age / 1.3)
	var low := 9.0
	for h: int in _hands:
		low = minf(low, skel.get_bone_global_pose(h).origin.y)
	var k := _w * lerpf(0.4, 1.0, smoothstep(LOW * 0.6, LOW * 1.4, low / _tall))
	var back := (BACK.x + BACK.y * deep + BACK.z * push) * k
	var turn := (TURN.x * deep + TURN.y * push) * k * seed_side
	var roll := ROLL * sin(PI * u) * k
	if feet != null and feet.weight > 0.5 and _hip >= 0:
		var g := skel.get_bone_global_pose(_hip)
		g.origin += Vector3(SWAY * sin(PI * u), -(SINK.x * deep + SINK.y * push), 0.0) * _tall * k
		if _spider:   # 여섯 다리로 받친 몸은 통째로 젖힌다
			g.basis = Basis(Vector3.UP, turn * 0.6) * Basis(Vector3.RIGHT, -back * 0.7) * Basis(Vector3.BACK, roll) * g.basis
		skel.set_bone_global_pose(_hip, g)
	var share := 1.0 / float(maxi(_trunk.size(), 1))
	var spin := Basis(Vector3.UP, turn * share) * Basis(Vector3.RIGHT, -back * share) * Basis(Vector3.BACK, roll * share)
	for b: int in _trunk:
		_turn(skel, b, spin)
	for i in _arms.size():
		var s := -1.0 if i % 2 == 0 else 1.0
		var quake := SHIVER * sin(_age * 47.0 + float(i) * 2.1) * deep
		_turn(skel, _arms[i], Basis(Vector3.RIGHT, (-LIFT * push + quake) * k) * Basis(Vector3.BACK, (0.05 * deep * s + quake) * k))
	if _head >= 0:   # 눈은 겨눈 쪽에 남는다
		_turn(skel, _head, Basis(Vector3.UP, -turn * 0.8) * Basis(Vector3.RIGHT, back * 0.7) * Basis(Vector3.BACK, -roll * 0.6))


static func _turn(skel: Skeleton3D, bone: int, by: Basis) -> void:
	var g := skel.get_bone_global_pose(bone)
	skel.set_bone_global_pose(bone, Transform3D(by * g.basis, g.origin))
