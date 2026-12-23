class_name NpcReact
extends RefCounted
## 마을 사람이 둘레에 반응하는 몸짓(성훈 님 12-23 「모션 행동별로 더 추가」). 보이는 것만 — 규칙·길막힘은 그대로다.
##  - 싸움: 깨어난 적이 다가오면 뒷걸음치거나, 달아나 웅크리거나, 앉은 채 떤다. 잠잠해지면 일어나 제자리로 걸어 돌아온다.
##  - 무기: 바로 곁에서 무기를 휘두르면 움찔 물러선다.
##  - 알아봄: 주인공이 다가오면 고개로 보고, 서 있는 사람 몇은 몸을 돌려 인사한다.
##  - 자세 바꾸기: 무릎 꿇거나 앉은 사람이 일어서고 다시 앉을 때 그 사이 동작을 거친다(자세가 그냥 바뀌지 않게).

const FEAR_R := 6.5         ## 깨어난 적이 이 안에 들면 겁먹는다(m)
const CALM_R := 9.0         ## 이 밖으로 나가야 마음을 놓는다
const CALM_FOR := 2.5       ## 잠잠한 채로 이만큼(초)
const SWING_R := 3.2        ## 곁에서 무기를 휘두를 때
const SEE_R := 4.6          ## 고개로 보는 거리
const GREET_R := 3.2
const GREET_AGAIN := 70.0   ## 같은 사람이 다시 인사하기까지(초)
const GREET_SHARE := 55     ## 백에 몇
const HEAD_MAX := 1.0       ## 고개를 돌리는 끝(라디안)
const GLANCE := 3.0         ## 앉아서 일하던 사람이 쳐다보는 동안(초), 그 뒤엔 하던 일로
const DOWN := {"kneel": "l_kneel_down", "ground": "l_sit_down", "crouch": "l_crouch_down"}
const UP := {"kneel": "l_kneel_up", "ground": "l_up_sit", "crouch": "l_crouch_up"}
const FROZEN := ["l_scared", "l_guard_face", "l_crouch_fear", "l_wary", "l_wary_b"]
const FEAR_LOW := {"kneel": "l_kn_fear", "ground": "l_sg_fear", "chair": "l_si_fear", "crouch": "l_cower"}
const FLEE := ["l_run_dark", "l_run_cover", "l_run_rush"]

var view: MapView
var foes := PackedVector2Array()   ## 깨어 있는 가까운 적(WorldView가 넣음)
var swinging := false              ## 주인공이 무기를 휘두르는 중
var _st: Dictionary = {}           ## 사람 → {why, steps, home, yaw, calm, t, begun, …}
var _met: Dictionary = {}          ## 사람 → 마지막 인사 시각
var _seen: Dictionary = {}         ## 사람 → 주인공이 곁에 온 시각
var _head: Dictionary = {}         ## 사람 → 지금 고개 각
var _greet_at := 0.0


func _init(map_view: MapView) -> void:
	view = map_view


func busy(i: int) -> bool:
	return _st.has(i)


func scared(i: int) -> bool:
	return _st.has(i) and _st[i]["why"] == "fear"


## 자리를 뜬 사람의 원래 자리(그림자 판이 자리에 남지 않게). 안 떴으면 INF.
func home(i: int) -> Vector2:
	return _st[i]["home"] if _st.has(i) else Vector2.INF


## 말을 걸었다: 하던 반응을 그만두고, 원래 보던 쪽을 돌려준다.
func release(i: int) -> float:
	if not _st.has(i):
		return view.npcs[i].rotation.y
	var yaw := float(_st[i]["yaw"])
	_st.erase(i)
	return yaw


## 이 사람을 여기서 움직였으면 true(하던 일 돌리기를 쉰다).
func tick(i: int, hero: Vector2, now: float, dt: float) -> bool:
	var cm := view.npcs[i]
	var at := Vector2(cm.position.x, cm.position.z)
	var threat := _threat(at, hero, FEAR_R)
	var st: Dictionary = _st.get(i, {})
	if threat != Vector2.INF and (st.is_empty() or st["why"] != "fear" or bool(st.get("over", false))) and not view.is_moved(i):
		_scare(i, at, threat, threat == hero)
	elif st.is_empty() and foes.is_empty():
		_greet(i, at, hero, now)
	_turn_head(i, at, threat if threat != Vector2.INF else hero, now, dt)
	if not _st.has(i):
		return false
	st = _st[i]
	if st["why"] == "fear" and not bool(st.get("over", false)):
		st["calm"] = 0.0 if _threat(at, hero, CALM_R if foes.size() > 0 else SWING_R) != Vector2.INF else float(st["calm"]) + dt
		if float(st["calm"]) > (1.0 if bool(st["swing"]) else CALM_FOR):
			st["over"] = true
			_go_back(i, st)
	var steps: Array = st["steps"]
	if steps.is_empty() or _step(i, st, steps[0], dt):
		if not steps.is_empty():
			steps.pop_front()
			st["t"] = 0.0
			st["begun"] = false
		if steps.is_empty():
			_st.erase(i)
			view.resume(i)
	return true


