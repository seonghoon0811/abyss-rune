extends SceneTree
## 사람들 움직임 세기(그리지 않음): 지도마다 사람 둘레에 서서 40초 돌리고, 쓴 동작 가짓수·걷는 사람·미끄러짐·순간이동을 센다.
##   xvfb-run -a -s "-screen 0 160x120x24" godot --path game --rendering-driver opengl3 --resolution 160x90 --fixed-fps 30 -s res://tests/life_audit.gd -- --maps=field_01:143,-8;ash_01:-12,-10
## (--headless는 지도를 못 바꾼다) 미끄러짐 = 걸음 동작이 아닌데 움직임, 또는 걸음 동작 빠르기와 실제 빠르기가 15% 넘게 다름.

var _why := false   ## --why: 사람마다 한 줄


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var spots := "field_01:143,-8;ash_01:-12,-10"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--maps="):
			spots = a.substr(7)
		elif a == "--why":
			_why = true
	var main := (load("res://src/app/main.tscn") as PackedScene).instantiate()
	main.set("auto_graphics", false)
	main.set("skip_warm", true)
	root.add_child(main)
	while not bool(main.get("playing")):
		await process_frame
	var world: World = main.get("world")
	var view: WorldView = main.get("view")
	world.spawn_enabled = false
	(main.get("router") as InputRouter).override_cmd = PlayerCmd.new()
	for s in spots.split(";"):
		world.load_map(s.get_slice(":", 0))
		var at := s.get_slice(":", 1)
		world.player.place(Vector2(float(at.get_slice(",", 0)), float(at.get_slice(",", 1))))
		for i in 200:   # 새 지도는 불러오는 화면 뒤에 바뀐다
			world.enemies.clear()
			await process_frame
		print(world.map.id, " 주인공 ", world.player.pos)
		while (view.get("map_view") as MapView).map.id != world.map.id:
			await process_frame
		world.enemies.clear()
		for i in 60:
			await process_frame
		await _count(view.get("map_view") as MapView, s)
	quit()


func _count(mv: MapView, tag: String) -> void:
	RenderingServer.render_loop_enabled = false
	var clips := {}
	var walked := {}
	var slid := {}
	var jumps := 0
	var seen := {}
	var last := PackedVector3Array()
	for cm in mv.npcs:
		last.append(cm.global_position)
	for f in 1200:
		await process_frame
		for i in mv.npcs.size():
			var cm: CharacterModel = mv.npcs[i]
			var d := cm.global_position - last[i]
			d.y = 0.0
			last[i] = cm.global_position
			if not cm.visible or not cm.is_visible_in_tree() or cm.anim == null or not cm.anim.is_playing():
				continue
			seen[i] = true
			var clip := str(cm.anim.current_animation)
			clips[clip] = int(clips.get(clip, 0)) + 1
			var v := d.length() * 30.0
			if v > 9.0:
				jumps += 1
				continue
			if v < 0.05:
				continue
			walked[i] = true
			var st := CharacterModel.stride(clip)
			var want := st * cm.anim.get_playing_speed() * cm.scale.x
			if st <= 0.0 or absf(want - v) > maxf(0.15 * v, 0.2):
				var key := "%d %s" % [i, clip]
				if not slid.has(key):
					slid[key] = [0, 0.0, v, want]
				slid[key][0] += 1
	RenderingServer.render_loop_enabled = true
	print("\n== %s 보인 사람 %d · 걸은 사람 %d · 동작 %d가지 · 순간이동 %d" % [tag, seen.size(), walked.size(), clips.size(), jumps])
	print("   ", clips.keys())
	if _why:
		for i in mv.npcs.size():
			if seen.has(i):
				print("     %d %s %s %s 걸음 계획 %s" % [i, mv._npc_src[i]["body"], mv._npc_src[i].get("anim", ""), mv._npc_src[i]["at"], not (mv._strolls.get(i, {}) as Dictionary).is_empty()])
		print("     둘레 ", mv.map.id, " 사람 ", mv.npcs.size())
	for k: String in slid:
		print("   미끄러짐 ", k, " 장면 ", slid[k][0], " 실제 %.2f 동작 %.2f" % [slid[k][2], slid[k][3]])
