extends SceneTree
## 진짜 그래픽카드가 있는 PC에서 fps·끊김 재기와 영상 찍기(성훈 님 12-23 「테스트는 내 집컴퓨터 사양으로 해도돼 영상 촬영도 그렇고」).
## 불러오기는 사람이 켤 때와 같이 다 한다(미리 그리기 포함). 사람 손(human_hand)이 만든 명령을 게임에 바로 넣어, 그 PC의 진짜 마우스는 건드리지 않는다.
##   재기:  godot --path game --resolution 1920x1080 -s res://tests/pc_perf.gd -- --out=폴더 [--scenes=camp,field,boss,travel] [--gfx=2] [--secs=30] [--class=berserker] [--vsync=0]
##   찍기:  godot --path game --resolution 1920x1080 --fixed-fps 60 --write-movie 폴더/boss.ogv -s res://tests/pc_perf.gd -- --scenes=boss --film=1 --secs=40
##   찍은 영상은 한 장씩 다 그려 붙이므로 언제나 매끄럽다 → 렉은 영상이 아니라 재기의 숫자로 볼 것.
## 저장·설정이 섞이지 않게 APPDATA(윈도우)·XDG_DATA_HOME(리눅스)을 따로 둔 폴더로 바꿔서 부를 것.

const Hand := preload("res://tests/human_hand.gd")
const Habit := preload("res://tests/human_habit.gd")
const LV := {"camp": 1, "field": 6, "boss": 17, "travel": 6, "under": 10, "troop": 17}

var _a := {"out": "user://perf", "scenes": "camp,field,boss,travel", "gfx": "", "secs": "30", "class": "berserker", "vsync": "0", "film": "0", "seed": "3"}
var _main: Node
var _w: World
var _hand: Hand
var _habit: Habit
var _film := false
var _lines: PackedStringArray = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		_a[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	_film = str(_a["film"]) == "1"
	root.unfocusable = true   # 다른 일을 하는 사람의 창을 빼앗지 않게
	_run.call_deferred()


func _say(s: String) -> void:
	print(s)
	_lines.append(s)


func _run() -> void:
	var out := str(_a["out"])
	DirAccess.make_dir_recursive_absolute(out)
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)   # 슬롯 화면 없이 바로, 재는 동안 단계가 바뀌지 않게
	_main.set("skip_warm", OS.has_environment("ABYSS_SKIP_WARM"))   # 클라우드에서 글자만 맞는지 볼 때
	var t0 := Time.get_ticks_msec()
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	var g: Graphics = (_main.get("view") as WorldView).graphics
	if str(_a["gfx"]) != "" and int(str(_a["gfx"])) != g.level:
		await _main.call("_change_graphics", false, "", int(str(_a["gfx"])))
	_say("판 %s · %s · %s · 창 %s · 그래픽 %s · 불러오기 %.1f초" % [str((_main.get("data") as GameData).balance["version"]), RenderingServer.get_video_adapter_name(),
		RenderingServer.get_video_adapter_api_version(), str(root.size), Graphics.LEVELS[g.level], (Time.get_ticks_msec() - t0) / 1000.0])
	_w = _main.get("world")
	_w.set_class(str(_a["class"]))
	(_main.get("view") as WorldView).rebuild_player()
	_hand = Hand.new(int(str(_a["seed"])))
	_habit = Habit.new(int(str(_a["seed"])), 1.7 if str(_a["class"]) == "berserker" else 7.0)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for s in str(_a["scenes"]).split(",", false):
		await _scene(s)
	if not _film:
		var f := FileAccess.open(out.path_join("fps.txt"), FileAccess.WRITE)
		f.store_string("\n".join(_lines) + "\n")
		f.close()
	quit()


