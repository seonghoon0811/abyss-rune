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
## 석궁 칸(왼손 연장): ml = 살이 나가는 쪽, mh = 활대가 누운 쪽(tr과 같은 틀). ml이 0이면 쓰지 않는다.
## 활 칸(왼손): bl = 살이 나가는 쪽, bh = 윗활대가 향하는 쪽(tr과 같은 틀). bl이 0이면 쓰지 않는다.
## spin = 허리 위만 왼쪽으로 돈 각(한 바퀴를 넘어도 된다 — 기계 몸만).
## feet = 두 발과 무릎이 몸 가운데를 축으로 왼쪽으로 돌아선 각(뒤로 돌아설 때 yaw와 함께).
## spike = 손목 너머로 더 뻗은 길이(팔뚝에서 자란 결정 다리, g1.3.409). 바닥 틀(wl·wr = 1)에서는 gl·gr이 손목이 아니라 그 끝의 자리다.
## 한 번 하는 동작은 그 위에 칸마다 무게가 다른 용수철을 얹는다(_loosen). rigid = 기계 몸이라 얹지 않음, drag = 매달린 것의 무게.
## 칸마다 단조 3차 보간(열쇠 사이는 둥글고 넘치지 않음). 빠진 칸은 앞 열쇠 값을 잇는다.
## 걸음(gait): 디딘 발은 몸이 가는 만큼 정확히 뒤로 밀려 미끄러지지 않는다 — 몸은 상대를 본 채 앞·옆·뒤로 걷는다.

const OUT := "res://assets/characters/boss_moves.res"
const FPS := 30.0
const NUM := ["up", "fwd", "side", "lean", "yaw", "roll", "bend", "turn", "tilt", "nod", "look", "wl", "wr", "el", "er", "pl", "pr", "two", "spin", "feet", "haft", "spike"]
const VEC := ["hl", "hr", "gl", "gr", "fl", "fr", "tr", "th", "sn", "su", "ml", "mh", "bl", "bh"]
const ARM_REACH := 0.965   ## 팔은 끝까지 펴도 팔꿈치가 조금 굽는다(막대기처럼 잠기지 않게)
const WIDE := 0.17         ## 선 자세에서 발이 옆으로 벌어진 거리(엉덩이 중심에서)
## 짐을 진 거인의 선 자세(모든 동작이 여기서 시작해 여기로 끝난다)
const STAND := {"up": -0.04, "fwd": -0.02, "side": 0.0, "lean": 12.0, "yaw": 0.0, "roll": 0.0, "bend": 16.0, "turn": 0.0, "tilt": 0.0,
	"nod": -14.0, "look": 0.0, "wl": 0.0, "wr": 0.0, "el": 38.0, "er": 38.0, "pl": 0.0, "pr": 0.0,
	"hl": [0.34, -0.28, 0.14], "hr": [-0.34, -0.28, 0.14], "gl": [0.3, 0.2, 0.5], "gr": [-0.3, 0.2, 0.5],
	"fl": [0.0, 0.0, 0.1], "fr": [0.0, 0.0, -0.08], "two": 0.0, "spin": 0.0, "feet": 0.0, "haft": 0.36, "spike": 0.0, "tr": [0, 0, 0], "th": [0, 1, 0], "sn": [0, 0, 0], "su": [0, 1, 0], "ml": [0, 0, 0], "mh": [1, 0, 0], "bl": [0, 0, 0], "bh": [0, 1, 0]}

const SETS := [preload("res://tools/anim/own_clips_n.gd"), preload("res://tools/anim/own_clips_m.gd"), preload("res://tools/anim/own_clips_l.gd"), preload("res://tools/anim/own_clips_h.gd"), preload("res://tools/anim/own_clips_i.gd"), preload("res://tools/anim/own_clips_j.gd"), preload("res://tools/anim/own_clips_k.gd"), preload("res://tools/anim/own_clips_g.gd"), preload("res://tools/anim/own_clips_f.gd"), preload("res://tools/anim/own_clips_e.gd"), preload("res://tools/anim/gait_clips.gd"), preload("res://tools/anim/hold_clips.gd"), preload("res://tools/anim/post_clips.gd"), preload("res://tools/anim/cis_clips.gd"), preload("res://tools/anim/hama_clips.gd"), preload("res://tools/anim/glim_clips.gd"), preload("res://tools/anim/land_clips.gd"), preload("res://tools/anim/bargon_clips.gd"), preload("res://tools/anim/ice_clips.gd"), preload("res://tools/anim/giant_clips.gd"), preload("res://tools/anim/morc_clips.gd"), preload("res://tools/anim/colossus_clips.gd"), preload("res://tools/anim/plinth_clips.gd"), preload("res://tools/anim/lord_clips.gd"), preload("res://tools/anim/priest_clips.gd"), preload("res://tools/anim/kinan_clips.gd"), preload("res://tools/anim/keeper_clips.gd"), preload("res://tools/anim/gate_clips.gd"), preload("res://tools/anim/foe_clips.gd"), preload("res://tools/anim/weapon_clips.gd"), preload("res://tools/anim/rune_clips.gd"), preload("res://tools/anim/levy_clips.gd"), preload("res://tools/anim/levy_head_clips.gd"), preload("res://tools/anim/own_clips.gd"), preload("res://tools/anim/own_clips_b.gd"), preload("res://tools/anim/own_clips_c.gd"), preload("res://tools/anim/own_clips_d.gd"), preload("res://tools/anim/forest_clips.gd"), preload("res://tools/anim/chain_clips.gd"), preload("res://tools/anim/quench_clips.gd"), preload("res://tools/anim/oslan_clips.gd"), preload("res://tools/anim/crown_clips.gd"), preload("res://tools/anim/last_clips.gd")]
## 드랄의 문짝이 쉬는 자세에서 보는 쪽(앞면)과 위(mh_foes.py의 SHIELD_N·SHIELD_U를 Godot 축으로)
const GATE_N := Vector3(0.84, 0.45, 0.30)
const GATE_U := Vector3(-0.54, 0.68, 0.49)
## 왕관 활잡이의 활이 쉬는 자세에서 살을 보내는 쪽과 위(crown_foes.py가 지을 때 찍어 주는 값)
const BOW_N := Vector3(0.6650, -0.7033, 0.2512)
const BOW_U := Vector3(-0.1209, 0.2306, 0.9655)

var _sk: Skeleton3D
var _lq: Array[Quaternion] = []
var _lp: Array[Vector3] = []
var _g: Array[Transform3D] = []
var _rest: Array[Transform3D] = []
var _b := {}
var _ground := Vector2.ZERO   ## 이 동작이 쥔 자루의 뒤·앞 길이(ground), 없으면 0
var _want := {}   ## 이번 자세가 발목을 두려던 자리(foot_l·foot_r)


