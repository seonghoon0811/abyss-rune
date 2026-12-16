extends SceneTree
## 임시 스킬(Q·W·E·R·F, g1.3.41) 화면 캡처: 들판에 감염자 무리를 세워 두고 스킬마다 판정 순간·직후를 찍는다.
## 동작(내려찍기·회전·돌진·함성·땅 찍기)과 연출(땅 가름·고리·빛 줄)·스킬 칸(재사용 대기·룬빛 값)을 눈으로 확인하는 용도.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --fixed-fps 60 \
##     --resolution 1600x900 -s res://tests/skill_shots.gd -- --out=/tmp/skills [--at=x,y]
## 결과: s1_q_a(판정 순간) s1_q_b(직후) … s5_f_b

const MAIN_SCENE := "res://src/app/main.tscn"
const ORDER := [[&"skill_q", "s1_q"], [&"skill_w", "s2_w"], [&"skill_e", "s3_e"], [&"skill_r", "s4_r"], [&"ult", "s5_f"]]

var _out := "/tmp/skills"
var _at := Vector2.INF
var _main: Node
var _cmd := PlayerCmd.new()
var _world: World


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--at="):
			var v := arg.substr(5).split(",")
			_at = Vector2(float(v[0]), float(v[1]))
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
	var stand := _at if _at != Vector2.INF else _open_spot()
	_world.player.place(stand)
	_world.player.hp_max = 9999.0
	_world.player.hp = 9999.0
	await _frames(30)
	for spec: Array in ORDER:
		var key: StringName = spec[0]
		# 스킬마다 무리를 새로 세운다(앞 3~6m에 6마리)
		for e in _world.enemies:
			e.hp = 0.0
		var ahead := Vector2(1, 1).normalized()   # 화면 아래쪽 = 지도 (+1,+1)
		var side := Vector2(1, -1).normalized()
		var foes: Array[Enemy] = []
		for k in 6:
			var p := _world.player.pos + ahead * (3.0 + 1.3 * float(k % 3)) + side * (float(k / 3) * 2.4 - 1.2)
			if not _world.nav.walkable(p):
				continue
			var e := _world.add_enemy("husk", p)
			e.hp_max = 5000.0
			e.hp = 5000.0
			e.aggro = 0.0
			foes.append(e)
		_world.player.facing = ahead.angle()
		_world.player.rune = 100.0
		for k: StringName in _world.player.skill_cd:
			_world.player.skill_cd[k] = 0.0
		await _frames(20)
		var def: Dictionary = _world.player.skills[key]
		var hit_t := float((def["hits"] as Array)[0])
		_cmd.cursor = _world.player.pos + ahead * 5.0
		_cmd.presses[key] = true
		await _frames(1)
		_cmd.presses.clear()
		for i in 120:
			if _world.player.act == Player.Act.SKILL and _world.player.act_t >= hit_t:
				break
			await _frames(1)
		await _frames(2)
		await _shot(str(spec[1]) + "_a")
		await _frames(9)
		await _shot(str(spec[1]) + "_b")
		await _frames(50)
	quit()


## 시작 야영지 문 밖 들판 쪽: 둘레 8m가 모두 걸을 수 있는 자리.
func _open_spot() -> Vector2:
	var c := _world.player.pos
	for r in range(10, 90, 4):
		for i in 16:
			var p := c + Vector2.from_angle(TAU * i / 16.0) * float(r)
			var ok := true
			for k in 8:
				if not _world.nav.walkable(p + Vector2.from_angle(TAU * k / 8.0) * 8.0):
					ok = false
					break
			if ok:
				return p
	return c


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := _out.path_join(name + ".png")
	img.save_png(path)
	print("캡처 ", path)