func _go(map: String, at := Vector2.INF) -> float:
	var t := Time.get_ticks_usec()
	if _w.map.id != map:
		_w.load_map(map, at)
	elif at != Vector2.INF:
		_w.player.place(at)
	for i in 5:
		await process_frame
	while not bool(_main.get("playing")):
		await process_frame
	return (Time.get_ticks_usec() - t) / 1e6


func _scene(s: String) -> void:
	_w.player.set_level(int(LV.get(s, 6)), 0.0)
	match s:
		"camp":
			await _go("ash_01")
			await _measure("야영지", func() -> void: _want_walk())
		"field":
			await _go("ash_01")
			_w.player.place(_crowd())
			await _measure("들판 무리", func() -> void: _want_fight(null))
		"under":   # 넓어진 지하 들판: 화로가 많은 곳을 걷고, 무리와 싸운다
			var ut := await _go("under_01")
			await _measure("지하 걷기", func() -> void: _want_walk(), 0.0, " · 넘어가기 %.1f초" % ut)
			await _go("under_01")   # 걷다가 드나드는 굴을 밟아 위로 나갔으면 다시
			_w.player.place(_crowd())
			await _measure("지하 무리", func() -> void: _want_fight(null))
		"troop":   # 외성 보루의 징발군 조
			var bt := await _go("bulwark_01")
			_w.player.place(_crowd())
			await _measure("징발군", func() -> void: _want_fight(null), 0.0, " · 넘어가기 %.1f초" % bt)
		"boss":
			await _go("dungeon_01_f2")
			var e: Enemy = null
			for x in _w.enemies:
				if x.rank == "boss":
					e = x
			var dir := (e.pos - e.manner.post).normalized() if e.manner != null and e.manner.post != Vector2.INF else Vector2.RIGHT
			_w.player.place(e.pos + dir * 9.5)
			_w.player.face_to(e.pos)
			await _measure("문지기", func() -> void: _want_fight(e))
		"travel":
			for m: String in ["ash_01", "dungeon_01", "ash_02", "monastery_01", "ash_01"]:
				var sec := await _go(m)
				await _measure("넘어간 뒤 " + m, func() -> void: _want_walk(), 5.0, " · 넘어가기 %.1f초" % sec)


## 적이 가장 많이 모인 자리(18m 안)
func _crowd() -> Vector2:
	var best := _w.player.pos
	var most := -1
	var outs := _w.map.markers_of("exit")
	for e in _w.enemies:
		if outs.any(func(m: Dictionary) -> bool: return MapDef.marker_pos(m).distance_to(e.pos) < 25.0):
			continue   # 싸우다 나가는 길을 밟아 다른 지도에서 재지 않게
		var n := 0
		for o in _w.enemies:
			if o.pos.distance_to(e.pos) < 18.0:
				n += 1
		if n > most:
			most = n
			best = e.pos
	var at := _w.nav.nearest_walkable(best + Vector2(12, 0), 10.0)
	return at if at != Vector2.INF else best


var _cmd := PlayerCmd.new()
var _t := 0.0


func _want_walk() -> void:   # 3초마다 다른 쪽으로 걷는다
	var a := floorf(_t / 3.0) * 2.4
	_cmd.cursor = _w.player.pos + Vector2.from_angle(a) * 7.0
	_cmd.move_held = true


func _want_fight(boss: Enemy) -> void:
	var p := _w.player
	p.hp = maxf(p.hp, p.hp_max * 0.5)   # 재는 동안 쓰러져 장면이 끊기지 않게
	for pd: Dictionary in _w._enemy_pending:
		if World.order_hits(pd["o"], p.pos, p.radius + 0.2):
			for r: float in [2.0, 3.0, 4.0, 5.0]:
				for k in 12:
					var q := p.pos + Vector2.from_angle(TAU * k / 12.0) * r
					if _w.nav.walkable(q) and not World.order_hits(pd["o"], q, p.radius + 0.2):
						_cmd.cursor = q
						_cmd.move_held = true
						return
	var foe := boss
	if foe == null or not foe.targetable():
		var near := INF
		for e in _w.enemies:
			var d := e.pos.distance_to(p.pos)
			if e.targetable() and d < near:
				near = d
				foe = e
	if foe == null:
		return _want_walk()
	_cmd.cursor = foe.pos
	_cmd.target_id = foe.id
	_cmd.attack_held = true
	for k: StringName in Player.SKILL_KEYS:
		if p._skill_ready(k):
			_cmd.presses[k] = true
			break


