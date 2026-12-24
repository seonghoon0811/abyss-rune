extends SceneTree
## 들판 한 장으로 넘어갈 때 걸리는 시간: 규칙(World) · 화면 짓기(MapView, 앞에서/뒤에서). 클라우드 값은 앞뒤 비교로만 쓴다.
##   godot --headless --path game -s res://tests/sheet_load.gd -- --map=ash_01


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var id := "ash_01"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			id = a.substr(6)
	var data := GameData.load_default()
	var t := Time.get_ticks_msec()
	data.map(id)
	print("지도 읽기 ", Time.get_ticks_msec() - t)
	t = Time.get_ticks_msec()
	var w := World.new(data, 1, id)
	print("규칙 짓기 ", Time.get_ticks_msec() - t, " · 길 격자 ", w.nav.build_ms, " · 적 ", w.enemies.size())
	for back: bool in [false, true]:
		var mv := MapView.new()
		mv.cam_dir = Vector2(0.7, 0.7)
		var worst := 0
		t = Time.get_ticks_msec()
		if back:
			var th := Thread.new()
			th.start(func() -> void: mv.build(w.map, w.nav))
			while th.is_alive():
				var a := Time.get_ticks_msec()
				await process_frame
				worst = maxi(worst, Time.get_ticks_msec() - a)
			th.wait_to_finish()
		else:
			mv.build(w.map, w.nav)
		var t2 := Time.get_ticks_msec()
		root.add_child(mv)
		print("화면 짓기 뒤에서=", back, " ", t2 - t, " · 붙이기 ", Time.get_ticks_msec() - t2, " · 가장 긴 멈춤 ", worst)
		mv.free()
	quit()
