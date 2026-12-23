extends "res://tests/pack_film.gd"
## 징발군 한 조를 찍는다(g1.3.434): 앞 watch초는 순찰하는 조를 게임 카메라 각도에서 따라가고, 그다음은 게임 화면 그대로 사람 손으로 싸운다.
##   … -s res://tests/troop_film.gd -- --map=bulwark_01 --lv=17 --watch=6 --secs=20 --out=/tmp/t [--pick=몇 번째 조] [--start=10(조에서 떨어진 거리)] [--calm=8(이 동안은 안 치고 앞에서 옆으로 걷기만)]


func _run() -> void:
	var m := (load("res://src/app/main.tscn") as PackedScene).instantiate()
	m.set("auto_graphics", false)
	m.set("skip_warm", true)
	root.disable_3d = true
	root.add_child(m)
	while not bool(m.get("playing")):
		await process_frame
	var cmd := PlayerCmd.new()
	var w: World = m.get("world")
	for lb: String in ["_fps", "_warn"]:
		((m.get("hud") as Hud).get(lb) as CanvasItem).modulate.a = 0.0
	Arena.dress(w, int(str(_a["lv"])))
	w.load_map(str(_a.get("map", "bulwark_01")))
	var packs: Array[int] = []
	for pi: int in w._pack_specs:
		if str((w._pack_specs[pi] as Dictionary).get("faction", "")) == "levy" and (w._packs[pi] as Array).size() >= 8:
			packs.append(pi)
	var pack := packs[int(str(_a.get("pick", "0"))) % packs.size()]
	var at: Vector2 = w._pack_specs[pack]["at"]
	var pl := w.player
	pl.iframe_t = 99999.0
	pl.place(w.nav.nearest_walkable(at + Vector2(26, 4), 12.0))
	for i in 40:
		await process_frame
	while not bool(m.get("playing")):
		await process_frame
	root.disable_3d = false
	_hand = Mouse.new(m, 3)
	_habit = Habit.new(3, 1.7 if pl.class_id == "berserker" else 7.0)
	var cam := Camera3D.new()
	root.add_child(cam)
	var game := root.get_camera_3d()
	cam.fov = game.fov
	var arm := game.global_position - Vector3(pl.pos.x, 0, pl.pos.y)
	var watch := roundi(float(str(_a.get("watch", "6"))) * 30.0)
	var mid := Watch._middle(w._packs[pack])
	for n in watch + roundi(float(str(_a["secs"])) * 30.0):
		if n < watch:
			mid = mid.lerp(Watch._middle(w._packs[pack]), 0.06)
			cam.global_position = Vector3(mid.x, 0, mid.y) + arm * float(str(_a.get("near", "0.8")))
			cam.look_at(Vector3(mid.x, 0.8, mid.y))
			cam.make_current()
			(m.get("hud") as CanvasLayer).visible = false
		else:
			if n == watch:
				(m.get("hud") as CanvasLayer).visible = true
				game.make_current()
				at = Watch._middle(w._packs[pack])
				_a["start"] = _a.get("start", "10")
				var q := at
				for k in 24:
					q = at + Vector2.from_angle(TAU * k / 24.0 + 0.8) * float(str(_a["start"]))
					if w.nav.walkable(q) and w.nav.line_clear(q, at):
						break
				pl.place(q)
				pl.face_to(at)
			if n - watch < roundi(float(str(_a.get("calm", "0"))) * 30.0):
				_stroll(w, cmd, w._packs[pack], n - watch)
			else:
				_play(w, cmd, at)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(str(_a["out"]).path_join("%05d.jpg" % n), 0.88)
		var s := w.troops.squads.get(pack) as Troops.Squad
		if n % 30 == 0 and s != null:
			print("%4.1f초 국면 %s · 병사 %d · 줄과 나 %.1fm" % [n / 30.0, Troops.Phase.keys()[s.phase], s.row.size(), s.at.distance_to(pl.pos)])
	quit()


## 치지 않고 조 앞을 옆으로 오간다(줄이 서고, 밀고 오고, 도는 것을 보려고).
func _stroll(w: World, cmd: PlayerCmd, pack: Array, n: int) -> void:
	cmd.clear_presses()
	cmd.attack_held = false
	cmd.target_id = -1
	var mid := Watch._middle(pack)
	var out := (w.player.pos - mid).normalized()
	cmd.cursor = w.nav.nearest_walkable(mid + out.rotated(0.75 if (n / 75) % 2 == 0 else -0.75) * 7.5, 6.0)
	cmd.move_held = n % 24 < 3
	_hand.drive(cmd, 1.0 / 30.0)