## 바탕이 앉은 자세인 사람이 일어나서 clip을 하고 다시 앉는다. 그럴 수 없으면 false.
func stand_for(i: int, clip: String) -> bool:
	var base := LifeMoves.posture(view.npcs[i].current)
	if not UP.has(base) or view.pinned(i):
		return false
	var a := view.npcs[i].anim.get_animation(clip)
	var secs := a.length - 0.4 if a.loop_mode == Animation.LOOP_NONE else maxf(a.length, 5.0)
	var st := _begin(i, "stand")
	st["steps"] = [["clip", _up(i, base), 0.0], ["clip", clip, secs]]
	_go_back(i, st)
	return true


func _begin(i: int, why: String) -> Dictionary:
	var cm := view.npcs[i]
	var old: Dictionary = _st.get(i, {})
	var st := {"why": why, "steps": [], "home": old.get("home", view.home_of(i)), "yaw": old.get("yaw", view.yaw_of(i)),
		"calm": 0.0, "t": 0.0, "begun": false, "v": 0.0, "swing": false}
	_st[i] = st
	cm.pace(1.0)
	return st


func _threat(at: Vector2, hero: Vector2, r: float) -> Vector2:
	var best := Vector2.INF
	var bd := r * r
	for f in foes:
		var d := f.distance_squared_to(at)
		if d < bd:
			bd = d
			best = f
	if best == Vector2.INF and swinging and hero.distance_squared_to(at) < SWING_R * SWING_R:
		return hero
	return best


func _up(i: int, from: String) -> String:
	return "l_up_ground" if from == "ground" and LifeMoves.kind(view.npc_src(i)) in ["old", "hurt"] else str(UP[from])


## 겁먹음: 사람마다 다르게.
func _scare(i: int, at: Vector2, threat: Vector2, swing: bool) -> void:
	var cm := view.npcs[i]
	var n := LifeMoves.seed_of(view.npc_src(i))
	var pose := LifeMoves.posture(cm.current)
	var stuck := view.pinned(i)
	var st := _begin(i, "fear")
	st["swing"] = swing
	var steps: Array = st["steps"]
	steps.append(["wait", float(n % 9) * 0.05])   # 알아채는 때가 사람마다 조금 다르다
	if FEAR_LOW.has(pose):
		if stuck or swing or pose == "chair" or pose == "crouch" or n % 3 == 0:
			steps.append(["stay", FEAR_LOW[pose]])
			return
		steps.append(["clip", "l_up_sit" if pose == "ground" else UP[pose], 0.0, 1.35])
	var hold := str(FROZEN[(n / 3) % FROZEN.size()])
	if stuck:
		steps.append(["face", threat])
		steps.append(["stay", hold])
		return
	var way := n % 3
	if swing:
		way = 0
	var away := _room(i, at, threat, 1.1 if swing else ([2.4, 6.5, 0.0][way] as float))
	if away == Vector2.INF:
		way = 2
	match way:
		0:
			steps.append(["back", away, "l_back" if LifeMoves.kind(view.npc_src(i)) == "old" else "l_back_fear", 1.0 if swing else 0.85])
			steps.append(["stay", hold])
		1:
			steps.append(["run", away, FLEE[(n / 3) % FLEE.size()]])
			steps.append(["face", threat])
			steps.append(["clip", "l_crouch_down", 0.0, 1.5])
			steps.append(["stay", "l_cower" if n % 2 == 0 else "l_cower_b"])
		_:
			steps.append(["clip", "l_crouch_down", 0.0, 1.6])
			steps.append(["stay", "l_cower_b" if n % 2 == 0 else "l_cower"])


## 위협에서 멀어지는 쪽으로 far만큼 비어 있는 자리. 없으면 INF.
func _room(i: int, at: Vector2, threat: Vector2, far: float) -> Vector2:
	if view.nav == null or far <= 0.0:
		return Vector2.INF
	var dir := (at - threat).normalized() if at.distance_to(threat) > 0.05 else Vector2.RIGHT
	var side := 1.0 if LifeMoves.seed_of(view.npc_src(i)) % 2 == 0 else -1.0   # 옆 사람과 같은 길로 겹쳐 달아나지 않게
	for turn: float in [0.25, -0.2, 0.7, -0.7, 1.1, -1.1]:
		var way := dir.rotated(turn * side)
		var to := at + way * far
		if view.nav.line_clear(at + way * minf(MapView.STROLL_OUT, far * 0.9), to) and view.clear_of_people(i, at, to):
			return to
	return Vector2.INF


