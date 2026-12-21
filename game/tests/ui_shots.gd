extends SceneTree
## 화면 틀(UI) 캡처(g1.3.45): 시작 화면 · 싸움 중(체력 낮음·재사용 대기·강화·룬빛 모자람·네임드 대상 띠) · 멈춤 메뉴+조작표 · 큰 지도.
## 참고작 화면 구성과 나란히 놓고 비교하는 용도.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --fixed-fps 60 \
##     --resolution 1600x900 -s res://tests/ui_shots.gd -- --out=/tmp/ui
## 결과: u1_start u2_fight u3_menu u4_map(겹쳐 보는 큰 지도) u5_zoom_in u6_zoom_out(휠 입력을 실제로 넣어 확인) u7_tip_*(스킬 칸·자동 스킬 칸 툴팁) u8_win_*(캐릭터·스킬·가방 창) u9_level_up

const MAIN_SCENE := "res://src/app/main.tscn"

var _out := "/tmp/ui"
var _main: Node
var _world: World
var _hud: Hud


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	_world = _main.get("world")
	_hud = _main.get("hud")
	await _frames(90)
	await _shot("u1_start")
	print("그리기 호출(시작 화면) ", _hud.draws)

	# 싸움 중: 네임드 하나 + 감염자 둘, 체력 38%·룬빛 30, Q·W 재사용 대기(g1.3.53: 전쟁 함성 강화는 스킬에서 빠져 안 띄움)
	var p := _world.player.pos
	var ahead := Vector2(1, 1).normalized()
	var named := _world.add_enemy("husk", p + ahead * 4.0)
	named.rank = "named"
	named.name = "잿불 망자 우두머리"
	named.hp_max = 900.0
	named.hp = 520.0
	named.aggro = 0.0
	for k in 2:
		var e := _world.add_enemy("husk", p + ahead * 5.5 + Vector2(1, -1).normalized() * (float(k) * 3.0 - 1.5))
		e.aggro = 0.0
	await _frames(10)
	_world.player.hp = _world.player.hp_max * 0.38
	await _frames(4)
	_world.player.hp = _world.player.hp_max * 0.3
	_world.player.rune = 30.0
	_world.player.skill_cd[&"skill_q"] = 1.6
	_world.player.skill_cd[&"skill_w"] = 3.4
	_world.player.dash_cd_t = 1.1
	_hud.target.on_hit(named.id)
	named.hp = 300.0
	await _frames(20)
	_hud.target.on_hit(named.id)
	await _frames(2)
	await _shot("u2_fight")

	# g1.3.131 메뉴: 설정(화면·전투 보기·키) · 조작 · 확인 창
	_hud.menu.graphics_label = "그래픽 상"
	_hud.menu.open()
	_hud.menu.set("_hover", 1)
	await _frames(3)
	await _shot("u3_menu")
	_hud.menu.set("_page", "settings")
	for t: String in ["screen", "combat", "bind"]:
		_hud.menu.set("_tab", t)
		_hud.menu.queue_redraw()
		await _frames(3)
		await _shot("u3_set_" + t)
	_hud.menu.set("_capture", "skill_q")
	_hud.menu.queue_redraw()
	await _frames(3)
	await _shot("u3_set_bind_wait")
	_hud.menu.set("_capture", "")
	_hud.menu.set("_page", "keys")
	_hud.menu.queue_redraw()
	await _frames(3)
	await _shot("u3_keys")
	_hud.menu.set("_page", "")
	_hud.menu.set("_confirm", "restart")
	_hud.menu.queue_redraw()
	await _frames(3)
	await _shot("u3_confirm")
	_hud.menu.close()

	# 큰 지도: 들판 전체를 가 본 것으로 칠해 겹쳐 보기 모습을 본다
	var b := _world.map.bounds
	var y := b.position.y
	while y < b.end.y:
		var x := b.position.x
		while x < b.end.x:
			_hud.minimap.call("_reveal", Vector2(x, y))
			x += 20.0
		y += 20.0
	_hud.world_map.toggle()
	await _frames(20)
	await _shot("u4_map")
	_hud.world_map.toggle()

	# 휠: 실제 입력 이벤트로 넣는다(키 배치 → main → 카메라까지 이어졌는지)
	var rig: CameraRig = _main.get("rig")
	for i in 8:
		_wheel(MOUSE_BUTTON_WHEEL_UP)
		await _frames(2)
	await _frames(40)
	print("확대 배율 ", rig.zoom)
	await _shot("u5_zoom_in")
	for i in 12:
		_wheel(MOUSE_BUTTON_WHEEL_DOWN)
		await _frames(2)
	await _frames(40)
	print("축소 배율 ", rig.zoom)
	await _shot("u6_zoom_out")

	# 툴팁: 마우스를 칸 위에 올린다(실제 마우스 움직임 입력)
	for kind: String in ["skill_q", "skill_w", "skill_e", "skill_r", "ult", "slash", "flask", "auto_blades", "auto_wave"]:
		var r: Rect2 = _hud.bar.auto_rect(kind.substr(5)) if kind.begins_with("auto_") else _hud.bar.slot_rect(kind)
		var at := _hud.bar.get_global_transform() * r.get_center()
		Input.warp_mouse(at)
		var mv := InputEventMouseMotion.new()
		mv.position = at
		mv.global_position = at
		Input.parse_input_event(mv)
		await _frames(12)
		await _shot("u7_tip_" + kind)

	# 경험치·레벨 + 메뉴 창(g1.3.49)
	Input.warp_mouse(Vector2(800, 300))
	var mv2 := InputEventMouseMotion.new()
	mv2.position = Vector2(800, 300)
	mv2.global_position = mv2.position
	Input.parse_input_event(mv2)
	_world.player.add_xp(_world.player.xp_next() * 0.97)
	await _frames(30)
	for k2: String in ["char", "skills", "bag"]:
		_hud.window.open(k2)
		_hud.dock.set_hover(["char", "bag", "skills"].find(k2))
		await _frames(6)
		await _shot("u8_win_" + k2)
	# g1.3.133: 캐릭터 창 풍선(무기 = 룬 그릇 칸 · 투구 칸) · 짐 창 탭(룬 · 기록 — 읽은 기록 둘을 넣어 봄)
	_hud.window.open("char")
	await _frames(4)
	for hv: Array in [["u8_char_tip_weapon", Vector2(64, 446)], ["u8_char_tip_helm", Vector2(64, 160)]]:
		_hud.window.set("_mouse", hv[1])
		_hud.window.queue_redraw()
		await _frames(3)
		await _shot(str(hv[0]))
	var recs := _world.data.map("dungeon_01").markers_of("record")
	for i in mini(2, recs.size()):
		_world.records_read["dungeon_01/" + str(recs[i]["id"])] = true
	_hud.window.open("bag")
	_hud.window.set("_mouse", Vector2(-1, -1))
	for tab: String in ["rune", "record"]:
		_hud.window.bag_tab = tab
		await _frames(3)
		await _shot("u8_bag_" + tab)
	_hud.window.bag_tab = "gear"
	_hud.window.close()
	_hud.dock.set_hover(-1)
	var lv := _world.player.level
	_world.call("_on_kill", _world.add_enemy("husk", _world.player.pos + Vector2(30, 30)), Vector2.RIGHT)
	await _frames(14)
	print("레벨 ", lv, " → ", _world.player.level)
	await _shot("u9_level_up")
	quit()


func _wheel(button: MouseButton) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.position = Vector2(1100, 300)
		ev.global_position = ev.position
		Input.parse_input_event(ev)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := _out.path_join(name + ".png")
	img.save_png(path)
	print("캡처 ", path)
