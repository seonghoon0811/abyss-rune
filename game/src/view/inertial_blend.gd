class_name InertialBlend
extends SkeletonModifier3D
## 동작 이어 주기(g1.3.194, 성훈 님 12-22 「더 부드럽게」): 동작이 바뀌는 순간의 자세 차이를 뼈마다 기억했다가 짧게 풀어 준다(관성 섞기).
## AnimationPlayer의 섞기는 같은 동작을 처음부터 다시 틀 때(연달아 맞기·연속 베기·회오리 되풀이)나 중간 자리로 건너뛸 때
## 섞지 못해 몸이 한 프레임에 최대 70cm 튀었다. 새 동작은 제 박자 그대로 나가고(판정 순간 안 밀림) 옛 자세만 위에서 스러진다.
## 첫 번째 뼈 보정이어야 한다(기울임·손 잡기·망토는 이어진 자세 위에서 계산).

const EPS := 0.004   ## 이보다 작은 각 차이(라디안)·자리 차이(m)는 버린다

## 켜면 손발의 속도까지 이어 준다(g1.3.195): 자세만 이으면 바뀌는 프레임에 몸이 한 칸 멈췄다 다시 나가 툭 끊겨 보였다.
## 매 프레임 자세를 적어 두므로 주인공에만 켠다.
var carry := false
## 적의 이어 주기(g1.3.409, 성훈 님 12-23 「로봇처럼 딱딱 끊어서 움직여지는」): 옛 자세에서 새 자세로 옮기는 동안 빠르기도 이어 준다.
## 자세만 풀면 걷다가 치는 순간마다 팔다리가 한 번 섰다가 다시 떠난다. 차이를 임계 감쇠 용수철로 풀되 첫 빠르기 = 옛 동작 − 새 동작
## (「기어스 오브 워 4」의 관성 섞기와 같은 생각, GDC 2018). 수가 많으니 손가락·천은 빼고 큰 뼈만 적는다.
var flow := false:
	set(on):
		flow = on
		active = active or on
const FLOW_SKIP: Array[String] = ["index", "middle", "ring", "pinky", "thumb", "skirt", "ik_", "ball"]
const FLOW_TOP := 14.0                    ## 이어 주는 빠르기의 한도(rad/s)
var _big := PackedInt32Array()            ## 큰 뼈
var _dt := 0.016
var _vel := PackedVector3Array()          ## 큰 뼈가 화면에서 돌던 빠르기(회전 벡터/초)
var _new_r: Array[Quaternion] = []        ## 바뀐 첫 프레임의 새 동작 자세
var _big_off := PackedVector3Array()      ## 큰 뼈의 자세 차이(회전 벡터)
var _off_v := PackedVector3Array()        ## 차이의 첫 빠르기
var _run := 0.0                           ## 바뀐 첫 프레임부터 흐른 시간
var _turns := 0                           ## 바뀐 뒤 몇 프레임째
var _seen := -1                           ## 마지막으로 자세를 적은 프레임
var _last_r: Array[Quaternion] = []       ## 화면에 보인 자세(지난 프레임)
var _last_p := PackedVector3Array()
var _step_r: Array[Quaternion] = []       ## 그 프레임에 움직인 몫
var _step_p := PackedVector3Array()
var _dur := 0.0
var _age := 0.0
var _k := 0.0                             ## 지금 남은 몫(1 → 0)
var _fresh := false                       ## 옛 자세만 담아 둠 — 새 자세를 보면 차이를 만든다
var _frame := -1                          ## 마지막으로 담은 프레임(한 프레임에 두 번 바뀌면 처음 것이 화면에 보인 자세)
var _from_r: Array[Quaternion] = []
var _from_p := PackedVector3Array()
var _bones := PackedInt32Array()          ## 차이가 있는 뼈
var _off_r: Array[Quaternion] = []
var _off_p := PackedVector3Array()


## 동작을 바꾸기 '직전'에 부른다. dur초에 걸쳐 풀린다.
func begin(dur: float) -> void:
	var sk := get_skeleton()
	var now := Engine.get_process_frames()
	if sk == null or dur <= 0.0 or now == _frame:
		return
	_frame = now
	var n := sk.get_bone_count()
	_from_r.resize(n)
	_from_p.resize(n)
	for i in n:
		_from_r[i] = sk.get_bone_pose_rotation(i)
		_from_p[i] = sk.get_bone_pose_position(i)
	if carry and _last_r.size() == n and now - _seen <= 1:   # 보이던 자세에서 한 칸 더 나아간 자리부터 잇는다
		for i in n:
			_from_r[i] = (_step_r[i] * _last_r[i]).normalized()
			_from_p[i] = _last_p[i] + _step_p[i]
	elif _k > 0.0 and not _fresh:   # 아직 풀리는 중에 또 바뀜: 화면에 보이던 자세에서 잇는다
		for j in _bones.size():
			var b := _bones[j]
			_from_r[b] = Quaternion.IDENTITY.slerp(_off_r[j], _k) * _from_r[b]
			_from_p[b] += _off_p[j] * _k
	_dur = dur
	_age = 0.0
	_k = 1.0
	_fresh = true
	active = true


