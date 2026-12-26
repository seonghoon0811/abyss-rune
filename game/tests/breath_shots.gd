extends SceneTree
## 숨등 캡처(g1.3.274): 칸(가득·절반·바닥) · 처치한 빛이 날아와 담김 · 붓는 순간 · 짐 창 · 툴팁.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --fixed-fps 60 \
##     --resolution 1600x900 -s res://tests/breath_shots.gd -- --out=/tmp/breath [--class=hunter]

var _out := "/tmp/breath"
var _cls := ""
var _main: Node
var _w: World


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--class="):
			_cls = a.substr(8)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	World.spawn_default = false
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	_main.set("skip_warm", true)   # 셰이더 미리 그리기 건너뜀(소프트웨어 그리기에서 5분)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	_w = _main.get("world")
	if _cls != "":
		_w.set_class(_cls)
	await _frames(60)
	var pl := _w.player
	await _shot("1_full")
	# 셋을 쓰러뜨림 → 빛이 날아옴
	pl.light = pl.light_cap * 0.35
	pl.hp = pl.hp_max * 0.3
	await _frames(50)
	var ahead := Vector2(1, 1).normalized()
	var foes: Array[Enemy] = []
	for k in 5:
		foes.append(_w.add_enemy("husk", pl.pos + ahead.rotated(k * 0.5 - 1.0) * 4.2))
	await _frames(12)
	for k in 5:
		foes[k].rank = "elite" if k == 2 else ""
		foes[k].hp = 0.0
		foes[k].state = Enemy.State.DEAD
		_w._on_kill(foes[k], ahead)
	for i in 5:
		await _frames(9)
		await _shot("2_gain_%d" % i)
	await _frames(40)
	pl.hp = pl.hp_max * 0.3
	pl.pour()
	for i in 16:   # 붓는 0.75초를 3장면마다(빛줄기가 어떻게 내려오는지 이어 봄)
		await _frames(2)
		await _shot("3_pour_%02d" % i)
	pl.light = 6.0
	await _frames(70)
	await _shot("4_low")
	quit()


func _frames(n: int) -> void:
	root.disable_3d = true   # 사이 프레임은 3D를 안 그림(빠르게)
	for i in n:
		await process_frame
	root.disable_3d = false
	await process_frame


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_out + "/" + n + ".jpg", 0.93)
	print("찍음 ", n)
