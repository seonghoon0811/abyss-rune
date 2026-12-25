extends SceneTree
## 적 새 종류 게임 안 캡처(g1.3.129): 지도마다 정해 둔 종류 곁(9m)으로 옮겨 무리를 깨우고, 다가오고·쏘고·터지는 순간을 찍는다.
## 몸·크기·색이 실제 지도 빛·안개 속에서 어떻게 읽히는지 보는 용도(창작 칸 확인 — 이것만으로 「완료」 아님, 사람 플레이 필요).
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver vulkan --resolution 1600x900 \
##     -s res://tests/foe_shots.gd -- --out=/tmp/foes [--only=dungeon_03]
## 결과: <지도>_<종류>_a(깨움 직후) · _b(1.6초 뒤 — 다가옴·쏨·터지기 예고)

const MAIN_SCENE := "res://src/app/main.tscn"
const PLAN := [
	["monastery_01", ["lampkeeper", "lamp_husk", "husk_priest"]],
	["field_01", ["hound", "carrion_crow", "beast_alpha", "xbow", "chain_hound"]],
	["dungeon_01", ["gatekeeper", "husk_priest"]],
	["dungeon_02", ["morc"]],
	["dungeon_03", ["colossus", "warden", "drone", "resonator"]],
	["rift_01", ["rift_mother", "resonant"]],
	["rift_02", ["crystal_predator"]],
	["spring_01", ["root_mother"]],
]

## 아직 지도가 없는 지상 던전 적(수도원·외성 보루)은 들판 빈터에 무리로 세워 찍는다 — [이름, [종류(:boss), 앞으로 m, 옆으로 m]...]
const STAGE := [
	["monastery", [["lamp_husk", 4.5, -2.0], ["lamp_husk", 4.5, 2.0], ["lamp_husk", 5.5, 0.0], ["lampkeeper:boss", 8.0, 0.0]]],
	["fort", [["faceless_shield", 4.5, -1.3], ["faceless_shield", 4.5, 1.3], ["garrison_husk", 5.0, -3.2], ["garrison_husk", 5.0, 3.2],
		["garrison_archer", 7.0, -3.6], ["garrison_archer", 7.0, 3.6], ["gatebearer:boss", 8.0, 0.0]]],
]

var _out := "/tmp/foes"
var _only := ""
var _main: Node
var _cmd := PlayerCmd.new()
var _world: World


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
	_main.set("skip_warm", true)   # 소프트웨어 그리기에서 미리 그리기만 5분이 넘어 한 장도 못 찍음
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	var router: InputRouter = _main.get("router")
	router.override_cmd = _cmd
	_world = _main.get("world")
	_world.auto_on = false   # 주인공 자동 기술(날아다니는 금빛 검·룬 원)이 화면을 가리고 적을 바로 죽인다 — 적만 보이게 끈다
	for step: Array in PLAN:
		var mid: String = step[0]
		if _only != "" and not _only.split(",").has(mid):
			continue
		if _world.map.id != mid:
			_world.load_map(mid)
			await _frames(30)
			if mid == "monastery_01":
				_world.set_flag("abbey_ember")   # 오르엔은 불씨를 얻은 뒤에야 뜰에 선다
				await _frames(5)
		for kind: String in step[1]:
			var e := _find(kind)
			if e == null:
				print("없음 %s/%s" % [mid, kind])
				continue
			# 보스는 가까이(g1.3.192: 12m 떨어지면 화면 위 끝에 잘려 몸이 안 보였다)
			var d := (5.5 if e.rank == "boss" else 9.0) + float((_world.data.section("enemies")[kind] as Dictionary).get("radius", 0.5)) * (2.0 if e.rank == "boss" else 3.0)
			var stand := _free_spot(e.pos, d)
			_world.player.place(stand)
			_world.player.facing = (e.pos - stand).angle()
			_world.player.prev_facing = _world.player.facing
			_world.player.hp = _world.player.hp_max
			_world.player.iframe_t = 999.0   # g1.3.192: 보스 무리에 쓰러지면 입구로 돌아가 다음 컷이 입구에서 찍혔다
			await _frames(20)
			# g1.3.192: 지도를 막 바꾼 뒤엔 들어가는 장면이 주인공을 입구로 되돌릴 수 있다 — 자리에 없으면 다시 놓음
			for k in 6:
				if _world.player.pos.distance_to(stand) < 3.0:
					break
				print("다시 놓음 %s → %s" % [_world.player.pos, stand])
				_world.player.place(stand)
				_world.player.facing = (e.pos - stand).angle()
				await _frames(20)
			_world.wake_pack(e)
			await _frames(12)
			await _shot("%s_%s_a" % [mid, kind], e)
			await _frames(95)
			_world.player.hp = _world.player.hp_max
			await _shot("%s_%s_b" % [mid, kind], e)
	if _only == "" or _only.split(",").has("stage"):
		await _stage_all()
	quit()


