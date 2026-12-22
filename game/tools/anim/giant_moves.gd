extends SceneTree
## 거인 보스 동작 굽기(g1.3.241, 성훈 님 12-22 「보스들이 그냥 허수아비 마냥 서있고 뭔 패턴들만 나오는게 문제」):
## 사람 뼈대에 열쇠 자세(골반·허리·목·두 손 자리·두 발 자리)를 얹고 팔다리를 두 마디로 풀어 30fps로 굽는다
## → assets/characters/boss_moves.res(이름은 g_ = 묘역의 문지기). 주인공 동작 묶음에 더해져 모든 사람 뼈대 몸이 쓸 수 있다.
##   godot --headless --path game -s res://tools/anim/giant_moves.gd
## 길이 = 뼈대 m(키 1.8, 엉덩이 0.95), 각도 = 도. 앞 = +Z, 위 = +Y, 왼쪽 = +X.
## 몸통 칸: up·fwd·side 골반 옮김, lean 골반째 앞으로 숙임, yaw 골반째 왼쪽으로 돌림, roll 왼쪽으로 기울임,
##   bend 허리 숙임, turn 허리 왼쪽으로 돌림, tilt 허리 왼쪽으로 기울임, nod 고개 숙임, look 고개 왼쪽.
## 손 칸: hl·hr = 가슴 틀에서의 손목 자리 [왼쪽, 위, 앞](몸이 돌면 손도 따라 돈다), gl·gr = 바닥 틀에서의 자리, wl·wr = 0 가슴 틀 ~ 1 바닥 틀.
##   el·er = 팔꿈치가 벌어지는 각(0 = 아래, 90 = 옆).  발 칸: fl·fr = 선 자리에서 옮김 [왼쪽, 위, 앞], pl·pr = 발끝 든 각.
## 연장 칸: tr = 오른손에 쥔 자루가 향하는 쪽, th = 그 머리가 보는 쪽(위·앞이 바닥 틀이고 yaw + turn만큼만 돈다), two = 왼손도 자루를 쥔 정도.
## haft = 두 손으로 쥐었을 때 왼손이 오른손보다 자루 뒤로 물러난 거리.
## 문짝 칸(왼손에 붙은 방패): sn = 앞면이 보는 쪽, su = 위쪽 모서리가 향하는 쪽(tr과 같은 틀). sn이 0이면 손목을 곧게 둔다.
## spin = 허리 위만 왼쪽으로 돈 각(한 바퀴를 넘어도 된다 — 기계 몸만).
## feet = 두 발과 무릎이 몸 가운데를 축으로 왼쪽으로 돌아선 각(뒤로 돌아설 때 yaw와 함께).
## 칸마다 단조 3차 보간(열쇠 사이는 둥글고 넘치지 않음). 빠진 칸은 앞 열쇠 값을 잇는다.
## 걸음(gait): 디딘 발은 몸이 가는 만큼 정확히 뒤로 밀려 미끄러지지 않는다 — 몸은 상대를 본 채 앞·옆·뒤로 걷는다.

const OUT := "res://assets/characters/boss_moves.res"
const FPS := 30.0
const NUM := ["up", "fwd", "side", "lean", "yaw", "roll", "bend", "turn", "tilt", "nod", "look", "wl", "wr", "el", "er", "pl", "pr", "two", "spin", "feet", "haft"]
const VEC := ["hl", "hr", "gl", "gr", "fl", "fr", "tr", "th", "sn", "su"]
const WIDE := 0.17         ## 선 자세에서 발이 옆으로 벌어진 거리(엉덩이 중심에서)
## 짐을 진 거인의 선 자세(모든 동작이 여기서 시작해 여기로 끝난다)
const STAND := {"up": -0.1, "fwd": -0.02, "side": 0.0, "lean": 12.0, "yaw": 0.0, "roll": 0.0, "bend": 16.0, "turn": 0.0, "tilt": 0.0,
	"nod": -14.0, "look": 0.0, "wl": 0.0, "wr": 0.0, "el": 38.0, "er": 38.0, "pl": 0.0, "pr": 0.0,
	"hl": [0.34, -0.28, 0.14], "hr": [-0.34, -0.28, 0.14], "gl": [0.3, 0.2, 0.5], "gr": [-0.3, 0.2, 0.5],
	"fl": [0.0, 0.0, 0.1], "fr": [0.0, 0.0, -0.08], "two": 0.0, "spin": 0.0, "feet": 0.0, "haft": 0.36, "tr": [0, 0, 0], "th": [0, 1, 0], "sn": [0, 0, 0], "su": [0, 1, 0]}

