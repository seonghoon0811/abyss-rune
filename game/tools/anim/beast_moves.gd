extends SceneTree
## 짐승 공격 동작 굽기(g1.3.232): 받아 온 여우 동작은 물기·울기뿐이라 네임드 짐승이 무슨 기술을 쓰든 제자리에서 한 번 물기만 했다.
## 받은 자세(서기·걷기·달리기) 위에 열쇠 자세(몸 높이·앞뒤·숙임·등 굽힘·목·머리·턱·꼬리·귀·네 발 자리)를 얹고,
## 네 다리는 발이 정한 자리에 닿게 풀어(CCD) 30fps로 굽는다 → assets/characters/beast/beast_moves.res(이름은 모두 b_).
##   godot --headless --path game -s res://tools/anim/beast_moves.gd
## 길이 단위 = 뼈대 단위(엉덩이 높이 1.07 · 엉덩이~머리 1.69), 각도 = 도. 앞 = +Z, 위 = +Y.
## pitch + = 앞이 낮아짐, neck·head + = 고개 숙임, arch + = 등이 솟음, tail + = 꼬리 듦, ear + = 귀 눕힘, 발 = [앞, 위, 왼쪽(없으면 0)], yaw + = 몸째 왼쪽으로 돎, side + = 왼쪽.

const OUT := "res://assets/characters/beast/beast_moves.res"
const FPS := 30.0
const SETS := [preload("res://tools/anim/own_beasts_f.gd"), preload("res://tools/anim/predator_clips.gd"), preload("res://tools/anim/cast_clips.gd"), preload("res://tools/anim/root_clips.gd"), preload("res://tools/anim/stag_clips.gd"), preload("res://tools/anim/own_beasts.gd"), preload("res://tools/anim/own_beasts_b.gd"), preload("res://tools/anim/own_beasts_c.gd"), preload("res://tools/anim/own_beasts_d.gd"), preload("res://tools/anim/own_beasts_e.gd")]   ## 보스 짐승(g1.3.246)·이름 있는 짐승(g1.3.481)의 동작 묶음
const GAIT_BOOK := preload("res://tools/anim/beast_gaits.gd")   ## 짐승마다 제 서기·걷기·속보·달리기(g1.3.852)
const TROT_BEAT := 0.27                  ## 걷기에서 앞발 둘을 이만큼 늦추면 대각선 두 발이 함께 딛는다
const NUM := ["up", "fwd", "side", "yaw", "pitch", "roll", "arch", "neck", "nyaw", "head", "hyaw", "jaw", "tail", "ear"]
## 받은 경계 자세(idle-alert)는 몸이 왼쪽으로 14° 틀어지고 왼 앞발이 0.57 옆으로 뻗어 있어, 그 위에 얹은 모든 공격이 한 발을 옆으로 내민 채 나갔다(g1.3.849).
## 그래서 서서 시작하는 동작은 반듯이 선 자세(idle)에 그 자세의 낮은 몸·숙인 목·엇디딘 발만 얹는다.
const READY := {"up": 0.02, "pitch": 1.5, "neck": 12.0, "head": -4.0, "tail": 12.0,
	"fl": Vector3(0.02, 0.0, 0.03), "fr": Vector3(0.14, 0.0, -0.03), "bl": Vector3(-0.04, 0.0, 0.03), "br": Vector3(0.12, 0.0, -0.03)}
const PAWS := {"fl": "front_leg_%s_l", "fr": "front_leg_%s_r", "bl": "back_leg_%s_l", "br": "back_leg_%s_r"}

