extends SceneTree
## 캐릭터 고르기 → 프롤로그가 이어지는지 사람처럼 마우스 하나로 눌러 보며 찍는다(창에 넣는 진짜 마우스 이벤트).
##   XDG_DATA_HOME=/tmp/hearth xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --resolution 1280x720 --fixed-fps 24 \
##     -s res://tests/hearth_film.gd -- --out=/tmp/hearth [--part=new|saved] [--pick=0..2] [--stills] [--sec=9]
## --stills = 몇 장만(영상 프레임은 안 남김). 저장은 따로 둔 폴더를 쓴다.

var _out := "/tmp/hearth"
var _part := "new"
var _pick := 0
var _stills := false
var _sec := 9.0
var _main: Node
var _n := 0
var _film := false
var _bad := 0
var _fps := 24.0      ## --fixed-fps와 같게(--fps=)
var _at := Vector2(640, 600)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--part="):
			_part = a.substr(7)
		elif a.begins_with("--pick="):
			_pick = int(a.substr(7))
		elif a.begins_with("--sec="):
			_sec = float(a.substr(6))
		elif a.begins_with("--fps="):
			_fps = float(a.substr(6))
		elif a == "--stills":
			_stills = true
	DirAccess.make_dir_recursive_absolute(_out)
	SaveStore.dir = "user://hearth_saves"
	for i in SaveStore.SLOTS:
		SaveStore.erase(i)
	_run.call_deferred()


func _run() -> void:
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("skip_warm", not "--warm" in OS.get_cmdline_user_args())
	if _part != "new":
		_fake_saves()
	root.add_child(_main)
	while _main.get("view") == null or (_main.get("view") as WorldView).graphics == null:
		await process_frame
	(_main.get("view") as WorldView).graphics.chosen = true
	while not bool(_main.get("playing")):
		await process_frame
	print("t 준비 ", Time.get_ticks_msec())
	var hud: Hud = _main.get("hud")
	_ok(hud.slots.visible and not hud.visible, "고르는 동안 다른 창·막대는 안 보임")
	if _part == "saved":
		await _saved(hud)
	elif _part == "broken":
		await _broken(hud)
	else:
		await _new(hud)
	for i in SaveStore.SLOTS:
		SaveStore.erase(i)
	print("끝 · 어긋남 %d · %d장 · %d ms" % [_bad, _n, Time.get_ticks_msec()])
	quit(1 if _bad > 0 else 0)


func _new(hud: Hud) -> void:
	var w: World = _main.get("world")
	_film = not _stills
	await _wait(1.6)
	await _shot("1_고르기")
	for i: int in [2, 1, 0]:
		if i != _pick:
			await _glide(hud.slots.stage.screen_rect(i).get_center(), 0.5)
			await _wait(0.45)
			if i == 1:
				await _shot("2_올림")
	await _glide(hud.slots.stage.screen_rect(_pick).get_center(), 0.5)
	await _wait(0.5)
	var spot: Vector2 = hud.slots.stage.spot(_pick)
	var cid := str(hud.slots.stage.men[_pick]["cid"])
	_click()
	await _wait(1.3)
	_ok(bool(_main.get("paused")) and hud.slots.sel == _pick, "누르면 직업 소개가 열리고 아직 시작하지 않음")
	await _shot("2_소개")
	await _press("wp:1")
	await _wait(0.3)
	await _shot("2_소개_무기")
	await _hover("sk:1")
	await _wait(0.3)
	await _shot("2_소개_기술")
	await _press("wp:0")
	await _press("go")
	for k in 6:
		await _wait(0.55)
		await _shot("3_넘어가기_%d" % k)
	while bool(_main.get("paused")):
		await _frame()
	await _wait(0.1)
	_ok(w.player.class_id == cid and Prologue.active(w) and w.map.id == Prologue.MAP, "%s로 프롤로그 시작" % cid)
	_ok(w.player.pos.distance_to(spot) < 0.05, "고른 그 자리에 서 있음")
	_ok(not (_main.get("loading") as LoadingScreen).visible, "불러오는 화면 없음")
	_ok(w.tale.crew.size() == 4 and hud.visible, "길동무 넷 · 화면 막대 보임")
	_ok(SaveStore.exists(0), "저장됨")
	await _wait(maxf(_sec - 4.0, 0.5))
	await _shot("4_시작")
	root.grab_focus()   # 창에 초점이 없으면 게임이 조작을 받지 않는다(xvfb)
	await _wait(0.3)
	print("  창 초점 ", root.has_focus())
	# 동쪽 길로 한 번 눌러 걷기
	_at = Vector2(root.size) * Vector2(0.62, 0.36)
	_move()
	Input.warp_mouse(_at)   # 게임은 땅 위 자리를 진짜 커서에서 읽는다
	await _wait(0.2)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.position = _at
	ev.global_position = _at
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(1.6)
	var ev2 := ev.duplicate() as InputEventMouseButton
	ev2.pressed = false
	Input.parse_input_event(ev2)
	await _wait(0.4)
	_ok(w.player.pos.distance_to(spot) > 1.0, "바로 걸을 수 있음")
	await _shot("5_걷기")