const SETS := [preload("res://tools/anim/giant_clips.gd"), preload("res://tools/anim/morc_clips.gd"), preload("res://tools/anim/colossus_clips.gd"), preload("res://tools/anim/keeper_clips.gd"), preload("res://tools/anim/gate_clips.gd")]
## 드랄의 문짝이 쉬는 자세에서 보는 쪽(앞면)과 위(mh_foes.py의 SHIELD_N·SHIELD_U를 Godot 축으로)
const GATE_N := Vector3(0.84, 0.45, 0.30)
const GATE_U := Vector3(-0.54, 0.68, 0.49)

var _sk: Skeleton3D
var _lq: Array[Quaternion] = []
var _lp: Array[Vector3] = []
var _g: Array[Transform3D] = []
var _rest: Array[Transform3D] = []
var _b := {}


func _initialize() -> void:
	var inst := (load("res://assets/characters/foe_gatekeeper.glb") as PackedScene).instantiate()
	root.add_child(inst)
	_sk = inst.find_child("Skeleton3D", true, false)
	var n := _sk.get_bone_count()
	_lq.resize(n)
	_lp.resize(n)
	_g.resize(n)
	for b in n:
		_b[_sk.get_bone_name(b)] = b
		_rest.append(_sk.get_bone_global_rest(b))
	var lib := AnimationLibrary.new()
	var path := str(inst.get_path_to(_sk))
	for st: GDScript in SETS:
		var poses: Dictionary = st.get("POSES")
		var gaits: Dictionary = st.get("GAITS")
		for nm: String in poses:
			lib.add_animation(nm, _bake(poses[nm], path, nm))
		for nm: String in gaits:
			lib.add_animation(nm, _bake_gait(gaits[nm], path))
	print("저장 ", error_string(ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS)), " ", lib.get_animation_list().size(), "개")
	quit()


func _new_anim(length: float, loop: bool, path: String) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	a.track_set_path(a.add_track(Animation.TYPE_POSITION_3D), path + ":pelvis")
	for b in _sk.get_bone_count():
		a.track_set_path(a.add_track(Animation.TYPE_ROTATION_3D), path + ":" + _sk.get_bone_name(b))
	return a


func _put(a: Animation, t: float) -> void:
	a.position_track_insert_key(0, t, _lp[_b["pelvis"]])
	for b in _sk.get_bone_count():
		a.rotation_track_insert_key(b + 1, t, _lq[b].normalized())


func _bake(c: Dictionary, path: String, nm: String) -> Animation:
	var keys := _fill(c["keys"], c.get("from", {}))
	var length := float((keys[keys.size() - 1] as Dictionary)["t"])
	var a := _new_anim(length, bool(c.get("loop", false)), path)
	var n := roundi(length * FPS)
	var worst := 0.0
	for i in n + 1:
		var t := length * float(i) / float(n)
		var k := _at(keys, t)
		if c.has("shake"):   # 힘을 준 떨림 [시작, 끝, 크기]
			var s: Array = c["shake"]
			if t >= float(s[0]) and t <= float(s[1]):
				k["bend"] = float(k["bend"]) + sin(t * 47.0) * float(s[2])
				k["turn"] = float(k["turn"]) + sin(t * 61.0) * float(s[2])
		if bool(c.get("breathe", false)):
			var u := sin(TAU * t / length)
			k["bend"] = float(k["bend"]) - 2.6 * u
			k["up"] = float(k["up"]) + 0.012 * u
			k["nod"] = float(k["nod"]) + 1.6 * u
		worst = maxf(worst, _pose(k, float(c.get("fist", 0.75))))
		_put(a, t)
	print("%s %.2f초 · 손발이 못 닿은 최대 %.3f" % [nm, length, worst])
	return a