## 이름 → {base 밑 자세, loop, still 밑 자세를 첫 장면에 세움, keys}. f = 앞발 둘, b = 뒷발 둘을 같이 적는 줄임.
const CLIPS := {
	"b_stalk": {"base": "walk", "loop": true, "keys": [
		{"t": 0.0, "up": -0.25, "neck": 26, "head": -20, "tail": -18, "ear": 28}]},
	"b_run_low": {"base": "run", "loop": true, "keys": [
		{"t": 0.0, "up": -0.12, "neck": 12, "head": -10, "ear": 42, "tail": -6}]},
	"b_crouch": {"base": "idle-alert", "still": true, "keys": [
		{"t": 0.0},
		{"t": 0.26, "up": -0.25, "fwd": -0.2, "pitch": 4, "f": [0.16, 0.0], "neck": 26, "head": -26, "ear": 46, "tail": -10},
		{"t": 0.46, "up": -0.27, "fwd": -0.27, "pitch": 5, "neck": 28, "head": -28, "roll": 3.5},
		{"t": 0.56, "roll": -3.5}, {"t": 0.66, "roll": 3.5}, {"t": 0.76, "roll": 0.0, "fwd": -0.34, "up": -0.29, "tail": 6},
		{"t": 1.0}]},
	"b_pounce": {"base": "idle-alert", "still": true, "keys": [
		{"t": 0.0, "up": -0.29, "fwd": -0.34, "pitch": 5, "f": [0.16, 0.0], "neck": 28, "head": -28, "ear": 46},
		{"t": 0.09, "up": 0.0, "fwd": 0.12, "pitch": -20, "neck": 6, "head": -4, "f": [0.2, 0.42], "b": [-0.3, 0.0], "jaw": 10},
		{"t": 0.24, "up": 0.06, "fwd": 0.12, "pitch": -4, "neck": 0, "head": -6, "f": [0.6, 0.55], "b": [-0.62, 0.42], "jaw": 38, "tail": -6, "ear": 60},
		{"t": 0.42, "up": 0.02, "fwd": 0.16, "pitch": 14, "neck": -6, "head": 0, "f": [0.52, 0.2], "b": [-0.3, 0.6], "jaw": 46, "tail": 24},
		{"t": 0.5, "up": -0.12, "fwd": 0.2, "pitch": 13, "neck": 12, "head": 14, "f": [0.38, 0.0], "b": [0.02, 0.42], "jaw": 2},
		{"t": 0.66, "up": -0.27, "fwd": 0.1, "pitch": 2, "neck": 18, "head": 0, "f": [0.28, 0.0], "b": [0.24, 0.0], "tail": 8},
		{"t": 1.0, "up": -0.16, "fwd": 0.0, "pitch": 0, "neck": 14, "head": -10, "f": [0.0, 0.0], "b": [0.0, 0.0], "ear": 30}]},
	"b_snap": {"base": "idle-alert", "still": true, "keys": [
		{"t": 0.0},
		{"t": 0.3, "up": -0.18, "fwd": -0.24, "pitch": 3, "neck": -6, "head": 12, "jaw": 16, "ear": 50, "tail": 8},
		{"t": 0.42, "up": -0.2, "fwd": -0.28, "jaw": 20},
		{"t": 0.5, "up": -0.16, "fwd": 0.3, "pitch": 6, "neck": 10, "head": -14, "jaw": 52, "fl": [0.34, 0.12], "fr": [0.05, 0.0]},
		{"t": 0.56, "fwd": 0.44, "head": 12, "jaw": 0, "fl": [0.42, 0.0], "fr": [0.12, 0.0]},
		{"t": 0.72, "fwd": 0.34, "head": 16, "hyaw": 12},
		{"t": 0.95, "up": -0.1, "fwd": 0.0, "pitch": 0, "neck": 12, "head": -8, "hyaw": 0, "fl": [0.0, 0.0], "fr": [0.0, 0.0], "ear": 30}]},
	"b_hop": {"base": "idle-alert", "still": true, "keys": [
		{"t": 0.0, "up": -0.14, "neck": 12, "head": -8, "ear": 30},
		{"t": 0.09, "up": -0.25, "fwd": 0.1, "pitch": -4},
		{"t": 0.2, "up": 0.02, "fwd": -0.1, "pitch": -12, "f": [0.24, 0.34], "b": [0.2, 0.12]},
		{"t": 0.32, "up": 0.04, "pitch": -4, "f": [0.3, 0.3], "b": [-0.16, 0.2]},
		{"t": 0.42, "up": -0.25, "pitch": -6, "f": [0.22, 0.08], "b": [-0.1, 0.0]},
		{"t": 0.5, "up": -0.27, "pitch": 2, "f": [0.08, 0.0], "b": [-0.02, 0.0]},
		{"t": 0.72, "up": -0.2, "fwd": 0.0, "neck": 22, "head": -18, "f": [0.0, 0.0], "b": [0.0, 0.0]}]},
	"b_bristle": {"base": "idle-alert", "still": true, "shiver": 1.6, "keys": [
		{"t": 0.0},
		{"t": 0.3, "up": -0.06, "fwd": -0.08, "arch": 13, "neck": 30, "head": -22, "jaw": 14, "tail": 34, "ear": 55},
		{"t": 0.9, "arch": 16, "neck": 33, "head": -25, "jaw": 20, "tail": 40},
		{"t": 1.2, "arch": 14}]},
	"b_shake": {"base": "idle-alert", "still": true, "keys": [
		{"t": 0.0, "up": -0.18, "fwd": 0.28, "pitch": 8, "neck": 8, "head": 6, "jaw": 8, "ear": 50, "fl": [0.3, 0.0], "fr": [0.1, 0.0]},
		{"t": 0.1, "nyaw": 20, "hyaw": 24, "roll": 5}, {"t": 0.24, "nyaw": -22, "hyaw": -26, "roll": -5},
		{"t": 0.38, "nyaw": 22, "hyaw": 26, "roll": 5}, {"t": 0.52, "nyaw": -22, "hyaw": -26, "roll": -5},
		{"t": 0.66, "nyaw": 16, "hyaw": 18, "roll": 3, "fwd": 0.12},
		{"t": 0.95, "up": -0.12, "fwd": 0.0, "pitch": 0, "neck": 12, "head": -8, "nyaw": 0, "hyaw": 0, "roll": 0, "jaw": 0, "fl": [0.0, 0.0], "fr": [0.0, 0.0]}]},
	"b_pant": {"base": "idle", "still": true, "loop": true, "keys": [
		{"t": 0.0, "up": -0.17, "neck": 30, "head": 2, "jaw": 24, "tail": -26, "ear": 26, "arch": 3},
		{"t": 0.24, "up": -0.13, "jaw": 34, "arch": 7, "head": -2},
		{"t": 0.5, "up": -0.17, "jaw": 24, "arch": 3, "head": 2}]},
	"b_swipe": {"base": "idle-alert", "still": true, "keys": [
		{"t": 0.0},
		{"t": 0.32, "up": -0.12, "fwd": -0.16, "pitch": -9, "roll": -7, "neck": 6, "nyaw": -12, "fr": [0.1, 0.55], "fl": [0.05, 0.0], "ear": 45, "jaw": 16},
		{"t": 0.46, "pitch": -11, "fr": [0.06, 0.64]},
		{"t": 0.56, "up": -0.12, "fwd": 0.22, "pitch": 4, "roll": 6, "nyaw": 14, "fr": [0.66, 0.34], "jaw": 34},
		{"t": 0.63, "up": -0.2, "fwd": 0.28, "pitch": 9, "roll": 3, "fr": [0.6, 0.0]},
		{"t": 1.0, "up": -0.06, "fwd": 0.0, "pitch": 0, "roll": 0, "nyaw": 0, "neck": 8, "fr": [0.0, 0.0], "fl": [0.0, 0.0], "jaw": 0}]},
	"b_rear": {"base": "idle-alert", "still": true, "keys": [
		{"t": 0.0},
		{"t": 0.22, "up": -0.22, "fwd": -0.12, "pitch": 5, "neck": 10},
		{"t": 0.62, "up": 0.06, "fwd": -0.3, "pitch": -44, "neck": 26, "head": 6, "f": [0.0, 1.0], "b": [0.12, 0.0], "jaw": 30, "tail": -30},
		{"t": 0.84, "up": 0.08, "pitch": -47, "fr": [0.05, 1.12], "fl": [0.0, 1.0]},
		{"t": 0.95, "up": -0.1, "fwd": 0.12, "pitch": 0, "neck": 6, "f": [0.38, 0.2], "jaw": 40},
		{"t": 1.0, "up": -0.28, "fwd": 0.16, "pitch": 11, "head": 10, "f": [0.34, 0.0], "jaw": 6},
		{"t": 1.5, "up": -0.06, "fwd": 0.0, "pitch": 0, "neck": 8, "head": 0, "f": [0.0, 0.0], "b": [0.0, 0.0], "tail": 0, "jaw": 0}]},
}

