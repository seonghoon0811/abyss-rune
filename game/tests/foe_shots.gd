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
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	var router: InputRouter = _main.get("router")
	router.override_cmd = _cmd
	_world = _main.get("world")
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
			await _shot("%s_%s_a" % [mid, kind])
			await _frames(95)
			_world.player.hp = _world.player.hp_max
			await _shot("%s_%s_b" % [mid, kind])
	quit()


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


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_jpg(_out.path_join(name + ".jpg"), 0.88)
	print("캡처 ", name)