func _stage_all() -> void:
	if _world.map.id != "field_01":
		_world.load_map("field_01")
		await _frames(30)
	for st: Array in STAGE:
		var spot := _quiet_spot()
		_world.player.place(spot)
		_world.player.facing = -PI * 0.5   # 화면 위쪽(-y)을 본다 — 무리가 주인공 너머에 선다
		_world.player.prev_facing = _world.player.facing
		_world.player.iframe_t = 999.0
		await _frames(20)
		var group: Array[Enemy] = []
		for m: Array in st[1]:
			var parts := String(m[0]).split(":")
			var at := spot + Vector2(float(m[2]), -float(m[1]))
			var e := _world.add_enemy(parts[0], at)
			if parts.size() > 1:
				e.apply_rank(parts[1], _world.data.section("spawn"), "")
			e.facing = PI * 0.5   # 주인공 쪽
			group.append(e)
		await _frames(10)
		for e in group:
			e.wake()
		await _frames(12)
		await _shot("stage_%s_a" % st[0], group[-1])
		await _frames(70)
		_world.player.hp = _world.player.hp_max
		await _shot("stage_%s_b" % st[0], group[-1])
		await _frames(50)
		_world.player.hp = _world.player.hp_max
		await _shot("stage_%s_c" % st[0], group[-1])
		for e in group:
			e.hp = 0.0
			e.state = Enemy.State.DEAD
		for e in group:
			_world.enemies.erase(e)
		await _frames(10)


## 야영지에서 60m 넘게 떨어지고 앞(-y) 10m가 트인 들판 빈터 — 둘레 20m 안의 들판 몹은 치운다(무리만 보이게)
func _quiet_spot() -> Vector2:
	var c: Vector2 = _world.map.spawn
	for r in range(70, 260, 10):
		for i in 24:
			var p := c + Vector2.from_angle(TAU * i / 24.0 + 0.3) * float(r)
			if not _world.nav.walkable(p) or not _world.nav.line_clear(p, p + Vector2(0, -10)):
				continue
			if not _world.nav.line_clear(p + Vector2(-4, -6), p + Vector2(4, -6)) or not _world.nav.walkable(p + Vector2(0, -8)):
				continue
			var near: Array[Enemy] = []
			for e: Enemy in _world.enemies:
				if e.pos.distance_to(p) < 20.0:
					near.append(e)
			for e in near:
				_world.enemies.erase(e)
			print("빈터 %s (치운 몹 %d)" % [p, near.size()])
			return p
	return c


func _find(kind: String) -> Enemy:
	var best: Enemy = null
	for e: Enemy in _world.enemies:
		if e.kind == kind and e.state != Enemy.State.DEAD and (best == null or e.rank == "boss"):
			best = e
	return best


func _free_spot(c: Vector2, dist: float) -> Vector2:
	for k: float in [1.0, 0.75, 0.5]:
		for i in 16:
			var p := c + Vector2.from_angle(TAU * i / 16.0 + 0.6) * dist * k
			if _world.nav.walkable(p) and _world.nav.line_clear(p, c):
				return p
	return c + Vector2(dist, 0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String, e: Enemy = null) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_jpg(_out.path_join(name + ".jpg"), 0.88)
	print("캡처 ", name)
	# 화면 좌표(주인공·대상 몸 가운데) — 모음 그림에서 둘 사이를 잘라 크게 보이게 할 때 쓴다
	var cam := root.get_camera_3d()
	if cam != null and e != null:
		var pp := _world.player.pos
		var a := cam.unproject_position(Vector3(pp.x, 0.9, pp.y))
		var b := cam.unproject_position(Vector3(e.pos.x, e.height * 0.5 + e.fly, e.pos.y))
		print("AT %s %d %d %d %d %d" % [name, int(a.x), int(a.y), int(b.x), int(b.y), int(e.state)])