var _sk: Skeleton3D
var _ap: AnimationPlayer
var _g: Array[Transform3D] = []      ## 지금 자세(뼈대 공간)
var _lq: Array[Quaternion] = []      ## 뼈마다 제 회전
var _lp: Array[Vector3] = []


func _initialize() -> void:
	var inst := (load("res://assets/characters/beast/beast.glb") as PackedScene).instantiate()
	root.add_child(inst)
	_sk = inst.find_child("Skeleton3D", true, false)
	_ap = AnimationPlayer.new()
	inst.add_child(_ap)
	var src := AnimationLibrary.new()
	for n: String in ["idle", "idle-alert", "walk", "run"]:
		var g := (load("res://assets/characters/beast/anim_%s.glb" % n) as PackedScene).instantiate()
		var p: AnimationPlayer = g.find_child("AnimationPlayer", true, false)
		src.add_animation(n, p.get_animation(p.get_animation_list()[0]).duplicate())
		g.free()
	_ap.add_animation_library("", src)
	_lq.resize(_sk.get_bone_count())
	_lp.resize(_sk.get_bone_count())
	_g.resize(_sk.get_bone_count())
	var lib := AnimationLibrary.new()
	for n: String in CLIPS:
		var worst := [0.0]
		lib.add_animation(n, _bake(CLIPS[n], worst))
		print("%s %.2f초 · 발이 정한 자리에서 벗어난 최대 %.3f" % [n, lib.get_animation(n).length, worst[0]])
	for st: GDScript in SETS:
		var clips: Dictionary = st.get("CLIPS")
		var gaits: Dictionary = st.get("GAITS")
		for n: String in clips:
			var worst := [0.0]
			lib.add_animation(n, _bake(clips[n], worst))
			print("%s %.2f초 · 발이 정한 자리에서 벗어난 최대 %.3f" % [n, lib.get_animation(n).length, worst[0]])
		for n: String in gaits:
			var worst := [0.0]
			lib.add_animation(n, _bake({"base": "idle", "still": true, "loop": true, "gait": gaits[n],
				"keys": [{"t": 0.0}, {"t": float(gaits[n]["t"])}]}, worst))
			print("%s 걸음 · 벗어난 최대 %.3f" % [n, worst[0]])
	for id: String in GAIT_BOOK.BEASTS:
		_bake_steps(lib, id, GAIT_BOOK.BEASTS[id])
	(load("res://tools/anim/trim_keys.gd") as GDScript).call("trim", lib)   # 값이 그대로인 열쇠 걷기
	print("저장 ", error_string(ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS)))
	quit()