var _held := {}   ## 방금 푼 자세의 연장·팔꿈치 틀(_unflip이 읽는다)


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
	var only: PackedStringArray = []   # -- --only=ne_,nz_hand : 그 앞머리만 다시 굽고 나머지는 저장된 것을 그대로 둔다(전부는 2분 가까이)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=").split(",", false)
	if not only.is_empty():
		var old := load(OUT) as AnimationLibrary
		for nm in old.get_animation_list():
			if not Array(only).any(func(o: String) -> bool: return str(nm).begins_with(o)):
				lib.add_animation(nm, old.get_animation(nm))
	var wanted := func(nm: String) -> bool:
		return only.is_empty() or Array(only).any(func(o: String) -> bool: return nm.begins_with(o))
	var path := str(inst.get_path_to(_sk))
	var made := {}   # 동작 이름 → 묶음. 앞머리가 겹치면 남의 서기·걸음을 덮어쓴다
	for st: GDScript in SETS:
		var poses: Dictionary = st.get("POSES")
		var gaits: Dictionary = st.get("GAITS")
		for nm: String in poses.keys() + gaits.keys():
			if made.has(nm):
				push_error("동작 이름이 겹침: %s (%s, %s)" % [nm, made[nm], st.resource_path])
				quit(1)
				return
			made[nm] = st.resource_path
		for nm: String in poses:
			if not wanted.call(nm):
				continue
			lib.add_animation(nm, _bake(poses[nm], path, nm))
		for nm: String in gaits:
			if not wanted.call(nm):
				continue
			lib.add_animation(nm, _bake_gait(gaits[nm], path, nm))
	for step: StringName in [&"trim", &"thin", &"round_keys"]:   # 값이 그대로인 열쇠, 곧은 줄 위의 열쇠를 걷고 회전값의 눈금을 맞춘다
		(load("res://tools/anim/trim_keys.gd") as GDScript).call(step, lib)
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
	var gr: Array = c.get("ground", [0.0, 0.0])
	_ground = Vector2(float(gr[0]), float(gr[1]))
	var length := float((keys[keys.size() - 1] as Dictionary)["t"])
	var alive := bool(c.get("breathe", false))
	var still := alive and keys.size() == 2   # 서 있기: 숨 두 번에 무게를 한 번 옮긴다
	if still:
		length *= 2.0
	var hits := [] if bool(c.get("loop", false)) else _find_hits(keys)
	if not hits.is_empty():
		_widen_fit(keys, float(c.get("big", BIG)), float(c.get("fist", 0.75)))
	var a := _new_anim(length, bool(c.get("loop", false)), path)
	var n := roundi(length * FPS)
	var worst := 0.0
	var once := not bool(c.get("loop", false)) and not c.has("rigid")
	var soft := _loosen(keys, n, length, hits, float(c.get("drag", 1.0))) if once else ([] as Array[Dictionary])
	var poses: Array[Dictionary] = []
	for i in n + 1:
		var t := length * float(i) / float(n)
		var k := soft[i] if once else (keys[0] as Dictionary).duplicate(true) if still else _at(keys, t) if hits.is_empty() else _at_lead(keys, t, hits)
		if c.has("shake"):   # 힘을 준 떨림 [시작, 끝, 크기]
			var s: Array = c["shake"]
			if t >= float(s[0]) and t <= float(s[1]):
				k["bend"] = float(k["bend"]) + sin(t * 47.0) * float(s[2])
				k["turn"] = float(k["turn"]) + sin(t * 61.0) * float(s[2])
		if still:
			_stand_alive(k, t / length)
		elif alive:
			var u := sin(TAU * t / length)
			k["bend"] = float(k["bend"]) - 2.6 * u
			k["up"] = float(k["up"]) + 0.012 * u
			k["nod"] = float(k["nod"]) + 1.6 * u
		_shock(k, t, hits)
		poses.append(k)
	var beats: Array[int] = []
	for h: Array in hits:
		beats.append(roundi(float(h[1]) * FPS))
	_unflip(poses, float(c.get("fist", 0.75)), beats)
	var easy := _let_go(poses, float(c.get("fist", 0.75))) if once else {}
	var roll := _share_twist(poses, float(c.get("fist", 0.75)), bool(c.get("loop", false)), easy)
	for i in n + 1:
		worst = maxf(worst, _pose(poses[i], float(c.get("fist", 0.75))))
		if easy.has(i):
			_set_rot(_b["hand_l"], easy[i])
		_roll_arm("r", roll[0][i])
		_roll_arm("l", roll[1][i])
		_put(a, length * float(i) / float(n))
	print("%s %.2f초 · 손발이 못 닿은 최대 %.3f" % [nm, length, worst])
	return a


const LET_GO := 90.0   ## 왼손이 한 장에 이보다 많이 돌면 쥐었던 것을 놓은 것이다(도)
const LET_GO_N := 8    ## 놓은 손이 제 모양으로 풀리는 장 수


## 들고 있던 것(문짝·자루)을 놓은 왼손이 한 장 만에 뒤집히지 않고 풀리게 한다. 돌려줌 = 장 번호 → 손이 향할 쪽.
func _let_go(poses: Array[Dictionary], fist: float) -> Dictionary:
	var hand: Array[Quaternion] = []
	for k in poses:
		_pose(k, fist)
		hand.append(_q(_b["hand_l"]))
	var out := {}
	for i in range(1, hand.size()):
		if rad_to_deg(hand[i].angle_to(hand[i - 1])) < LET_GO:
			continue
		var from := hand[i - 1]
		var z := mini(i - 1 + LET_GO_N, hand.size() - 1)
		for j in range(i, z):
			hand[j] = from.slerp(hand[z], smoothstep(0.0, 1.0, float(j - i + 1) / float(z - i + 1)))
			out[j] = hand[j]
	return out


const TWIST_SHARE := 0.5   ## 손이 비틀린 만큼 가운데 아래팔이 함께 도는 몫(사람 팔은 손목이 아니라 아래팔이 돈다, g1.3.795)
const TWIST_MAX := 80.0    ## 아래팔이 도는 한도(도)


