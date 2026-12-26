class_name FootPlant
extends SkeletonModifier3D
## 디딘 발은 땅에 붙어 있다(g1.3.403, 성훈 님 「제자리에서 몸은 굳은채로 스으으윽 옆으로 도는거 진짜 존나 어색해」 「보스가 왜 갑자기 밀리듯이 움직여지냐」).
## 몸(규칙의 자리와 방향)이 돌거나 옮겨 가도 디딘 발은 그 자리에 남고, 몸과 너무 틀어지면 한 발씩 들어 새 자리로 옮겨 딛는다.
## 동작이 스스로 발을 들면 놓아주고, 동작의 발이 땅에 닿으면 다시 붙인다 → 서기·겨누기·내려치기 어느 동작 위에서도 된다.
##  - 골반은 발 쪽에 남고 가슴이 먼저 돌아본다. 한 발을 들면 버티는 발 쪽으로 무게가 실리고 몸이 조금 가라앉는다.
##  - 두 발(사람 뼈대) · 네 발(여우 뼈대, 대각선 짝으로 딛는다) · 거미 다리(leg_0_a…, 하나 건너 하나씩).
## goal(0~1)은 EnemyView가 정한다: 걷고 뛰는 동작은 제 발걸음이 있으니 0, 그 밖은 1.
## 뼈대 좌표: 위 +Y, 앞 +Z, 캐릭터의 왼쪽 +X. 거리 값은 몸 배율 1일 때의 m.

const LIFTED := 0.05          ## 동작의 발바닥이 이만큼 뜨면 든 발
const FAR_BIPED := 0.17       ## 발이 제자리에서 이만큼 벗어나면 옮겨 딛는다
const FAR_FOUR := 0.13
const FAR_SPIDER := 0.24
const TWIST := 0.52           ## 발끝이 이만큼(라디안) 틀어져도 옮겨 딛는다
const DRAG := 2.1             ## 한계의 이 배까지만 남는다(그 뒤엔 끌려온다)
const STEP_TIME := 0.27       ## 한 걸음(초, 몸 배율 1). 큰 몸은 √배율만큼 길다
const STEP_HIGH := 0.1        ## 발을 드는 높이
const STEP_GAP := 0.03        ## 다음 발을 들기까지
const SETTLE_AT := 0.35       ## 몸이 멈춘 뒤 이만큼 틀어진 발은 마저 옮긴다
const SETTLE_TIME := 0.22
const FAST := Vector2(4.5, 7.0)   ## 이 빠르기(m/s)부터 놓아주기 시작해 끝에서 다 놓는다
const LEAD := 0.4             ## 몸이 계속 가고 돌 쪽으로 이만큼(한계의 몫) 앞서 딛는다
const RUN_REACH := 0.42       ## 달음질: 발이 골반 앞뒤로 닿는 거리
const RUN_LONG := 1.7         ## 달음질 두 걸음의 거리
const RUN_HIGH := 0.26

const ROCK := 0.11            ## 한 발로 버틸 때 골반이 기우는 각(라디안)
const DIP := 0.05             ## 그때 몸이 가라앉는 깊이
## 큰 보스(heavy, g1.3.404): 위에서 보면 발이 옷자락과 짐에 가린다 → 걸음이 몸통에서 읽히게 크게 기울고, 발을 내려놓을 때 쿵 가라앉는다.
const HEAVY_ROCK := 2.1
const HEAVY_DIP := 2.2
const HEAVY_TIME := 1.45      ## 한 걸음이 이만큼 길다
const HEAVY_GAP := 0.13       ## 딛고 나서 다음 발까지 버티는 시간
const THUD := 0.95            ## 내려놓는 순간 몸이 떨어지는 빠르기

enum { LOCK, FREE, SWING }

var goal := 0.0
var weight := 0.0

## 돌진하는 빠르기(m/s, 세계 바닥). 0이 아니면 두 발이 그 빠르기로 달음질한다(EnemyView가 긴 내딛기 동안 넣는다).
var run := Vector3.ZERO

## 큰 보스의 무거운 걸음.
var heavy := false

## 제 힘으로 옮겨 디딘 발이 이번 프레임에 땅에 닿은 자리(세계). EnemyView가 꺼내 먼지를 낸다.
var thuds := PackedVector3Array()

var _drop := 0.0              ## 딛고 가라앉은 깊이(용수철)
var _drop_v := 0.0

## 걷는 동작이 나가는 중: 발을 드는 것은 동작에 맡기고, 디딘 발만 붙여 둔다(걸으며 도는 동안 미끄러지지 않게).
var gait := false