## 한 짐승의 서기·걷기·속보·달리기 네 개. 속보 = 제 걷기의 앞발 둘을 늦추고 몸이 한 바퀴에 두 번 튀는 것.
func _bake_steps(lib: AnimationLibrary, id: String, g: Dictionary) -> void:
	var trot: Dictionary = (g["walk"] as Dictionary).duplicate(true)
	var beat: Dictionary = trot.get("beat", {})
	if not (beat.has("fl") and beat.has("fr")):   # 이미 짝을 지어 걷는 짐승은 그 짝 그대로 빨라진다
		beat["fl"] = float(beat.get("fl", 0.0)) + TROT_BEAT
		beat["fr"] = float(beat.get("fr", 0.0)) + TROT_BEAT
	trot["beat"] = beat
	var cyc: Dictionary = trot["cyc"]
	cyc["up"] = (cyc["up"] if cyc.has("up") and cyc["up"][0] is Array else [cyc["up"]] if cyc.has("up") else []) + [[0.045, 2, 0.1]]
	for it: Array in [["idle", "idle", g["idle"], 1.0], ["walk", "walk", g["walk"], BeastGait.reach(id, 0)], ["trot", "walk", trot, BeastGait.reach(id, 0)], ["run", "run", g["run"], BeastGait.reach(id, 1)]]:
		var worst := [0.0]
		var c: Dictionary = (it[2] as Dictionary).duplicate()
		c.merge({"base": it[1], "loop": true, "reach": it[3], "keys": [{"t": 0.0}]})
		lib.add_animation("%s_%s" % [id, it[0]], _bake(c, worst))
		print("%s_%s · 벗어난 최대 %.3f" % [id, it[0], worst[0]])


## 그 짐승이 서 있던 자세를 on만큼 얹는다: 맞거나 쓰러질 때 제 자세에서 시작하게.
func _stand_as(k: Dictionary, idle: Dictionary, on: float) -> void:
	for s: String in idle["set"]:
		k[s] = float(k[s]) + float(idle["set"][s]) * on
	var own: Dictionary = idle.get("paws", {})
	for p: String in PAWS:
		var d := Vector3(0.0, 0.0, float(idle.get("wide", 0.0)) * (1.0 if p.ends_with("l") else -1.0))
		if own.has(p):
			d += _paw(own[p])
		k[p] = (k[p] as Vector3) + d * on


## 밑 동작에서 네 발이 지나는 길: 발마다 [자리, 발목 각도, 발 각도] × 장 수.
func _paths(base: String, n: int) -> Dictionary:
	var out := {}
	for p: String in PAWS:
		out[p] = []
	for i in n:
		_ap.play(base)
		_ap.seek(_ap.get_animation(base).length * float(i) / float(n), true)
		for b in _sk.get_bone_count():
			_lq[b] = _sk.get_bone_pose_rotation(b)
			_lp[b] = _sk.get_bone_pose_position(b)
		_solve()
		for p: String in PAWS:
			var f := _sk.find_bone(str(PAWS[p]) % "foot")
			var an := _sk.find_bone(str(PAWS[p]) % "ankle")
			(out[p] as Array).append([_g[f].origin, _g[an].basis.get_rotation_quaternion(), _g[f].basis.get_rotation_quaternion()])
	return out


