extends SceneTree
## 적·보스가 굳은 자세로 미끄러지는 것 찾기(g1.3.401, 성훈 님 「모션 똑같이 공중부양하고 이펙트만」 — freeze_audit는 주인공, 이것은 적).
## 실제 게임(보기 포함)에서 적 하나씩 세워 놓고, 기술을 하나씩 걸고 이어서 달아나는 주인공을 secs초 쫓게 하며 뼈를 잰다.
##   godot --headless --path game --fixed-fps 30 -s res://tests/foe_freeze.gd -- --foes=husk,named:elda,boss:morc@dungeon_02 [--secs=12] [--part=0/3]
##   --foes를 빼면 게임의 모든 적. --part=k/n이면 그 몫만(나눠 돌리기).
## 미끄럼 = WIN초 동안 몸이 MOVE_MIN m 넘게 갔는데 뼈가 (몸통에 대해) POSE_MAX m도 안 움직임. 몸째 돌기만 하는 것도 굳음으로 센다.
## 섬 = 공격하는 중인데 STAND초 넘게 뼈가 STAND_MAX m도 안 움직임.

const WIN := 0.4
const MOVE_MIN := 0.8
const POSE_MAX := 0.06
const STAND := 0.7
const STAND_MAX := 0.025
const DT := 1.0 / 30.0

