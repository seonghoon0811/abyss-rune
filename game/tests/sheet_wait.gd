extends SceneTree
## 들판 다음 장을 뒤에서 짓는 도중에 넘거나(--how=finish) 게임을 꺼도(--how=drop) 멈추지 않는지. 화면 없는 실행에선 안 드러나므로 진짜 그리기로 돌린다.
##   xvfb-run -a godot --path game --rendering-driver vulkan -s res://tests/sheet_wait.gd -- --how=finish  → "끝 … ms"가 나와야 통과
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var m: Node = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	m.set("auto_graphics", false)
	m.set("skip_warm", true)
	root.add_child(m)
	while not bool(m.get("playing")):
		await process_frame
	var v: WorldView = m.get("view")
	RenderingServer.render_loop_enabled = false
	while not v.ahead.busy():
		await process_frame
	print("[D] busy ", Time.get_ticks_msec())
	for i in 2:
		await process_frame
	var t := Time.get_ticks_msec()
	print("[D] th alive ", v.ahead.get("_th") != null and (v.ahead.get("_th") as Thread).is_alive(), " ", t)
	var how := "finish"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--how="):
			how = a.substr(6)
	print("[D] 짓는 중 ", v.ahead.id, " → ", how)
	if how == "finish":
		v.ahead.finish(m.get("data"), v, (m.get("hud") as Hud).minimap)
	else:
		v.ahead.drop()
	print("[D] ", how, " 끝 ", Time.get_ticks_msec() - t, " ms")
	quit()
