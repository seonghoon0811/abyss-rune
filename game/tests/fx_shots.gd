extends SceneTree
## 이펙트 낱장 캡처(전후 비교용): 실제 게임에서 적 하나를 세워 진짜로 베어 맞는 순간·죽는 동안을, 또는 획득·레벨업을 찍는다.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" godot --path game \
##     --rendering-method forward_plus --fixed-fps 30 --resolution 1280x720 -s res://tests/fx_shots.gd -- --out=/tmp/fx --acts=husk,warden,level
## acts: 적 종류 이름(balance enemies) · level(레벨업) · shards(빛 조각) · rune(그릇 룬 얻음) · env:<지도 id>@x,y(그 자리 풍경)
## 결과: <out>/<act>_<번호>_<초>.png (화면 가운데를 자른 그림)

const MAIN_SCENE := "res://src/app/main.tscn"
const CROP := Vector2i(560, 480)

var _out := "/tmp/fx"
var _acts := PackedStringArray(["husk"])
var _main: Node
var _cmd := PlayerCmd.new()
var _world: World
var _stand := Vector2.ZERO
var _lvl := 2


func _initialize() -> void:
	seed(11)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--acts="):
			_acts = arg.substr(7).split(",")
		elif arg.begins_with("--lvl="):
			_lvl = arg.substr(6).to_int()
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	ShaderWarmup.skip = true
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	(_main.get("router") as InputRouter).override_cmd = _cmd
	_world = _main.get("world")
	var view: WorldView = _main.get("view")
	view.set_graphics(_lvl)
	var rig: Variant = _main.get("rig")
	if rig != null:
		rig.set("zoom", 0.72)
	(_main.get("hud") as CanvasLayer).visible = false
	for e in _world.enemies:
		e.state = Enemy.State.DEAD
		e.respawn = -1.0
		e.dead_t = 99.0
	_world.auto_on = false
	_world.player.hp_max = 99999.0
	_world.player.hp = 99999.0
	_stand = _open_spot(9.0)
	print("자리 ", _stand)
	for a in _acts:
		_world.player.place(_stand)
		_world.player.facing = Vector2(1, 0).angle()
		match a:
			"level":
				await _frames(20)
				_world.gain_xp(_world.player.growth.xp_need() * 1.01)
				await _series(a, [1, 3, 4, 5, 8, 12], Vector3(0, 1.2, 0))
			"shards":
				await _frames(20)
				_world.player.growth.add_shards(12)
				_world.events.push(&"shards_gained", {"n": 12, "pos": _stand + Vector2(4, -2), "source": "kill"})
				await _series(a, [2, 6, 7, 7, 6, 8], Vector3(1.5, 1.0, -1))
			"rune":
				await _frames(20)
				_world.events.push(&"rune_gained", {"id": "chain", "key": "chain", "name": "사슬", "desc": "", "pos": _stand})
				await _series(a, [2, 8, 10, 12, 14, 14], Vector3(0, 1.4, 0))
			_:
				await _foe(a)
		await _frames(20)
	quit()


func _foe(kind: String) -> void:
	var at := _stand + Vector2(1.75, 0)
	var e := _world.add_enemy(kind, at)
	e.hp_max = 100000.0
	e.hp = 100000.0
	e.speed_now = 0.0
	await _frames(24)
	e.pos = at
	_cmd.target_id = e.id
	_cmd.cursor = e.pos
	await _strike(e)
	await _series(kind + "_hit", [1, 1, 2, 3], Vector3(1.2, 1.0, 0))
	await _frames(24)
	e.pos = at
	e.hp = 1.0
	await _strike(e)
	await _series(kind + "_die", [2, 12, 7, 5, 6, 8, 10, 14], Vector3(1.4, 0.9, 0))


## 한 번 베고 맞는 순간까지.
func _strike(e: Enemy) -> void:
	var hp0 := e.hp
	_cmd.target_id = e.id
	_cmd.cursor = e.pos
	_cmd.attack_pressed = true
	for i in 60:
		await _frames(1)
		_cmd.attack_pressed = false
		if e.hp < hp0:
			return
	print("안 맞음 ", e.kind)


func _series(tag: String, gaps: Array, focus: Vector3) -> void:
	var f := 0
	for k in gaps.size():
		await _frames(int(gaps[k]))
		f += int(gaps[k])
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var c := Vector2i(root.get_camera_3d().unproject_position(Vector3(_stand.x, 0, _stand.y) + focus))
		var r := Rect2i((c - CROP / 2).clamp(Vector2i.ZERO, img.get_size() - CROP), CROP)
		img.get_region(r).save_png(_out.path_join("%s_%02d_%.2f.png" % [tag, k, f / 30.0]))
	print("찍음 ", tag)


func _open_spot(need: float) -> Vector2:
	var best := _world.player.pos
	var bs := -1.0
	for i in 500:
		var p := Vector2(randf_range(10, 120), randf_range(-90, 0))
		if not _world.nav.walkable(p):
			continue
		var s := need
		for k in 12:
			var d := Vector2.from_angle(TAU * k / 12.0)
			for q in range(1, int(need)):
				if not _world.nav.walkable(p + d * q):
					s = minf(s, float(q))
					break
		if s > bs:
			bs = s
			best = p
	return best


func _frames(n: int) -> void:
	for i in n:
		await process_frame