## 동작 말고 다른 보정이 골반을 흔드는 중(HoldHeave): 몸이 제자리여도 쉬지 않고 발을 붙든다.
var stir := false

var _asleep := false          ## 발이 다 제자리고 몸도 가만하다 → 몸이 움직일 때까지 쉰다
var _run_w := 0.0
var _run_u := 0.0
var _run_dir := Vector3.FORWARD
var _striding := false
var _pelvis := -1
var _spine := -1
var _legs: Array[PackedInt32Array] = []    ## [허벅지, 정강이, 발목(없으면 -1)]
var _sole: Array[PackedInt32Array] = []    ## 땅에 닿는 뼈
var _sole_h: Array[PackedFloat32Array] = []
var _tip := PackedVector3Array()           ## 발목이 없는 다리: 정강이 뼈에서 본 발끝
var _group := PackedInt32Array()           ## 함께 딛는 짝
var _far := FAR_BIPED

var _mode := PackedInt32Array()
var _at := PackedVector3Array()            ## 붙은 자리(세계) · 든 발은 떠난 자리
var _yaw := PackedFloat32Array()           ## 붙을 때 몸 방향
var _off := PackedVector3Array()           ## 동작의 발에서 벗어난 만큼(세계)
var _twist := PackedFloat32Array()
var _was := PackedVector3Array()           ## 지난 프레임 동작의 발(세계)
var _vel := PackedVector3Array()
var _swing := -1                           ## 지금 딛는 짝
var _u := 0.0
var _len := 0.3
var _lead := PackedVector3Array()
var _lead_yaw := 0.0
var _gap := 0.0
var _still := 0.0
var _body := 0.0
var _root := Vector3.ZERO
var _w_yaw := 0.0
var _speed := 0.0
var _shift := Vector3.ZERO
var _hip := 0.0
var _rock := 0.0
var _ahead := 0.0


func setup(skel: Skeleton3D) -> bool:
	_pelvis = skel.find_bone("pelvis")
	_spine = skel.find_bone("spine_01")
	if skel.find_bone("front_leg_upper_l") >= 0:
		_far = FAR_FOUR
		_pelvis = -1
		for n: String in ["front_l", "front_r", "back_l", "back_r"]:
			var f := n.get_slice("_", 0) + "_leg_%s_" + n.get_slice("_", 1)
			_add(skel, [f % "upper", f % "lower", f % "ankle"], [f % "foot", f % "tip"], 0 if n in ["front_l", "back_r"] else 1)
	elif skel.find_bone("leg_0_a") >= 0:
		_far = FAR_SPIDER
		var i := 0
		while skel.find_bone("leg_%d_a" % i) >= 0:
			_add(skel, ["leg_%d_a" % i, "leg_%d_b" % i, ""], [], i % 2)
			i += 1
	else:
		for s: String in ["l", "r"]:
			_add(skel, ["thigh_" + s, "calf_" + s, "foot_" + s], ["foot_" + s, "ball_" + s], 0 if s == "l" else 1)
	var n := _legs.size()
	for a: PackedVector3Array in [_at, _off, _was, _vel, _lead]:
		a.resize(n)
	_mode.resize(n)
	_yaw.resize(n)
	_twist.resize(n)
	return n >= 2


func _add(skel: Skeleton3D, leg: Array, sole: Array, group: int) -> void:
	var b := PackedInt32Array([skel.find_bone(leg[0]), skel.find_bone(leg[1]), skel.find_bone(leg[2]) if leg[2] != "" else -1])
	if b[0] < 0 or b[1] < 0 or (leg[2] != "" and b[2] < 0):
		return
	var tip := Vector3.ZERO
	if b[2] < 0:   # 다리 뼈의 끝 = 쉬는 자세에서 땅(y 0)에 닿는 곳
		var r := skel.get_bone_global_rest(b[1])
		tip = Vector3(0.0, -r.origin.y / minf(r.basis.y.y, -0.1), 0.0)
	var sb := PackedInt32Array()
	var sh := PackedFloat32Array()
	for nm: String in sole:
		var i := skel.find_bone(nm)
		if i >= 0:
			sb.append(i)
			sh.append(skel.get_bone_global_rest(i).origin.y)
	_legs.append(b)
	_sole.append(sb)
	_sole_h.append(sh)
	_tip.append(tip)
	_group.append(group)


## 몸이 옮겨졌다(점멸·되살아남): 발을 새 자리에서 다시 붙인다.
func drop() -> void:
	weight = 0.0


