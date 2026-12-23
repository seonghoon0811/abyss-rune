extends SceneTree
## 부드러움 재기(g1.3.194): 실제 게임을 60fps 고정으로 돌리며 걷고·싸우고·맞는 동안, 화면에 그려진 몸(뼈 보정까지 끝난 자세)이
## 한 프레임에 툭 튄 순간을 센다. 빠른 칼질은 여러 프레임에 걸쳐 움직이므로 세지 않고, '앞뒤 프레임보다 갑자기 큰 한 칸'만 센다.
##   뼈 튐 = 몸 기준 손·발·머리·골반이 앞뒤 칸의 2.5배 + 3cm 넘게 옮겨 간 칸 · 출발·멈춤 = 몸 자리의 속도가 한 칸에 4m/s 넘게 바뀐 칸 ·
##   홱 돌기 = 몸이 한 칸에 20도 넘게 돎 · 동작 깜빡 = 0.12초도 안 돼 다른 동작으로 다시 바뀜 · 화면 덜컥 = 카메라 속도가 한 칸에 4m/s 넘게 바뀜
##   XDG_DATA_HOME=/tmp/s xvfb-run -a -s "-screen 0 640x360x24" godot --path game --rendering-driver opengl3 --resolution 320x180 \
##     --fixed-fps 60 -s res://tests/smooth.gd -- --class=berserker --seed=1001 --frames=1500 --out=/tmp/smooth.json
##   --map=dungeon_01 다른 지도에서 · --foe=boss 보스만 상대(죽지 않게 채움)

const BONES := ["pelvis", "head", "Head", "hand_l", "hand_r", "foot_l", "foot_r"]
var _main: Node
var _cmd := PlayerCmd.new()
var _tr: Dictionary = {}      ## 몸 이름 → {skel, rows:[[프레임, 자리, 각, 동작, {뼈: 자리}]]}
var _cam: Array = []
var _n := 0


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _run() -> void:
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while _main.get("view") == null:
		await process_frame
	var view: WorldView = _main.get("view")
	view.graphics.level = 0
	view.apply_graphics()
	var rd: Variant = view.get("_rehearsed")   # 셰이더 준비는 여기서 볼 일이 아니다(시간 아낌)
	if rd is Dictionary:
		rd[view._rehearsal_key()] = true
		rd["지도|0|field_01"] = true
	while not bool(_main.get("playing")):
		await process_frame
	(_main.get("router") as InputRouter).override_cmd = _cmd
	for i in 30:
		await process_frame
	if _arg("map", "") != "":
		var w: World = _main.get("world")
		w.load_map(_arg("map", ""))
		for i in 60:
			await process_frame
	await _tour(_main.get("world"), view, int(_arg("frames", "1500")))
	_report()
	quit(0)


## 무리로 옮겨 가 싸우다(평타·스킬·대시), 100프레임마다 45프레임은 다른 쪽으로 꺾어 걷는다. 체력은 채운다.
func _tour(world: World, view: WorldView, frames: int) -> void:
	var goal: Enemy = null
	var keys: Array[StringName] = [&"skill_q", &"skill_w", &"skill_e", &"skill_r", &"ult"]
	var stay := 0
	for i in frames:
		var pl := world.player
		pl.hp = pl.hp_max
		if goal != null and _arg("foe", "") != "":
			goal.hp = goal.hp_max   # 끝까지 싸운다
		if goal == null or not goal.targetable() or stay > 400:
			goal = null
			stay = 0
			var best := INF
			for e: Enemy in world.enemies:
				var d := e.pos.distance_to(pl.pos)
				if e.targetable() and _arg("foe", "") != "" and e.rank != _arg("foe", ""):
					continue   # --foe=boss: 보스만 상대
				if e.targetable() and d < best:
					best = d
					goal = e
			if goal != null and best > 25.0:
				var at := world.nav.nearest_walkable(goal.pos + Vector2(12, 0), 8.0)
				if at != Vector2.INF:
					pl.place(at)
		stay += 1
		var walk := i % 100 >= 55
		_cmd.move_held = walk
		_cmd.attack_held = not walk
		if walk:
			if i % 15 == 10:
				_cmd.move_pressed = true
			_cmd.target_id = -1
			_cmd.cursor = pl.pos + Vector2.from_angle(float(i / 15) * 2.1) * 5.0
		elif goal != null:
			_cmd.cursor = goal.pos
			_cmd.target_id = goal.id
			_cmd.attack_pressed = i % 12 == 0
			if goal.pos.distance_to(pl.pos) < 8.0 and i % 40 == 20:
				_cmd.presses[keys[(i / 40) % keys.size()]] = true
				for c: StringName in pl.skill_cd:
					pl.skill_cd[c] = 0.0
				pl.rune = pl.rune_max
		if i % 170 == 90:
			_cmd.presses[&"dash"] = true
		await process_frame
		_n = i
		_cam.append((_main.get("rig") as CameraRig)._focus)   # 타격 흔들림은 일부러 넣은 것이라 뺀다
		_watch("주인공", view.player_view.model)
		for id: int in view._enemy_views:
			var v: EnemyView = view._enemy_views[id]
			if v.visible and Vector2(v.position.x, v.position.z).distance_to(pl.pos) < 18.0:
				_watch("%s#%d" % [v.enemy.kind, id], v.model)