## 연장을 쥔 손의 비틀림을 손목 한 곳에 몰지 않고 아래팔과 나눈다. 돌려줌 = [오른팔, 왼팔]의 장마다 아래팔이 돌 각(도).
## 앞 장에서 이어지게 세고(반 바퀴를 넘어도 반대로 튀지 않는다), 앞뒤 두 장과 섞어 부드럽게 한다.
func _share_twist(poses: Array[Dictionary], fist: float, loop: bool, easy: Dictionary) -> Array[PackedFloat32Array]:
	var raw: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
	for i in poses.size():
		_pose(poses[i], fist)
		if easy.has(i):
			_set_rot(_b["hand_l"], easy[i])
		for j in 2:
			var s: String = ["r", "l"][j]
			var lo: int = _b["lowerarm_" + s]
			var ha: int = _b["hand_" + s]
			var axis := (_g[ha].origin - _g[lo].origin).normalized()
			var d := _q(ha) * _aim(lo, _rest[lo], _rest[ha]).inverse()
			var w := rad_to_deg(2.0 * atan2(Vector3(d.x, d.y, d.z).dot(axis), d.w))
			var m := raw[j].size()
			var was := raw[j][m - 1] if m > 0 else 0.0
			raw[j].append(was + wrapf(w - was, -180.0, 180.0))
	var out: Array[PackedFloat32Array] = []
	for line in raw:
		var m := line.size()
		var soft := PackedFloat32Array()
		for i in m:
			var sum := 0.0
			for o in range(-2, 3):
				var at := wrapi(i + o, 0, m - 1) if loop else clampi(i + o, 0, m - 1)
				sum += clampf(line[at] * TWIST_SHARE, -TWIST_MAX, TWIST_MAX) * [1.0, 4.0, 6.0, 4.0, 1.0][o + 2] / 16.0
			soft.append(sum)
		out.append(soft)
	return out


## 아래팔만 제 축 둘레로 돌린다. 팔꿈치와 손의 자리, 손이 향한 쪽은 그대로다.
func _roll_arm(s: String, deg: float) -> void:
	var lo: int = _b["lowerarm_" + s]
	var ha: int = _b["hand_" + s]
	var hand := _q(ha)
	var axis := (_g[ha].origin - _g[lo].origin).normalized()
	_set_rot(lo, Quaternion(axis, deg_to_rad(deg)) * _q(lo))
	_set_rot(ha, hand)


const FLIP := 50.0        ## 한 장(1/30초)에 이보다 많이 돌면 손목·팔꿈치가 뒤집힌 것으로 본다(도)
const FLIP_CALM := 26.0   ## 뒤집힘을 펴 놓을 때 한 장에 도는 각(도)
const FLIP_SNAP := 60.0   ## 치는 순간을 지키느라 한 장에 이보다 많이 돌면 그 순간도 넘어서 편다(도)
const FLIP_WIDE := 7      ## 앞뒤로 펴는 장 수의 한도


## 쥔 연장의 방향과 팔꿈치가 굽는 쪽은 벡터로 이어서, 반대쪽으로 넘어갈 때 한 장 만에 뒤집힌다(「딱딱 끊어서 움직여지는」).
## 그런 곳을 찾아 앞뒤 여러 장에 나눠 돌린다. 손이 닿는 자리는 그대로이고, 치는 순간(beats)의 자세는 건드리지 않는다.
func _unflip(poses: Array[Dictionary], fist: float, beats: Array[int]) -> void:
	for again in 3:
		var seen: Array[Dictionary] = []
		for k in poses:
			_pose(k, fist)
			seen.append(_held.duplicate())
		if again == 0:
			_bridge(poses, seen)
		var dirty := false
		for part: String in ["tool", "off", "arm_r", "arm_l"]:
			var arm := part.begins_with("arm")
			for i in range(1, poses.size()):
				if not seen[i].has(part) or not seen[i - 1].has(part) or _between(_carry(seen, part, i - 1, i, arm), seen[i][part]) < FLIP:
					continue
				var lo := maxi(i - 1 - FLIP_WIDE, 0)
				var hi := mini(i + FLIP_WIDE, poses.size() - 1)
				for b in beats:
					if b <= i - 1:
						lo = maxi(lo, b)
					else:
						hi = mini(hi, b)
				var a := i - 1
				var z := i
				while _between(_carry(seen, part, a, z, arm), seen[z][part]) > FLIP_CALM * float(z - a) and (a > lo or z < hi):
					if a > lo and seen[a - 1].has(part):
						a -= 1
					else:
						lo = a
					if z < hi and seen[z + 1].has(part):
						z += 1
					else:
						hi = z
				# 치는 순간 바로 곁이라 펼 자리가 없으면 그 순간까지 넘어서 편다: 한 장에 뒤집히는 손이 조금 비껴 닿은 날보다 나쁘다
				while _between(_carry(seen, part, a, z, arm), seen[z][part]) > FLIP_SNAP * float(z - a):
					var back := a > 0 and i - a <= FLIP_WIDE and seen[a - 1].has(part)
					var on := z < poses.size() - 1 and z - i < FLIP_WIDE and seen[z + 1].has(part)
					if not back and not on:
						break
					a -= int(back)
					z += int(on)
				var from: Quaternion = seen[a][part]
				var to: Quaternion = seen[z][part]
				var last := _carry(seen, part, a, z, arm)
				var twist := (last * Vector3.BACK).signed_angle_to(to * Vector3.BACK, to * Vector3.UP)
				for j in range(a + 1, z):
					var u := float(j - a) / float(z - a)
					var q := from.slerp(to, lerpf(u, smoothstep(0.0, 1.0, u), 0.5))
					if arm:   # 팔이 뻗은 쪽은 그대로, 팔꿈치만 그 둘레로 나눠 돌린다
						q = _carry(seen, part, j - 1, j, true)
						q = Quaternion((q * Vector3.UP).normalized(), twist / float(z - a)) * q
					seen[j][part] = q
					poses[j]["fix_" + part] = q
					dirty = true
		if not dirty:
			return


const GAP := 6   ## 연장이 향한 쪽이 비는 장 수가 이보다 적으면 넘어가는 중으로 본다(많으면 정말 빈손)


## 연장이 앞뒤 반대로 넘어갈 때 한가운데 몇 장은 향한 쪽이 0이라 손이 제멋대로 놓였다(한 장에 170도, g1.3.795). 앞 장의 것으로 잇는다.
func _bridge(poses: Array[Dictionary], seen: Array[Dictionary]) -> void:
	for part: String in ["tool", "off"]:
		var last := -1
		for i in seen.size():
			if not seen[i].has(part):
				continue
			if last >= 0 and i - last > 1 and i - last <= GAP + 1:
				for j in range(last + 1, i):
					seen[j][part] = seen[last][part]
					poses[j]["fix_" + part] = seen[last][part]
					for d: String in (["tr"] if part == "tool" else ["sn", "ml", "bl"]):   # 0이 된 방향도 되살려야 그 손이 따른다
						poses[j][d] = poses[last][d]
			last = i


