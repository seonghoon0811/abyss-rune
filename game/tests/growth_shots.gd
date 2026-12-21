extends SceneTree
## 캐릭터 슬롯·성장 화면 캡처(g1.3.13x): 사람이 켤 때의 흐름을 그대로 밟는다 —
## 캐릭터 고르기(찬 슬롯 하나 + 빈 슬롯) → 새 캐릭터 → 직업 고르기 → 이름 짓기 → 야영지 레벨 1(Q~F 닫힘) →
## 레벨 2(단련 점 · Q 「+」) → 스킬 창(배우기) → 레벨 3 야영지(세라의 첫 룬 · 그릇) → 캐릭터 창(능력치).
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 \
##     -s res://tests/growth_shots.gd -- --out=/tmp/growth
var _out := "/tmp/growth"
var _main: Node
var _n := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	_n += 1
	var p := "%s/%02d-%s.png" % [_out, _n, name]
	root.get_texture().get_image().save_png(p)
	print("저장 ", p)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	SaveStore.dir = "user://shot_saves"
	for i in SaveStore.SLOTS:
		SaveStore.erase(i)
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	await _wait(20)
	var world: World = _main.get("world")
	var hud: Hud = _main.get("hud")
	# 찬 슬롯 하나(시험용 길잡이 14레벨)를 먼저 만들어 둔다
	var w0 := World.new(world.data, 5, "field_01")
	w0.set_class("hunter")
	w0.save_name = "바람길의 아이"
	w0.player.set_level(14, 0.0)
	w0.player.growth.play_time = 3.0 * 3600.0 + 25.0 * 60.0
	SaveStore.write(0, SaveStore.pack(w0, "시험", 0, "잿빛 들판 · 사슬 약탈단 목책"))
	world.data.class_id = world.player.class_id   # w0이 바꾼 직업 표시를 되돌림(같은 GameData를 씀)
	_main.call("_open_slots")
	await _wait(3)
	var mv := InputEventMouseMotion.new()
	mv.position = hud.slots._card_rect(1).get_center()
	hud.slots._gui_input(mv)
	await _shot("캐릭터-고르기")
	hud.slots.create.emit(1)
	await _wait(3)
	await _shot("새-캐릭터-직업")
	hud.class_select.chosen.emit("berserker")
	await _wait(3)
	await _shot("이름-짓기")
	hud.slots.named.emit(1, "잿빛 방랑자")
	await _wait(60)
	world = _main.get("world")
	await _shot("레벨1-야영지-평타만")
	world.gain_xp(world.player.xp_next())
	await _wait(30)
	await _shot("레벨2-단련점-Q열림")
	hud.window.open("skills")
	await _wait(3)
	await _shot("스킬창-배우기")
	world.player.growth.learn(&"skill_q", world.player.skills[&"skill_q"])
	world.gain_xp(world.player.xp_next())
	await _wait(40)
	hud.window.queue_redraw()
	await _shot("레벨3-세라의-첫룬-그릇")
	hud.window.open("char")
	await _wait(3)
	await _shot("캐릭터창-능력치")
	print("슬롯 2 저장: ", SaveStore.list()[1])
	for i in SaveStore.SLOTS:
		SaveStore.erase(i)
	quit()