func _watch(who: String, m: CharacterModel) -> void:
	if m == null or m.skeleton == null or _tr.has(who):
		return
	var t := {"rows": []}
	_tr[who] = t
	m.skeleton.skeleton_updated.connect(_sample.bind(m, t))


## 뼈 보정(기울임·손 잡기 등)이 다 끝난 자세 = 화면에 그려지는 자세.
func _sample(m: CharacterModel, t: Dictionary) -> void:
	var rows: Array = t["rows"]
	if not rows.is_empty() and int(rows[-1][0]) == _n:
		rows.pop_back()   # 한 프레임에 여러 번 불리면 마지막 것
	var body := m.get_parent() as Node3D
	var sk := m.skeleton
	var to_body := body.global_transform.affine_inverse() * sk.global_transform
	var bs := {}
	for b: String in BONES:
		var i := sk.find_bone(b)
		if i >= 0:
			bs[b] = to_body * sk.get_bone_global_pose(i).origin
	rows.append([_n, body.global_position, body.global_rotation.y, m.current if m.motion_name == "" else m.motion_name, bs])


## 몸 자리는 빼고 몸 방향은 넣은 뼈 자리.
func _turned(row: Array, b: String) -> Vector3:
	return (row[4][b] as Vector3).rotated(Vector3.UP, row[2])