## 걸음 한 순간: 걸음 박자의 흔들림을 얹고, 발마다 제 차례·보폭·높이로 갈 자리를 정한다.
func _gait_pose(k: Dictionary, c: Dictionary, paths: Dictionary, ph: float) -> Dictionary:
	for s: String in c["set"]:
		k[s] = float(c["set"][s])
	for s: String in c["cyc"]:
		for w: Array in (c["cyc"][s] if c["cyc"][s][0] is Array else [c["cyc"][s]]):
			k[s] = float(k[s]) + float(w[0]) * sin(TAU * (ph * float(w[1]) + float(w[2])))
	var beat: Dictionary = c.get("beat", {})
	var own: Dictionary = c.get("paws", {})
	var goal := {}
	for p: String in PAWS:
		var way: Array = paths[p]
		var n := way.size()
		var x := fposmod(ph - float(beat.get(p, 0.0)), 1.0) * float(n)
		var a: Array = way[int(x) % n]
		var b: Array = way[(int(x) + 1) % n]
		var at: Vector3 = (a[0] as Vector3).lerp(b[0], fposmod(x, 1.0))
		var mid := 0.0
		var low := INF
		for w: Array in way:
			mid += (w[0] as Vector3).z / float(n)
			low = minf(low, (w[0] as Vector3).y)
		at.z = mid + (at.z - mid) * float(c["reach"])
		at.y = low + (at.y - low) * float(c.get("lift", 1.0))
		at.x += float(c.get("wide", 0.0)) * (1.0 if p.ends_with("l") else -1.0)
		if own.has(p):
			at += Vector3(own[p][2], own[p][1], own[p][0])
		goal[p] = [at, (a[1] as Quaternion).slerp(b[1], fposmod(x, 1.0)), (a[2] as Quaternion).slerp(b[2], fposmod(x, 1.0))]
	return goal


func _bake(c: Dictionary, worst: Array) -> Animation:
	var src: Array = c["keys"]
	if c.has("home"):   # 이 때까지 처음 자세로 돌아온다
		src = src + [{"t": c["home"], "up": 0.0, "fwd": 0.0, "side": 0.0, "yaw": 0, "pitch": 0, "roll": 0, "arch": 0, "neck": 0, "nyaw": 0, "head": 0, "hyaw": 0, "jaw": 0, "tail": 0, "ear": 0, "f": [0.0, 0.0], "b": [0.0, 0.0]}]
	var keys := _fill(src)
	var base := str(c["base"])
	var ready := base == "idle-alert" and bool(c.get("still", false))
	if ready:
		base = "idle"
	var loop := bool(c.get("loop", false))
	var len_base := _ap.get_animation(base).length
	var length := float((keys[keys.size() - 1] as Dictionary)["t"])
	if not bool(c.get("still", false)):
		length = len_base
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var hip := _sk.find_bone("hips")
	var pt := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(pt, "Armature/Skeleton3D:hips")
	var tr := PackedInt32Array()
	for b in _sk.get_bone_count():
		var ti := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(ti, "Armature/Skeleton3D:" + _sk.get_bone_name(b))
		tr.append(ti)
	var n := roundi(length * FPS)
	var paths := _paths(base, n * 2) if c.has("reach") else {}
	for i in n + 1:
		var t := length * float(i) / float(n)
		_ap.play(base)
		_ap.seek(0.0 if bool(c.get("still", false)) else fmod(t, len_base), true)
		for b in _sk.get_bone_count():
			_lq[b] = _sk.get_bone_pose_rotation(b)
			_lp[b] = _sk.get_bone_pose_position(b)
		for m: Array in c.get("mix", []):
			_mix(m, t)
		_solve()
		var k := _at(keys, t)
		if ready:
			for n_k: String in READY:
				k[n_k] += READY[n_k]
		if c.has("as"):
			_stand_as(k, GAIT_BOOK.BEASTS[c["as"]]["idle"], 1.0 - smoothstep(0.0, float(c["fade"]), t) if c.has("fade") else 1.0)
		if c.has("gait"):
			_step(k, c["gait"], t)
		if c.has("run"):   # [시작, 끝, 한 바퀴 초, 디딘 동안 가는 거리]: 내닫는 동안 네 발이 달린다
			var r: Array = c["run"]
			var on := clampf((t - float(r[0])) / 0.08, 0.0, 1.0) * clampf((float(r[1]) - t) / 0.1, 0.0, 1.0)
			if on > 0.0:
				_gallop(k, (t - float(r[0])) / float(r[2]), float(r[3]), on)
		if c.has("shake"):   # [시작, 끝, 크기]: 몸을 턴다
			var s: Array = c["shake"]
			var on := smoothstep(float(s[0]), float(s[0]) + 0.15, t) * (1.0 - smoothstep(float(s[1]) - 0.2, float(s[1]), t))
			k["roll"] = float(k["roll"]) + sin(t * TAU * 5.0) * float(s[2]) * on
			k["hyaw"] = float(k["hyaw"]) - sin(t * TAU * 5.0 - 0.9) * float(s[2]) * 1.6 * on
		if bool(c.get("breathe", false)):
			var u := sin(TAU * t / length)
			k["up"] = float(k["up"]) + 0.02 * u
			k["arch"] = float(k["arch"]) + 1.6 * u
			k["head"] = float(k["head"]) + 1.5 * u
		if c.has("shiver"):
			k["hyaw"] = float(k["hyaw"]) + sin(t * TAU * 11.0) * float(c["shiver"]) * smoothstep(0.15, 0.4, t)
		var goal := _gait_pose(k, c, paths, t / length) if c.has("reach") else {}
		worst[0] = maxf(worst[0], _pose(k, goal))
		a.position_track_insert_key(pt, t, _lp[hip])
		for b in _sk.get_bone_count():
			a.rotation_track_insert_key(tr[b], t, _lq[b].normalized())
	return a


