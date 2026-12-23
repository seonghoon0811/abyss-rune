extends SceneTree
## 사람이 켜는 흐름 확인(g1.3.178): 처음 화면(불가) → 새 캐릭터 → 야영지에서 놀기 → 지하(이미 지은 지도) → 던전(새 지도) → 직업 변경 →
## 그래픽 단계 변경 → 저장 → 처음 화면으로 → 이어 하기. 미리 그리기(기술·적·지도 훑기)가 끼어든 뒤에도 자리·적·기술이 그대로인지 본다.
##   XDG_DATA_HOME=/tmp/flow xvfb-run -a -s "-screen 0 960x540x24" godot --path game --rendering-driver opengl3 --resolution 960x540 \
##     --fixed-fps 30 -s res://tests/flow.gd -- --out=/tmp/flow     (진짜 저장을 건드리지 않게 XDG_DATA_HOME을 꼭 따로)

var _out := "/tmp/flow"
var _part := ""   ## maps = 지도 옮기기만 · class = 직업·그래픽·이어 하기만(나눠 돌리면 빠름) · 비우면 모두
var _bad := 0
var _main: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--part="):
			_part = a.substr(7)
	DirAccess.make_dir_recursive_absolute(_out)
	SaveStore.dir = "user://flow_saves"
	for i in SaveStore.SLOTS:
		SaveStore.erase(i)
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://src/app/main.tscn")
	await _boot()
	var hud: Hud = _main.get("hud")
	_ok(hud.slots.visible and bool(_main.get("paused")), "처음 화면 = 캐릭터 고르기")
	await _wait(20)
	hud.slots.hovered = 2
	hud.slots.begin.emit(0, "hunter", "시험이", false)   # 야영지에서 시작(프롤로그로 이어지는 길은 hearth_film)
	while not hud.visible:
		await process_frame
	await _wait(6)
	await _shot("1_loading")
	await _play()
	var w: World = _main.get("world")
	var view: WorldView = _main.get("view")
	_ok(w.player.class_id == "hunter" and w.save_name == "시험이" and w.map.id == w.data.str_of("world.start_map"), "사냥꾼으로 야영지에서 시작")
	_ok(w.player.growth.level == 1 and w.player.pos.distance_to(w.map.spawn) < 1.0, "레벨 1 · 시작 자리 그대로(미리 그리기가 진짜 세계를 안 건드림)")
	_ok(view.world == w and not view.needs_rehearsal(), "그림이 진짜 세계를 다시 본다")
	await _wait(20)
	await _shot("2_start")
	for m: String in (["under_01", "dungeon_01"] if _part != "class" else []):
		w.load_map(m)
		await _wait(4)
		_ok(not bool(_main.get("playing")), "%s: 처음 들어갈 때 불러오는 화면" % m)
		await _play()
		await _wait(20)
		_ok(w.map.id == m and view.is_swept(m), "%s 들어감" % m)
		_ok(str((SaveStore.read(0).get("world", {}) as Dictionary).get("map", "")) == m, "%s: 옮기면 저장" % m)
		await _shot("3_" + m)
	if _part != "class":
		w.load_map(w.data.str_of("world.start_map"))
		await _wait(4)
		_ok(bool(_main.get("playing")), "갔던 지도로 돌아올 땐 바로")
	if _part != "maps":
		await _class_and_continue(w, view, hud)
	for i in SaveStore.SLOTS:
		SaveStore.erase(i)
	print("흐름 확인 끝 · 어긋남 %d" % _bad)
	quit(1 if _bad > 0 else 0)


func _class_and_continue(w: World, view: WorldView, hud: Hud) -> void:
	_main.call("_open_class_select", true)
	hud.class_select.chosen.emit("mage")
	await _wait(3)
	await _play()
	_ok(w.player.class_id == "mage" and not bool(_main.get("paused")), "마법사로 바꿈")
	await _wait(20)
	await _shot("4_mage")
	_main.call("_change_graphics", false, "", 1)
	await _wait(3)
	await _play()
	_ok(view.graphics.level == 1 and view.is_swept(w.map.id), "그래픽 중으로 바꿈")
	await _shot("5_mid")
	_main.call("_on_menu", "slots")
	await _wait(2)
	await _boot()
	hud = _main.get("hud")
	_ok(hud.slots.visible, "처음 화면으로")
	await _wait(20)
	hud.slots.hovered = 0
	hud.slots.play.emit(0)
	while not hud.visible:
		await process_frame
	await _wait(4)
	await _play()
	w = _main.get("world")
	_ok(w.player.class_id == "mage" and w.save_name == "시험이", "이어 하기: 마법사 시험이")
	await _wait(20)
	await _shot("6_continue")


func _boot() -> void:
	while current_scene == null or current_scene == _main or current_scene.get("view") == null:
		await process_frame
	_main = current_scene
	var g: Graphics = (_main.get("view") as WorldView).graphics
	g.chosen = true   # 자동 낮춤 끔(소프트웨어 그리기라 늘 느리다)
	g.level = 0
	(_main.get("view") as WorldView).apply_graphics()
	await _play()


func _play() -> void:
	while not bool(_main.get("playing")):
		await process_frame
	await _wait(40)


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _ok(v: bool, what: String) -> void:
	print(("좋음  " if v else "어긋남  ") + what)
	if not v:
		_bad += 1


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_out.path_join(name + ".jpg"), 0.9)