func _report() -> void:
	var out := {"pops": {}, "who": {}, "series": {}}
	var sum := {}
	for who: String in _tr:
		var rows: Array = _tr[who]["rows"]
		var kind := "주인공" if who == "주인공" else "몬스터"
		var s: Dictionary = sum.get_or_add(kind, {"칸": 0, "뼈 튐": 0, "출발·멈춤 툭": 0, "홱 돌기": 0, "동작 깜빡": 0})
		var last_change := -99
		for i in range(2, rows.size() - 1):
			if int(rows[i + 1][0]) - int(rows[i - 2][0]) != 3:
				last_change = -99
				continue
			s["칸"] += 1
			var changed: bool = rows[i][3] != rows[i - 1][3]
			var worst := 0.0
			var wb := ""
			for b: String in rows[i][4]:
				var d0: float = rows[i - 1][4][b].distance_to(rows[i - 2][4][b])
				var d1: float = rows[i][4][b].distance_to(rows[i - 1][4][b])
				var d2: float = rows[i + 1][4][b].distance_to(rows[i][4][b])
				var ex := d1 - 2.5 * maxf(d0, d2) - 0.03
				if ex > 0.0:   # 몸이 도는 첫 칸엔 땅에 붙은 발이 '몸 기준'으로만 움직인다 → 세계 방향으로도 튀었을 때만 센다
					var w0 := _turned(rows[i - 1], b).distance_to(_turned(rows[i - 2], b))
					var w1 := _turned(rows[i], b).distance_to(_turned(rows[i - 1], b))
					var w2 := _turned(rows[i + 1], b).distance_to(_turned(rows[i], b))
					ex = minf(ex, w1 - 2.5 * maxf(w0, w2) - 0.03)
				if ex > worst:
					worst = ex
					wb = b
			if worst > 0.0:
				s["뼈 튐"] += 1
				var key := "%s %s → %s (%s)" % [kind if kind == "주인공" else who.get_slice("#", 0), rows[i - 1][3], rows[i][3], wb]
				var p: Array = out["pops"].get_or_add(key, [0, 0.0])
				p[0] += 1
				p[1] = maxf(p[1], worst)
				if _arg("trace", "") != "" and kind == "주인공":   # 튄 칸 앞뒤로 그 뼈가 한 칸에 간 거리(cm)
					var tr := []
					for j in range(maxi(i - 4, 1), mini(i + 5, rows.size())):
						tr.append("%.0f" % (rows[j][4][wb].distance_to(rows[j - 1][4][wb]) * 100.0))
					print("    %d %s [%s] (다섯째가 튄 칸)" % [rows[i][0], key, " ".join(tr)])
			var v0: Vector3 = (rows[i - 1][1] - rows[i - 2][1]) * 60.0
			var v1: Vector3 = (rows[i][1] - rows[i - 1][1]) * 60.0
			if v0.distance_to(v1) > 4.0 and v1.length() < 60.0 and v0.length() < 60.0:
				s["출발·멈춤 툭"] += 1
				var jk := "출발멈춤 %s %s → %s" % [kind if kind == "주인공" else who.get_slice("#", 0), rows[i - 1][3], rows[i][3]]
				var jp: Array = out["pops"].get_or_add(jk, [0, 0.0])
				jp[0] += 1
				if _arg("trace", "") != "" and kind == "주인공":
					var vs := []
					for j in range(maxi(i - 4, 1), mini(i + 5, rows.size())):
						vs.append("%.1f" % ((rows[j][1] as Vector3).distance_to(rows[j - 1][1]) * 60.0))
					print("    %d %s 빠르기 [%s] (다섯째가 그 칸)" % [rows[i][0], jk, " ".join(vs)])
				jp[1] = maxf(jp[1], v0.distance_to(v1) / 100.0)   # cm 자리에 m/s로 찍힌다
			if absf(angle_difference(rows[i][2], rows[i - 1][2])) > deg_to_rad(20.0):
				s["홱 돌기"] += 1
			if changed:
				if i - last_change < 7:
					s["동작 깜빡"] += 1
					var fk := "깜빡 %s %s → %s → %s" % [kind if kind == "주인공" else who.get_slice("#", 0), rows[last_change - 1][3], rows[i - 1][3], rows[i][3]]
					var fp: Array = out["pops"].get_or_add(fk, [0, 0.0])
					fp[0] += 1
				last_change = i
		out["who"][who] = rows.size()
	var cam_j := 0
	var cs: Array = []
	for i in range(2, _cam.size()):
		var a: Vector3 = (_cam[i - 1] - _cam[i - 2]) * 60.0
		var b: Vector3 = (_cam[i] - _cam[i - 1]) * 60.0
		cs.append(b.length())
		if a.distance_to(b) > 4.0 and b.length() < 100.0 and a.length() < 100.0:
			cam_j += 1
	sum["화면"] = {"칸": _cam.size(), "화면 덜컥": cam_j}
	out["sum"] = sum
	out["cam"] = cs
	var hero := []
	for r: Array in _tr["주인공"]["rows"]:
		hero.append([r[0], r[2], r[3], r[4].get("hand_r", Vector3.ZERO).x, r[4].get("hand_r", Vector3.ZERO).y, r[4].get("hand_r", Vector3.ZERO).z])
	out["hero"] = hero
	for k: String in sum:
		print(k, " ", sum[k])
	var ks: Array = out["pops"].keys()
	ks.sort_custom(func(a: String, b: String) -> bool: return out["pops"][a][0] > out["pops"][b][0])
	for k: String in ks.slice(0, 28):
		print("  %3d번 · 최대 %.0fcm · %s" % [out["pops"][k][0], out["pops"][k][1] * 100.0, k])
	var f := FileAccess.open(_arg("out", "/tmp/smooth.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
