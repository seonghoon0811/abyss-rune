extends SceneTree
## 몰려온 적 재기(g1.3.196): 적 N마리를 주인공 둘레에 모아 싸우며 한 프레임에 드는 CPU 시간(규칙·스크립트·동작·뼈)과 그리기 양을 잰다.
##   XDG_DATA_HOME=/tmp/c xvfb-run -a -s "-screen 0 640x360x24" godot --path game --rendering-driver opengl3 --resolution 320x180 \
##     --fixed-fps 60 -s res://tests/crowd.gd -- --n=0,20,40,80 --frames=200 --level=0
##   CPU 시간은 그리기를 끄고(render_loop_enabled) 재고, 그리기 호출·삼각형은 그 뒤 몇 프레임만 켜서 센다.
## 시간은 이 기계 값이라 PC와 다르다 → 전후 비교와 마리당 비용만 본다.

var _main: Node
var _cmd := PlayerCmd.new()


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


## --sim=1: 화면 없이 규칙만(--headless로 돌림). 세 구역으로 나눠 최소값도 본다(다른 일과 겹쳐 느려진 몫 거르기).
func _sim() -> void:
	for ns: String in _arg("n", "20,40,80").split(","):
		var w := World.new(GameData.load_default(), 1001)
		w.auto_on = false
		var at := _open(w)
		w.player.place(at)
		_gather(w, w.enemies.duplicate(), at, int(ns))
		w.set("_active_t", 0.0)
		var ticks := int(_arg("frames", "300"))
		var times: Array[float] = []
		for i in ticks + 30:
			w.player.hp = w.player.hp_max
			_cmd.attack_held = i % 240 > 120
			_cmd.move_held = i % 240 <= 120   # 뛰어다니며(쫓아오게) · 서서 베며
			_cmd.cursor = at + Vector2.from_angle(i * 0.03) * 5.0
			var t0 := Time.get_ticks_usec()
			w.step(_cmd)
			if i >= 30:
				times.append(float(Time.get_ticks_usec() - t0) / 1000.0)
			w.events.drain()
		var sig := 0
		for e: Enemy in w.enemies:
			sig = hash([sig, e.id, e.pos, e.hp, int(e.state)])
		var sum := 0.0
		for t in times:
			sum += t
		times.sort()
		print("규칙만 · 적 %s · 한 칸 평균 %.2f · 가운데 %.2f · 99%% %.2f ms · 지문 %x" % [ns, sum / ticks, times[ticks / 2], times[int(ticks * 0.99)], sig])


func _run() -> void:
	if _arg("sim", "") != "":
		_sim()
		quit(0)
		return
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while _main.get("view") == null:
		await process_frame
	var view: WorldView = _main.get("view")
	view.graphics.level = int(_arg("level", "1"))
	view.apply_graphics()
	var rd: Variant = view.get("_rehearsed")
	if rd is Dictionary:
		rd[view._rehearsal_key()] = true
		for m: String in ["field_01", _arg("map", "field_01")]:
			rd["지도|%d|%s" % [view.graphics.level, m]] = true
	while not bool(_main.get("playing")):
		await process_frame
	(_main.get("router") as InputRouter).override_cmd = _cmd
	var w: World = _main.get("world")
	w.auto_on = false
	var at := _open(w)
	w.player.place(at)
	var all := w.enemies.duplicate()
	for ns: String in _arg("n", "0,20,40,80").split(","):
		await _measure(w, view, all, at, int(ns))
	quit(0)


func _gather(w: World, all: Array, at: Vector2, n: int) -> void:
	var used: Array[Enemy] = []
	for e: Enemy in all:
		if e.rank != "normal":
			continue
		if used.size() < n:
			var a := used.size() * 2.4
			var p := w.nav.nearest_walkable(at + Vector2.from_angle(a) * (3.0 + sqrt(float(used.size())) * 0.9), 6.0)
			_put(e, p if p != Vector2.INF else at)
			e.home = at
			e.hp_max = 1.0e7
			e.hp = e.hp_max
			e.state = Enemy.State.CHASE
			used.append(e)
		else:
			_put(e, at + Vector2(300, 0))
			e.home = e.pos
			e.state = Enemy.State.IDLE
	for e: Enemy in all:
		if e.rank != "normal":
			_put(e, at + Vector2(300, 0))
			e.home = e.pos


func _put(e: Enemy, p: Vector2) -> void:
	e.pos = p
	e.save_prev()


## 둘레 9m가 트인 자리.
func _open(w: World) -> Vector2:
	var best := w.player.pos
	var bk := -1
	for e: Enemy in w.enemies:
		if w.in_safe(e.pos):
			continue
		var k := 0
		for i in 48:
			if w.nav.walkable(e.pos + Vector2.from_angle(i * 0.7) * (1.0 + i * 0.19)):
				k += 1
		if k > bk:
			bk = k
			best = e.pos
	return best


func _measure(w: World, view: WorldView, all: Array, at: Vector2, n: int) -> void:
	_gather(w, all, at, n)
	w.set("_active_t", 0.0)   # 옮긴 적을 바로 깨워 둘 목록에
	for i in 40:
		await process_frame
	var times: Array[float] = []
	var parts := {}
	var draws := 0
	var tris := 0
	var frames := int(_arg("frames", "200"))
	RenderingServer.render_loop_enabled = false
	for i in frames:
		var pl := w.player
		pl.hp = pl.hp_max
		_cmd.attack_held = true
		_cmd.cursor = pl.pos + Vector2.from_angle(i * 0.05) * 3.0
		if i % 60 == 20:
			_cmd.presses[&"skill_q"] = true
			pl.rune = pl.rune_max
			for c: StringName in pl.skill_cd:
				pl.skill_cd[c] = 0.0
		var t0 := Time.get_ticks_usec()
		await process_frame
		times.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		for k: StringName in HitchLog.parts:
			parts[k] = float(parts.get(k, 0.0)) + float(HitchLog.parts[k]) / 1000.0 / frames
	RenderingServer.render_loop_enabled = true
	for i in 8:
		await process_frame
	draws = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	tris = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var sum := 0.0
	for t in times:
		sum += t
	times.sort()
	var seen := 0
	for id: int in view._enemy_views:
		if (view._enemy_views[id] as EnemyView).visible:
			seen += 1
	print("적 %d(보임 %d) · 프레임 평균 %.2f · 가운데 %.2f · 99%% %.2f ms · 그리기 %d · 삼각형 %dK" % [n, seen, sum / frames, times[frames / 2],
		times[int(frames * 0.99)], draws, tris / 1000])
	var ks := parts.keys()
	ks.sort_custom(func(a: StringName, b: StringName) -> bool: return parts[a] > parts[b])
	for k: StringName in ks.slice(0, 7):
		print("    %-12s %.2f ms" % [k, parts[k]])
