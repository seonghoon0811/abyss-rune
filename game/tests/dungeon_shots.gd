extends SceneTree
## 던전만 캡처(shots.gd의 05~08 + 벽 밑 두 장). 화면 캡처 시험. 실제 게임 장면을 띄워 정해진 곳으로 옮기거나 걷게 하고 PNG로 저장한다.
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
		elif arg.begins_with("--seed="):
			_seed = arg.substr(7).to_int()
		elif arg == "--pillar":
			_pillar = true
		elif arg.begins_with("--only="):
			_only = arg.substr(7)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


var _seed := -1         # --seed=N: 던전 시드를 정해 찍는다(같은 시드 = 같은 던전)
var _pillar := false   # --pillar: 대회랑 가운데 납골 기둥(둥근 대회랑)이 나오는 시드를 찾아 그 둘레만 찍는다(g1.3.12)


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
	var world: World = _main.get("world")
	if _seed >= 0:
		world.data.set_map_seed(_seed)
	if _pillar:
		for sd in range(1, 400):
			world.data.set_map_seed(sd)
			var big := false
			for b: MapShape in world.data.map("dungeon_01").blocks:
				if b.look == "pillar" and b.r > 1.6:
					big = true
			if big:
				print("납골 기둥 시드 ", sd)
				break
	world.load_map("dungeon_01")
	await _frames(4)
	var waited := 0
	while (world.map.id != "dungeon_01" or not bool(_main.get("playing"))) and waited < 600:
		await _frames(1)
		waited += 1   # 던전은 처음 들어갈 때 불러오는 화면 뒤에서 짓는다(g1.1.10)
	# 던전은 판 시드로 지어지므로 좌표 대신 방 위치(구역 모양 가운데)를 찾아 선다
	var dm := world.map
	if _pillar:
		for b: MapShape in dm.blocks:
			if b.look == "pillar" and b.r > 1.6:
				var cam := Vector2(1, 1).normalized()
				await _place(b.center + cam * (b.r + 3.5), b.center)
				await _shot("11_great_pillar")
				await _place(b.center + cam.rotated(1.4) * (b.r + 3.0), b.center)
				await _shot("11b_great_pillar_side")
				await _place(b.center - cam * (b.r + 2.2), b.center)
				await _shot("11c_great_pillar_behind")
		quit(0)
		return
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
	for lm: Dictionary in dm.landmarks:
		if str(lm.get("look", "")) == "altar":
			var at := Vector2(float(lm["at"][0]), float(lm["at"][1]))
			await _place(at + Vector2(3.2, 3.2), at)   # 화면 아래 = 지도 (+1, +1) → 제단이 주인공 위쪽에 보인다
			await _shot("10_boss_altar")
	var far := dm.spawn
	for s in dm.areas:
		if s.bbox.get_center().distance_to(dm.spawn) > far.distance_to(dm.spawn) and s.id.contains("room"):
			far = s.bbox.get_center()
	await _place(far, far + Vector2(5, -5))
	await _shot("09_dungeon_room")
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
