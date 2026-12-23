extends SceneTree
## 적 무리 하나와 싸우는 장면 찍기·렉 재기(g1.3.398). 무리 키우기를 켠 판과 끈 판을 같은 자리에서 견준다.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 \
##     -s res://tests/pack_film.gd -- --map=rift_01 --lv=52 --secs=9 --out=/tmp/f [--grow=0] [--tree=str=40:aaaaa] [--gfx=0] [--skip=skill_q(안 쓸 칸)]
##   --cost=1(--seed=1로 같은 배치): 그림 대신 잰다 — 홀수 장은 그리지 않고 한 장의 CPU 시간을, 짝수 장은 그리기 호출·삼각형을 센다(작은 해상도로 돌릴 것).
## 주인공은 그 레벨의 장비를 입고(balance_arena와 같게) 쓰러지지 않는다. 적의 생명·공격은 게임 그대로.

const Arena := preload("res://tests/balance_arena.gd")

var _rng := Rng.new(7)
var _next := ""          ## 다음에 누를 것(hit·move·기술 칸), 커서가 닿으면 누른다
var _aim := Vector2.ZERO
var _foe := -1
var _wait := 0.0
var _beat := 0
var _a := {"map": "rift_01", "lv": "52", "secs": "9", "out": "/tmp/pack_film", "grow": "1", "tree": "", "cost": "0", "gfx": "-1", "skip": ""}


func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		var i := s.find("=")
		if s.begins_with("--") and i > 0:
			_a[s.substr(2, i - 2)] = s.substr(i + 1)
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
	var cmd := PlayerCmd.new()
	var router: InputRouter = m.get("router")
	router.override_cmd = cmd
	var w: World = m.get("world")
	for lb: String in ["_fps", "_warn"]:   # 왼쪽 위 개발 글자
		((m.get("hud") as Hud).get(lb) as CanvasItem).modulate.a = 0.0
	Arena.tree_text = str(_a["tree"])
	Arena.dress(w, int(str(_a["lv"])))
	w.load_map(str(_a["map"]))
	var at := _biggest(w)   # 키운 판에서 고른 자리를 끈 판에서도 쓴다
	if str(_a["grow"]) == "0":
		(w.data.section("spawn")["pack_grow"] as Dictionary)["from_lv"] = 999
		w.load_map(str(_a["map"]))
	if int(str(_a["gfx"])) >= 0:
		(m.get("view") as WorldView).graphics.set_level(int(str(_a["gfx"])))
	var pl := w.player
	pl.iframe_t = 99999.0
	pl.place(_stand(w, at))
	pl.face_to(at)
	for i in 40:
		await process_frame
	while not bool(m.get("playing")):
		await process_frame
	root.disable_3d = false
	print("시작 적 ", w.enemies.size(), " 자리 ", at, " 둘레 14m ", _around(w, at))
	var cpu: Array[float] = []
	var draws := 0
	var tris := 0
	var most := 0
	var kills0 := w.kills
	var frames := roundi(float(str(_a["secs"])) * 30.0)
	for n in frames:
		_play(w, cmd, at)
		if str(_a["cost"]) == "0":
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(str(_a["out"]).path_join("%05d.jpg" % n), 0.9)
			continue
		RenderingServer.render_loop_enabled = n % 2 == 0
		await process_frame
		if n % 2 == 1:
			var t0 := Time.get_ticks_usec()   # 신호에서 다음 신호까지 = 한 장(규칙·스크립트·동작·뼈, 그리기 빼고)
			await process_frame
			cpu.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		else:
			await RenderingServer.frame_post_draw
			draws = maxi(draws, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			tris = maxi(tris, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		most = maxi(most, _around(w, pl.pos))
	RenderingServer.render_loop_enabled = true
	cpu.sort()
	if not cpu.is_empty():
		print("잼 %s 키움 %s · 곁의 적 최대 %d · 잡음 %d · CPU 가운데 %.1f · 95%% %.1f ms · 그리기 최대 %d · 삼각형 최대 %dk" % [_a["map"], _a["grow"],
			most, w.kills - kills0, cpu[cpu.size() / 2], cpu[int(cpu.size() * 0.95)], draws, tris / 1000])
	print("끝 잡음 ", w.kills - kills0)
	quit()


func _around(w: World, p: Vector2) -> int:
	return w.enemies.filter(func(e: Enemy) -> bool: return e.alive and e.pos.distance_to(p) < 14.0).size()


func _biggest(w: World) -> Vector2:
	var best := Vector2.ZERO
	var n := -1
	for pi: int in w._pack_specs:
		var p: Array = w._packs[pi]
		if p.size() > n and not p.any(func(e: Enemy) -> bool: return e.rank == "boss" or e.rank == "named"):
			n = p.size()
			best = w._pack_specs[pi]["at"]
	return best


## 무리에서 9~11m 떨어진, 곧장 보이는 자리.
func _stand(w: World, at: Vector2) -> Vector2:
	for r: float in [11.0, 9.0, 7.0]:
		for k in 24:
			var q := at + Vector2.from_angle(TAU * k / 24.0 + 0.8) * r
			if w.nav.walkable(q) and w.nav.line_clear(q, at):
				return q
	return at


## 사람 손 하나처럼: 커서가 미끄러져 가서(1초 22m) 닿으면 하나만 누르고, 다음 누름까지 0.18~0.42초 쉰다.
## 차례는 적 클릭 두세 번(누른 채) → 기술 하나 → 때때로 옆으로 물러서는 이동 클릭.
func _play(w: World, cmd: PlayerCmd, at: Vector2) -> void:
	cmd.clear_presses()
	var dt := 1.0 / 30.0
	var pl := w.player
	if _next == "":
		var e: Enemy = null
		for x in w.enemies:
			if x.targetable() and x.pos.distance_to(at) < 40.0 and (e == null or x.pos.distance_squared_to(pl.pos) < e.pos.distance_squared_to(pl.pos)):
				e = x
		cmd.target_id = -1
		if e == null:
			cmd.attack_held = false
			return
		_beat += 1
		_aim = e.pos
		_foe = e.id
		_next = "hit"
		if e.pos.distance_to(pl.pos) < 5.5 and _beat % 3 == 0:
			for k: StringName in Player.SKILL_KEYS:
				if pl._skill_ready(k) and not str(k) in str(_a["skip"]).split(","):
					_next = str(k)
					break
		elif _beat % 7 == 5:   # 무리 옆으로 자리를 옮긴다
			var side := (pl.pos - e.pos).normalized().rotated(1.1 if _beat % 2 == 0 else -1.1) * 3.4
			var q := w.nav.nearest_walkable(pl.pos + side, 3.0)
			if q != Vector2.INF:
				_aim = q
				_next = "move"
	cmd.cursor = cmd.cursor.move_toward(_aim, 22.0 * dt)
	_wait -= dt
	if _wait > 0.0 or cmd.cursor.distance_to(_aim) > 0.3:
		return
	cmd.attack_held = _next == "hit"
	cmd.move_held = false
	if _next == "hit":
		cmd.attack_pressed = true
		cmd.target_id = _foe
	elif _next == "move":
		cmd.move_pressed = true
	else:
		cmd.presses[StringName(_next)] = true
	_wait = _rng.range_f(0.18, 0.42) + (0.35 if _next == "move" else 0.0)
	_next = ""
