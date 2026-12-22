extends SceneTree
## 적 공격 예고 촬영(g1.3.215~): 보스 기술 하나씩을 실제 게임에서 처음부터 쓰게 하고, 정한 순간의 화면만 찍는다.
## 그 사이 프레임은 그리지 않아 빠르다. 전후 비교는 같은 자리·같은 씨앗으로 두 판을 찍어 나란히 놓는다.
##   VK_ICD_FILENAMES=… xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver vulkan \
##     --rendering-method forward_plus --fixed-fps 60 --resolution 1280x720 -s res://tests/tele_shots.gd -- \
##     --out=/tmp/tele --set=smash:brute,bone_lances:brute --at=24,-20 --t=0.5,0.9,1.3 [--map=dungeon_01] [--film=2.0]
## --foe=네임드 id 면 그 이의 몸·기술로 찍는다(기술 id는 named.moves). --rank=named 로 순위를 바꾼다.
## --t = 기술이 시작된 뒤 초(게임 시간). --film=초 면 그동안 두 프레임마다 다 찍음(동영상용).

const MAIN_SCENE := "res://src/app/main.tscn"

var _opt := {"out": "/tmp/tele", "set": "smash:brute", "at": "", "t": "0.5,0.9,1.3", "film": "0", "map": "", "gap": "5.0", "level": "", "foe": "", "rank": "boss"}
var _main: Node
var _cmd := PlayerCmd.new()
var _world: World


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			_opt[kv[0]] = kv[1]
	DirAccess.make_dir_recursive_absolute(str(_opt["out"]))
	_run.call_deferred()


func _run() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	_draw(false)
	while not bool(_main.get("playing")):
		await process_frame
	print("시작 %.0f초" % (Time.get_ticks_msec() / 1000.0))
	(_main.get("router") as InputRouter).override_cmd = _cmd
	_world = _main.get("world")
	if str(_opt["map"]) != "":
		_world.load_map(str(_opt["map"]))
		for i in 30:   # 지도 바뀜 소식이 화면에 닿을 때까지
			await process_frame
		while not bool(_main.get("playing")):
			await process_frame
	for e in _world.enemies:
		e.state = Enemy.State.DEAD
		e.respawn = -1.0
		e.dead_t = 99.0
	var stand := _world.player.pos
	if str(_opt["at"]) != "":
		var xy := str(_opt["at"]).split(",")
		stand = Vector2(float(xy[0]), float(xy[1]))
	_world.player.hp_max = 99999.0
	_world.player.hp = 99999.0
	_world.auto_on = false
	var times: Array = Array(str(_opt["t"]).split(",")).map(func(s: String) -> float: return float(s))
	for item in str(_opt["set"]).split(","):
		var mk := item.split(":")
		await _one(mk[0], mk[1] if mk.size() > 1 else "brute", stand, times)
	quit()


func _one(id: String, kind: String, stand: Vector2, times: Array) -> void:
	var ahead := Vector2(1, 1).normalized()
	_world.player.place(stand)
	_world.player.facing = (-ahead).angle()
	_cmd.cursor = stand - ahead * 3.0
	seed(11)
	var bb := _world.data.section("boss")
	var e := _world.add_enemy(kind, stand - ahead * float(_opt["gap"]))
	if str(_opt["foe"]) != "":   # 이름 있는 이의 몸·크기·기술 그대로(--foe=beast_howler)
		var nd := _world.data.section("named")
		var foe: Dictionary = nd["foes"][str(_opt["foe"])]
		e.apply_named(str(_opt["foe"]), foe, nd["tiers"][str(foe["tier"])])
		_world.give_moves(e)
	else:
		e.apply_rank(str(_opt["rank"]), _world.data.section("spawn"), "시험 보스")
		_world.give_moves(e)
		e.set_moves(bb["moves"], [id], bb["boss_cfg"])
	e.stagger_max = 1e9
	e.hp_max = 1e6
	e.hp = 1e6
	e.wake()
	_draw(false)
	for i in 40:
		await process_frame
	e.pos = stand - ahead * float(_opt["gap"])
	e.set("_gap", 99.0)
	_world.set("_enemy_pending", [] as Array[Dictionary])
	for i in 90:   # 부르자마자 쓴 기술이 있으면 그 자국이 걷힐 때까지
		e.set("_gap", 99.0)
		await process_frame
	_world.player.place(stand)
	e.pos = stand - ahead * float(_opt["gap"])
	var md: Dictionary = e.call("_move_def", id)
	e.call("_start_move", md, _world)
	var film := float(_opt["film"])
	var last: float = film if film > 0.0 else times[times.size() - 1]
	var t := 0.0
	var k := 0
	var n := 0
	while t <= last + 0.02:
		var want := false
		if film > 0.0:
			want = n % 2 == 0
		elif k < times.size() and t >= float(times[k]):
			want = true
		_draw(want)
		if want:
			await RenderingServer.frame_post_draw
			var nm := "%s_%04d.jpg" % [id, n / 2] if film > 0.0 else "%s_%d.jpg" % [id, k]
			root.get_texture().get_image().save_jpg(str(_opt["out"]).path_join(nm), 0.92)
			k += 1
		await process_frame
		e.set("_gap", 99.0)
		t += 1.0 / 60.0
		n += 1
	_draw(false)
	_world.enemies.erase(e)
	e.state = Enemy.State.DEAD
	e.dead_t = 99.0
	e.respawn = -1.0
	_world.set("_enemy_pending", [] as Array[Dictionary])
	for i in 60:
		await process_frame
	print("찍음 %s · %.0f초" % [id, Time.get_ticks_msec() / 1000.0])


## 찍지 않는 프레임은 3D를 그리지 않는다(소프트웨어 그리기에서 한 프레임이 0.5초 넘게 걸림).
func _draw(on: bool) -> void:
	root.disable_3d = not on