var w: World
var _view: WorldView
var _stand := Vector2.ZERO
var _sk: Skeleton3D
var _pose := PackedVector3Array()
var _cmd := PlayerCmd.new()
var _opt := {"foes": "", "secs": "12", "part": "0/1"}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			_opt[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	var m := (load("res://src/app/main.tscn") as PackedScene).instantiate()
	m.set("auto_graphics", false)
	m.set("skip_warm", true)
	root.add_child(m)
	while not bool(m.get("playing")):
		await process_frame
	(m.get("router") as InputRouter).override_cmd = _cmd
	w = m.get("world")
	_view = m.get("view")
	w.auto_on = false
	_stand = _open_spot()   # 시작 지도 그대로: 지도를 바꾸면 불러오는 화면이 그리기를 기다려 화면 없이는 멈춘다
	w.spawn_enabled = false
	var part := str(_opt["part"]).split("/")
	var foes := _all() if str(_opt["foes"]) == "" else str(_opt["foes"]).split(",")
	for i in foes.size():
		if i % int(part[1]) == int(part[0]):
			await _one(foes[i])
	quit()


## 둘레 16m가 가장 트인, 야영지 밖 적의 자리.
func _open_spot() -> Vector2:
	var best := w.player.pos
	var most := -1
	for e in w.enemies:
		if w.in_safe(e.pos) or e.pos.distance_to(w.map.spawn) < 60.0:
			continue
		var n := 0
		for i in 64:
			if w.nav.walkable(e.pos + Vector2.from_angle(i * 0.7) * (1.0 + i * 0.24)):
				n += 1
		if n > most:
			most = n
			best = e.pos
	return best


func _all() -> PackedStringArray:
	var out := PackedStringArray()
	var bb := w.data.section("boss")
	for k: String in w.data.section("enemies"):
		if not k.begins_with("_") and k != "dummy":
			out.append(k)
	for k: String in w.data.section("named")["foes"]:
		out.append("named:" + k)
	for pair: Array in [["gatekeeper", "dungeon_01"], ["morc", "dungeon_02"], ["colossus", "dungeon_03"], ["rift_mother", "rift_01"], ["crystal_predator", "rift_02"], ["lampkeeper", "monastery_01"], ["gatebearer", "bulwark_top"]]:
		if bb["kits_by_map"].has(pair[1]) or bb["kits"].has(pair[0]):
			out.append("boss:%s@%s" % pair)
	return out


func _add(what: String, at: Vector2) -> Enemy:
	var e: Enemy
	if what.begins_with("named:"):
		var nd := w.data.section("named")
		var foe: Dictionary = nd["foes"][what.trim_prefix("named:")]
		e = w.add_enemy(str(foe["kind"]), at)
		e.apply_named(what.trim_prefix("named:"), foe, nd["tiers"][str(foe["tier"])])
		w.give_moves(e)
	elif what.begins_with("boss:"):
		var bb := w.data.section("boss")
		e = w.add_enemy(what.trim_prefix("boss:").get_slice("@", 0), at)
		e.apply_rank("boss", w.data.section("spawn"), "시험")
		e.set_moves(bb["moves"], bb["kits_by_map"].get(what.get_slice("@", 1), bb["kits"].get(e.kind, [])), bb["boss_cfg"])
	else:
		e = w.add_enemy(what, at)
	e.hp_max = 1e7
	e.hp = 1e7
	e.leash = 1e6
	e.aggro = 60.0
	return e


func _one(what: String) -> void:
	for x: Enemy in w.enemies.duplicate():
		w.drop_enemy(x)
	var stand := _stand
	w.player.place(stand)
	w.player.hp_max = 1e7
	w.player.hp = 1e7
	var e := _add(what, w.nav.nearest_walkable(stand + Vector2(6, 0), 3.0))
	e.wake()
	if e.manner != null:
		e.manner.rouse = 0.0
	var bad := {}      # 장면 → [가장 긴 초, 그때 간 거리, 동작]
	for i in 6:
		await process_frame
	for mv: Dictionary in e.moves.duplicate():
		var id := str(mv["id"])
		w.player.place(w.nav.nearest_walkable(e.pos + Vector2.from_angle(e.facing) * 5.0, 4.0))
		e.state = Enemy.State.CHASE
		e._start_move(mv, w)
		var rows: Array = []
		var t := 0.0
		while e.state == Enemy.State.MOVE and t < 9.0:
			t += DT
			_kite(t, e)
			await _sample(e, rows)
		_judge(rows, "기술 " + id, bad)
	var rows2: Array = []
	var t2 := 0.0
	while t2 < float(str(_opt["secs"])):
		t2 += DT
		_kite(t2, e)
		await _sample(e, rows2)
	_judge(rows2, "", bad)
	print("FOE %-26s 기술 %d %s" % [what, e.moves.size(), "이상 없음" if bad.is_empty() else ""])
	for k: String in bad:
		print("  BAD %-26s %-34s %.1f초 · %.1fm · 동작 %s" % [what, k, bad[k][0], bad[k][1], bad[k][2]])


## 주인공: 3초 달아나고 2초 선다(쫓기·치기가 다 나오게).
func _kite(t: float, e: Enemy) -> void:
	_cmd.clear_presses()
	_cmd.move_held = fmod(t, 5.0) < 3.0
	var out := (w.player.pos - e.pos).normalized().rotated(0.9)
	_cmd.cursor = w.nav.nearest_walkable(w.player.pos + out * 5.0, 6.0)


func _sample(e: Enemy, rows: Array) -> void:
	await process_frame
	var v: EnemyView = (_view.get("_enemy_views") as Dictionary).get(e.id)
	if v == null or v.model == null or v.model.skeleton == null:
		return
	if not v.visible or e.air > 5.0:   # 하늘·땅속으로 사라진 동안은 보이지 않는다(자리를 끊어 앞뒤가 이어지지 않게)
		_judge_gap(rows)
		return
	var sk := v.model.skeleton
	# 뼈 고침(BodyLean 등)이 얹힌 자세는 이 신호 때만 읽힌다(그 뒤에는 동작 그대로의 값으로 되돌아간다)
	if _sk != sk:
		_sk = sk
		sk.skeleton_updated.connect(_grab.bind(sk))
	var pose := _pose
	rows.append([Vector2(v.global_position.x, v.global_position.z), pose, str(v.model.anim.current_animation), int(e.state), e.air, str(e.move.get("id", ""))])


func _grab(sk: Skeleton3D) -> void:
	var k := sk.global_basis.get_scale().x
	_pose = PackedVector3Array()
	for b in sk.get_bone_count():
		_pose.append(sk.get_bone_global_pose(b).origin * k)


## 보이지 않은 동안을 한 번만 빈 줄로 적는다(빈 줄이 든 창은 세지 않는다).
func _judge_gap(rows: Array) -> void:
	if not rows.is_empty() and not (rows.back()[1] as PackedVector3Array).is_empty():
		rows.append([Vector2.ZERO, PackedVector3Array(), "", -1, 0.0, ""])


func _judge(rows: Array, scene: String, bad: Dictionary) -> void:
	_scan(rows, scene, bad, WIN, POSE_MAX, true)
	_scan(rows, scene, bad, STAND, STAND_MAX, false)


## 창(win초)마다 뼈가 처음 자세에서 가장 멀리 간 거리를 보고, 굳은 창이 이어진 길이를 잰다.
func _scan(rows: Array, scene: String, bad: Dictionary, win: float, most: float, slide: bool) -> void:
	var n := roundi(win / DT)
	var start := -1
	for i in rows.size() - n:
		var a: Array = rows[i]
		var hit := true
		if slide:
			hit = (rows[i + n][0] as Vector2).distance_to(a[0]) >= MOVE_MIN
		else:
			hit = int(a[3]) in [Enemy.State.WINDUP, Enemy.State.RECOVER, Enemy.State.MOVE] and int(rows[i + n][3]) == int(a[3])
		var j := 2
		while hit and j <= n:
			hit = _apart(a[1], rows[i + j][1]) < most
			j += 2
		if hit and start < 0:
			start = i
		if start >= 0 and (not hit or i == rows.size() - n - 1):
			var secs := float(i - start) * DT + win
			var st: int = rows[start][3]
			var name := ("미끄럼 " if slide else "섬 ") + (scene if scene != "" else ("기술 " + str(rows[start][5]) if st == Enemy.State.MOVE else str(Enemy.State.find_key(st))))
			if not bad.has(name) or bad[name][0] < secs:
				bad[name] = [secs, (rows[mini(i + n, rows.size() - 1)][0] as Vector2).distance_to(rows[start][0]), rows[start][2]]
			start = -1


func _apart(a: PackedVector3Array, b: PackedVector3Array) -> float:
	if a.size() != b.size() or a.is_empty():
		return INF
	var d := 0.0
	for i in a.size():
		d = maxf(d, a[i].distance_squared_to(b[i]))
	return sqrt(d)
