extends SceneTree
## 몸에 박는 룬 을 한 장에(g1.3.557, RuneHeart): 위 = 가까이, 아래 = 게임 거리 크기.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 --resolution 1280x720 -s res://tests/rune_heart_sheet.gd -- --out=/tmp/hearts.jpg


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp/hearts.jpg"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.13, 0.12, 0.11)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.environment.ambient_light_energy = 0.7
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 9.0
	cam.position = Vector3(0, 0, 10)
	root.add_child(cam)
	var i := 0
	for r: String in ["awaken", "bladewind", "chain", "echo", "endure", "gust", "hunt", "lamp", "riposte", "runelight", "sweep"]:
		for far in 2:
			var h := RuneHeart.new()
			root.add_child(h)
			h.setup(r, 0.95 if far == 0 else 0.11)
			h.position = Vector3((i % 6 - 2.5) * 2.6, 2.9 - (i / 6) * 3.6 - far * 1.75, 0)
			h.rotation_degrees = Vector3(12, -18, 0)
		i += 1
	for k in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out, 0.92)
	quit()
