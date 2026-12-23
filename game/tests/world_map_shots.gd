extends SceneTree
## 세계 지도 네 장을 찍는다(g1.3.495, 이름 겹침 보기): -s res://tests/world_map_shots.gd -- --out=/tmp/wm
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp/wm"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var m := (load("res://src/app/main.tscn") as PackedScene).instantiate()
	m.set("auto_graphics", false)
	root.add_child(m)
	while not bool(m.get("playing")):
		await process_frame
	(m.get("router") as InputRouter).override_cmd = PlayerCmd.new()
	var wm: Control = (m.get("hud") as Hud).world_map
	wm.call("toggle_full")
	wm.set("tab", "world")
	wm.call("_open_world")
	for ly: String in ["surface", "under", "rift"]:
		wm.set("layer", ly)
		wm.queue_redraw()
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out.path_join("w_%s.jpg" % ly), 0.9)
	quit()
