extends SceneTree
## 불빛 그림자 점검 캡처(g1.3.167, 지적 15·18): 등불 곁 여러 자리 + 같은 자리 여러 프레임(흔들림).
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver vulkan --resolution 1600x900 \
##     -s res://tests/shadow_shots.gd -- --out=/tmp/sh --map=field_01 --at="-3,-40;..." [--frames=3] [--near=0.6]
const MAIN_SCENE := "res://src/app/main.tscn"
var _out := "/tmp/sh"
var _spots: Array[Vector2] = []
var _map := ""
var _marks: Array[String] = []
var _frames := 1
var _near := 0.6
var _tag := ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--map="):
			_map = arg.substr(6)
		elif arg.begins_with("--frames="):
			_frames = int(arg.substr(9))
		elif arg.begins_with("--near="):
			_near = float(arg.substr(7))
		elif arg.begins_with("--tag="):
			_tag = arg.substr(6)
		elif arg.begins_with("--at="):
			for s: String in arg.substr(5).split(";", false):
				if s.begins_with("@"):
					_marks.append(s.substr(1))   # @표식id[,dx,dy]: 그 지도의 표식 자리에서(시드로 짓는 던전용, g1.3.181)
					_spots.append(Vector2.INF)
					continue
				var xy := s.split(",")
				_spots.append(Vector2(float(xy[0]), float(xy[1])))
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var main: Node = (load(MAIN_SCENE) as PackedScene).instantiate()
	main.set("auto_graphics", false)
	root.add_child(main)
	while not bool(main.get("playing")):
		await process_frame
	var world: World = main.get("world")
	if _map != "" and world.map.id != _map:
		world.load_map(_map)
		var waited := 0
		while (world.map.id != _map or not bool(main.get("playing"))) and waited < 600:
			await process_frame
			waited += 1
	var rig: CameraRig = main.get("rig")
	rig.set("_offset", (rig.get("_offset") as Vector3) * _near)
	var k := 0
	var mi := 0
	for p0 in _spots:
		var p := p0
		if p0 == Vector2.INF:
			var parts := _marks[mi].split(",")
			mi += 1
			for mk in world.map.markers:
				if str(mk.get("id", "")) == parts[0]:
					p = MapDef.marker_pos(mk) + (Vector2(float(parts[1]), float(parts[2])) if parts.size() == 3 else Vector2(3, 3))
			if parts[0].begins_with("zone:"):   # @zone:구역 이름(일부)[,dx,dy] — 그 구역 첫 땅 가운데(던전은 씨앗마다 자리가 달라서)
				for z: Dictionary in world.map.zones:
					if p == Vector2.INF and str(z.get("name", "")).contains(parts[0].substr(5)):
						for a: MapShape in world.map.areas:
							if a.id == str((z["areas"] as Array)[0]):
								p = a.bbox.get_center() + (Vector2(float(parts[1]), float(parts[2])) if parts.size() == 3 else Vector2.ZERO)
			if p == Vector2.INF:
				print("표식 없음 ", parts[0])
				continue
		world.player.place(p)
		for i in 40:
			await process_frame
		for f in _frames:
			for i in 7:
				await process_frame
			await RenderingServer.frame_post_draw
			var path := _out.path_join("%s%02d_%d.png" % [_tag, k, f])
			root.get_texture().get_image().save_png(path)
			print("캡처 ", path)
		k += 1
	quit(0)
