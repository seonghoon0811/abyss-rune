extends SceneTree
## 동작 낱장 표(12-24): 동작마다 고른 순간들의 자세를 한 장에 — 새 무기 동작을 빨리 훑어 다듬기(clip_film보다 열 배 빠름, 움직임은 clip_film으로).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver vulkan --resolution 400x440 -s res://tests/pose_sheet.gd -- \
##     --kind=dual_crossbow --clips=hx_atk1,hx_idle@0@1.2 --n=8 --cams=near,game --out=/tmp/ps
## 윗줄부터 카메라마다 한 줄, 왼쪽부터 시간 순서(이름@처음@끝 초). near = 앞 오른쪽 3/4 · side = 몸 오른쪽 옆 · game = 게임 카메라 각.

var _opt := {"kind": "greatsword", "clips": "", "n": "8", "cams": "near,game", "out": "/tmp/ps", "yaw": "-90"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			_opt[kv[0]] = kv[1]
	DirAccess.make_dir_recursive_absolute(str(_opt["out"]))
	_run.call_deferred()


func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.2, 0.2, 0.22)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.62, 0.62, 0.68)
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 1.8
	sun.shadow_enabled = true
	stage.add_child(sun)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.33, 0.31, 0.28)
	pm.material = fm
	fl.mesh = pm
	stage.add_child(fl)
	var cm := CharacterModel.new()
	stage.add_child(cm)
	cm.setup(true, "hero", str(_opt["kind"]))
	cm.rotation.y = deg_to_rad(float(_opt["yaw"]))
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.current = true
	var cams := str(_opt["cams"]).split(",")
	var n := int(_opt["n"])
	for i in 8:
		await process_frame
	for spec: String in str(_opt["clips"]).split(","):
		var p := spec.split("@")
		if not cm.has_move(p[0]):
			print(p[0], " 없음")
			continue
		cm.play_from(p[0], 0.0, 0.0, 0.0)
		var t0 := float(p[1]) if p.size() > 1 else 0.0
		var t1 := float(p[2]) if p.size() > 2 else cm.anim.get_animation(p[0]).length
		var sheet: Image = null
		for k in n:
			cm.anim.seek(minf(lerpf(t0, t1, float(k) / maxf(n - 1, 1)), cm.anim.get_animation(p[0]).length - 0.001), true)
			for j in cams.size():
				var focus := Vector3(0, 1.05, 0)
				match cams[j]:
					"near":
						cam.fov = 21.0
						cam.position = focus + Vector3(-3.6, 2.2, 5.6)
					"side":
						cam.fov = 21.0
						cam.position = focus + Vector3(-7.0, 0.5, 0.0)
					"front":
						cam.fov = 21.0
						cam.position = focus + Vector3(0.0, 0.8, 7.0)
					_:
						cam.fov = 15.0
						cam.position = focus + Vector3(-4.6, 8.2, 4.6)
				cam.look_at(focus, Vector3.UP)
				await process_frame
				await RenderingServer.frame_post_draw
				var img := root.get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				if sheet == null:
					sheet = Image.create(img.get_width() * n, img.get_height() * cams.size(), false, Image.FORMAT_RGB8)
				sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(img.get_width() * k, img.get_height() * j))
		sheet.save_jpg(str(_opt["out"]).path_join(p[0] + ".jpg"), 0.88)
		print(p[0], " %.2f~%.2f" % [t0, t1])
	quit()
