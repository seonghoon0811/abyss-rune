extends SceneTree
## 큰 보스 몸 뒤에 선 주인공이 보이나(그래픽 단계마다 한 장). -- --map=dungeon_01_f2 --out=/tmp/bh [--act=1 휘두르는 중]

var _a := {"map": "dungeon_01_f2", "out": "/tmp/bh", "levels": "0,2", "class": "berserker"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		_a[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(str(_a["out"]))
	var m := (load("res://src/app/main.tscn") as PackedScene).instantiate()
	m.set("auto_graphics", false)
	m.set("skip_warm", true)
	root.disable_3d = true
	root.add_child(m)
	while not bool(m.get("playing")):
		await process_frame
	var cmd := PlayerCmd.new()
	(m.get("router") as InputRouter).override_cmd = cmd
	var w: World = m.get("world")
	var view: WorldView = m.get("view")
	w.auto_on = false
	w.load_map(str(_a["map"]))
	w.player.iframe_t = 1e9
	var e: Enemy
	for x in w.enemies:
		if x.rank == "boss":
			e = x
	for i in 5:
		await process_frame
	while not bool(m.get("playing")):
		await process_frame
	w.player.place(e.pos + Vector2(-0.707, -0.707) * (e.radius + 0.7))   # 카메라에서 볼 때 바로 뒤
	if _a.has("hurt"):   # 한 대 맞은 뒤
		view.player_view.model.hurt(Vector2.RIGHT, 0.5)
	for i in 20:
		await process_frame
	root.disable_3d = false
	for lv in str(_a["levels"]).split(","):
		view.graphics.level = int(lv)
		view.apply_graphics()
		cmd.cursor = e.pos
		cmd.attack_held = _a.has("act")
		cmd.target_id = e.id if _a.has("act") else -1
		for i in 14:
			await process_frame
		var md: CharacterModel = view.player_view.model
		var rim: ShaderMaterial = md.get("_rim")
		print("단계 %s 가림 %.2f 덧그리기 %s 거리 %.1f" % [lv, float(view.get("_behind_k")), rim.next_pass if rim != null else "테두리 없음", w.player.pos.distance_to(e.pos)])
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(str(_a["out"]).path_join("lv%s%s.png" % [lv, "_act" if _a.has("act") else ""]))
	quit()
