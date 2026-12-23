extends SceneTree
## 굳은 채 미끄러짐 찾기(12-23, 성훈 님 「저 모션인 채로 멈추고 앞으로 공중부양하듯이 날아가는데」): 실제 게임(보기 포함)에서
## 평타·기술·회피를 쓰고 바로 달려 나가는 장면을 차례로 돌리며, 몸이 1m 넘게 움직이는 동안 뼈 자세가 거의 그대로인 구간을 센다.
##   godot --headless --path game --fixed-fps 30 -s res://tests/freeze_audit.gd -- --class=berserker [--wip] [--only=skill_w] [--csv=/tmp/fz.csv]
##   [--weapon=sns] [--equip=skill_q:hwimori,skill_w:mulkko]
## 굳음 = 그 사이 동작이 한 번도 앞으로 안 감(멈춤 · 빠르기 0.3 아래 · 같은 동작인데 재생 위치 그대로) 또는
##   동작은 돌아도 손·발·머리(자리만 뺀 세상 방향)가 6cm 넘게 안 움직임(뻗은 자세만 되풀이하며 미끄러짐 — 12-23 회리).
## 결과 한 줄마다: 장면 · 굳어 미끄러진 구간 수 · 가장 긴 구간(초·m) · 그때 동작 이름·동작 빠르기(speed_scale)·멈춤 남은 시간.
## fixed-fps 30 = 성훈 님 내장 그래픽(UHD 630, 최하) 25~35장과 같은 한 장 시간.

const MAIN_SCENE := "res://src/app/main.tscn"
const WIN := 0.4          ## 이만큼(초) 사이에
const MOVE_MIN := 0.9     ## 몸이 이만큼(m) 넘게 움직였는데
const POSE_MAX := 0.06    ## 손·발 자세 변화(몸 기준, m)가 이 아래면 굳은 것

var _main: Node
var _world: World
var _cmd := PlayerCmd.new()
var _only := ""
var _weapon := ""         ## --weapon=sns 그 무기를 쥐고
var _equip: Array = []    ## --equip=skill_q:hwimori,skill_w:mulkko 그 칸에 그 기술을 끼우고(연출 전 기술은 게임에 --wip도)
var _csv: FileAccess
var _rows: Array = []      ## 장면 안의 칸 기록 [t, 몸 자리, 자세 점들, 동작, 빠르기, 멈춤]
var _report: Array = []


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.get_slice("=", 1)
		elif arg.begins_with("--weapon="):
			_weapon = arg.get_slice("=", 1)
		elif arg.begins_with("--equip="):
			_equip = Array(arg.get_slice("=", 1).split(","))
		elif arg.begins_with("--csv="):
			_csv = FileAccess.open(arg.get_slice("=", 1), FileAccess.WRITE)
			_csv.store_line("scene,t,x,z,anim,speed,stop,act,pose,apos,playing,len")
	_run.call_deferred()


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	_main.set("skip_warm", true)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	var router: InputRouter = _main.get("router")
	router.override_cmd = _cmd
	_world = _main.get("world")
	_world.auto_on = false
	var pl := _world.player
	pl.set_level(30, 0.0)
	if _weapon != "":
		_world.set_weapon(_weapon)
	for e: String in _equip:
		if not pl.equip_skill(StringName(e.get_slice(":", 0)), e.get_slice(":", 1)):
			push_error("끼우기 실패: " + e)
	_clear_foes()
	var stand := _open_spot(9.0)
	var scenes: Array = []
	for k: StringName in Player.SKILL_KEYS:
		if pl.skills.has(k):
			scenes.append(["skill_" + str(k).trim_prefix("skill_"), k])
	scenes.append(["combo_move", &"combo"])
	scenes.append(["combo_click", &"click"])
	scenes.append(["combo_dash", &"dash"])
	scenes.append(["combo_hold_run", &"hold"])
	for sc: Array in scenes:
		if _only != "" and str(sc[0]) != _only:
			continue
		await _scene(str(sc[0]), sc[1], stand)
	for r: String in _report:
		print(r)
	if _csv != null:
		_csv.close()
	quit()


func _clear_foes() -> void:
	for e in _world.enemies:
		e.state = Enemy.State.DEAD
		e.respawn = -1.0
		e.dead_t = 99.0