## mix 한 칸 [시작, 끝, 밑 동작, 빠르기]: 그동안 밑 자세를 받은 걷기·달리기로 바꾼다. 양 끝 0.12초는 섞는다.
func _mix(m: Array, t: float) -> void:
	var from := float(m[0])
	var on := smoothstep(0.0, 1.0, clampf((float(m[1]) - t) / 0.12, 0.0, 1.0))
	if from > 0.0:
		on *= smoothstep(0.0, 1.0, clampf((t - from) / 0.12, 0.0, 1.0))
	if t < from or on <= 0.0:
		return
	_ap.play(str(m[2]))
	_ap.seek(fmod((t - from) * float(m[3]), _ap.get_animation(str(m[2])).length), true)
	for b in _sk.get_bone_count():
		_lq[b] = _lq[b].slerp(_sk.get_bone_pose_rotation(b), on)
		_lp[b] = _lp[b].lerp(_sk.get_bone_pose_position(b), on)


## 걸음 한 순간: go = [앞, 왼쪽], 디딘 발은 몸이 가는 만큼 뒤로 밀린다. 네 발은 왼뒤 → 왼앞 → 오른뒤 → 오른앞 차례.
func _step(k: Dictionary, g: Dictionary, t: float) -> void:
	var p := t / float(g["t"])
	var go := Vector2(g["go"][0], g["go"][1])
	var duty := float(g["duty"])
	for f: String in g["pose"]:
		k[f] = float(g["pose"][f])
	for i in 4:
		var q := fposmod(p + [0.0, 0.25, 0.5, 0.75][i], 1.0)
		var d := 0.0
		var lift := 0.0
		if q < duty:
			d = float(g["stride"]) * (0.5 - q / duty)
		else:
			var u := (q - duty) / (1.0 - duty)
			d = float(g["stride"]) * (smoothstep(0.0, 1.0, u) - 0.5)
			lift = float(g["lift"]) * pow(sin(PI * u), 0.8)
		k[["bl", "fl", "br", "fr"][i]] = Vector3(go.x * d, lift, go.y * d)
	var w := sin(TAU * p)
	k["roll"] = float(k["roll"]) + 3.2 * w
	k["side"] = 0.035 * w
	k["yaw"] = 2.5 * cos(TAU * p) * go.x
	k["nyaw"] = -3.0 * cos(TAU * p) * go.x
	k["up"] = float(k["up"]) - 0.02 * cos(TAU * 2.0 * p)
	k["neck"] = float(k["neck"]) + 2.5 * sin(TAU * 2.0 * p)
	k["tail"] = float(k["tail"]) + 4.0 * w


## 내닫기 한 순간: 뒷발 둘이 차고 앞발 둘이 받는다.
func _gallop(k: Dictionary, p: float, reach: float, on: float) -> void:
	for i in 4:
		var q := fposmod(p + [0.0, 0.1, 0.5, 0.6][i], 1.0)
		var d := reach * (0.5 - q / 0.42) if q < 0.42 else reach * (smoothstep(0.0, 1.0, (q - 0.42) / 0.58) - 0.5)
		var lift := 0.34 * sin(PI * (q - 0.42) / 0.58) if q > 0.42 else 0.0
		var paw: String = ["bl", "br", "fl", "fr"][i]
		k[paw] = (k[paw] as Vector3).lerp(Vector3(d, lift, 0.0), on)
	k["pitch"] = float(k["pitch"]) + 7.0 * sin(TAU * p) * on
	k["arch"] = float(k["arch"]) + 10.0 * sin(TAU * p + 1.2) * on
	k["up"] = float(k["up"]) + 0.06 * sin(TAU * p + 0.6) * on