## 걸음 한 바퀴. go = 가는 쪽 [왼쪽, 앞], stride = 한 바퀴에 가는 거리(배율 1), t = 한 바퀴 시간.
func _bake_gait(c: Dictionary, path: String) -> Animation:
	var base := _fill([{"t": 0.0}], c.get("pose", {}))[0] as Dictionary
	var length := float(c["t"])
	var a := _new_anim(length, true, path)
	var go := Vector2(c["go"][0], c["go"][1]).normalized()
	var duty := float(c.get("duty", 0.62))
	var half := float(c["stride"]) * duty * 0.5
	var lift := float(c.get("lift", 0.1))
	var sway := float(c.get("sway", 0.05))
	var n := roundi(length * FPS)
	for i in n + 1:
		var p := float(i) / float(n)
		var k := base.duplicate(true)
		for s in 2:
			var q := fposmod(p + 0.5 * s, 1.0)
			var f := Vector3.ZERO
			var toe := 0.0
			if q < duty:
				f = Vector3(go.x, 0.0, go.y) * lerpf(half, -half, q / duty)
			else:
				var u := (q - duty) / (1.0 - duty)
				var e := u * u * (3.0 - 2.0 * u)
				f = Vector3(go.x, 0.0, go.y) * lerpf(-half, half, e) + Vector3(0.0, lift * pow(sin(PI * u), 0.8), 0.0)
				toe = -26.0 * sin(PI * u) * (1.0 - u) * go.y + 10.0 * u * sin(PI * u) * go.y
			k["fl" if s == 0 else "fr"] = f + (base["fl" if s == 0 else "fr"] as Vector3)
			k["pl" if s == 0 else "pr"] = toe
		# 디딘 발 쪽으로 무게가 실리고, 두 발이 다 닿는 순간 몸이 내려앉는다
		var w := cos(TAU * (p - duty * 0.5))
		k["side"] = float(k["side"]) + sway * w
		k["roll"] = float(k["roll"]) - float(c.get("rock", 3.0)) * w
		k["tilt"] = float(k["tilt"]) + float(c.get("rock", 3.0)) * 0.7 * w
		var drop := cos(TAU * 2.0 * (p - (duty - 0.5) * 0.5))
		k["up"] = float(k["up"]) - float(c.get("bob", 0.03)) * (0.5 + 0.5 * drop)
		k["nod"] = float(k["nod"]) - 1.5 * drop
		var arm := float(c.get("arm", 0.1)) * sin(TAU * (p - duty * 0.5))
		k["yaw"] = float(k["yaw"]) - float(c.get("hip", 5.0)) * go.y * sin(TAU * (p - duty * 0.5 + 0.25))
		k["turn"] = float(k["turn"]) + float(c.get("hip", 5.0)) * 1.8 * go.y * sin(TAU * (p - duty * 0.5 + 0.21))
		k["hl"] = (k["hl"] as Vector3) + Vector3(0.0, 0.0, arm)
		k["hr"] = (k["hr"] as Vector3) - Vector3(0.0, 0.0, arm)
		_pose(k, float(c.get("fist", 0.6)))
		_put(a, length * p)
	return a


func _fill(src: Array, from: Dictionary) -> Array:
	var prev := {}
	for f: String in NUM:
		prev[f] = float(from.get(f, STAND[f]))
	for f: String in VEC:
		prev[f] = _v(from.get(f, STAND[f]))
	var out: Array = []
	for raw: Dictionary in src:
		var k := prev.duplicate()
		k["t"] = float(raw["t"])
		if raw.has("stand"):   # 선 자세로 돌아온다
			for f: String in NUM:
				k[f] = float(from.get(f, STAND[f]))
			for f: String in VEC:
				k[f] = _v(from.get(f, STAND[f]))
		for f: String in raw:
			if NUM.has(f):
				k[f] = float(raw[f])
			elif VEC.has(f):
				k[f] = _v(raw[f])
		out.append(k)
		prev = k
	return out