func _saved(hud: Hud) -> void:
	var w: World = _main.get("world")
	_film = not _stills
	await _wait(1.5)
	_ok(hud.slots.stage.men.size() == 3 and not hud.slots.fresh, "내 캐릭터 셋이 불가에")
	await _glide(hud.slots.stage.screen_rect(1).get_center(), 0.4)
	await _wait(0.5)
	await _shot("s1_내캐릭터")
	_click()
	await _wait(0.5)
	await _press("del:1")
	await _shot("s2_지우기확인")
	_ok(SaveStore.exists(1), "한 번 눌러서는 안 지워짐")
	await _press("new")
	await _wait(1.6)
	_ok(hud.slots.fresh and hud.slots.stage.men.size() == 3, "새 캐릭터 고르기")
	await _shot("s3_새캐릭터")
	await _press("west")
	await _press("back")
	await _wait(1.6)
	_ok(not hud.slots.fresh, "뒤로")
	await _glide(hud.slots.stage.screen_rect(2).get_center(), 0.4)
	await _wait(0.3)
	_click()
	await _wait(0.4)
	await _shot("s4_고름")
	_ok(hud.slots.visible and bool(_main.get("paused")), "한 번 눌러서는 이어지지 않음")
	await _press("go")
	await _wait(0.9)
	await _shot("s4_이어하기")
	while hud.slots.visible or not bool(_main.get("playing")):
		await _frame()
	await _wait(0.6)
	_ok(w.save_name == "셋째" and hud.visible and w.map.id == w.data.str_of("world.start_map"), "셋째로 야영지에서 이어 함")
	await _shot("s5_야영지")


## 저장 셋을 만들어 둔다(직업마다 하나).
## 둘째 칸을 읽을 수 없을 때: 안 고르면 「캐릭터 삭제」가 없고, 칸 비우기는 두 번 눌러야 하며 파일을 남긴다.
func _broken(hud: Hud) -> void:
	await _wait(1.5)
	var keys := func() -> Array: return (hud.slots.get("_buttons") as Array).map(func(b: Array) -> String: return str(b[1]))
	_ok(not (keys.call() as Array).any(func(k: String) -> bool: return k.begins_with("del:")), "안 고르면 캐릭터 삭제가 없음")
	await _shot("b1_안고름")
	await _glide(hud.slots.stage.screen_rect(0).get_center(), 0.4)
	await _wait(0.3)
	_click()
	await _wait(0.5)
	_ok("del:0" in keys.call(), "고르면 그 캐릭터의 삭제")
	await _shot("b2_고름")


func _fake_saves() -> void:
	var d := GameData.load_default()
	var names := ["첫째", "둘째", "셋째"]
	for i in 3:
		var w := World.new(d, 1)
		w.set_class(str(d.class_ids()[i]))
		w.save_name = names[i]
		w.player.growth.set_open_all(false)
		w.player.set_level(4 + i * 9, 0.0)
		SaveStore.write(i, SaveStore.pack(w, "시험", 0, w.map.name))
	d.class_id = str(d.class_ids()[0])
	if _part == "broken":
		for q: String in ["", ".bak"]:
			var f := FileAccess.open(SaveStore.path(1) + q, FileAccess.WRITE)
			f.store_string("{깨짐")
			f.close()


func _press(key: String) -> void:
	if await _hover(key):
		_click()
	await _wait(0.2)


func _hover(key: String) -> bool:
	var slots: CharacterSlots = (_main.get("hud") as Hud).slots
	for b: Array in slots.get("_buttons"):
		if str(b[1]) == key:
			await _glide((b[0] as Rect2).get_center(), 0.35)
			return true
	_ok(false, "단추 %s" % key)
	return false


func _glide(to: Vector2, sec: float) -> void:
	to = root.get_final_transform() * to
	var from := _at
	var n := maxi(int(sec * _fps), 2)
	for i in n:
		_at = from.lerp(to, smoothstep(0.0, 1.0, float(i + 1) / n))
		_move()
		await _frame()


func _move() -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = _at
	ev.global_position = _at
	Input.parse_input_event(ev)


func _click() -> void:
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = _at
		ev.global_position = _at
		ev.pressed = down
		Input.parse_input_event(ev)


func _wait(sec: float) -> void:
	for i in int(sec * _fps):
		await _frame()


func _frame() -> void:
	await process_frame
	if _film:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/f_%04d.jpg" % [_out, _n], 0.92)
		_n += 1


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, name], 0.93)
	print("찍음 ", name, " ", Time.get_ticks_msec())


func _ok(good: bool, what: String) -> void:
	print("  %s %s" % ["맞음" if good else "어긋남!", what])
	if not good:
		_bad += 1
