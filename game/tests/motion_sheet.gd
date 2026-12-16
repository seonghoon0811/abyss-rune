extends SceneTree
## 열쇠 자세 동작 낱장(g1.3.50): 주인공에 data/motions.json 동작을 걸고, 시간마다 여러 각도로 찍어 한 장에 모은다.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
##     -s res://tests/motion_sheet.gd -- --out=/tmp/ms --motion=guard_idle --times=0,1.7 --views=q,qf,qb,side,front
## 보기(게임 카메라 yaw 45°·pitch 55°): q = 화면 오른쪽 아래를 봄, qd = 아래(카메라 쪽), ql = 왼쪽 아래, qu = 위(등), side = 옆, front = 앞.

var _out := "/tmp/ms"
var _motion := "guard_idle"
var _times := PackedFloat32Array([0.0])
var _views := PackedStringArray(["q", "qd", "ql", "qu", "side", "front"])
var _tile := Vector2i(360, 400)
var _dist := 0.0      ## 0 = 보기마다 기본(쿼터뷰 4.4m·옆 5.2m)
var _aim_y := 1.0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--motion="):
			_motion = arg.substr(9)
		elif arg.begins_with("--times="):
			_times = PackedFloat32Array(Array(arg.substr(8).split(",")).map(func(x: String) -> float: return x.to_float()))
		elif arg.begins_with("--dist="):
			_dist = arg.substr(7).to_float()
		elif arg.begins_with("--aim="):
			_aim_y = arg.substr(6).to_float()
		elif arg.begins_with("--views="):
			_views = arg.substr(8).split(",")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.2, 0.2, 0.22)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.75, 0.8)
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	stage.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(10, 10)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.32, 0.31, 0.3)
	floor_mi.material_override = fm
	stage.add_child(floor_mi)
	# 바닥 1m 눈금(발 자리 확인용)
	for k in range(-4, 5):
		for axis in 2:
			var ln := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(10, 0.004, 0.01) if axis == 0 else Vector3(0.01, 0.004, 10)
			ln.mesh = bm
			ln.position = Vector3(0, 0.002, k) if axis == 0 else Vector3(k, 0.002, 0)
			var lm := StandardMaterial3D.new()
			lm.albedo_color = Color(0.4, 0.4, 0.4)
			ln.material_override = lm
			stage.add_child(ln)
	var holder := Node3D.new()
	stage.add_child(holder)
	var m := CharacterModel.new()
	holder.add_child(m)
	m.setup(true, "hero")
	for i in 4:
		await process_frame
	m.play_motion(_motion, 0.0, 0.0, 0.0)   # 재생 속도 0 = 시간은 낱장마다 직접 맞춘다(소프트웨어 그리기는 한 프레임이 길어 시간이 앞서 간다)
	var cam := Camera3D.new()
	cam.fov = 30
	stage.add_child(cam)
	cam.current = true
	root.get_viewport().size = _tile
	var tiles: Array[Image] = []
	for t in _times:
		for v in _views:
			# 게임 쿼터뷰: 카메라 yaw 45°·pitch 55°. 캐릭터 정면(+X 규칙)을 보기마다 돌린다.
			var face := 0.0
			var yaw := deg_to_rad(45.0)
			var pitch := deg_to_rad(55.0)
			match v:
				"q":
					face = 0.0                    # 화면 오른쪽 아래(게임에서 가장 흔한 방향)
				"qd":
					face = deg_to_rad(-45.0)      # 화면 아래(카메라 쪽)
				"ql":
					face = deg_to_rad(-90.0)      # 화면 왼쪽 아래
				"qu":
					face = deg_to_rad(135.0)      # 화면 위(등을 보임)
				"side":
					pitch = deg_to_rad(8.0)
					yaw = 0.0
					face = 0.0                    # 오른쪽을 봄(+X) — 카메라는 +Z 쪽에서
				"front":
					pitch = deg_to_rad(8.0)
					yaw = deg_to_rad(90.0)
					face = 0.0
			holder.rotation.y = face
			var dist := _dist if _dist > 0.0 else (4.4 if v.begins_with("q") else 5.2)
			var aim := Vector3(0, _aim_y, 0)
			cam.position = Vector3(0.0, sin(pitch) * dist, cos(pitch) * dist).rotated(Vector3.UP, yaw) + aim
			cam.look_at(aim)
			m.rig.time = t
			m.rig.weight = 1.0
			var al := m.anim.current_animation_length
			m.anim.seek(fposmod(t, al) if al > 0.0 else 0.0, true)
			for k in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			if v == _views[0] and not m.rig.pose.is_empty():
				var sk := m.skeleton
				var wl := sk.global_transform.affine_inverse() * m.weapon.global_transform
				print("t=%.2f 칼 방향(뼈대 공간)=%s 손목 못 미침=%.3fm" % [t, wl.basis.y.normalized(), m.rig.reach_err])
			var img := root.get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			tiles.append(img)
	var cols := _views.size()
	var rows := _times.size()
	var sheet := Image.create(_tile.x * cols, _tile.y * rows, false, Image.FORMAT_RGB8)
	for i in tiles.size():
		sheet.blit_rect(tiles[i], Rect2i(Vector2i.ZERO, _tile), Vector2i((i % cols) * _tile.x, (i / cols) * _tile.y))
	sheet.save_jpg(_out + "/%s.jpg" % _motion, 0.88)
	print("저장 ", _out, "/", _motion, ".jpg")
	quit()