## a번째 장의 팔 틀을 팔이 뻗은 방향만 따라 z번째 장까지 비틀림 없이 옮긴 것(팔이 아니면 a번째 것 그대로).
func _carry(seen: Array[Dictionary], part: String, a: int, z: int, arm: bool) -> Quaternion:
	var q: Quaternion = seen[a][part]
	if arm:
		for j in range(a + 1, z + 1):
			var to := ((seen[j][part] as Quaternion) * Vector3.UP).normalized()
			q = (Quaternion((q * Vector3.UP).normalized(), to) * q).normalized()
	return q


func _between(p: Quaternion, q: Quaternion) -> float:
	return rad_to_deg(4.0 * asin(clampf(minf((p - q).length(), (p + q).length()) * 0.5, 0.0, 1.0)))


## 이 자세에서 연장·팔꿈치가 놓인 틀을 적어 두고, 펴 놓은 값이 있으면 그것을 쓴다.
func _hold(k: Dictionary, part: String, frame: Quaternion) -> Quaternion:
	var q: Quaternion = k.get("fix_" + part, frame)
	_held[part] = q
	return q


## 서 있기: 한쪽 다리에 무게를 싣고 버티다 다른 다리로 옮긴다. 숨은 어깨와 가슴이 쉰다(들이쉴 땐 빠르고 내쉴 땐 느리다).
func _stand_alive(k: Dictionary, p: float) -> void:
	var b := fposmod(p * 2.0, 1.0)
	var air := smoothstep(0.0, 0.38, b) * (1.0 - smoothstep(0.45, 1.0, b))
	var lag := fposmod(p * 2.0 - 0.07, 1.0)
	var air2 := smoothstep(0.0, 0.38, lag) * (1.0 - smoothstep(0.45, 1.0, lag))
	var w := tanh(3.2 * sin(TAU * p)) / tanh(3.2)
	var w2 := tanh(3.2 * sin(TAU * (p - 0.03))) / tanh(3.2)
	k["side"] = float(k["side"]) + 0.035 * w
	k["up"] = float(k["up"]) - 0.014 * (1.0 - w * w) + 0.006 * air
	k["roll"] = float(k["roll"]) - 2.6 * w
	k["tilt"] = float(k["tilt"]) + 3.4 * w2
	k["turn"] = float(k["turn"]) + 3.0 * w2
	k["look"] = float(k["look"]) - 3.0 * w2
	k["bend"] = float(k["bend"]) - 5.0 * air
	k["nod"] = float(k["nod"]) + 3.5 * air2
	for h: String in ["hl", "hr"]:
		k[h] = (k[h] as Vector3) + Vector3(0.0, 0.022 * air2, 0.012 * air2)


## 온 힘이 실려 끝나는 토막들 [열쇠 번호, 때, 세기 0~1, 홀로 섰나, 휘두르기의 끝인가]: 손이나 자루 끝이 빠르게 움직여 멈추는 곳.
func _find_hits(keys: Array) -> Array:
	var out: Array = []
	for i in range(1, keys.size()):
		var a: Dictionary = keys[i - 1]
		var b: Dictionary = keys[i]
		var h := float(b["t"]) - float(a["t"])
		if h < 0.05 or h > 0.45:
			continue
		var far := 0.0
		for s: String in ["l", "r"]:
			var turn := deg_to_rad(float(b["yaw"]) + float(b["turn"]) - float(a["yaw"]) - float(a["turn"]))
			far = maxf(far, (b["h" + s] as Vector3).distance_to(a["h" + s]) + absf(turn) * 0.5)
		far = maxf(far, (b["tr"] as Vector3).distance_to(a["tr"]) * 0.7 + (float(a["up"]) - float(b["up"])))
		var v := far / h
		if v > 2.6:
			out.append([i, float(b["t"]), clampf((v - 2.0) / 4.0, 0.0, 1.0), true, true])
	# 이어진 토막은 한 번의 휘두르기: 토막마다 느려졌다 빨라지면 끊겨 보인다 → 홀로 선 토막만 당기고, 되튐은 마지막에만
	for j in range(1, out.size()):
		if int(out[j][0]) == int(out[j - 1][0]) + 1:
			out[j][3] = false
			out[j - 1][3] = false
			out[j - 1][4] = false
	return out


const BIG := 1.4   ## 공격에서 몸통이 도는·숙이는·옮겨 가는 폭을 열쇠에 적힌 것보다 키우는 배율
const WIDE_LIMIT := {"yaw": 60.0, "turn": 62.0, "lean": 58.0, "bend": 50.0, "tilt": 26.0, "roll": 20.0, "side": 0.2, "fwd": 0.4, "up": 0.46}


## 손발이 두려던 자리에 못 닿게 되는 만큼(원래보다 0.06m 넘게)은 키우지 않는다: 땅을 짚거나 찍는 동작이 어긋나지 않게.
func _widen_fit(keys: Array, big: float, fist: float) -> void:
	var plain := _miss(keys, fist)
	var k := big
	while k > 1.0:
		var trial := keys.duplicate(true)
		_widen(trial, k)
		if _miss(trial, fist) <= plain + 0.06:
			for i in keys.size():
				keys[i] = trial[i]
			return
		k -= 0.1


func _miss(keys: Array, fist: float) -> float:
	var worst := 0.0
	var length := float(keys[keys.size() - 1]["t"])
	var n := roundi(length * 12.0)
	for i in n + 1:
		worst = maxf(worst, _pose(_at(keys, length * float(i) / float(n)), fist))
	return worst


## 공격 자세를 첫 자세에서 더 멀리 벌린다(성훈 님 12-23 「흐느적거려」: 게임 카메라에서는 몸통이 크게 돌고 꺼져야 힘이 읽힌다).
## 이미 큰 자세는 한도까지만 — 판정 때는 그대로다. 고개는 몸이 더 돈 만큼 되돌려 상대를 본다.
func _widen(keys: Array, big: float) -> void:
	var from: Dictionary = (keys[0] as Dictionary).duplicate()
	for k: Dictionary in keys:
		var more := 0.0
		for f: String in WIDE_LIMIT:
			var was := float(k[f])
			var top := maxf(float(WIDE_LIMIT[f]), absf(was))
			var now := clampf(float(from[f]) + (was - float(from[f])) * big, -top, top)
			k[f] = now
			if f == "yaw" or f == "turn":
				more += now - was
		k["look"] = float(k["look"]) - more