## 열쇠마다 빠진 칸은 앞 열쇠 값을 잇는다.
func _fill(src: Array) -> Array:
	var prev := {"fl": Vector3.ZERO, "fr": Vector3.ZERO, "bl": Vector3.ZERO, "br": Vector3.ZERO}
	for f: String in NUM:
		prev[f] = 0.0
	var out: Array = []
	for raw: Dictionary in src:
		var k := prev.duplicate()
		k["t"] = float(raw["t"])
		for f: String in NUM:
			if raw.has(f):
				k[f] = float(raw[f])
		for two: String in ["f", "b"]:
			if raw.has(two):
				k[two + "l"] = _paw(raw[two])
				k[two + "r"] = k[two + "l"]
		for p: String in PAWS:
			if raw.has(p):
				k[p] = _paw(raw[p])
		out.append(k)
		prev = k
	return out


func _paw(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2] if a.size() > 2 else 0.0)


func _at(keys: Array, t: float) -> Dictionary:
	var i := 0
	while i + 1 < keys.size() and float(keys[i + 1]["t"]) <= t:
		i += 1
	if i + 1 >= keys.size():
		return (keys[i] as Dictionary).duplicate()
	var a: Dictionary = keys[i]
	var b: Dictionary = keys[i + 1]
	var u := smoothstep(0.0, 1.0, (t - float(a["t"])) / maxf(float(b["t"]) - float(a["t"]), 1e-4))
	var o := {}
	for f: String in a:
		o[f] = lerp(a[f], b[f], u)
	return o


func _solve() -> void:
	for b in _sk.get_bone_count():
		_g[b] = _local(b) if _sk.get_bone_parent(b) < 0 else _g[_sk.get_bone_parent(b)] * _local(b)


func _local(b: int) -> Transform3D:
	return Transform3D(Basis(_lq[b]), _lp[b])


## 부모가 자식보다 뒤 번호인 뼈대라 위에서부터 다시 푼다.
func _solve_from(b: int) -> void:
	var p := _sk.get_bone_parent(b)
	_g[b] = _local(b) if p < 0 else _g[p] * _local(b)
	for c in _sk.get_bone_children(b):
		_solve_from(c)


## 뼈를 뼈대 공간 축으로 돌린다.
func _spin(b: int, axis: Vector3, deg: float) -> void:
	if absf(deg) < 1e-4:
		return
	_set_rot(b, Quaternion(axis, deg_to_rad(deg)) * _g[b].basis.get_rotation_quaternion())


func _set_rot(b: int, q: Quaternion) -> void:
	var p := _sk.get_bone_parent(b)
	_lq[b] = ((_g[p].basis.get_rotation_quaternion().inverse() if p >= 0 else Quaternion.IDENTITY) * q).normalized()
	_solve_from(b)