func _v(a: Variant) -> Vector3:
	return a if a is Vector3 else Vector3(a[0], a[1], a[2])


## 단조 3차(PCHIP) 보간.
func _at(keys: Array, t: float) -> Dictionary:
	var n := keys.size()
	if n == 1:
		return (keys[0] as Dictionary).duplicate()
	var i := 0
	while i + 2 < n and float(keys[i + 1]["t"]) <= t:
		i += 1
	var h := float(keys[i + 1]["t"]) - float(keys[i]["t"])
	var u := clampf((t - float(keys[i]["t"])) / maxf(h, 1e-4), 0.0, 1.0)
	var o := {}
	for f: String in NUM:
		o[f] = _her(keys, i, u, h, func(k: Dictionary) -> float: return k[f])
	for f: String in VEC:
		o[f] = Vector3(_her(keys, i, u, h, func(k: Dictionary) -> float: return (k[f] as Vector3).x),
			_her(keys, i, u, h, func(k: Dictionary) -> float: return (k[f] as Vector3).y),
			_her(keys, i, u, h, func(k: Dictionary) -> float: return (k[f] as Vector3).z))
	return o


func _her(keys: Array, i: int, u: float, h: float, get_v: Callable) -> float:
	var a: float = get_v.call(keys[i])
	var b: float = get_v.call(keys[i + 1])
	var m0 := _slope(keys, i, get_v) * h
	var m1 := _slope(keys, i + 1, get_v) * h
	var u2 := u * u
	var u3 := u2 * u
	return (2.0 * u3 - 3.0 * u2 + 1.0) * a + (u3 - 2.0 * u2 + u) * m0 + (-2.0 * u3 + 3.0 * u2) * b + (u3 - u2) * m1


func _slope(keys: Array, i: int, get_v: Callable) -> float:
	if i == 0 or i == keys.size() - 1:
		return 0.0
	var h0 := float(keys[i]["t"]) - float(keys[i - 1]["t"])
	var h1 := float(keys[i + 1]["t"]) - float(keys[i]["t"])
	var here: float = get_v.call(keys[i])
	var d0: float = (here - float(get_v.call(keys[i - 1]))) / maxf(h0, 1e-4)
	var d1: float = (float(get_v.call(keys[i + 1])) - here) / maxf(h1, 1e-4)
	if d0 * d1 <= 0.0:
		return 0.0
	var w1 := 2.0 * h1 + h0
	var w2 := h1 + 2.0 * h0
	return (w1 + w2) / (w1 / d0 + w2 / d1)


# ------------------------------------------------------------------ 자세 풀기

func _local(b: int) -> Transform3D:
	return Transform3D(Basis(_lq[b]), _lp[b])


func _solve_from(b: int) -> void:
	var p := _sk.get_bone_parent(b)
	_g[b] = _local(b) if p < 0 else _g[p] * _local(b)
	for c in _sk.get_bone_children(b):
		_solve_from(c)


func _set_rot(b: int, q: Quaternion) -> void:
	var p := _sk.get_bone_parent(b)
	_lq[b] = ((_g[p].basis.get_rotation_quaternion().inverse() if p >= 0 else Quaternion.IDENTITY) * q).normalized()
	_solve_from(b)


func _q(b: int) -> Quaternion:
	return _g[b].basis.get_rotation_quaternion()


## 뼈를 (자기 부모가 돈 만큼 돈) 몸 축으로 돌린다: x = 숙임, y = 왼쪽 돌림, z = 왼쪽 기울임
func _twist(b: int, body: Quaternion, pitch: float, turn: float, tilt: float) -> Quaternion:
	var d := Quaternion(Vector3.UP, deg_to_rad(turn)) * Quaternion(Vector3.RIGHT, deg_to_rad(pitch)) * Quaternion(Vector3.BACK, deg_to_rad(-tilt))
	var q := body * d
	_set_rot(b, q * _rest[b].basis.get_rotation_quaternion())
	return q


