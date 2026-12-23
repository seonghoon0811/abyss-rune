extends SceneTree
## 적은 차례대로 진짜 마우스·키를 누르는 보기(tests/human_mouse.gd의 queue·play). -- [--out=/tmp/hs --every=2]
const Mouse := preload("res://tests/human_mouse.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var m := (load("res://src/app/main.tscn") as PackedScene).instantiate()
	m.set("auto_graphics", false)
	m.set("skip_warm", true)
	root.add_child(m)
	while not bool(m.get("playing")):
		await process_frame
	var w: World = m.get("world")
	w.load_map("test_open")
	for i in 5:
		await process_frame
	while not bool(m.get("playing")):
		await process_frame
	w.player.iframe_t = 1e9
	var e := w.add_enemy("husk", w.player.pos + Vector2(6, 0))
	e.hp_max = 1e6
	e.hp = 1e6
	var h := Mouse.new(m, 5)
	h.queue([["move", 3, 0], ["wait", 0.4], ["attack", e.id, 1.2], ["key", "skill_q"], ["wait", 0.2], ["move", -2, 1], ["key", "dash"], ["drag", 4, 2, 0.8]])
	while h.play(1.0 / 30.0):
		await process_frame
	print("\n".join(h.log_rows))
	quit()
