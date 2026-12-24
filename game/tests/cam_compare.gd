extends SceneTree
## 카메라 거리 견주기(g1.3.362, 성훈 님 12-23 「화면 배율이 너무 확대되어 있다」): 같은 순간을 거리만 바꿔 여러 장 찍고, 주인공 키가 화면 높이의 몇 %인지와
## 화면에 보이는 땅(가운데에서 위·아래·옆 끝까지 m)을 적는다.
##   … -s res://tests/cam_compare.gd -- --out=/tmp/cam --at=camp|field|boss --dist=18,22.5,25,28 (또는 55@23,45@23 = 각도@거리)

var _main: Node


func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.substr(key.length() + 3)
	return def


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	WorldView.prewarm = false
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while _main.get("view") == null:
		await process_frame
	var view: WorldView = _main.get("view")
	view.graphics.level = int(_arg("level", "2"))
	while not bool(_main.get("playing")):
		await process_frame
	view.apply_graphics()
	var w: World = _main.get("world")
	var hud: Hud = _main.get("hud")
	var what := _arg("at", "field")
	w.auto_on = false
	if what == "boss":
		w.load_map(_arg("map", "dungeon_01_f2"))
		view.on_events(w.events.drain())
	elif what != "at" and w.map.id != "ash_01":   # 새 캐릭터는 서쪽 길에서 시작한다
		w.load_map("ash_01")
		view.on_events(w.events.drain())
	w.player.hp_max = 1e7
	w.player.hp = 1e7
	var foe: Enemy = null
	if what == "boss":
		for e: Enemy in w.enemies:
			if e.rank == "boss":
				foe = e
		w.player.place(w.nav.nearest_walkable(foe.pos + Vector2(-3.5, 3.0), 8.0))
	elif what == "at":   # 정한 자리(--map= --x= --y=), 가장 가까운 적을 본다
		w.load_map(_arg("map", "ash_10"))
		view.on_events(w.events.drain())
		w.player.place(w.nav.nearest_walkable(Vector2(float(_arg("x", str(w.map.spawn.x))), float(_arg("y", str(w.map.spawn.y)))), 8.0))   # 자리를 안 적으면 지도 시작 자리
	elif what == "field":   # 여섯 넘게 모인 가장 가까운 무리
		var best := INF
		for e: Enemy in w.enemies:
			var n := 0
			for o: Enemy in w.enemies:
				n += int(o.pos.distance_to(e.pos) < 7.0)
			if n >= 6 and e.pos.distance_to(w.map.spawn) < best:
				best = e.pos.distance_to(w.map.spawn)
				foe = e
		w.player.place(w.nav.nearest_walkable(foe.pos + Vector2(-5.0, 4.0), 8.0))
	else:
		w.player.place(w.map.spawn)
	var cmd := PlayerCmd.new()
	for i in int(float(_arg("wait", "2.5" if what != "camp" else "0.5")) / w.dt):
		if foe != null:
			cmd.cursor = foe.pos
		w.step(cmd)
		if i % 4 == 0:
			var evs := w.events.drain()
			view.on_events(evs)
			hud.on_events(evs)
	for i in 40:   # 들머리 가림막(지도 이름·어둠)이 걷힐 때까지
		await process_frame
	_main.set("paused", true)
	(hud.get("_about") as Control).visible = false
	(hud.get("_banner") as Control).visible = false
	var rig: CameraRig = _main.get("rig")
	var base := float(w.data.num("camera.distance"))
	for pd in _arg("dist", "18,23,26,30").split(","):   # "거리" 또는 "각도@거리"(각도 견주기)
		var d := pd.get_slice("@", 1) if pd.contains("@") else pd
		if pd.contains("@"):
			rig.set_pitch(float(pd.get_slice("@", 0)))
		rig.zoom = float(d) / base
		rig.set("_zoom_cur", rig.zoom)
		rig.set("_started", false)   # 뒤따름 없이 바로
		rig.follow(view.focus_point(), 5.0)
		for i in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s_%s_%s.jpg" % [_arg("out", "/tmp/cam"), _arg("name", what), pd.replace("@", "_")], 0.93)
		var size := root.get_visible_rect().size
		var foot := view.player_view.global_position
		var tall := rig.camera.unproject_position(foot).y - rig.camera.unproject_position(foot + Vector3(0, 1.85, 0)).y
		var reach := PackedFloat32Array()
		for p: Vector2 in [Vector2(size.x * 0.5, 0), Vector2(size.x * 0.5, size.y), Vector2(0, size.y * 0.5)]:
			var g: Variant = rig.screen_to_ground(p)
			reach.append((g as Vector3).distance_to(foot) if g != null else -1.0)
		print("CAM %s %s · 주인공 %.1f%% · 위 %.1f 아래 %.1f 옆 %.1f m · 그리기 %d 삼각형 %dK" % [what, pd, tall / size.y * 100.0, reach[0], reach[1], reach[2],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	quit()
