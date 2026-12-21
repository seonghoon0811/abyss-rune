extends SceneTree
## 보이지 않는 벽 캡처(g1.3.120): 게임 화면 그대로 찍고, 같은 자리를 '못 가는 칸 = 빨강 판'을 땅에 깔아 한 번 더 찍는다.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --fixed-fps 60 \
##     --resolution 1600x900 -s res://tests/wall_shots.gd -- --out=/tmp/ws --map=field_01 --at=-10,34;7,-95
## 빨강 판은 소품에 가려진다(깊이 검사) → 화면에 빨강이 보이는 곳 = 맨땅인데 못 가는 곳.

const MAIN_SCENE := "res://src/app/main.tscn"

var _out := "/tmp/ws"
var _map := "field_01"
var _ats: Array[Vector2] = []
var _looks := PackedStringArray()   ## --looks=coffin,pillar → 그 막힘 앞에서 하나씩
var _plain := false   ## --plain: 빨강 판 없이 HUD·적 그대로 한 장씩(작은 지도·출구 표시 확인용)
var _main: Node
var _world: World


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--map="):
			_map = arg.substr(6)
		elif arg == "--plain":
			_plain = true
		elif arg.begins_with("--looks="):
			_looks = arg.substr(8).split(",")
		elif arg.begins_with("--at="):
			for s in arg.substr(5).split(";"):
				var xy := s.split(",")
				_ats.append(Vector2(float(xy[0]), float(xy[1])))
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	World.spawn_default = _plain
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	_world = _main.get("world")
	if not _plain:
		_world.spawn_enabled = false
		_world.enemies.clear()
	if _world.map.id != _map:
		_world.load_map(_map)
		if not _plain:
			_world.enemies.clear()
	await _frames(30)
	for lk in _looks:
		for b in _world.map.blocks:
			if b.look == lk:
				_ats.append(b.bbox.get_center() + Vector2(1.5, 2.5))
				break
	var hud: CanvasLayer = _main.get("hud")
	for i in _ats.size():
		var p := _world.nav.nearest_walkable(_ats[i], 8.0)
		if p == Vector2.INF:
			p = _ats[i]
		_world.player.place(p)
		if _plain:
			await _frames(40)
			await _shot("%s_%d_%d_plain" % [_map, roundi(_ats[i].x), roundi(_ats[i].y)])
			continue
		_world.enemies.clear()
		await _frames(40)
		hud.visible = false
		await _shot("%s_%d_%d_a" % [_map, roundi(_ats[i].x), roundi(_ats[i].y)])
		var ov := _overlay(p)
		await _frames(3)
		await _shot("%s_%d_%d_b" % [_map, roundi(_ats[i].x), roundi(_ats[i].y)])
		ov.queue_free()
		hud.visible = true
	quit()


func _overlay(p: Vector2) -> Node3D:
	var n := _world.nav
	var wv: WorldView = _main.get("view")
	var terrain: FieldTerrain = wv.map_view.terrain
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	var quad := QuadMesh.new()
	quad.size = Vector2(n.cell, n.cell) * 0.92
	quad.orientation = PlaneMesh.FACE_Y
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	var xfs: Array[Transform3D] = []
	var cols: Array[Color] = []
	var c0 := n.cell_of(p)
	var k := ceili(16.0 / n.cell)
	for y in range(c0.y - k, c0.y + k):
		for x in range(c0.x - k, c0.x + k):
			var c := Vector2i(x, y)
			if not n.in_grid(c):
				continue
			var i := y * n.w + x
			if n.walk[i] == 1:
				continue
			var q := n.center_of(c)
			var gy := terrain.height_at(q) if terrain != null else 0.0
			xfs.append(Transform3D(Basis(), Vector3(q.x, gy + 0.06, q.y)))
			cols.append(Color(1, 0.1, 0.05, 0.55) if n.raw[i] == 1 else Color(1, 0.55, 0.0, 0.45))
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_color(i, cols[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wv.add_child(mi)
	return mi


func _frames(k: int) -> void:
	for i in k:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_jpg("%s/%s.jpg" % [_out, name], 0.85)
	print("캡처 ", name)