const LEAD_HIP := 0.025     ## 골반이 손보다 먼저 도는 시간(초)
const LEAD_CHEST := 0.012
const HIPS := ["yaw", "lean", "roll", "side"]
const CHEST := ["bend", "turn", "tilt"]


## 공격: 골반 → 가슴 → 손 차례로 움직이고, 힘이 실린 토막은 느리게 떠나 맞는 순간 가장 빠르다. 손과 연장이 닿는 때는 열쇠 때 그대로다.
func _at_lead(keys: Array, t: float, hits: Array) -> Dictionary:
	var o := _at(keys, _snap(keys, t, hits))
	var hip := _at(keys, _snap(keys, t + LEAD_HIP, hits))
	var chest := _at(keys, _snap(keys, t + LEAD_CHEST, hits))
	var ease := smoothstep(0.0, 0.15, t)
	for f: String in HIPS:
		o[f] = lerpf(float(o[f]), float(hip[f]), ease)
	for f: String in CHEST:
		o[f] = lerpf(float(o[f]), float(chest[f]), ease)
	return o


## 뼈마디마다 다른 무게(1초에 흔들리는 빠르기 rad/s, 감쇠): 골반은 단단하고 가슴·고개·빈손으로 갈수록 늦게 따라와 지나쳤다가 돌아온다.
const LOOSE := {"up": [26.0, 0.8], "fwd": [26.0, 0.8], "side": [20.0, 0.7], "lean": [21.0, 0.7], "yaw": [21.0, 0.7], "roll": [17.0, 0.6],
	"bend": [16.0, 0.58], "turn": [16.0, 0.58], "tilt": [13.0, 0.5], "nod": [11.0, 0.45], "look": [13.0, 0.55], "el": [12.0, 0.5], "er": [12.0, 0.5],
	"hl": [14.0, 0.5], "hr": [16.0, 0.55], "tr": [18.0, 0.6]}
## 버티는 동안에도 멎지 않는 떨림의 크기(도·m)와 빠르기.
const ALIVE := {"bend": [1.3, 1.7], "turn": [1.1, 1.3], "tilt": [1.2, 1.1], "nod": [2.0, 2.3], "look": [1.6, 1.9], "side": [0.007, 1.1], "up": [0.005, 2.1]}
const LOOSE_STEP := 8        ## 한 장을 몇 걸음으로 나눠 푸는가


## 한 번 하는 동작(공격·맞기·쓰러지기)의 모든 장(g1.3.409, 성훈 님 12-23 「로봇처럼 딱딱 끊어서 움직여지는」).
## 열쇠 자세를 그대로 이으면 온몸 관절이 같은 순간에 출발하고 같은 순간에 멎는다. 칸마다 무게가 다른 용수철에 매달아
## 늦게 따라오고, 지나쳤다 돌아오고, 버티는 동안에도 멎지 않게 한다. 닿는 때의 자세는 열쇠 그대로다(판정과 어긋나지 않게).
## drag = 매달린 것의 무게(1보다 크면 더 늦고 크게 흔들린다).
func _loosen(keys: Array, n: int, length: float, hits: Array, drag: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in n + 1:
		var t := length * float(i) / float(n)
		out.append(_at(keys, t) if hits.is_empty() else _at_lead(keys, t, hits))
	var dt := length / float(n) / LOOSE_STEP
	for f: String in LOOSE:
		var w := float(LOOSE[f][0]) / sqrt(drag)
		var z := float(LOOSE[f][1])
		var ahead := 2.0 * z / w   # 용수철이 뒤처지는 만큼 앞을 내다봐, 크게는 제때에 움직인다
		var is_vec := out[0][f] is Vector3
		var track: Array[Vector3] = []
		for i in n + 1:
			track.append(out[i][f] if is_vec else Vector3(float(out[i][f]), 0.0, 0.0))
		var y := track[0]
		var v := Vector3.ZERO
		for i in n + 1:
			var t := length * float(i) / float(n)
			var near := 0.0   # 닿는 때에는 열쇠 자세
			for h: Array in hits:
				near = maxf(near, 1.0 - smoothstep(0.02, 0.13, absf(t - float(h[1]))))
			var ends := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(length - 0.12, length, t))
			var now := track[i].lerp(y, ends * (1.0 - near))
			if ALIVE.has(f):
				var a: Array = ALIVE[f]
				var u := t * float(a[1])
				now.x += float(a[0]) * ends * (1.0 - near) * (sin(TAU * u + float(a[1]) * 5.0) * 0.6 + sin(TAU * u * 1.73 + 2.0) * 0.4)
			out[i][f] = now if is_vec else now.x
			for s in LOOSE_STEP:
				var at := clampf((float(i) + float(s) / LOOSE_STEP) + ahead * float(n) / length, 0.0, float(n))
				var j := mini(int(at), n - 1)
				var want := track[j].lerp(track[j + 1], at - float(j))
				v += ((want - y) * w * w - v * 2.0 * z * w) * dt
				y += v * dt
	return out


func _snap(keys: Array, t: float, hits: Array) -> float:
	for h: Array in hits:
		var t0 := float(keys[int(h[0]) - 1]["t"])
		var t1 := float(h[1])
		if bool(h[3]) and t > t0 and t < t1:
			var u := (t - t0) / (t1 - t0)
			return lerpf(t0, t1, lerpf(u, pow(u, 2.3), 0.75 * float(h[2])))
	return minf(t, float(keys[keys.size() - 1]["t"]))


## 맞은 바로 뒤 몸이 되튀었다 가라앉는다.
func _shock(k: Dictionary, t: float, hits: Array) -> void:
	for h: Array in hits:
		var u := t - float(h[1])
		if not bool(h[4]) or u <= 0.0 or u > 0.6:
			continue
		var s := sin(24.0 * u) * exp(-9.0 * u) * float(h[2])
		k["bend"] = float(k["bend"]) + 7.0 * s
		k["up"] = float(k["up"]) - 0.03 * maxf(s, 0.0)
		k["nod"] = float(k["nod"]) + 6.0 * s
		k["hl"] = (k["hl"] as Vector3) - Vector3(0.0, 0.035 * s, 0.0)
		k["hr"] = (k["hr"] as Vector3) - Vector3(0.0, 0.035 * s, 0.0)