func _greet(i: int, at: Vector2, hero: Vector2, now: float) -> void:
	var pr := view.npc_src(i)
	if view.hush or at.distance_squared_to(hero) > GREET_R * GREET_R or now < _greet_at or view.is_moved(i):
		return
	if now - float(_met.get(i, -INF)) < GREET_AGAIN or LifeMoves.posture(view.npcs[i].current) != "stand" or view.strolling(i):
		return
	_met[i] = now
	var ways: Array = LifeMoves.GREET[LifeMoves.kind(pr)]
	if ways.is_empty() or pr.has("hold") or pr.has("set") or LifeMoves.seed_of(pr) % 100 >= GREET_SHARE:
		return
	_greet_at = now + 1.4
	var st := _begin(i, "greet")
	st["steps"] = [["face", hero], ["clip", ways[LifeMoves.seed_of(pr) / 7 % ways.size()], 0.0], ["clip", view.base_of(i), 1.6], ["yaw"]]


## 원래 자리·보던 쪽·앉은 자세로 돌아가는 차례를 덧붙인다.
func _go_back(i: int, st: Dictionary) -> void:
	var steps: Array = st["steps"]
	var now := LifeMoves.posture(view.npcs[i].current)
	var base := LifeMoves.posture(view.base_of(i))
	if st["why"] == "fear":
		var moved: bool = (st["home"] as Vector2).distance_to(Vector2(view.npcs[i].position.x, view.npcs[i].position.z)) > 0.1 \
			or absf(angle_difference(float(st["yaw"]), view.npcs[i].rotation.y)) > 0.1
		steps.clear()
		if now == base and not moved:
			return
		if UP.has(now):
			steps.append(["clip", _up(i, now), 0.0])
		elif steps.is_empty():
			steps.append(["clip", "l_wait_watch", 2.4])   # 둘러보고 나서야 돌아간다
	steps.append(["home"])
	steps.append(["yaw"])
	if DOWN.has(base):
		steps.append(["clip", DOWN[base], 0.0])


## 앉는 동작이 몸을 옮기고 돌리는 만큼 미리 어긋난 자리(거기서 앉으면 꼭 제자리다).
func _stand_at(i: int, st: Dictionary) -> Array:
	var yaw := float(st["yaw"])
	var spot: Vector2 = st["home"]
	var base := LifeMoves.posture(view.base_of(i))
	if DOWN.has(base):
		var s: Vector3 = LifeTable.SHIFT[DOWN[base]]
		yaw -= s.z
		spot -= _turned(s, yaw) * view.npcs[i].scale.x
	return [spot, yaw]


## 동작이 옮기는 거리(왼쪽, 앞)를 지도 위 방향으로. 모델 앞 = 노드의 +x, 왼쪽 = 노드의 −z.
static func _turned(s: Vector3, yaw: float) -> Vector2:
	var v := Basis(Vector3.UP, yaw) * Vector3(s.y, 0.0, -s.x)
	return Vector2(v.x, v.z)


