extends SceneTree
## 동작 한 묶음을 한 장에(g1.3.241): 같은 몸 여럿을 줄 세워 저마다 다른 순간의 자세로 굳혀 찍는다(움직임을 눈으로 고를 때).
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 \
##     -s res://tests/clip_sheet.gd -- --body=foe_gatekeeper --clips=g_sweep,g_chain --n=10 --out=/tmp/clip [--yaw=35] [--rows=3] [--hold=pick,axe]
## 한 줄 = 동작 하나, 왼쪽부터 시간 순서.

var _tools: Array[CharacterModel] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var body := "foe_gatekeeper"
	var clips: PackedStringArray = []
	var n := 10
	var yaw := 35.0
	var out := "/tmp/clip"
	var rows := 3
	var holds: PackedStringArray = []   # 동작마다 손에 들 것(--hold=pick,axe)
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--body": body = v
			"--clips": clips = v.split(",")
			"--n": n = int(v)
			"--hold": holds = v.split(",")
			"--rows": rows = int(v)
			"--yaw": yaw = float(v)
			"--out": out = v
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.42, 0.44, 0.47)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.78, 0.85)
	env.environment.ambient_light_energy = 0.9
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.6
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(cam)
	var row := 2.45
	var gap := 13.0 / n * rows / 3.0 * (root.size.x / float(root.size.y)) / (16.0 / 9.0)   # 창 비율에 맞춘 사람 사이
	for page in ceili(clips.size() / float(rows)):
		var mine := clips.slice(page * rows, page * rows + rows)
		var made: Array[Node3D] = []
		for r in mine.size():
			for i in n:
				var m := CharacterModel.new()
				root.add_child(m)
				m.setup(false, body, "")
				var h := Node3D.new()
				root.add_child(h)
				m.reparent(h)
				h.position = Vector3((i - (n - 1) * 0.5) * gap, -r * row, 0)
				h.rotation_degrees.y = -90.0 + yaw
				var fl := MeshInstance3D.new()
				fl.mesh = PlaneMesh.new()
				(fl.mesh as PlaneMesh).size = Vector2(gap * 0.96, 1.6)
				fl.position = h.position
				root.add_child(fl)
				made.append(h)
				made.append(fl)
				var L := m.move_of(mine[r]).length
				var t := L * float(i) / float(n if m.move_of(mine[r]).loop_mode != Animation.LOOP_NONE else n - 1)
				m.anim.play(mine[r])
				m.anim.seek(minf(t, L - 0.001), true)
				m.anim.speed_scale = 0.0
				m.set_process(false)
				var k := page * rows + r
				if k < holds.size() and holds[k] != "":
					m.current = mine[r]
					m.hold(holds[k])
					_tools.append(m)
				var lb := Label3D.new()
				lb.text = "%s %.2f" % [mine[r] if i == 0 else "", t]
				lb.font_size = 40
				lb.position = h.position + Vector3(0, -0.22, 0.8)
				lb.modulate = Color.BLACK
				lb.outline_size = 0
				root.add_child(lb)
				made.append(lb)
		var mid := 0.95 - row * (rows - 1) * 0.5
		cam.size = row * rows
		cam.position = Vector3(0, mid, 12) + Vector3(0, 2.2, 0)
		cam.look_at(Vector3(0, mid, 0))
		for k in 4:
			await process_frame
		for m in _tools:
			if m.tool != null:
				m.tool.tick(1.0)
		_tools.clear()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s_%d.jpg" % [out, page], 0.9)
		for x in made:
			x.queue_free()
		await process_frame
	quit()