## 걸음 한 바퀴(g1.3.405, 성훈 님 12-23 「아직도 너무 어색하고 흐느적거려」: 전엔 무릎이 내내 굽고 온몸이 고른 물결로 흔들렸다).
## go = 가는 쪽 [왼쪽, 앞], stride = 한 바퀴에 가는 거리(배율 1), t = 한 바퀴 시간.
## 골반 높이는 적지 않는다: 디딘 다리가 FLEX대로 펴진 만큼 몸이 서고(가운데서 높고 두 발이 닿을 때 낮다), 발이 닿은 바로 뒤에 무릎이 무게를 받아 꺼진다.
## flex = 그 위에 더 굽히는 각(웅크린 몸), arm = 팔이 다리와 엇갈려 흔들리는 폭 [왼손, 오른손] m, load = 쥔 것의 무게(닿을 때 손이 처지는 정도),
## paws = 두 팔도 땅을 딛는다 [옆 자리, 앞 자리, 드는 높이, 왼손이 왼발보다 늦은 바퀴](끝이 몸이 가는 만큼 정확히 밀려 미끄러지지 않는다).
## ride = 다리가 없는 몸의 골반 높이 [가운데, 팔로 당길 때 솟는 폭]: 두 발은 자세에 적힌 자리에 끌려온다.
## limp = 왼다리를 저는 정도 0~1(왼발은 짧게 디디고 뻣뻣하게 끈다), roll = 발끝 떼기·뒤꿈치 닿기의 크기.
const FLEX_WALK: Array[Vector2] = [Vector2(0.0, 9.0), Vector2(0.2, 23.0), Vector2(0.55, 8.0), Vector2(0.8, 13.0), Vector2(1.0, 36.0)]
const FLEX_RUN: Array[Vector2] = [Vector2(0.0, 20.0), Vector2(0.4, 40.0), Vector2(0.75, 24.0), Vector2(1.0, 14.0)]


func _bake_gait(c: Dictionary, path: String, nm: String) -> Animation:
	var base := _fill([{"t": 0.0}], c.get("pose", {}))[0] as Dictionary
	var length := float(c["t"])
	var a := _new_anim(length, true, path)
	var n := roundi(length * FPS)
	var duty := float(c.get("duty", 0.62))
	var fist := float(c.get("fist", 0.6))
	var frames: Array[Dictionary] = []
	var ups: Array[float] = []
	var caps: Array[float] = []
	for i in n:
		var k := _step_frame(c, base, float(i) / float(n))
		k["up"] = 0.0
		_pose(k, fist)
		var h := _leg_heights(c, float(i) / float(n), duty)
		if c.has("ride"):
			h = Vector2.ONE * (float(c["ride"][0]) + float(c["ride"][1]) * absf(sin(TAU * (float(i) / float(n) - 0.1))))
		frames.append(k)
		ups.append(h.x)
		caps.append(h.y)
	# 공중에 뜬 동안(뛰기)은 앞뒤 디딘 높이를 잇는다
	for i in n:
		if is_nan(ups[i]):
			var b := 1
			while is_nan(ups[posmod(i - b, n)]):
				b += 1
			var f := 1
			while is_nan(ups[(i + f) % n]):
				f += 1
			ups[i] = lerpf(ups[posmod(i - b, n)], ups[(i + f) % n], float(b) / float(b + f)) + 9.8 * pow(length * float(b + f) / float(n), 2.0) / 8.0 * sin(PI * float(b) / float(b + f))
	var soft: Array[float] = []
	for i in n:
		soft.append(minf(0.25 * ups[posmod(i - 1, n)] + 0.5 * ups[i] + 0.25 * ups[(i + 1) % n], caps[i]))
	var jolt := _follow(soft, length)
	var load_k := float(c.get("load", 1.0))
	var poses: Array[Dictionary] = []
	for i in n + 1:
		var j := i % n
		var k := frames[j].duplicate(true)
		k["up"] = soft[j]
		# 몸통과 두 손은 골반보다 늦게 따라온다: 닿는 순간 처졌다가 되올라온다
		var w := jolt[j]
		k["bend"] = float(k["bend"]) - 110.0 * w
		k["nod"] = float(k["nod"]) + 80.0 * w
		k["hl"] = (k["hl"] as Vector3) + Vector3(0.0, 0.9 * load_k * w, 0.0)
		k["hr"] = (k["hr"] as Vector3) + Vector3(0.0, 0.9 * load_k * w, 0.0)
		poses.append(k)
	_unflip(poses, fist, [])
	var worst := 0.0
	for i in n + 1:
		worst = maxf(worst, _pose(poses[i], fist))
		_put(a, length * float(i) / float(n))
	print("%s 걸음 %.2f초 · 손발이 못 닿은 최대 %.3f" % [nm, length, worst])
	return a


## 골반 위아래에 용수철로 매달린 살덩이가 뒤처지는 거리(m, 아래로 −). 세 바퀴 돌려 고리가 이어지게 한다.
func _follow(ys: Array[float], length: float) -> Array[float]:
	var n := ys.size()
	var out: Array[float] = []
	out.resize(n)
	var y := ys[0]
	var v := 0.0
	var dt := length / float(n) / 8.0
	for i in n * 24 * 2:
		var at := float(i) / 8.0
		var here := lerpf(ys[int(at) % n], ys[(int(at) + 1) % n], at - floorf(at))
		v += ((here - y) * 420.0 - v * 16.0) * dt
		y += v * dt
		if i % 8 == 7:
			out[(int(at) + 1) % n] = clampf(y - ys[(int(at) + 1) % n], -0.05, 0.05)
	return out


## 디딘 다리가 정한 골반 높이(x)와 두 다리가 닿는 끝 높이(y). 방금 _pose로 푼 자세를 읽는다(골반 높이 0일 때).
func _leg_heights(c: Dictionary, p: float, duty: float) -> Vector2:
	var sum := 0.0
	var wt := 0.0
	var cap := INF
	var running := duty < 0.52
	for s: String in ["l", "r"]:
		var q := fposmod(p + (0.0 if s == "l" else 0.5), 1.0)
		var d := _duty(c, s, duty)
		if q >= d:
			continue
		var u := q / d
		var hip := _g[_b["thigh_" + s]].origin
		var l1 := hip.distance_to(_g[_b["calf_" + s]].origin)
		var foot: Vector3 = _want["foot_" + s]
		var l2 := _g[_b["calf_" + s]].origin.distance_to(_g[_b["foot_" + s]].origin)
		var flat := Vector2(foot.x - hip.x, foot.z - hip.z).length_squared()
		var flex := _curve(FLEX_RUN if running else FLEX_WALK, u) + float(c.get("flex", 0.0))
		if s == "l":
			flex = lerpf(flex, 4.0, float(c.get("limp", 0.0)))
		var y := foot.y - hip.y + sqrt(maxf(l1 * l1 + l2 * l2 + 2.0 * l1 * l2 * cos(deg_to_rad(flex)) - flat, 0.01))
		var w := maxf(smoothstep(-0.02, 0.14, u) * (1.0 - smoothstep(0.72, 1.0, u)), 0.001)
		sum += y * w
		wt += w
		cap = minf(cap, foot.y - hip.y + sqrt(maxf(pow(l1 + l2 - 0.006, 2.0) - flat, 0.01)))
	return Vector2(sum / wt if wt > 0.0 else NAN, cap)