## 풀던 것을 버린다(순간 이동·안 보이던 몸이 다시 나올 때).
func clear() -> void:
	_k = 0.0
	_fresh = false
	active = carry or flow


func _process(delta: float) -> void:
	_dt = maxf(delta, 0.001)
	if _k <= 0.0:
		return
	_age += delta
	var u := clampf(_age / _dur, 0.0, 1.0)
	_k = 1.0 - u * u * (3.0 - 2.0 * u)
	if u >= 1.0:
		clear()


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if flow:
		if _k > 0.0:
			_flow(sk)
		_watch(sk)
		return
	if _k > 0.0:
		_blend(sk)
	if carry:
		_note(sk)


static func _vec(q: Quaternion) -> Vector3:
	var r := q if q.w >= 0.0 else -q
	var a := r.get_angle()
	return r.get_axis() * a if a > 0.0001 else Vector3.ZERO


static func _quat(v: Vector3) -> Quaternion:
	var a := v.length()
	return Quaternion(v / a, a) if a > 0.0001 else Quaternion.IDENTITY


## 화면에 보인 큰 뼈의 자세와 빠르기를 적는다.
func _watch(sk: Skeleton3D) -> void:
	var now := Engine.get_process_frames()
	if _big.is_empty():
		for i in sk.get_bone_count():
			var nm := sk.get_bone_name(i)
			if not FLOW_SKIP.any(func(w: String) -> bool: return nm.begins_with(w)):
				_big.append(i)
		_last_r.resize(_big.size())
		_vel.resize(_big.size())
	elif now == _seen:
		return
	var first := now - _seen > 1
	for j in _big.size():
		var r := sk.get_bone_pose_rotation(_big[j])
		_vel[j] = Vector3.ZERO if first else (_vec(r * _last_r[j].inverse()) / _dt).limit_length(FLOW_TOP)
		_last_r[j] = r
	_seen = now


## 큰 뼈는 빠르기까지 이어 풀고, 손가락과 자리(골반)는 자세만 푼다.
func _flow(sk: Skeleton3D) -> void:
	var fresh := _fresh
	_blend(sk, _big)
	if _big.is_empty() or _from_r.size() != sk.get_bone_count():
		return
	var n := _big.size()
	_run = 0.0 if fresh else _run + _dt
	if fresh:
		_turns = 0
		_new_r.resize(n)
		_off_v.resize(n)
		_big_off.resize(n)
	elif _big_off.size() != n:   # 켜기 전에 시작한 섞기
		return
	var w := 5.0 / maxf(_dur, 0.05)
	for j in n:
		var b := _big[j]
		var r := sk.get_bone_pose_rotation(b)
		if fresh:   # 첫 프레임: 옛 빠르기로 한 칸 더 간 자세를 그대로 보인다
			_new_r[j] = r
			_off_v[j] = _vel[j]
			_big_off[j] = _vec(_quat(_vel[j] * _dt) * _last_r[j] * r.inverse())
		elif _turns == 1:   # 둘째 프레임에 새 동작의 빠르기를 안다
			_off_v[j] = (_off_v[j] - _vec(r * _new_r[j].inverse()) / _dt).limit_length(FLOW_TOP)
		var x := (_big_off[j] + (_off_v[j] + _big_off[j] * w) * _run) * exp(-w * _run)
		sk.set_bone_pose_rotation(b, _quat(x * minf(1.0, _k * 4.0)) * r)
	_turns += 1


func _note(sk: Skeleton3D) -> void:
	var now := Engine.get_process_frames()
	var n := sk.get_bone_count()
	if now == _seen and _last_r.size() == n:
		return
	var first := _last_r.size() != n or now - _seen > 1
	_last_r.resize(n)
	_last_p.resize(n)
	_step_r.resize(n)
	_step_p.resize(n)
	for i in n:
		var r := sk.get_bone_pose_rotation(i)
		var p := sk.get_bone_pose_position(i)
		_step_r[i] = Quaternion.IDENTITY if first else (r * _last_r[i].inverse()).normalized()
		_step_p[i] = Vector3.ZERO if first else p - _last_p[i]
		_last_r[i] = r
		_last_p[i] = p
	_seen = now


func _blend(sk: Skeleton3D, but := PackedInt32Array()) -> void:
	if _fresh:
		_fresh = false
		_bones.clear()
		_off_r.clear()
		_off_p.clear()
		for i in mini(sk.get_bone_count(), _from_r.size()):
			var q := (_from_r[i] * sk.get_bone_pose_rotation(i).inverse()).normalized()
			var p := _from_p[i] - sk.get_bone_pose_position(i)
			if i in but:
				q = Quaternion.IDENTITY
			if q.get_angle() > EPS and TAU - q.get_angle() > EPS or p.length_squared() > EPS * EPS:
				_bones.append(i)
				_off_r.append(q)
				_off_p.append(p)
	for j in _bones.size():
		var b := _bones[j]
		sk.set_bone_pose_rotation(b, Quaternion.IDENTITY.slerp(_off_r[j], _k) * sk.get_bone_pose_rotation(b))
		sk.set_bone_pose_position(b, sk.get_bone_pose_position(b) + _off_p[j] * _k)
