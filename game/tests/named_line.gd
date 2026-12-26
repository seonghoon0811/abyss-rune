extends SceneTree
## 이름 있는 적을 게임 카메라 거리에서 나란히 세우고 이름을 가린 채 찍는다(g1.3.557): 윤곽만으로 갈리는지 보는 그림.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 \
##     -s res://tests/named_line.gd -- --out=/tmp/line --foes=wall_palm,debt_hard [--gfx=2 --shape=0 --map=ash_02 --at=x,y --kind=husk --turn=180 --die=1 --measure=1]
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
	if _a.has("gfx"):   # --gfx=2: 그래픽 상(가장자리 다듬기 켬). 사람에게 보일 그림은 --rendering-method forward_plus로 이것을 켜서
		(m.get("view") as WorldView).graphics.set_level(int(str(_a["gfx"])))
		(m.get("view") as WorldView).apply_graphics()
	w.player.iframe_t = 1e9
	w.player.place(mid)
	var nd := w.data.section("named")
	if _a.has("measure"):   # 지금 얹힌 밝힘(lift_out)을 떼고 맨몸을 잰다
		for box: Dictionary in [nd["foes"], w.data.section("enemies")]:
			for id: String in box:
				if box[id] is Dictionary:
					(box[id] as Dictionary).erase("lift_out")
	for i in 10:
		await process_frame
	var cam := (m.get("view") as WorldView).camera.global_basis
	var right := Vector2(cam.x.x, cam.x.z).normalized()
	var down := Vector2(cam.z.x, cam.z.z).normalized()
	var views: Dictionary = (m.get("view") as WorldView)._enemy_views
	(m.get("hud") as CanvasLayer).visible = false
	var sets := str(_a["foes"]).split("/", false)   # 빗금으로 나누면 여러 줄을 한 번 켜서 차례로 찍는다
	var made: Array[Enemy] = []
	for n in sets.size():
		for e in made:
			e.pos = Vector2(-9000, -9000)
			e.home = e.pos
			e.prev_pos = e.pos
		made = _line_up(w, nd, sets[n].split(",", false), mid, right, down)
		w.events.push(&"enemies_spawned", {"count": w.enemies.size(), "packs": 0})
		paused = false
		root.disable_3d = true
		for i in 40:
			await process_frame
		root.disable_3d = false
		for e in made:
			_mute(views[e.id])
		if _a.has("measure"):
			await _measure(m.get("view") as WorldView, made, views, n)
			continue
		if sets.size() > 1:
			(await _shot()).save_png(str(_a["out"]).path_join("line%d.png" % n))
	if _a.has("measure"):
		quit()
		return
	if sets.size() > 1:
		quit()
		return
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
	if str(_a.get("shape", "1")) == "0":   # --shape=0: 윤곽 그림은 빼고(고급 그리기는 한 장에 오래 걸린다)
		full.save_png(str(_a["out"]).path_join("line.png"))
		quit()
		return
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


## --measure=1: 몸과 둘레 땅의 밝기를 잰다(이름, 지금 몸, 겉을 두 배로 밝힌 몸, 땅, 화소 수). tools/foe_lift.py의 재료(g1.3.823).
func _measure(wv: WorldView, made: Array[Enemy], views: Dictionary, n: int) -> void:
	var a := await _shot()
	a.save_jpg(str(_a["out"]).path_join("s%02d.jpg" % n), 0.9)
	for e in made:
		(views[e.id] as EnemyView).model.tint_body(Color(2.0, 2.0, 2.0))
	var b := await _shot()
	for e in made:
		var md: CharacterModel = (views[e.id] as EnemyView).model
		md.set_overlay(1.0, 0.0)
		if md._overlay != null:
			md._overlay.set_shader_parameter(&"flash", 1.0)
	var mask := await _shot()
	for e in made:
		(views[e.id] as EnemyView).model.visible = false
	var bare := await _shot()
	for e in made:
		var c := wv.camera.unproject_position(Vector3(e.pos.x, 1.0, e.pos.y))
		var s := [0.0, 0.0, 0.0]
		var k := 0
		var g := 0
		for y in range(maxi(int(c.y) - 110, 0), mini(int(c.y) + 90, a.get_height()), 2):
			for x in range(maxi(int(c.x) - 100, 0), mini(int(c.x) + 100, a.get_width()), 2):
				var q := bare.get_pixel(x, y)
				if mask.get_pixel(x, y).get_luminance() - q.get_luminance() > 0.12:
					s[0] += a.get_pixel(x, y).get_luminance()
					s[1] += b.get_pixel(x, y).get_luminance()
					k += 1
				else:
					s[2] += q.get_luminance()
					g += 1
		print("M %s %.3f %.3f %.3f %d" % [e.named_id if e.named_id != "" else e.kind, s[0] / maxi(k, 1), s[1] / maxi(k, 1), s[2] / maxi(g, 1), k])
	paused = false


## 견줄 졸개 하나를 끝에 덧붙여 한 무리를 세운다. 이름 있는 적의 id 대신 종류(gatekeeper 따위)를 써도 된다.
func _line_up(w: World, nd: Dictionary, ids: PackedStringArray, mid: Vector2, right: Vector2, down: Vector2) -> Array[Enemy]:
	var made: Array[Enemy] = []
	for i in ids.size() + 1:
		var last := i == ids.size()
		var foe: Dictionary = {} if last else (nd["foes"] as Dictionary).get(ids[i], {})
		var row := i / COLS
		var n := mini(COLS, ids.size() + 1 - row * COLS)
		var at := mid + right * GAP * (i % COLS - (n - 1) * 0.5) + down * GAP * (row * 2 - 1)
		var e := w.add_enemy(str(_a["kind"]) if last else str(foe.get("kind", ids[i])), at)
		if not foe.is_empty():
			e.apply_named(ids[i], foe, nd["tiers"][str(foe["tier"])])
		e.aggro = -1.0
		e.home = at
		e.facing = (down.rotated(deg_to_rad(float(str(_a["turn"]))))).angle()
		e.home_facing = e.facing
		e.prev_facing = e.facing
		made.append(e)
	return made


## 이름표·막대·바닥 고리를 끈다.
func _mute(v: EnemyView) -> void:
	for c in v.get_children():
		if c != v.model and c is Node3D:
			(c as Node3D).visible = false


func _shot() -> Image:
	if _a.has("gfx"):
		root.msaa_3d = Viewport.MSAA_4X   # 소프트웨어 그리기는 상 단계의 2배를 못 해 꺼 버린다 → 되는 것 중 가장 가까운 4배
	paused = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
