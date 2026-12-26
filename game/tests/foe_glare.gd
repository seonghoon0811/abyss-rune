extends SceneTree
## 하얗게 뜨는 적 찾기(12-24, 들개·흰옷 입은 적이 어두운 들판에서 온통 하얗던 것): 적 종류와 이름 있는 적을 하나씩 들판의 몸 빛
## (WorldView.BODY_FIELD) 아래 게임과 같은 45도에서 찍고, 몸 넓이 가운데 밝은 화소(200 넘음)의 몫과 가운데 밝기를 적는다.
## 주인공 등불이 없는 자리이므로 여기서 하얀 몸은 까닭 없이 밝은 것이다.
##   xvfb-run -a godot --path game --rendering-driver vulkan -s res://tests/foe_glare.gd -- [--only=hound,n_elda] [--out=/tmp/glare]
const RAW := Vector2i(300, 340)
var _only: PackedStringArray = []
var _out := ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.substr(7).split(",")
		elif arg.begins_with("--out="):
			_out = arg.substr(6)
	_run.call_deferred()


func _run() -> void:
	var data := GameData.load_default()
	var foes: Dictionary = data.balance.get("enemies", {})
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	var vp := SubViewport.new()
	vp.size = RAW
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.52, 0.54, 0.6)
	env.ambient_light_energy = WorldView.AMBIENT_FIELD
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_color = WorldView.BODY_COLOR
	key.light_energy = WorldView.BODY_FIELD
	key.light_specular = 0.25
	key.rotation_degrees = WorldView.BODY_ROT
	vp.add_child(key)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	var n := 0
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
		v.rotation.y = deg_to_rad(20.0)
		for i in 8:
			await process_frame
		for m: Node in v.find_children("*", "MeshInstance3D", true, false):   # 보스 발밑 룬 원판(납작한 판)은 숨김
			var mi := m as MeshInstance3D
			if mi.mesh != null and mi.get_aabb().size.y < 0.06 and maxf(mi.get_aabb().size.x, mi.get_aabb().size.z) > 0.8:
				mi.visible = false
		var box := _bounds(v)
		if box.size.y <= 0.01:
			v.queue_free()
			continue
		var c := box.get_center()
		cam.position = c + Vector3(1.0, 1.41, 1.0).normalized() * box.size.length() * 0.62 / tan(deg_to_rad(cam.fov * 0.5))
		cam.look_at(c, Vector3.UP)
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var px := img.get_data()
		var lum: Array[int] = []
		var hot := 0
		for i in range(0, px.size(), 4):
			if px[i + 3] > 200:
				var l := int(px[i] * 0.3 + px[i + 1] * 0.59 + px[i + 2] * 0.11)
				lum.append(l)
				hot += int(l > 200)
		lum.sort()
		if not lum.is_empty():
			print("GLARE %5.1f%% mid %3d %s" % [100.0 * hot / lum.size(), lum[lum.size() / 2], kind])
		if _out != "":
			img.save_png(_out.path_join(kind + ".png"))
		n += 1
		v.queue_free()
		await process_frame
	print("다 잼 ", n)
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