func _measure(label: String, want: Callable, secs := 0.0, tail := "") -> void:
	var router: InputRouter = _main.get("router")
	if not _film and str(_a["vsync"]) == "0":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var total := secs if secs > 0.0 else float(str(_a["secs"]))
	var times: Array[float] = []
	var gpu: Array[float] = []
	var cpu: Array[float] = []
	var foes := 0
	var parts := {}
	var log: HitchLog = _main.get("hitch")
	log.hitches.clear()
	_t = 0.0
	var last := Time.get_ticks_usec()
	while _t < total:
		var now := Time.get_ticks_usec()
		var dt := (now - last) / 1e6
		last = now
		if _film:
			dt = 1.0 / 60.0
		for k: StringName in HitchLog.parts:
			parts[k] = int(parts.get(k, 0)) + int(HitchLog.parts[k])
		if _t > 0.0:
			times.append(dt * 1000.0)
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu())
		_t += maxf(dt, 0.0001)
		_w = _main.get("world")
		_cmd = PlayerCmd.new()
		want.call()
		router.override_cmd = _hand.act(_w, _habit.want(_w, _cmd, minf(dt, 0.1)), minf(dt, 0.1))
		if times.size() % 30 == 0:
			foes = maxi(foes, _w.enemies.filter(func(e: Enemy) -> bool: return e.pos.distance_to(_w.player.pos) < 22.0 and e.state != Enemy.State.DEAD).size())
		await process_frame
	router.override_cmd = PlayerCmd.new()
	if _film:
		return
	var sorted := times.duplicate()
	sorted.sort()
	gpu.sort()
	cpu.sort()
	var n := sorted.size()
	var slow := sorted.slice(n - maxi(n / 100, 1))
	var sum := 0.0
	for v: float in times:
		sum += v
	var low := 0.0
	for v: float in slow:
		low += v
	_say("%s: 평균 %.0f fps · 느린 1%% %.0f fps · 가장 긴 장 %.0f ms · 25ms 넘음 %d · 50ms 넘음 %d (장 %d) · 그리기 GPU 가운데 %.1f·99%% %.1f ms · CPU %.1f ms · 둘레 적 %d · 그리기 호출 %d · 삼각형 %d만%s" % [
		label, n * 1000.0 / sum, slow.size() * 1000.0 / low, sorted[-1], sorted.filter(func(v: float) -> bool: return v > 25.0).size(),
		sorted.filter(func(v: float) -> bool: return v > 50.0).size(), n, gpu[n / 2], gpu[int(n * 0.99)], cpu[n / 2], foes,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 10000, tail])
	var names := parts.keys()
	names.sort_custom(func(a: StringName, b: StringName) -> bool: return int(parts[a]) > int(parts[b]))
	_say("    한 장 평균(ms): " + " · ".join(names.slice(0, 32).map(func(k: StringName) -> String: return "%s %.2f" % [k, int(parts[k]) / 1000.0 / n])))
	var worst := log.hitches.duplicate()
	worst.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["ms"]) > float(b["ms"]))
	for h: Dictionary in worst.slice(0, 5):
		_say("    끊김 " + HitchLog.describe(h, log.median))
	var f := FileAccess.open(str(_a["out"]).path_join("frames_%s.csv" % label.replace(" ", "_")), FileAccess.WRITE)
	f.store_string("\n".join(times.map(func(v: float) -> String: return "%.2f" % v)))
	f.close()