func _pose(k: Dictionary, fist: float) -> float:
	for b in _sk.get_bone_count():
		_lq[b] = _sk.get_bone_rest(b).basis.get_rotation_quaternion()
		_lp[b] = _sk.get_bone_rest(b).origin
	var pel: int = _b["pelvis"]
	var par := _sk.get_bone_parent(pel)
	_solve_from(0)
	_lp[pel] = _g[par].affine_inverse() * (_rest[pel].origin + Vector3(float(k["side"]), float(k["up"]), float(k["fwd"])))
	_solve_from(pel)
	var q := _twist(pel, Quaternion.IDENTITY, float(k["lean"]), float(k["yaw"]), float(k["roll"]))
	for s: Array in [["spine_01", 0.3], ["spine_02", 0.35], ["spine_03", 0.35]]:
		var f := float(s[1])
		q = _twist(_b[s[0]], q, float(k["bend"]) * f, float(k["turn"]) * f + (float(k["spin"]) if s[0] == "spine_01" else 0.0), float(k["tilt"]) * f)
	var chest: int = _b["spine_03"]
	var cq := q
	var c0 := _g[chest].origin
	var nq := _twist(_b["neck_01"], cq, float(k["nod"]) * 0.45, float(k["look"]) * 0.45, 0.0)
	_twist(_b["Head"], nq, float(k["nod"]) * 0.55, float(k["look"]) * 0.55, 0.0)
	var off := 0.0
	var tool_dir := Quaternion(Vector3.UP, deg_to_rad(float(k["yaw"]) + float(k["turn"]))) * (k["tr"] as Vector3)
	for s: String in ["r", "l"]:   # 연장을 쥔 오른손이 먼저, 왼손은 그 자루를 따라간다
		var sg := 1.0 if s == "l" else -1.0
		# 팔: 어깨도 손을 따라 조금 든다
		var goal := (c0 + cq * (k["h" + s] as Vector3)).lerp(k["g" + s] as Vector3, float(k["w" + s]))
		if s == "l" and float(k["two"]) > 0.0:
			goal = goal.lerp(_g[_b["hand_r"]].origin - tool_dir.normalized() * float(k["haft"]), float(k["two"]))
		var cl: int = _b["clavicle_" + s]
		var up: int = _b["upperarm_" + s]
		var lo: int = _b["lowerarm_" + s]
		var ha: int = _b["hand_" + s]
		var to := cq.inverse() * (goal - _g[up].origin)
		var hike := clampf(to.y, -0.5, 0.55) * 30.0
		_set_rot(cl, cq * Quaternion(Vector3.BACK, deg_to_rad(sg * maxf(hike, 0.0))) * Quaternion(Vector3.UP, deg_to_rad(-sg * clampf(to.z, -0.4, 0.5) * 30.0)) * _rest[cl].basis.get_rotation_quaternion())
		var e := deg_to_rad(float(k["e" + s]))
		var pole := cq * Vector3(sg * sin(e), -cos(e), -0.45).normalized()
		off = maxf(off, _limb(up, lo, ha, goal, pole))
		_set_rot(ha, _aim(lo, _rest[lo], _rest[ha]))
		if s == "r" and tool_dir.length_squared() > 0.01:   # 쥔 연장이 tr을 향하고 머리가 th를 보게 손목을 돌린다(쉬는 자세의 자루 = 앞, 머리 = 위)
			var face := Quaternion(Vector3.UP, deg_to_rad(float(k["yaw"]) + float(k["turn"]))) * (k["th"] as Vector3)
			_set_rot(ha, _frame(tool_dir.normalized(), face) * _frame(Vector3.BACK, Vector3.UP).inverse() * _rest[ha].basis.get_rotation_quaternion())
		var sn: Vector3 = k["sn"]
		if s == "l" and sn.length_squared() > 0.01:
			var turn := Quaternion(Vector3.UP, deg_to_rad(float(k["yaw"]) + float(k["turn"])))
			_set_rot(ha, turn * _frame(sn.normalized(), k["su"]) * _frame(GATE_N.normalized(), GATE_U).inverse() * _rest[ha].basis.get_rotation_quaternion())
		_curl(s, fist)
		# 다리
		var th: int = _b["thigh_" + s]
		var ca: int = _b["calf_" + s]
		var fo: int = _b["foot_" + s]
		var d: Vector3 = k["f" + s]
		var about := Quaternion(Vector3.UP, deg_to_rad(float(k["feet"])))
		var fg := about * (_rest[fo].origin + Vector3(sg * (WIDE - 0.091), 0.0, 0.0) + d)
		var pitch := float(k["p" + s])
		if pitch < 0.0:   # 뒤꿈치가 들리면 발목도 오른다
			fg.y += 0.13 * sin(deg_to_rad(-pitch))
		off = maxf(off, _limb(th, ca, fo, fg, about * Vector3(sg * 0.28, 0.0, 1.0)))
		_set_rot(fo, about * Quaternion(Vector3.UP, deg_to_rad(sg * 16.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(-pitch)) * _rest[fo].basis.get_rotation_quaternion())
	return off


## 손을 아래팔 방향 그대로(손목 곧게).
func _aim(lo: int, rlo: Transform3D, rha: Transform3D) -> Quaternion:
	return _q(lo) * (rlo.basis.get_rotation_quaternion().inverse() * rha.basis.get_rotation_quaternion())


## 두 마디 팔다리: 끝이 goal에, 가운데 마디가 pole 쪽으로. 돌려줌 = 못 닿은 거리.
func _limb(up: int, lo: int, en: int, goal: Vector3, pole: Vector3) -> float:
	var a := _g[up].origin
	var l1 := _rest[up].origin.distance_to(_rest[lo].origin)
	var l2 := _rest[lo].origin.distance_to(_rest[en].origin)
	var raw := a.distance_to(goal)
	var d := clampf(raw, absf(l1 - l2) + 0.03, l1 + l2 - 0.004)
	var dir := (goal - a).normalized()
	var side := (pole - dir * pole.dot(dir)).normalized()
	var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var mid := a + dir * along + side * sqrt(maxf(l1 * l1 - along * along, 0.0))
	var tip := a + dir * d
	# 쉬는 자세의 뼈 축 + 굽는 쪽을 함께 맞춘다(비틀림이 튀지 않게)
	var r1 := (_rest[lo].origin - _rest[up].origin).normalized()
	var r2 := (_rest[en].origin - _rest[lo].origin).normalized()
	var arm := absf(r1.x) > 0.7
	var rs := Vector3(0, -0.35, -1).normalized() if arm else Vector3(0, 0, 1)
	_set_rot(up, _frame((mid - a).normalized(), side) * _frame(r1, rs).inverse() * _rest[up].basis.get_rotation_quaternion())
	_set_rot(lo, _frame((tip - mid).normalized(), side) * _frame(r2, rs).inverse() * _rest[lo].basis.get_rotation_quaternion())
	return raw - d


func _frame(y: Vector3, side: Vector3) -> Quaternion:
	var z := (side - y * side.dot(y)).normalized()
	return Basis(y.cross(z), y, z).get_rotation_quaternion()


func _curl(s: String, k: float) -> void:
	for f: String in ["index", "middle", "ring", "pinky"]:
		for j: Array in [["_01_", 70.0], ["_02_", 85.0], ["_03_", 55.0]]:
			var b: int = _b[f + str(j[0]) + s]
			_lq[b] = _lq[b] * Quaternion(Vector3.RIGHT, deg_to_rad(float(j[1]) * k))
	for j: Array in [["thumb_02_", 30.0], ["thumb_03_", 40.0]]:
		var b: int = _b[str(j[0]) + s]
		_lq[b] = _lq[b] * Quaternion(Vector3.RIGHT, deg_to_rad(float(j[1]) * k))
	_solve_from(_b["hand_" + s])