func _duty(c: Dictionary, s: String, duty: float) -> float:
	return duty - (0.1 * float(c.get("limp", 0.0)) if s == "l" else 0.0)


func _curve(pts: Array[Vector2], u: float) -> float:
	for i in pts.size() - 1:
		if u <= pts[i + 1].x:
			return lerpf(pts[i].y, pts[i + 1].y, smoothstep(pts[i].x, pts[i + 1].x, u))
	return pts[pts.size() - 1].y


## 걸음의 한 장(골반 높이만 빼고).
func _step_frame(c: Dictionary, base: Dictionary, p: float) -> Dictionary:
	var k := base.duplicate(true)
	var go := Vector2(c["go"][0], c["go"][1]).normalized()
	var way := Vector3(go.x, 0.0, go.y)
	var duty := float(c.get("duty", 0.62))
	var stride := float(c["stride"])
	var lift := float(c.get("lift", 0.1))
	var roll := float(c.get("roll", 1.0))
	var limp := float(c.get("limp", 0.0))
	for s: String in ["l", "r"]:
		var q := fposmod(p + (0.0 if s == "l" else 0.5), 1.0)
		var d := _duty(c, s, duty)
		var half := stride * d * 0.5
		var hurt := limp if s == "l" else 0.0
		var f := Vector3.ZERO
		var toe := 0.0
		if q < d:
			var u := q / d
			f = way * lerpf(half, -half, u)
			if go.y > 0.5:   # 뒤꿈치부터 닿아 발바닥이 붙고, 끝에서 발볼로 민다
				toe = roll * (1.0 - hurt * 0.7) * (16.0 * (1.0 - smoothstep(0.0, 0.16, u)) - 34.0 * pow(smoothstep(0.62, 1.0, u), 1.3))
			else:
				toe = roll * -10.0 * smoothstep(0.75, 1.0, u)
		else:
			var u := (q - d) / (1.0 - d)
			var m := -2.0 * half / d * (1.0 - d)   # 떼고 닿을 때 발이 땅과 같은 빠르기라 툭 끊기지 않는다
			var u2 := u * u
			var u3 := u2 * u
			f = way * ((2.0 * u3 - 3.0 * u2 + 1.0) * -half + (u3 - 2.0 * u2 + u) * m + (-2.0 * u3 + 3.0 * u2) * half + (u3 - u2) * m * 0.5)
			f.y = lift * (1.0 - hurt * 0.8) * pow(sin(PI * pow(u, float(c.get("late", 1.0)))), 1.15)
			if go.y > 0.5:
				toe = roll * (1.0 - hurt * 0.5) * lerpf(-34.0, 16.0, smoothstep(0.1, 0.85, u))
			else:
				toe = roll * -10.0 * (1.0 - smoothstep(0.0, 0.7, u))
			if hurt > 0.0:   # 저는 다리는 옆으로 휘둘러 끈다
				f.x += 0.07 * hurt * sin(PI * u)
		var rad := deg_to_rad(-toe)
		if toe < 0.0:   # 발볼을 축으로 뒤꿈치가 든다(위로는 _pose가 올린다)
			f.z += 0.13 * (1.0 - cos(rad)) + 0.08 * sin(rad)
		else:
			f += Vector3(0.0, 0.05 * sin(-rad), -0.07 * sin(-rad))
		if not c.has("ride"):
			k["f" + s] = f + (base["f" + s] as Vector3)
			k["p" + s] = toe
		if c.has("paws"):
			k["g" + s] = _paw(c["paws"], p + (0.0 if s == "l" else 0.5), stride, duty) * Vector3(1.0 if s == "l" else -1.0, 1.0, 1.0)
	# 무게는 두 발이 닿는 짧은 동안 확 옮겨 가고, 디딘 다리 위에서 버틴다
	var w := tanh(1.9 * cos(TAU * (p - duty * 0.5))) / tanh(1.9)
	var late_w := tanh(1.9 * cos(TAU * (p - duty * 0.5 - 0.05))) / tanh(1.9)
	var rock := float(c.get("rock", 3.0))
	k["side"] = float(k["side"]) + float(c.get("sway", 0.05)) * w - 0.03 * limp * maxf(w, 0.0)
	k["roll"] = float(k["roll"]) - rock * w
	k["tilt"] = float(k["tilt"]) + rock * 1.25 * late_w + 7.0 * limp * maxf(w, 0.0)
	var hip := float(c.get("hip", 5.0)) * go.y
	var lead := cos(TAU * p)          # 왼발이 가장 앞에 있을 때 1
	var chase := cos(TAU * (p - 0.045))
	var yaw := -hip * lead
	var turn := hip * 2.1 * chase
	k["yaw"] = float(k["yaw"]) + yaw
	k["turn"] = float(k["turn"]) + turn
	k["look"] = float(k["look"]) - (yaw + turn) * 0.85   # 고개는 상대에게 붙어 있다
	var raw: Variant = c.get("arm", 0.1)
	var arm := Vector2(raw[0], raw[1]) if raw is Array else Vector2(raw, raw)
	var sw := -cos(TAU * (p - 0.05))   # 왼손은 오른발과 함께 앞으로
	k["hl"] = (k["hl"] as Vector3) + _arm_swing(sw * arm.x)
	k["hr"] = (k["hr"] as Vector3) + _arm_swing(-sw * arm.y)
	return k


## 땅을 딛는 팔 끝의 자리(왼쪽 기준).
func _paw(paws: Array, p: float, stride: float, duty: float) -> Vector3:
	var q := fposmod(p - float(paws[3]), 1.0)
	var half := stride * duty * 0.5
	if q < duty:
		return Vector3(float(paws[0]), 0.0, float(paws[1]) + lerpf(half, -half, q / duty))
	var u := (q - duty) / (1.0 - duty)
	return Vector3(float(paws[0]) + 0.08 * sin(PI * u), float(paws[2]) * sin(PI * u), float(paws[1]) + lerpf(-half, half, smoothstep(0.0, 1.0, u)))


