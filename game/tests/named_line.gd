extends SceneTree
## 이름 있는 적을 게임 카메라 거리에서 나란히 세우고 이름을 가린 채 찍는다(g1.3.557): 윤곽만으로 갈리는지 보는 그림.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 \
##     -s res://tests/named_line.gd -- --out=/tmp/line --foes=wall_palm,debt_hard [--map=ash_02 --at=x,y --kind=husk --turn=180 --die=1]
## 나오는 것: line.jpg(그대로) · shape.jpg(적이 있을 때와 없을 때의 차이만 희게 = 윤곽)

const GAP := 4.2   ## 자리 사이(m)
const COLS := 5
var _a := {"out": "/tmp/line", "map": "ash_02", "at": "", "foes": "", "kind": "husk", "turn": "0"}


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
	(m.get("router") as InputRouter).override_cmd = PlayerCmd.new()
	var w: World = m.get("world")
	w.auto_on = false
	w.load_map(str(_a["map"]))
	while not bool(m.get("playing")):
		await process_frame
	var mid := w.player.pos
	if str(_a["at"]) != "":
		mid = Vector2(float(str(_a["at"]).get_slice(",", 0)), float(str(_a["at"]).get_slice(",", 1)))
	for x in w.enemies:   # 그 지도의 적은 멀리 치운다
		x.pos = Vector2(-9000, -9000)
		x.home = x.pos
	w.player.iframe_t = 1e9
	w.player.place(mid)
	var nd := w.data.section("named")
	var ids := str(_a["foes"]).split(",", false)
	for i in 10:
		await process_frame
	var cam := (m.get("view") as WorldView).camera.global_basis
	var right := Vector2(cam.x.x, cam.x.z).normalized()
	var down := Vector2(cam.z.x, cam.z.z).normalized()
	var made: Array[Enemy] = []
	for i in ids.size() + 1:
		var last := i == ids.size()   # 마지막 칸 = 견줄 졸개
		var foe: Dictionary = {} if last else nd["foes"][ids[i]]
		var row := i / COLS
		var n := mini(COLS, ids.size() + 1 - row * COLS)
		var at := mid + right * GAP * (i % COLS - (n - 1) * 0.5) + down * GAP * (row * 2 - 1)
		var e := w.add_enemy(str(_a["kind"]) if last else str(foe["kind"]), at)
		if not last:
			e.apply_named(ids[i], foe, nd["tiers"][str(foe["tier"])])
		e.aggro = -1.0
		e.home = at
		e.facing = (down.rotated(deg_to_rad(float(str(_a["turn"]))))).angle()
		e.home_facing = e.facing
		e.prev_facing = e.facing
		made.append(e)
	w.events.push(&"enemies_spawned", {"count": w.enemies.size(), "packs": 0})
	for i in 60:
		await process_frame
	(m.get("hud") as CanvasLayer).visible = false
	root.disable_3d = false
	var views: Dictionary = (m.get("view") as WorldView)._enemy_views
	for e in made:
		_mute(views[e.id])
	if _a.has("die"):   # --die=1: 다 함께 쓰러지는 모습을 0.3초마다(룬이 떨어지며 꺼지는지)
		for e in made:
			e.take_hit(1e9, Vector2.ZERO, 0.0)
		for i in 72:
			if i % 9 == 0:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg(str(_a["out"]).path_join("die%d.jpg" % (i / 9)), 0.92)
			root.disable_3d = i % 9 != 8
			await process_frame
		quit()
		return
	var full := await _shot()
	for e in made:
		(views[e.id] as EnemyView).model.visible = false
	var bare := await _shot()
	full.save_jpg(str(_a["out"]).path_join("line.jpg"), 0.92)
	var shape := Image.create(full.get_width(), full.get_height(), false, Image.FORMAT_L8)
	for y in full.get_height():
		for x in full.get_width():
			var a := full.get_pixel(x, y)
			var b := bare.get_pixel(x, y)
			shape.set_pixel(x, y, Color.WHITE if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.1 else Color.BLACK)
	shape.save_jpg(str(_a["out"]).path_join("shape.jpg"), 0.92)
	quit()


## 이름표·막대·바닥 고리를 끈다.
func _mute(v: EnemyView) -> void:
	for c in v.get_children():
		if c != v.model and c is Node3D:
			(c as Node3D).visible = false


func _shot() -> Image:
	paused = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
