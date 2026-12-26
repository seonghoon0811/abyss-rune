extends SceneTree
## 도감(적·보스) 창의 생김새 그림을 굽는다(12-23): 적 종류마다 EnemyView를 빈 무대에 세워 3/4 앞에서 찍는다.
## 바탕은 투명, 따뜻한 정면 빛 + 차가운 테두리 빛. 결과 = assets/ui/foes/<종류>.png(320×400).
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 -s res://tests/foe_portraits.gd -- [--only=husk,beast]

const OUT := "res://assets/ui/foes/"
const SIZE := Vector2i(320, 400)
const RAW := Vector2i(720, 900)   ## 넓게 찍어 알파로 잘라 맞춤(뼈 붙은 몸은 AABB가 틀림)

var _only: PackedStringArray = []
var _YAW := -90.0
var _hero := ""   ## --hero=greatsword → 주인공 몸을 /tmp/hero_<무기>.png로(창 시안용)


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.substr(7).split(",")
		elif arg.begins_with("--hero="):
			_hero = arg.substr(7)
		elif arg.begins_with("--yaw="):
			_YAW = arg.substr(6).to_float()
	_run.call_deferred()


func _run() -> void:
	var data := GameData.load_default()
	var foes: Dictionary = data.balance.get("enemies", {})
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var vp := SubViewport.new()
	vp.size = RAW
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.52, 0.5)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.86, 0.7)
	key.light_energy = 2.4
	key.rotation_degrees = Vector3(-30, 35, 0)
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.7, 0.8, 1.0)
	rim.light_energy = 2.0
	rim.rotation_degrees = Vector3(-15, 200, 0)
	vp.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	var n := 0
	if _hero != "":
		for wk: String in _hero.split(","):
			var cm := CharacterModel.new()
			vp.add_child(cm)
			cm.setup(true, "hero", wk)
			cm.rotation.y = deg_to_rad(_YAW)
			for i in 10:
				await process_frame
			var hb := _bounds(cm)
			var hc := hb.get_center()
			var hh := maxf(hb.size.y, 1.0)
			cam.position = hc + Vector3(sin(deg_to_rad(20)), 0.12, cos(deg_to_rad(20))).normalized() * hh * 1.1 / tan(deg_to_rad(cam.fov * 0.5))
			cam.look_at(hc, Vector3.UP)
			for i in 6:
				await process_frame
			await RenderingServer.frame_post_draw
			var src := vp.get_texture().get_image()
			src.convert(Image.FORMAT_RGBA8)
			src.get_region(src.get_used_rect()).save_png("/tmp/hero_%s.png" % wk)
			print("주인공 ", wk)
			cm.queue_free()
		quit()
		return
	var jobs: Array = []   ## [파일 이름, 종류, 이름 있는 적 id]
	for kind: String in foes:
		if not kind.begins_with("_") and kind != "dummy":
			jobs.append([kind, kind, ""])
	var named: Dictionary = (data.balance.get("named", {}) as Dictionary).get("foes", {})
	for nid: String in named:
		jobs.append(["n_" + nid, str(named[nid]["kind"]), nid])
	for job: Array in jobs:
		var kind: String = job[0]
		if not _only.is_empty() and not _only.has(kind):
			continue
		var cfg: Dictionary = foes.get(str(job[1]), {})
		var e := Enemy.new()
		e.kind = str(job[1])
		e.rank = "boss" if bool(cfg.get("boss_body", false)) else "normal"
		if str(job[2]) != "":
			cfg = cfg.duplicate()
			cfg.merge(named[str(job[2])], true)
			e.rank = "named"
			e.named_id = str(job[2])
		var v := EnemyView.new()
		vp.add_child(v)
		v.setup(e, cfg, null)
		v.rotation.y = deg_to_rad(_YAW)
		for i in 8:
			await process_frame
		if job[2] == "" and kind == "cathedral_guardian":   # 고리를 받치고 선 제 자세로
			v.set_process(false)
			v.model.play_from("rk_idle", 0.7, 0.01, 0.0)
			for i in 4:
				await process_frame
			RingKeeperView.still(v)
		if job[2] == "" and kind == "bargon":   # 칼을 앞에 꽂고 선 자세(끌고 선 자세는 칼이 옆으로 길어 몸이 작아진다)
			v.set_process(false)
			v.model.play_from("bg_wait", 0.1, 0.01, 0.0)
			for i in 4:
				await process_frame
		if job[2] == "" and kind == "fort_lord":
			FortLordView.still()
		for m: Node in v.find_children("*", "MeshInstance3D", true, false):   # 보스 발밑 룬 원판(납작한 판)은 숨김
			var mi := m as MeshInstance3D
			if mi.mesh != null and mi.get_aabb().size.y < 0.06 and maxf(mi.get_aabb().size.x, mi.get_aabb().size.z) > 0.8:
				mi.visible = false
		for m: Node in v.find_children("*", "Decal", true, false):
			(m as Node3D).visible = false
		var box := _bounds(v)
		if box.size.y <= 0.01:
			push_warning("그림 없음 " + kind)
			v.queue_free()
			continue
		var c := box.get_center()
		var h := maxf(box.size.y, maxf(box.size.x, box.size.z) * 0.8)
		var dist := h * 1.1 / tan(deg_to_rad(cam.fov * 0.5))
		var dir := Vector3(sin(deg_to_rad(28)), 0.18, cos(deg_to_rad(28))).normalized()
		# 적은 +Z를 본다(EnemyView 기본) — 카메라를 앞쪽 비스듬히
		cam.position = c + dir * dist
		cam.look_at(c + Vector3(0, h * 0.04, 0), Vector3.UP)
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := _fit(vp.get_texture().get_image())
		img.save_png(ProjectSettings.globalize_path(OUT + kind + ".png"))
		print("그림 ", kind, " ", box.size)
		n += 1
		v.queue_free()
		await process_frame
	print("다 굽기 ", n)
	quit()


func _bounds(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for m: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var b := mi.global_transform * mi.get_aabb()
		if first:
			out = b
			first = false
		else:
			out = out.merge(b)
	return out


## 알파가 있는 곳만 잘라 SIZE 안에 아래 맞춤으로 넣는다(여백 6%).
func _fit(src: Image) -> Image:
	src.convert(Image.FORMAT_RGBA8)
	var used := src.get_used_rect()
	var out := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	if used.size.x <= 0:
		return out
	var part := src.get_region(used)
	var k := minf(SIZE.x * 0.88 / used.size.x, SIZE.y * 0.9 / used.size.y)
	part.resize(maxi(int(used.size.x * k), 1), maxi(int(used.size.y * k), 1), Image.INTERPOLATE_LANCZOS)
	out.blit_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i((SIZE.x - part.get_width()) / 2, SIZE.y - part.get_height() - int(SIZE.y * 0.04)))
	return out
