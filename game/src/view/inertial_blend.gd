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
	active = carry


func _process(delta: float) -> void:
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
	if _k > 0.0:
		_blend(sk)
	if carry:
		_note(sk)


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


func _blend(sk: Skeleton3D) -> void:
	if _fresh:
		_fresh = false
		_bones.clear()
		_off_r.clear()
		_off_p.clear()
		for i in mini(sk.get_bone_count(), _from_r.size()):
			var q := (_from_r[i] * sk.get_bone_pose_rotation(i).inverse()).normalized()
			var p := _from_p[i] - sk.get_bone_pose_position(i)
			if q.get_angle() > EPS and TAU - q.get_angle() > EPS or p.length_squared() > EPS * EPS:
				_bones.append(i)
				_off_r.append(q)
				_off_p.append(p)
	for j in _bones.size():
		var b := _bones[j]
		sk.set_bone_pose_rotation(b, Quaternion.IDENTITY.slerp(_off_r[j], _k) * sk.get_bone_pose_rotation(b))
		sk.set_bone_pose_position(b, sk.get_bone_pose_position(b) + _off_p[j] * _k)