## 짧은 내딛기: way(세계, 갈 길)만큼을 t초에 한 걸음으로 간다. 뒤처질 발부터 든다.
func stride(way: Vector3, t: float) -> void:
	if weight <= 0.0 or _legs.size() < 2:
		return
	if _swing < 0:
		var who := 0
		var least := INF
		for i in _legs.size():
			var ahead := (_was[i] + _off[i]).dot(way)
			if ahead < least:
				least = ahead
				who = _group[i]
		_lift(who, 1.0, _body, _was)
	_striding = true
	_len = maxf(t, 0.12)
	_u = minf(_u, 0.35) * 0.5
	_lead_yaw = 0.0
	for i in _legs.size():
		_lead[i] = Vector3.ZERO


func _foot(skel: Skeleton3D, i: int) -> Vector3:
	var b := _legs[i]
	return skel.get_bone_global_pose(b[2]).origin if b[2] >= 0 else skel.get_bone_global_pose(b[1]) * _tip[i]


func _is_lifted(skel: Skeleton3D, i: int, foot: Vector3) -> bool:
	if _sole[i].is_empty():
		return foot.y > LIFTED * 2.0
	var h := INF
	for j in _sole[i].size():
		h = minf(h, skel.get_bone_global_pose(_sole[i][j]).origin.y - _sole_h[i][j])
	return h > LIFTED


func _process_modification() -> void:
	var skel := get_skeleton()
	if skel == null or (goal <= 0.0 and weight <= 0.0):
		return
	var dt := get_process_delta_time()
	if dt <= 0.0:
		return
	var xf := skel.global_transform
	var body := atan2(xf.basis.z.x, xf.basis.z.z)
	if _asleep and not stir and weight >= goal and run == Vector3.ZERO:
		if xf.origin.distance_squared_to(_root) < 1e-5 and absf(wrapf(body - _body, -PI, PI)) < 0.002:
			return
		weight = 0.0
	var fresh := _asleep
	_asleep = false
	var k := xf.basis.get_scale().x
	var n := _legs.size()
	var foot := PackedVector3Array()
	var lifted: Array[bool] = []
	for i in n:
		var f := _foot(skel, i)
		foot.append(xf * f)
		lifted.append(_is_lifted(skel, i, f))
	if weight <= 0.0 or xf.origin.distance_squared_to(_root) > 4.0:
		_start(foot, lifted, body, xf.origin)
		weight = goal if fresh else 0.001
	var mix := 1.0 - exp(-dt / 0.08)
	_w_yaw = lerpf(_w_yaw, wrapf(body - _body, -PI, PI) / dt, mix)
	var gone := xf.origin - _root
	_speed = lerpf(_speed, Vector2(gone.x, gone.z).length() / dt, mix)
	_body = body
	_root = xf.origin
	var held := 1.0 if _striding else 1.0 - smoothstep(FAST.x, FAST.y, _speed)
	weight = move_toward(weight, goal * held, dt * 8.0)
	_run_w = move_toward(_run_w, 1.0 if run != Vector3.ZERO and _pelvis >= 0 else 0.0, dt * 9.0)
	if run != Vector3.ZERO:
		_run_dir = run.normalized()
		_run_u = fposmod(_run_u + run.length() / (RUN_LONG * k) * dt, 1.0)
	for i in n:
		_vel[i] = _vel[i].lerp((foot[i] - _was[i]) / dt, mix)
		_was[i] = foot[i]
	_walk(foot, lifted, body, k, dt)
	if weight > 0.0 or _run_w > 0.0:
		_pose(skel, xf, foot, k)


func _start(foot: PackedVector3Array, lifted: Array[bool], body: float, root: Vector3) -> void:
	for i in _legs.size():
		_mode[i] = FREE if lifted[i] else LOCK
		_at[i] = foot[i]
		_was[i] = foot[i]
		_yaw[i] = body
		_off[i] = Vector3.ZERO
		_vel[i] = Vector3.ZERO
		_twist[i] = 0.0
	_swing = -1
	_striding = false
	_gap = 0.0
	_still = 0.0
	_body = body
	_root = root
	_w_yaw = 0.0
	_speed = 0.0
	_shift = Vector3.ZERO
	_hip = 0.0
	_rock = 0.0
	_ahead = 0.0
	_drop = 0.0
	_drop_v = 0.0