## 한 단계. 끝났으면 true.
func _step(i: int, st: Dictionary, s: Array, dt: float) -> bool:
	var cm := view.npcs[i]
	var first := not bool(st["begun"])
	st["begun"] = true
	st["t"] = float(st["t"]) + dt
	var at := Vector2(cm.position.x, cm.position.z)
	var pr := view.npc_src(i)
	match s[0]:
		"wait":
			return float(st["t"]) >= float(s[1])
		"stay":
			if first:
				cm.play(s[1], 0.35)
			return false
		"clip":
			var speed: float = s[3] if s.size() > 3 else 1.0
			if first:
				cm.play(s[1], 0.35, speed)
				st["k"] = 0.0
				st["from"] = cm.rotation.y
			var length := cm.anim.get_animation(s[1]).length
			if LifeTable.SHIFT.has(s[1]):
				var k := clampf(cm.anim.current_animation_position / length, 0.0, 1.0) if cm.anim.is_playing() else 1.0
				k = k * k * (3.0 - 2.0 * k)
				var d: Vector3 = LifeTable.SHIFT[s[1]]
				var move := _turned(d, float(st["from"])) * cm.scale.x * (k - float(st["k"]))
				cm.position += Vector3(move.x, 0.0, move.y)
				cm.rotation.y += d.z * (k - float(st["k"]))
				st["k"] = k
				return k >= 1.0
			return float(st["t"]) >= (float(s[2]) if float(s[2]) > 0.0 else length / speed - 0.35)
		"back", "run":
			var to: Vector2 = s[1]
			var left := at.distance_to(to)
			if left < 0.05:
				return true
			var clip := str(s[2])
			var stride := CharacterModel.stride(clip) * cm.scale.x
			var top: float = stride * (1.35 if s[0] == "back" else 1.3)
			st["v"] = move_toward(float(st["v"]) if not first else 0.0, minf(top, maxf(left * 3.0, stride * 0.6)), dt * 5.0)
			var want := -(to - at).angle() + (PI if s[0] == "back" else 0.0)
			var off := absf(angle_difference(cm.rotation.y, want))
			cm.rotation.y = rotate_toward(cm.rotation.y, want, dt * minf(6.0, 1.0 + off * 6.0))
			var v := float(st["v"]) * clampf(1.4 - off, 0.15, 1.0)
			var p := at.move_toward(to, v * dt)
			cm.position = Vector3(p.x, cm.position.y, p.y)
			if first:
				cm.play(clip, 0.2)
			cm.pace(clampf(v / stride, 0.6, 1.5))
			return false
		"home":
			var goal: Vector2 = _stand_at(i, st)[0]
			var left := at.distance_to(goal)
			if left < 0.03:
				cm.position = Vector3(goal.x, cm.position.y, goal.y)
				return true
			var who := LifeMoves.kind(pr)
			var top := float({"old": 0.62, "hurt": 0.6, "big": 0.95, "child": 1.4}.get(who, 1.1))
			var want := -(goal - at).angle()
			var off := absf(angle_difference(cm.rotation.y, want))
			if left < 0.6 and off > 1.2:     # 한 걸음이면 돌아서지 않고 게걸음으로 물러선다
				want = cm.rotation.y
				off = 0.0
				top = 0.45
			cm.rotation.y = rotate_toward(cm.rotation.y, want, dt * minf(3.0, 0.6 + off * 4.0))
			st["v"] = move_toward(0.0 if first else float(st["v"]), minf(top * clampf(1.3 - off, 0.2, 1.0), maxf(left * 1.8, 0.25)), dt * 1.8)
			var p := at.move_toward(goal, float(st["v"]) * dt)
			cm.position = Vector3(p.x, cm.position.y, p.y)
			var g := LifeMoves.gait(who, LifeMoves.seed_of(pr), maxf(float(st["v"]), 0.3) / cm.scale.x, cm.current)
			cm.play_gait(g[0], 0.35, g[1], 0.0, CharacterModel.stride(cm.current) > 0.0)
			cm.pace(g[1])
			return false
		"face", "yaw":
			var want: float
			if s[0] == "yaw":
				want = _stand_at(i, st)[1]
			else:
				want = -((s[1] as Vector2) - at).angle()
				if absf(angle_difference(cm.rotation.y, want)) < 0.5:
					return true
			if LifeMoves.turn(cm, LifeMoves.kind(pr), LifeMoves.seed_of(pr), want, dt):
				return false
			if absf(angle_difference(cm.rotation.y, want)) > 0.02:
				return false
			return true
	return true


## 고개로 쳐다본다. 앉아 일하던 사람은 잠깐 보고 하던 일로 돌아간다.
func _turn_head(i: int, at: Vector2, to: Vector2, now: float, dt: float) -> void:
	var cm := view.npcs[i]
	if cm.lean == null:
		return
	var want := 0.0
	var fear := scared(i)
	if at.distance_squared_to(to) < SEE_R * SEE_R or fear:
		if not _seen.has(i):
			_seen[i] = now
		var off := angle_difference(cm.rotation.y, -(to - at).angle())
		var bored := LifeMoves.posture(cm.current) != "stand" and now - float(_seen[i]) > GLANCE and not fear
		if absf(off) < 1.9 and not bored and CharacterModel.stride(cm.current) <= 0.0:
			want = clampf(off, -HEAD_MAX, HEAD_MAX) * 0.85
	elif _seen.has(i) and at.distance_squared_to(to) > SEE_R * SEE_R * 2.0:
		_seen.erase(i)
	var head := float(_head.get(i, 0.0))
	if want == 0.0 and absf(head) < 0.002:
		if head != 0.0:
			_head.erase(i)
			cm.heed = 0.0
		return
	head = move_toward(lerpf(head, want, 1.0 - exp(-dt / 0.22)), want, dt * 0.05)
	_head[i] = head
	cm.heed = head
