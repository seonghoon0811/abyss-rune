extends SceneTree
## 직업 고르기 화면 캡처(g1.3.114): 게임을 띄우고 고르기를 연 뒤 가운데 카드에 마우스를 올려 찍는다.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 \
##     -s res://tests/class_select_shot.gd -- --out=/tmp/cs.png [--pick=hunter]
var _out := "/tmp/class_select.png"
var _pick := ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--pick="):
			_pick = arg.substr(7)
	_run.call_deferred()


func _run() -> void:
	var main: Node = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	main.set("auto_graphics", false)
	root.add_child(main)
	while not bool(main.get("playing")):
		await process_frame
	for i in 30:
		await process_frame
	main.call("_open_class_select", false)
	var hud: Hud = main.get("hud")
	var cs := hud.class_select
	for i in 5:
		await process_frame
	var ev := InputEventMouseMotion.new()
	ev.position = cs._card_rect(1).get_center()
	cs._gui_input(ev)
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out)
	print("저장 ", _out)
	# 스킬 설명(QA 12-21 #14): 가운데 카드의 R 줄·마지막 카드의 Q 그림에 올려 찍는다
	for pair: Array in [[1, 4, "_skill_r"], [2, 1, "_skill_q"]]:
		for h: Array in cs._skill_hot:
			if int(h[1]) == int(pair[0]) and int(h[2]) == int(pair[1]):
				var ev2 := InputEventMouseMotion.new()
				ev2.position = (h[0] as Rect2).get_center()
				cs._gui_input(ev2)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_out.get_basename() + str(pair[2]) + ".png")
	if _pick != "":
		cs.chosen.emit(_pick)
		for i in 90:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_out.get_basename() + "_after.png")
		print("고른 뒤 ", main.get("world").player.class_id)
	quit()