## 어깨에 매달린 팔: 앞으로 갈수록 들리고 뒤로는 조금만 간다.
func _arm_swing(x: float) -> Vector3:
	return Vector3(0.0, 0.35 * x * x / 0.2 + (0.18 * x if x > 0.0 else 0.0), x if x > 0.0 else x * 0.8)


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
	_held.clear()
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
	var grip := Quaternion.IDENTITY
	if tool_dir.length_squared() > 0.01:
		grip = _hold(k, "tool", _frame(tool_dir.normalized(), Quaternion(Vector3.UP, deg_to_rad(float(k["yaw"]) + float(k["turn"]))) * (k["th"] as Vector3)))
		tool_dir = grip * Vector3.UP * tool_dir.length()
	for s: String in ["r", "l"]:   # 연장을 쥔 오른손이 먼저, 왼손은 그 자루를 따라간다
		var sg := 1.0 if s == "l" else -1.0
		# 팔: 어깨도 손을 따라 조금 든다
		var goal := (c0 + cq * (k["h" + s] as Vector3)).lerp(k["g" + s] as Vector3, float(k["w" + s]))
		if s == "r" and _ground != Vector2.ZERO:   # 쓰러지는 몸(g1.3.784): 손은 땅 위에, 자루는 양 끝이 땅에 닿는 데까지만 기운다
			goal.y = maxf(goal.y, 0.08)
			if tool_dir.length_squared() > 0.01:
				var len := tool_dir.length()
				var d := tool_dir / len
				var y := clampf(d.y, -minf((goal.y - 0.05) / maxf(_ground.y, 0.05), 1.0), minf((goal.y - 0.05) / maxf(_ground.x, 0.05), 1.0))
				if y != d.y:
					var flat := Vector3(d.x, 0.0, d.z)
					if flat.length_squared() < 0.02:   # 곧추선 자루는 앞으로 눕는다
						flat = Quaternion(Vector3.UP, deg_to_rad(float(k["yaw"]) + float(k["turn"]))) * Vector3(-0.25, 0.0, 1.0)
					var laid := flat.normalized() * sqrt(maxf(1.0 - y * y, 0.0)) + Vector3.UP * y
					grip = Quaternion(d, laid) * grip
					tool_dir = laid * len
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
		off = maxf(off, _limb(up, lo, ha, goal, pole, ARM_REACH, float(k["spike"]) * float(k["w" + s]), k, "arm_" + s))
		_set_rot(ha, _aim(lo, _rest[lo], _rest[ha]))
		if s == "r" and tool_dir.length_squared() > 0.01:   # 쥔 연장이 tr을 향하고 머리가 th를 보게 손목을 돌린다(쉬는 자세의 자루 = 앞, 머리 = 위)
			_set_rot(ha, grip * _frame(Vector3.BACK, Vector3.UP).inverse() * _rest[ha].basis.get_rotation_quaternion())
		var sn: Vector3 = k["sn"]
		if s == "l" and sn.length_squared() > 0.01:
			var turn := Quaternion(Vector3.UP, deg_to_rad(float(k["yaw"]) + float(k["turn"])))
			_set_rot(ha, _hold(k, "off", turn * _frame(sn.normalized(), k["su"])) * _frame(GATE_N.normalized(), GATE_U).inverse() * _rest[ha].basis.get_rotation_quaternion())
		var ml: Vector3 = k["ml"]
		if s == "l" and ml.length_squared() > 0.01:
			var turn := Quaternion(Vector3.UP, deg_to_rad(float(k["yaw"]) + float(k["turn"])))
			_set_rot(ha, _hold(k, "off", turn * _frame(ml.normalized(), k["mh"])) * _frame(Vector3.BACK, Vector3.UP).inverse() * _rest[ha].basis.get_rotation_quaternion())
		var bl: Vector3 = k["bl"]
		if s == "l" and bl.length_squared() > 0.01:
			var turn := Quaternion(Vector3.UP, deg_to_rad(float(k["yaw"]) + float(k["turn"])))
			_set_rot(ha, _hold(k, "off", turn * _frame(bl.normalized(), k["bh"])) * _frame(BOW_N, BOW_U).inverse() * _rest[ha].basis.get_rotation_quaternion())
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
		_want["foot_" + s] = fg
		off = maxf(off, _limb(th, ca, fo, fg, about * Vector3(sg * 0.28, 0.0, 1.0)))
		_set_rot(fo, about * Quaternion(Vector3.UP, deg_to_rad(sg * 16.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(-pitch)) * _rest[fo].basis.get_rotation_quaternion())
	return off


## 손을 아래팔 방향 그대로(손목 곧게).
func _aim(lo: int, rlo: Transform3D, rha: Transform3D) -> Quaternion:
	return _q(lo) * (rlo.basis.get_rotation_quaternion().inverse() * rha.basis.get_rotation_quaternion())


## 두 마디 팔다리: 끝이 goal에, 가운데 마디가 pole 쪽으로. spike = 끝 마디를 그만큼 길게 본다. 돌려줌 = 못 닿은 거리.
func _limb(up: int, lo: int, en: int, goal: Vector3, pole: Vector3, reach := 1.0, spike := 0.0, k := {}, part := "") -> float:
	var a := _g[up].origin
	var l1 := _rest[up].origin.distance_to(_rest[lo].origin)
	var l2 := _rest[lo].origin.distance_to(_rest[en].origin) + spike
	var raw := a.distance_to(goal)
	var d := clampf(raw, absf(l1 - l2) + 0.03, (l1 + l2) * reach - 0.004)
	var dir := (goal - a).normalized()
	var side := (pole - dir * pole.dot(dir)).normalized()
	if part != "":
		var way := _hold(k, part, _frame(dir, side)) * Vector3.BACK
		side = (way - dir * way.dot(dir)).normalized()
	var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var mid := a + dir * along + side * sqrt(maxf(l1 * l1 - along * along, 0.0))
	var tip := a + dir * d
	# 쉬는 자세의 뼈 축 + 굽는 쪽을 함께 맞춘다(비틀림이 튀지 않게)
	var r1 := (_rest[lo].origin - _rest[up].origin).normalized()
	var r2 := (_rest[en].origin - _rest[lo].origin).normalized()
	var plane := dir.cross(side)   # 접히는 면. 깊이 접힌 아래마디는 굽는 쪽과 나란해져 그쪽으로 맞추면 뒤집힌다
	var arm := absf(r1.x) > 0.7
	var rs := Vector3(0, -0.35, -1).normalized() if arm else Vector3(0, 0, 1)
	_set_rot(up, _frame((mid - a).normalized(), plane.cross(mid - a)) * _frame(r1, rs).inverse() * _rest[up].basis.get_rotation_quaternion())
	_set_rot(lo, _frame((tip - mid).normalized(), plane.cross(tip - mid)) * _frame(r2, rs).inverse() * _rest[lo].basis.get_rotation_quaternion())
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
