extends SceneTree
## 화면에서 이동 누름이 안 먹는 자리(g1.3.486): 창을 하나도 안 편 채 화면을 촘촘히 훑어 화면 부품이 마우스를 가로채는 곳을 센다.
##   xvfb-run … godot --path game --rendering-driver opengl3 -s res://tests/dead_click.gd -- --out=/tmp/dead [--map=ash_01]
var _out := "/tmp/dead"
var _map := "ash_01"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--map="):
			_map = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var m: Node = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	m.set("auto_graphics", false)
	m.set("skip_warm", true)
	root.add_child(m)
	while not bool(m.get("playing")):
		await process_frame
	var w: World = m.get("world")
	if w.map.id != _map:
		w.load_map(_map)
	for i in 40:
		await process_frame
	var size := root.get_visible_rect().size
	var step := 16.0
	var hits := {}
	var n := 0
	var bad := 0
	var img := root.get_texture().get_image()
	var y := step / 2.0
	while y < size.y:
		var x := step / 2.0
		while x < size.x:
			var ev := InputEventMouseMotion.new()
			ev.position = Vector2(x, y)
			ev.global_position = ev.position
			root.push_input(ev, true)
			var c := root.gui_get_hovered_control()
			n += 1
			if c != null and c.mouse_filter == Control.MOUSE_FILTER_STOP:
				bad += 1
				var sc: Script = c.get_script()
				var key := str(c.get_path()).trim_prefix("/root/Main/") + " " + c.get_class() + (" " + sc.resource_path.get_file() if sc != null else "")
				if not hits.has(key):
					hits[key] = [0, c.get_global_rect()]
				hits[key][0] += 1
				img.fill_rect(Rect2i(int(x) - 3, int(y) - 3, 6, 6), Color.RED)
			x += step
		y += step
	img.save_jpg(_out.path_join("dead_%s.jpg" % _map), 0.85)
	print("화면 %s · 이동 누름을 가로채는 자리 %.1f%%" % [size, 100.0 * bad / n])
	for k: String in hits:
		print("  %4.1f%%  %s  %s" % [100.0 * float((hits[k] as Array)[0]) / n, k, (hits[k] as Array)[1]])
	quit()
