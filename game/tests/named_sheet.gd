extends SceneTree
## 적의 동작 고르기(g1.3.302): 한 줄 = 한 명(이름 있는 적 id 또는 적 종류, 제 몸·든 물건), 칸 = 동작@초.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 \
##     -s res://tests/named_sheet.gd -- --out=/tmp/ns "--row=abbey_ben:g_idle@0,g_sweep@0.96" ["--row=…"]

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var rows: PackedStringArray = []
	var out := "/tmp/ns"
	for a in OS.get_cmdline_user_args():
		match a.get_slice("=", 0):
			"--row": rows.append(a.trim_prefix("--row="))
			"--out": out = a.get_slice("=", 1)
	var data := GameData.load_default()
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
	for page in ceili(rows.size() / 3.0):
		var made: Array[Node3D] = []
		for r in mini(3, rows.size() - page * 3):
			var row := rows[page * 3 + r]
			var id := row.get_slice(":", 0)
			var foe: Dictionary = (data.section("named")["foes"] as Dictionary).get(id, {"kind": id})
			var kind: Dictionary = data.section("enemies")[str(foe["kind"])]
			var body := str(foe.get("body", kind.get("body", "ghoul")))
			var cells := row.get_slice(":", 1).get_slice("~", 0).split(",")
			for i in cells.size():
				var h := Node3D.new()
				root.add_child(h)
				var m := CharacterModel.new()
				h.add_child(m)
				m.setup(false, body, "")
				m.dress_as(str(foe.get("who", "")) if row.get_slice_count("~") < 2 else row.get_slice("~", 1))
				if foe.has("relic"):
					m.add_relic(str(foe["relic"]))
				var held := str(foe.get("held", kind.get("held", "")))
				if held != "":
					m.add_held(held)
				if str(kind.get("weapon", "")) == "blade" and held == "":
					m.hold_blade(0.7)
				h.position = Vector3((i - (cells.size() - 1) * 0.5) * 14.0 / cells.size(), -r * 2.7, 0)
				h.rotation_degrees.y = -55.0
				if foe.has("cap"):
					m.add_headgear(str(foe["cap"]))
				m.has_move(cells[i].get_slice("@", 0))
				m.anim.play(cells[i].get_slice("@", 0))
				m.anim.seek(float(cells[i].get_slice("@", 1)), true)
				m.anim.speed_scale = 0.0
				m.set_process(false)
				made.append(h)
				var lb := Label3D.new()
				lb.text = ("%s\n" % row.get_slice(":", 0) if i == 0 else "\n") + cells[i]
				lb.font_size = 34
				lb.position = h.position + Vector3(0, -0.25, 0.9)
				lb.modulate = Color.BLACK
				lb.outline_size = 0
				root.add_child(lb)
				made.append(lb)
		cam.size = 8.1
		cam.position = Vector3(0, -1.65, 12) + Vector3(0, 2.2, 0)
		cam.look_at(Vector3(0, -1.65, 0))
		for k in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s_%d.jpg" % [out, page], 0.9)
		for x in made:
			x.queue_free()
		await process_frame
	quit()
