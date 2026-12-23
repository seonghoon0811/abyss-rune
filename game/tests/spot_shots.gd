extends SceneTree
## 들판 아무 자리 찍기(g1.3.8): --at=x,y;x,y;... 자리마다 주인공을 세우고 찍는다(카메라는 게임 그대로, --near로 당김).
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 \
##     -s res://tests/spot_shots.gd -- --out=/tmp/spots --at="146,-96;164,-104" [--near=1.0] [--map=field_01]

const MAIN_SCENE := "res://src/app/main.tscn"

var _out := "user://spot_shots"
var _near := 1.0
var _spots: Array[Vector2] = []
var _map := ""
var _flags: PackedStringArray = []
var _outing := 0
var _meet: PackedStringArray = []
var _main: Node
var _clear := false


var _corridors := 0
var _rooms := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg == "--clear":   # 안개·화면 글자 없이(넓은 전경으로 배치 확인 — 게임 화면이 아님)
			_clear = true
		elif arg.begins_with("--near="):
			_near = float(arg.substr(7))
		elif arg.begins_with("--flags="):   # 부탁이 풀린 뒤 모습(g1.3.201): --flags=q_s03,settled:runaway
			_flags = arg.substr(8).split(",", false)
		elif arg.begins_with("--meet="):   # 떠돌이를 한 사람씩 자기 첫 자리에 세워 찍는다(이름:자리 번호, 예 trapper:2)
			_meet = arg.substr(7).split(",", false)
		elif arg.begins_with("--outing="):   # 상단·떠돌이가 몇 번째 나들이 자리에 있나
			_outing = int(arg.substr(9))
		elif arg.begins_with("--map="):
			_map = arg.substr(6)
		elif arg.begins_with("--rooms="):   # 던전 방 가운데(입구·대회랑·보스방·방 몇) — 내부 모습 비교용
			_rooms = int(arg.substr(8))
		elif arg.begins_with("--corridors="):
			_corridors = int(arg.substr(12))
		elif arg.begins_with("--at="):
			for s: String in arg.substr(5).split(";", false):
				var xy := s.split(",")
				_spots.append(Vector2(float(xy[0]), float(xy[1])))
	DirAccess.make_dir_recursive_absolute(_out)
	World.auto_default = false   # 자동 기술 이펙트가 땅을 가리지 않게
	_run.call_deferred()


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	_main.set("skip_warm", true)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	var world: World = _main.get("world")
	if _map != "" and world.map.id != _map:
		world.load_map(_map)
		var waited := 0
		while (world.map.id != _map or not bool(_main.get("playing"))) and waited < 600:
			await process_frame
			waited += 1
	if OS.get_cmdline_user_args().has("--title"):   # 지도에 들어설 때 뜨는 큰 이름
		var hud: Node = _main.get("hud")
		for i in 60:
			await process_frame
			if (hud.get("_banner") as CanvasItem).modulate.a > 0.9:
				break
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_out.path_join("title.png"))
	for f in _flags:
		world.set_flag(f)
	for i in _outing:
		world.places.advance()
	if _outing > 0:
		print("자리: ", world.places._site)
	if _corridors > 0:   # 던전(시드마다 모양이 달라 자리를 미리 모름): 통로 가운데 자리를 고른다 — 대각선·꺾인 것 먼저
		var diag: Array[Vector2] = []
		var other: Array[Vector2] = []
		for a in world.map.areas:
			if a.kind != MapShape.Kind.PATH or not a.id.begins_with("c"):
				continue
			var d := a.pts[a.pts.size() - 1] - a.pts[0]
			var mid := a.pts[a.pts.size() / 2]
			if absf(absf(d.x) - absf(d.y)) < 0.4 * d.length() or a.pts.size() > 3:
				diag.append(mid)
			else:
				other.append(mid)
		_spots.clear()
		_spots.append_array(diag.slice(0, _corridors))
		print("통로 자리: 대각선·꺾임 %d · 곧은 %d" % [diag.size(), other.size()])
	if _rooms > 0:
		_spots.clear()
		var seen := {}
		for want: String in ["_entry_", "_hall_", "_boss_", "_room_", "_branch_", "_room_", "_room_"]:
			for a in world.map.areas:
				if a.id.contains(want) and a.id.ends_with("_0") and not seen.has(a.id) and _spots.size() < _rooms:
					seen[a.id] = true
					var c := a.center if a.kind == MapShape.Kind.CIRCLE else _centroid(a.pts)
					_spots.append(c + Vector2(2.5, 2.5))
					break
	var rig: CameraRig = _main.get("rig")
	rig.set("_offset", (rig.get("_offset") as Vector3) * _near)
	if _clear:
		for c in root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		var env: Environment = (_main.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
		env.fog_enabled = false
		env.volumetric_fog_enabled = false
	var k := 0
	for row in _meet:
		var gid := row.get_slice(":", 0)
		var si := row.get_slice(":", 1).to_int() if row.contains(":") else 0
		for other: String in world.map.groups:
			if world.places.is_wanderer(other):
				world.places._site.erase(other)
		world.places._site[gid] = si
		world.places._place()
		world.events.push(&"places_changed", {})
		var at: Vector2 = (world.map.groups[gid] as Array)[si]
		world.player.place(world.nav.nearest_walkable(at + Vector2(2.2, 1.6), 3.0))
		for i in 26:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_out.path_join("w_%s.png" % gid))
	for p in _spots:
		world.player.place(world.nav.nearest_walkable(p, 6.0) if not world.nav.walkable(p) else p)
		RenderingServer.render_loop_enabled = false   # 소프트웨어 그리기에서 기다리는 틀을 건너뛰어 빨리 찍는다
		for i in 40:
			await process_frame
		(_main.get("view") as Node).set("_zone_k", -1.0)   # 구역 공기를 바로 맞춘다(실제로는 2초쯤에 걸쳐 바뀐다)
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := _out.path_join("s%02d_%d_%d.png" % [k, roundi(p.x), roundi(p.y)])
		root.get_texture().get_image().save_png(path)
		print("캡처 ", path)
		k += 1
	quit(0)


func _centroid(pts: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for q in pts:
		c += q
	return c / maxf(1.0, float(pts.size()))
