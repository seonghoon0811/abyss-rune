extends SceneTree
## 화면 캡처 시험. 실제 게임 장면을 띄워 정해진 곳으로 옮기거나 걷게 하고 PNG로 저장한다.
## 화면이 필요하다(클라우드에서는 xvfb):
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 \
##     -s res://tests/shots.gd -- --out=/tmp/shots
## 이름 하나만: -- --only=03

const MAIN_SCENE := "res://src/app/main.tscn"

var _out := "user://shots"
var _only := ""
var _main: Node
var _cmd := PlayerCmd.new()


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--only="):
			_only = arg.substr(7)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	var router: InputRouter = _main.get("router")
	while not bool(_main.get("playing")):
		await process_frame
	router = _main.get("router")
	router.override_cmd = _cmd
	await _frames(8)
	await _shot("00_start")
	# 야영지 안: 북쪽(숙소·대장간·우물) · 서쪽(기록실·모닥불) · 문 안쪽 · 문 밖에서 본 문
	await _place(Vector2(-15, -16), Vector2(-15, -22))
	await _shot("00b_camp_north")
	await _place(Vector2(-20, -9), Vector2(-24, -12))
	await _shot("00c_camp_west")
	await _place(Vector2(-3.0, -12), Vector2(3, -12))
	await _shot("00d_camp_gate_in")
	await _place(Vector2(6.5, -12), Vector2(12, -12))
	await _shot("00e_camp_gate_out")
	# 담 밖 어둠(북서 구석에서 담 너머: 검은 안개·죽은 숲·밤짐승 눈)
	await _place(Vector2(-27.5, -16.5), Vector2(-31, -20))
	await _frames(30)
	await _shot("00f_camp_dark_nw")
	if _only.begins_with("00"):
		quit()
		return

	# 우클릭 한 번으로 초소 들판을 가로질러 걷는 중
	await _place(Vector2(6.5, -12), Vector2(12, -12))
	await _walk_to(Vector2(40, -26), 40)
	await _shot("01_meadow_walk")

	# 꺼진 등불(초소 길)에 다가서면 켜진다: 불 켜짐 연출(1.2초) 뒤 + 알림 띠
	await _place(Vector2(28.5, -5.0), Vector2(27, -6.5))
	await _frames(6)
	await _shot("01b_lamp_lit")

	await _place(Vector2(90, -50), Vector2(90, -70))
	await _shot("02_wall_gate")

	await _place(Vector2(146, -92), Vector2(150, -100))
	await _shot("03_brazier")

	await _place(Vector2(54, -100), Vector2(54, -104))
	await _shot("04_named_pocket")

	# 가림 처리: 건물·탑 뒤(카메라 반대쪽)에 서면 가린 면이 플레이어 둘레만 옅어져야 한다
	await _place(Vector2(61, -17), Vector2(56, -20))
	await _shot("04b_behind_house")
	await _place(Vector2(34, -12), Vector2(30, -16))
	await _shot("04c_behind_tower")

	var world: World = _main.get("world")
	world.load_map("dungeon_01")
	await _frames(4)
	var waited := 0
	while (world.map.id != "dungeon_01" or not bool(_main.get("playing"))) and waited < 600:
		await _frames(1)
		waited += 1   # 던전은 처음 들어갈 때 불러오는 화면 뒤에서 짓는다(g1.1.10)
	# 던전은 판 시드로 지어지므로 좌표 대신 방 위치(구역 모양 가운데)를 찾아 선다
	var dm := world.map
	await _place(dm.spawn, dm.spawn + Vector2(0, -10))
	await _shot("05_dungeon_entry")
	var hall := _room_center(dm, "_hall_")
	await _place(hall + Vector2(0, 6), hall)
	await _shot("06_dungeon_hall")
	var rest := MapDef.marker_pos(dm.markers_of("rest")[0])
	var boss := rest
	for mk in dm.markers:
		if str(mk["id"]) == "boss":
			boss = MapDef.marker_pos(mk)   # 보스 표식은 type "reward"(reward = boss)
	await _place(rest + (boss - rest).normalized() * 2.4, boss)   # 모닥불은 막혀 있어 그 옆(보스방 쪽)에 선다
	await _shot("07_rest_to_boss")
	await _place(boss + Vector2(0, 8), boss)
	await _shot("08_boss_room")
	quit(0)


func _room_center(m: MapDef, tag: String) -> Vector2:
	for s in m.areas:
		if s.id.contains(tag):
			return s.bbox.get_center()
	return m.spawn


func _walk_to(p: Vector2, frames: int) -> void:
	_cmd.cursor = p
	_cmd.move_pressed = true
	await _frames(2)
	_cmd.move_pressed = false
	await _frames(frames)


func _place(p: Vector2, look_at: Vector2) -> void:
	var world: World = _main.get("world")
	world.player.place(p)
	world.player.facing = (look_at - p).angle()
	world.player.prev_facing = world.player.facing
	await _frames(6)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	if _only != "" and not name.begins_with(_only):
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := _out.path_join(name + ".png")
	img.save_png(path)
	print("캡처 ", path)