## 장면 하나: 무리를 세우고 → 쓰고 → 바로 반대쪽으로 2.5초 달림(누르고 있음).
func _scene(name: String, how: StringName, stand: Vector2) -> void:
	_clear_foes()
	var pl := _world.player
	pl.place(stand)
	pl.hp_max = 99999.0
	pl.hp = 99999.0
	pl.rune = pl.rune_max
	for k: Variant in pl.skill_cd.keys():
		pl.skill_cd[k] = 0.0
	pl.dash_cd_t = 0.0
	pl.act = Player.Act.FREE
	var ahead := Vector2.RIGHT
	pl.facing = 0.0
	for i in 14:   # 앞 2~5m에 망자 열넷(불탐·장판이 여럿에게 오래 남게)
		var p := stand + ahead * (2.5 + float(i % 4) * 0.9) + Vector2(0, (float(i / 4) - 1.5) * 1.1)
		if _world.nav.walkable(p):
			var e := _world.add_enemy("husk", p)
			e.hp_max = 1.0e7
			e.hp = 1.0e7
			e.aggro = 0.0
	_cmd.clear_presses()
	_cmd.move_held = false
	_cmd.move_pressed = false
	_cmd.attack_held = false
	_cmd.attack_pressed = false
	_cmd.cursor = stand + ahead * 3.0
	await _frames(6)
	_rows.clear()
	var t0 := _world.time
	if how == &"combo" or how == &"click" or how == &"dash" or how == &"hold":
		_cmd.attack_pressed = true
		_cmd.attack_held = true
		_cmd.stand_held = true
		var n := 0
		while n < 90:
			await _frame(name)
			_cmd.attack_pressed = false
			n += 1
			if pl.act == Player.Act.ATTACK and pl.combo_i >= 1 and pl.act_t > 0.1:
				break
		_cmd.stand_held = false
		if how != &"hold":
			_cmd.attack_held = false
		if how == &"dash":
			_cmd.cursor = stand - ahead * 6.0
			_cmd.presses[&"dash"] = true
		elif how == &"click":
			_cmd.cursor = stand - ahead * 10.0
			_cmd.move_pressed = true
	else:
		_cmd.presses[how] = true
		for i in 4:
			await _frame(name)
			_cmd.clear_presses()
		_cmd.cursor = stand + ahead * 12.0   # 도는·걸으며 쓰는 기술은 커서 쪽으로 걷게(누르고 있음)
		_cmd.move_held = true
		while pl.act == Player.Act.SKILL and _world.time - t0 < 6.0:
			await _frame(name)
		_cmd.move_held = false
	# 달려 나감(반대쪽 10m — 누르고 있음)
	_cmd.cursor = stand - ahead * 10.0 + Vector2(0, 2.0)
	_cmd.move_pressed = true
	_cmd.move_held = true
	var run_t := 0.0
	while run_t < 2.5:
		await _frame(name)
		run_t += _main.get_process_delta_time()
		_cmd.move_pressed = false
		_cmd.clear_presses()
	_cmd.move_held = false
	_cmd.attack_held = false
	_judge(name)


var _clock := 0.0


func _frame(scene: String) -> void:
	await process_frame
	_clock += _main.get_process_delta_time()
	var view: WorldView = _main.get("view")
	var m: CharacterModel = view.player_view.model
	var sk: Skeleton3D = m.skeleton
	var pose: Array[Vector3] = []
	var base := view.player_view.global_position   # 자리만 빼고 방향은 세상 그대로(몸째 도는 회리도 움직임으로 셈)
	for b: String in ["hand_r", "hand_l", "foot_l", "foot_r", "head"]:
		var i := sk.find_bone(b)
		pose.append((sk.global_transform * sk.get_bone_global_pose(i).origin) - base if i >= 0 else Vector3.ZERO)
	var at := view.player_view.position
	var ap := m.anim.current_animation_position if m.anim.current_animation != "" else -1.0
	var row := [_clock, Vector2(at.x, at.z), pose, str(m.anim.current_animation), m.anim.speed_scale, float(m.get("_stop_t")),
		int(_world.player.act), ap, m.anim.is_playing()]
	_rows.append(row)
	if _csv != null:
		var pc := 0.0
		if _rows.size() > 1:
			pc = _pose_d(_rows[_rows.size() - 2][2], pose)
		var ln := m.anim.current_animation_length if m.anim.current_animation != "" else -1.0
		_csv.store_line("%s,%d,%.3f,%.3f,%s,%.3f,%.3f,%d,%.4f,%.3f,%s,%.3f" % [scene, _rows.size(), at.x, at.z, row[3], row[4], row[5], row[6], pc, ap, m.anim.is_playing(), ln])


func _pose_d(a: Array, b: Array) -> float:
	var t := 0.0
	for i in a.size():
		t = maxf(t, (a[i] as Vector3).distance_to(b[i] as Vector3))
	return t


## 몸이 WIN초에 MOVE_MIN m 넘게 움직이는 동안 자세 변화가 POSE_MAX 아래인 구간.
func _judge(name: String) -> void:
	var bad := 0
	var worst := ""
	var worst_m := 0.0
	var i := 0
	while i < _rows.size():
		var a: Array = _rows[i]
		var w := 1
		while i + w < _rows.size() and float(_rows[i + w][0]) - float(a[0]) < WIN:
			w += 1
		if i + w >= _rows.size():
			break
		var b: Array = _rows[i + w]
		var moved := (a[1] as Vector2).distance_to(b[1] as Vector2)
		var pc := 0.0
		var still := true   # 동작이 멈춤: 재생 안 함 · 빠르기 0.3 아래 · 같은 동작인데 재생 위치가 그대로
		for j in range(i, i + w):
			pc = maxf(pc, _pose_d(_rows[j][2], _rows[i][2]))
			var r: Array = _rows[j]
			var r2: Array = _rows[j + 1]
			var adv := bool(r2[8]) and float(r2[4]) > 0.3 and (str(r2[3]) != str(r[3]) or absf(float(r2[7]) - float(r[7])) > 0.002)
			still = still and not adv
		if moved > MOVE_MIN and (still or pc < POSE_MAX):
			bad += 1
			if moved > worst_m:
				worst_m = moved
				worst = "%.2fm/%.1f초 동작=%s 빠르기=%.2f 멈춤=%.2f 행동=%d" % [moved, WIN, a[3], a[4], a[5], a[6]]
			i += w
			continue
		i += 1
	_report.append("%s\t%s\t굳어 미끄러짐 %d %s" % [_world.player.class_id, name, bad, worst])


## 둘레 clear m가 트인 자리.
func _open_spot(clear: float) -> Vector2:
	var c := _world.player.pos
	for r in range(20, 160, 4):
		for i in 16:
			var p := c + Vector2.from_angle(TAU * i / 16.0) * float(r)
			var ok := true
			for k in 16:
				for d: float in [clear * 0.5, clear]:
					if not _world.nav.walkable(p + Vector2.from_angle(TAU * k / 16.0) * d):
						ok = false
			if ok:
				return p
	return c


func _frames(n: int) -> void:
	for i in n:
		await process_frame
