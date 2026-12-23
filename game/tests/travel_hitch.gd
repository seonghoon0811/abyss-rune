extends SceneTree
## 맵을 넘어갈 때와 넘어간 직후의 끊김(g1.3.399, 성훈 님 12-23 「다른 맵으로 넘어갈때 로딩을 살짝 넣어서 부드럽게」).
## 지도를 차례로 넘어가며 장마다 걸린 시간을 잰다: 가림 없이 멈춘 시간 · 불러오는 화면이 떠 있던 시간 · 들어간 뒤 세 초의 가장 긴 장.
## 소프트웨어 그리기라 절댓값은 PC와 다르다 → 전후만 견준다.
##   xvfb-run … godot --rendering-driver vulkan --resolution 320x180 -s res://tests/travel_hitch.gd -- [--maps=ash_01,dungeon_01,ash_01,dungeon_01] [--level=0]

const AFTER := 90   ## 들어간 뒤 재는 장 수


func _initialize() -> void:
	_run.call_deferred()


func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.substr(key.length() + 3)
	return def


func _run() -> void:
	var m := (load("res://src/app/main.tscn") as PackedScene).instantiate()
	m.set("auto_graphics", false)
	root.add_child(m)
	while m.get("view") == null:
		await process_frame
	var view: WorldView = m.get("view")
	view.graphics.level = int(_arg("level", "0"))
	view.apply_graphics()
	while not bool(m.get("playing")):
		await process_frame
	(m.get("router") as InputRouter).override_cmd = PlayerCmd.new()
	var w: World = m.get("world")
	w.player.iframe_t = 1e9
	var bg: CanvasItem = (m.get("loading") as LoadingScreen).get("_bg")
	for i in 30:
		await process_frame
	for id in _arg("maps", "ash_01,dungeon_01,ash_01,dungeon_01,monastery_01,ash_01").split(","):
		(m.get("hitch") as HitchLog).hitches.clear()
		var t0 := Time.get_ticks_usec()
		w._pending_map = id   # 문을 연 것과 같다
		var bare := 0.0         # 불러오는 화면 없이 멈춘 가장 긴 장
		var shown := 0.0        # 불러오는 화면이 떠 있던 시간
		var rows: Array[float] = []
		var last := t0
		var n := 0
		while n < AFTER:
			await process_frame
			var now := Time.get_ticks_usec()
			var ms := float(now - last) / 1000.0
			last = now
			var covered := (m.get("loading") as LoadingScreen).visible and bg.modulate.a > 0.95
			if covered:
				shown += ms
			elif w.map.id == id and bool(m.get("playing")):
				rows.append(ms)
				n += 1
			else:
				bare = maxf(bare, ms)
		var hl: HitchLog = m.get("hitch")
		for h: Dictionary in hl.hitches:
			print("   튐 ", HitchLog.describe(h, hl.median))
		hl.hitches.clear()
		var first := rows[0]
		var rest := rows.slice(1)
		rest.sort()
		var slow := rest.filter(func(v: float) -> bool: return v > rest[rest.size() / 2] * 2.0).size()
		print("TRAVEL %-14s 가림 없이 멈춤 %6.0f ms · 불러오는 화면 %6.0f ms · 들어간 첫 장 %5.0f · 뒤 가장 긴 장 %5.0f · 보통 %4.0f · 두 배 넘은 장 %d" % [id, maxf(bare, first), shown, first, rest[-1], rest[rest.size() / 2], slow])
	quit()
