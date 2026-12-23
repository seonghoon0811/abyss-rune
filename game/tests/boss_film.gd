extends SceneTree
## 보스 싸움 한 판을 실제 보스 방에서 처음부터 끝까지 찍는다(g1.3.241): 규칙은 그대로 돌리고, 주인공은 각본대로 걷고 때린다.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 \
##     -s res://tests/boss_film.gd -- --map=dungeon_01_f2 --out=/tmp/gk --secs=90 [--from=0 --hp=0.02] [--only=gk_sweep,gk_chain]
##  hp = 1초에 깎는 보스 생명 비율(각본 싸움 길이를 줄인다). only = 그 기술만 차례로 걸어 봄. every = 몇 장면마다 한 장(1 = 모두).

var _a := {"map": "dungeon_01_f2", "out": "/tmp/boss", "secs": "60", "hp": "0.012", "only": "", "every": "1", "quiet": "1", "phase": "1", "stand": "0", "from": "1", "named": ""}
var _cmd := PlayerCmd.new()
var _n := 0
var _router: InputRouter
var w: World
var e: Enemy


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		_a[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(str(_a["out"]))
	_run.call_deferred()


func _run() -> void:
	var m := (load("res://src/app/main.tscn") as PackedScene).instantiate()
	m.set("auto_graphics", false)
	m.set("skip_warm", true)
	root.disable_3d = true
	root.add_child(m)
	while not bool(m.get("playing")):
		await process_frame
	print("시작 ", Time.get_ticks_msec())
	_router = m.get("router")
	_router.override_cmd = _cmd
	w = m.get("world")
	for lb: String in ["_fps", "_warn"]:   # 왼쪽 위 개발 글자
		((m.get("hud") as Hud).get(lb) as CanvasItem).modulate.a = 0.0
	w.auto_on = false
	w.player.set_level(8, 0.0)
	w.load_map(str(_a["map"]))
	if str(_a["map"]) == "monastery_01":   # 오르엔은 불씨를 얻은 뒤에야 뜰에 선다
		w.set_flag("abbey_ember")
	for x in w.enemies:
		if (x.named_id == str(_a["named"])) if str(_a["named"]) != "" else x.rank == "boss":   # --named=이름 있는 적의 id
			e = x
	if e == null:
		print("ERROR: 이 지도에 그 보스가 없다: ", _a["map"], " ", _a["named"])
		quit(1)
		return
	if _a.has("gfx"):
		(m.get("view") as WorldView).graphics.set_level(int(str(_a["gfx"])))
	w.player.iframe_t = 99999.0
	var out := (e.pos - e.manner.post).normalized() if e.manner != null and e.manner.post != Vector2.INF else Vector2.RIGHT
	w.player.place(e.pos + out * 9.5)
	w.player.face_to(e.pos)
	for i in 50:
		await process_frame
	while not bool(m.get("playing")):
		await process_frame
	root.disable_3d = false
	print("방에 섬 ", Time.get_ticks_msec())
	if _a.has("try"):   # --try=기술.json: 표에 넣기 전의 기술({id: 정의})을 이 적에게 쥐여 줘 본다(--only와 같이)
		var tries: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(str(_a["try"])))
		for id: String in tries:
			var d: Dictionary = tries[id]
			d["id"] = id
			e.moves.append(d)
	var only: PackedStringArray = str(_a["only"]).split(",", false)
	if not only.is_empty():
		e.wake()
		if e.manner != null:
			e.manner.rouse = 0.0
		e.phase = int(_a["phase"])
		for id in only:
			if not w.nav.walkable(e.pos + out * 9.0):   # 방 안쪽을 보게 돌린다(예전엔 바닥 밖 허공에 세웠다)
				out = (e.home - e.pos).normalized() if e.home.distance_to(e.pos) > 1.0 else -out
			w.player.place(w.nav.nearest_walkable(e.pos + out * 4.2, 6.0))
			e.facing = out.angle()
			e.state = Enemy.State.CHASE
			e._start_move(e._move_def(id), w)
			print("%s = %d장부터" % [id, _n])
			while e.state == Enemy.State.MOVE:
				await _frame()
			for i in 6:
				await _frame()
		quit()
		return
	var t := 0.0
	var side := 1.0
	var next_side := 3.0
	if float(_a["from"]) < 1.0:   # 뒤쪽 단계만 찍을 때: 그 단계 바로 앞의 생명에서 시작(예: --phase=2 --from=0.42)
		e.wake()
		e.phase = int(_a["phase"])
		e.hp = e.hp_max * float(_a["from"])
	while t < float(_a["secs"]):
		t += 1.0 / 30.0
		if e.state != Enemy.State.DEAD and e.state != Enemy.State.IDLE and (e.manner == null or e.manner.rouse <= 0.0):
			e.take_hit(minf(e.hp_max * float(_a["hp"]) / 30.0, maxf(e.hp - 1.0, 0.0) if t < float(_a["secs"]) - 6.0 else 1e9), Vector2.RIGHT, 0.0)
		_play(t, side)
		next_side -= 1.0 / 30.0
		if next_side <= 0.0:
			side = -side
			next_side = 4.5
		await _frame()
	quit()


## 주인공: 예고 안이면 가까운 바깥으로 걷고, 아니면 곁에서 때리거나 둘레를 돈다.
func _play(t: float, side: float) -> void:
	_cmd = PlayerCmd.new()
	_router.override_cmd = _cmd
	if t < 1.0 or bool(int(str(_a["stand"]))):
		return
	var p := w.player.pos
	var to := e.pos - p
	var away := Vector2.ZERO
	for pd: Dictionary in w._enemy_pending:
		if World.order_hits(pd["o"], p, w.player.radius + 0.2):
			var best := INF
			for r: float in [1.0, 2.0, 3.0, 4.0, 5.0]:
				for k in 16:
					var q := p + Vector2.from_angle(TAU * k / 16.0) * r
					if not w.nav.walkable(q) or not w.nav.line_clear(p, q):
						continue
					var bad := false
					for o2: Dictionary in w._enemy_pending:
						bad = bad or World.order_hits(o2["o"], q, w.player.radius + 0.2)
					if not bad and r + q.distance_to(e.pos) * 0.05 < best:
						best = r + q.distance_to(e.pos) * 0.05
						away = q
			break
	if away != Vector2.ZERO:
		_go(away)
	elif fmod(t, 6.5) > 4.2:   # 몇 번 때리고는 곁을 벗어나 둘레를 돈다(사람처럼)
		_go(p + to.normalized().rotated(side * PI * 0.5 + (0.45 if to.length() > 4.6 else -0.45) * side) * 1.6)
	elif to.length() > e.radius + 1.7:
		_go(e.pos - to.normalized().rotated(0.5 * side) * (e.radius + 1.2))
	else:
		_cmd.cursor = e.pos
		_cmd.attack_held = true
		_cmd.target_id = e.id


func _go(q: Vector2) -> void:
	_cmd.cursor = q
	_cmd.move_held = true


func _frame() -> void:
	var take := _n % int(str(_a["every"])) == 0
	root.disable_3d = not take   # 찍지 않는 장면은 3D를 그리지 않는다(소프트웨어 그리기)
	await process_frame
	if take:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(str(_a["out"]).path_join("%05d.jpg" % _n), 0.88)
	_n += 1
	if _n % 30 == 1:
		print("장 ", _n, " ", Time.get_ticks_msec())