## 발마다 붙음·듦을 한 칸 옮긴다.
func _walk(foot: PackedVector3Array, lifted: Array[bool], body: float, k: float, dt: float) -> void:
	var far := _far * k
	var s := 0.0
	if _swing >= 0:
		_u += dt / _len
		s = smoothstep(0.0, 1.0, minf(_u, 1.0))
	var worst := 0.0
	var who := -1
	var ease_off := exp(-dt / 0.07)
	for i in _legs.size():
		match _mode[i]:
			LOCK:
				_off[i] = _flat(_at[i] - foot[i])
				_twist[i] = wrapf(_yaw[i] - body, -PI, PI)
				if lifted[i]:
					_mode[i] = FREE
			FREE:
				_off[i] *= ease_off
				_twist[i] *= ease_off
				if not lifted[i]:
					_plant(i, foot[i], body)
			SWING:
				_off[i] = _flat(_at[i] - foot[i]).lerp(_lead[i], s)
				_twist[i] = lerpf(wrapf(_yaw[i] - body, -PI, PI), _lead_yaw, s)
				if _u >= 1.0:
					_plant(i, foot[i], body)
					if heavy:
						_drop_v = -THUD
						thuds.append(_at[i])
		if _mode[i] == LOCK:
			_off[i] = _off[i].limit_length(far * (DRAG * 2.0 if _striding else DRAG))
			_twist[i] = clampf(_twist[i], -TWIST * DRAG, TWIST * DRAG)
			_at[i] = foot[i] + _off[i]
			_yaw[i] = body + _twist[i]
			var off := maxf(_off[i].length() / far, absf(_twist[i]) / TWIST)
			if off > worst:
				worst = off
				who = _group[i]
	if _swing >= 0:
		if _u >= 1.0:
			_swing = -1
			_gap = 0.0 if _striding else (HEAVY_GAP if heavy else STEP_GAP)
			_striding = false
		return
	_gap -= dt
	_still = _still + dt if absf(_w_yaw) < 0.25 and _speed < 0.25 else 0.0
	if worst < 0.05 and _still > 0.5 and not gait and not stir:
		_asleep = true
	if _gap <= 0.0 and not gait and (worst > 1.0 or (worst > SETTLE_AT and _still > SETTLE_TIME)):
		_lift(who, k, body, foot)


func _lift(who: int, k: float, body: float, foot: PackedVector3Array) -> void:
	_swing = who
	_u = 0.0
	_len = STEP_TIME * sqrt(maxf(k, 0.5)) / (1.0 + 0.22 * absf(_w_yaw) + 0.18 * _speed) * (HEAVY_TIME if heavy else 1.0)
	_lead_yaw = clampf(_w_yaw * _len, -TWIST * LEAD, TWIST * LEAD)
	for i in _legs.size():
		if _group[i] == who and _mode[i] == LOCK:
			_mode[i] = SWING
			_at[i] = foot[i] + _off[i]
			_yaw[i] = body + _twist[i]
			_lead[i] = _flat(_vel[i] * _len).limit_length(_far * k * LEAD)


func _plant(i: int, foot: Vector3, body: float) -> void:
	_mode[i] = LOCK
	_at[i] = foot + _off[i]
	_yaw[i] = body + _twist[i]


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _pose(skel: Skeleton3D, xf: Transform3D, foot: PackedVector3Array, k: float) -> void:
	var inv := xf.affine_inverse()
	var up := sin(minf(_u, 1.0) * PI) if _swing >= 0 else 0.0
	var ends: Array[Transform3D] = []
	for i in _legs.size():
		var b := _legs[i]
		var g := skel.get_bone_global_pose(b[2] if b[2] >= 0 else b[1])
		var goal_w := foot[i] + _off[i] * weight
		var turn := Basis(Vector3.UP, _twist[i] * weight)
		if _mode[i] == SWING:
			goal_w.y += up * STEP_HIGH * k * weight
			if b[2] >= 0:
				turn = turn * Basis(Vector3.RIGHT, 0.4 * up * weight)   # 발끝이 늘어진다
		if _run_w > 0.0:
			goal_w = goal_w.lerp(_run_foot(foot[i], _root, _run_u + 0.5 * float(_group[i]), k), _run_w)
		ends.append(Transform3D(turn * g.basis, inv * goal_w))
	if _pelvis >= 0:
		_sway(skel, ends, up)
	for i in _legs.size():
		_solve(skel, i, ends[i], _twist[i] * weight * 0.5)


## 달음질하는 발: 반은 땅을 디뎌 뒤로 밀고, 반은 들어 앞으로 가져온다.
func _run_foot(clip: Vector3, root: Vector3, u: float, k: float) -> Vector3:
	var p := clip - _run_dir * (clip - root).dot(_run_dir)   # 옆 자리와 높이는 동작 그대로
	var f := fposmod(u, 1.0)
	var along := lerpf(1.0, -1.0, f * 2.0) if f < 0.5 else -cos((f - 0.5) * TAU)
	var high := 0.0 if f < 0.5 else sin((f - 0.5) * TAU) * RUN_HIGH
	p.y = lerpf(p.y, root.y + 0.09 * k, 0.8) + high * k
	return p + _run_dir * along * RUN_REACH * k