## 열쇠 자세를 얹고 네 발을 정한 자리에 맞춘다. 돌려줌 = 발이 벗어난 최대 거리.
## steps = 걸음일 때 발마다 [갈 자리, 발목 각도, 발 각도]. 비면 밑 자세의 발 자리에 열쇠를 더한다.
func _pose(k: Dictionary, steps := {}) -> float:
	for b in _sk.get_bone_count():
		if _sk.get_bone_parent(b) < 0:
			_solve_from(b)
	var feet := {}
	for p: String in PAWS:
		var f := _sk.find_bone(str(PAWS[p]) % "foot")
		feet[p] = [_g[f].origin, _g[f].basis.get_rotation_quaternion()]
	var hip := _sk.find_bone("hips")
	var gp := _g[_sk.get_bone_parent(hip)]
	# 몸통 한가운데(엉덩이 앞 0.75)를 축으로 숙인다: 엉덩이가 땅으로 박히지 않게
	var mid := _g[hip].origin + Vector3(0, 0, 0.62)
	var q := Quaternion(Vector3.UP, deg_to_rad(float(k["yaw"]))) * Quaternion(Vector3.RIGHT, deg_to_rad(float(k["pitch"]))) * Quaternion(Vector3.BACK, deg_to_rad(float(k["roll"])))
	var at := mid + q * (_g[hip].origin - mid) + Vector3(float(k["side"]), float(k["up"]), float(k["fwd"]))
	_lp[hip] = gp.affine_inverse() * at
	_set_rot(hip, q * _g[hip].basis.get_rotation_quaternion())
	_spin(_sk.find_bone("spine_1"), Vector3.RIGHT, -float(k["arch"]))
	_spin(_sk.find_bone("spine_2"), Vector3.RIGHT, float(k["arch"]))
	_spin(_sk.find_bone("spine_3"), Vector3.RIGHT, float(k["arch"]))
	for n: String in ["spine_4", "spine_5"]:
		_spin(_sk.find_bone(n), Vector3.RIGHT, float(k["neck"]) * 0.5)
		_spin(_sk.find_bone(n), Vector3.UP, float(k["nyaw"]) * 0.5)
	_spin(_sk.find_bone("head"), Vector3.RIGHT, float(k["head"]))
	_spin(_sk.find_bone("head"), Vector3.UP, float(k["hyaw"]))
	_spin(_sk.find_bone("mouth"), _g[_sk.find_bone("mouth")].basis.x.normalized() * signf(_g[_sk.find_bone("mouth")].basis.x.x), float(k["jaw"]))
	for n: String in ["tail_1", "tail_2", "tail_3"]:
		_spin(_sk.find_bone(n), Vector3.RIGHT, float(k["tail"]) * 0.5)
	for n: String in ["ear_1_l", "ear_1_r"]:
		_spin(_sk.find_bone(n), Vector3.RIGHT, -float(k["ear"]))
	var off := 0.0
	for p: String in PAWS:
		var s := str(PAWS[p])
		var foot := _sk.find_bone(s % "foot")
		var d: Vector3 = k[p]
		var goal: Vector3 = Quaternion(Vector3.UP, deg_to_rad(maxf(float(k["yaw"]) - 30.0, 0.0) * 360.0 / 330.0)) * (feet[p][0] as Vector3) + Vector3(d.z, d.y, d.x)
		if not steps.is_empty():
			goal = steps[p][0]
		var up := _sk.find_bone(s % "upper")
		var lo := _sk.find_bone(s % "lower")
		var an := _sk.find_bone(s % "ankle")
		# 발목 아래는 밑 자세 각도를 지키고 위 두 마디로 맞춘다(셋 다 풀면 몸을 낮출 때 손목이 땅 밑으로 꺾였다)
		var keep := _g[an].basis.get_rotation_quaternion() if d.y < 0.05 else Quaternion(Vector3.RIGHT, deg_to_rad(d.y * 60.0)) * _g[an].basis.get_rotation_quaternion()
		if not steps.is_empty():
			keep = steps[p][1]
		for it in 3:
			_two_bone(up, lo, an, goal - keep * (_g[an].basis.get_rotation_quaternion().inverse() * (_g[foot].origin - _g[an].origin)))
			_set_rot(an, keep)
		for it in 12:   # 닿지 않을 만큼 뻗으면 발목까지 편다
			if _g[foot].origin.distance_to(goal) < 0.004:
				break
			for j: int in [an, lo, up]:
				var v := (_g[foot].origin - _g[j].origin).normalized()
				var w := (goal - _g[j].origin).normalized()
				if v.dot(w) < 0.999999:
					_set_rot(j, Quaternion.IDENTITY.slerp(Quaternion(v, w), 0.6) * _g[j].basis.get_rotation_quaternion())
		off = maxf(off, _g[foot].origin.distance_to(goal))
		# 땅에 디딘 발은 평평하게, 든 발은 발끝을 늘어뜨린다
		_set_rot(foot, Quaternion(Vector3.RIGHT, deg_to_rad(clampf(d.y * 110.0, 0.0, 55.0))) * (feet[p][1] as Quaternion) if steps.is_empty() else steps[p][2] as Quaternion)
	return off


## 두 마디 다리: 무릎이 굽던 쪽을 지키며 끝(an)이 goal에 오게.
func _two_bone(up: int, lo: int, an: int, goal: Vector3) -> void:
	var a := _g[up].origin
	var l1 := a.distance_to(_g[lo].origin)
	var l2 := _g[lo].origin.distance_to(_g[an].origin)
	var d := clampf(a.distance_to(goal), absf(l1 - l2) + 0.02, l1 + l2 - 0.002)
	var dir := (goal - a).normalized()
	var knee := _g[lo].origin - a
	var side := knee - dir * knee.dot(dir)      # 무릎이 나와 있는 쪽
	var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var at := a + dir * along + side.normalized() * sqrt(maxf(l1 * l1 - along * along, 0.0))
	_set_rot(up, Quaternion((_g[lo].origin - a).normalized(), (at - a).normalized()) * _g[up].basis.get_rotation_quaternion())
	_set_rot(lo, Quaternion((_g[an].origin - _g[lo].origin).normalized(), (a + dir * d - _g[lo].origin).normalized()) * _g[lo].basis.get_rotation_quaternion())