## 몸통: 골반은 발 쪽에 반쯤 남고 가슴이 먼저 돌아본다. 한 발을 들면 버티는 발로 무게가 실려 몸이 기울고 가라앉았다가,
## 발을 내려놓으며 다시 선다. 치마나 옷자락에 발이 가린 몸도 이것으로 딛는 것이 보인다.
func _sway(skel: Skeleton3D, ends: Array[Transform3D], up: float) -> void:
	var dt := get_process_delta_time()
	var gp := skel.get_bone_global_pose(_pelvis)
	var want := Vector3.ZERO
	var twist := 0.0
	var roll := 0.0
	for i in ends.size():
		twist += _twist[i] / float(ends.size())
		if _swing >= 0 and _mode[i] != SWING:
			want = _flat(ends[i].origin - gp.origin) * 0.4
			roll = -signf(ends[i].origin.x - gp.origin.x) * ROCK * (HEAVY_ROCK if heavy else 1.0) * up
	want = want.limit_length(0.1)
	want.y = -DIP * (HEAVY_DIP if heavy else 1.0) * up
	_shift = _shift.lerp(want, 1.0 - exp(-dt / 0.06))
	_hip = lerpf(_hip, twist * 0.5, 1.0 - exp(-dt / 0.06))
	_rock = lerpf(_rock, roll, 1.0 - exp(-dt / 0.06))
	_ahead = lerpf(_ahead, clampf(_w_yaw * 0.16, -0.38, 0.38), 1.0 - exp(-dt / 0.12))
	if heavy:
		_drop_v += (-_drop * 190.0 - _drop_v * 15.0) * dt
		_drop = clampf(_drop + _drop_v * dt, -0.09, 0.03)
	var gs := skel.get_bone_global_pose(_spine)
	var turn := Basis(Vector3.UP, _hip * weight) * Basis(Vector3.BACK, _rock * weight)
	var shift := (_shift + Vector3(0.0, _drop, 0.0)) * weight
	skel.set_bone_global_pose(_pelvis, Transform3D(turn * gp.basis, gp.origin + shift))
	var chest := Basis(Vector3.UP, _ahead * weight) * Basis(Vector3.BACK, _rock * weight * (0.15 if heavy else -0.35)) * Basis(Vector3.RIGHT, (0.06 * up - _drop * 2.4) * weight)
	skel.set_bone_global_pose(_spine, Transform3D(chest * gs.basis, gp.origin + shift + turn * (gs.origin - gp.origin)))


## 한 발을 들어 옮기는 중인가(몸도 그 박자에 맞춰 돈다).
func stepping() -> bool:
	return _swing >= 0


## 두 마디 다리를 발 자리에 맞춘다. 무릎은 동작이 굽힌 쪽 그대로(발이 틀어진 만큼의 반만 따라 돈다).
func _solve(skel: Skeleton3D, i: int, end: Transform3D, bend: float) -> void:
	var b := _legs[i]
	var ga := skel.get_bone_global_pose(b[0])
	var gb := skel.get_bone_global_pose(b[1])
	var pa := ga.origin
	var pb := gb.origin
	var pc := _foot(skel, i)
	var l1 := pa.distance_to(pb)
	var l2 := pb.distance_to(pc)
	var to := end.origin - pa
	var d := clampf(to.length(), absf(l1 - l2) + 0.001, (l1 + l2) * 0.999)
	if d < 0.01 or l1 < 0.001 or l2 < 0.001:
		return
	var dir := to.normalized()
	var goal_p := pa + dir * d
	var old := (pc - pa).normalized()
	var knee := (pb - pa) - old * (pb - pa).dot(old)
	knee = Basis(Vector3.UP, bend) * knee
	knee -= dir * knee.dot(dir)
	if knee.length_squared() < 1e-7:
		knee = Vector3.BACK - dir * dir.z
	knee = knee.normalized()
	var c := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var mid := pa + dir * (c * l1) + knee * (sqrt(1.0 - c * c) * l1)
	var ra := Basis(Quaternion((pb - pa).normalized(), (mid - pa).normalized()))
	skel.set_bone_global_pose(b[0], Transform3D(ra * ga.basis, pa))
	var rb := Basis(Quaternion((ra * (pc - pb)).normalized(), (goal_p - mid).normalized()))
	skel.set_bone_global_pose(b[1], Transform3D(rb * ra * gb.basis, mid))
	if b[2] >= 0:
		skel.set_bone_global_pose(b[2], Transform3D(end.basis, goal_p))
