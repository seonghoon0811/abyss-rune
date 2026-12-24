extends SceneTree
## 모든 창 글 잘림·겹침 찾기(12-22 성훈 님 「여긴 왜 잘려?」).
## 창 크기 여럿(설정의 창 크기 목록 + 작은 창의 UI 배율) × 창·탭 전부 × 가장 긴 이름·설명을 그려 보고,
## UiProbe가 적은 글 네모가 ① 화면 밖으로 나가는지 ② 칸(줄·카드·설명판) 밖으로 넘치는지 ③ 다른 글과 겹치는지 센다.
##   xvfb-run -a -s "-screen 0 2560x1440x24" godot --path game --rendering-driver opengl3 -s res://tests/ui_fit.gd -- [--sizes=1600x900,1280x720] [--out=/tmp/fit]
## 결과: 문제마다 한 줄 + 마지막 줄 「잘림 N · 칸 넘침 N · 겹침 N」. --out을 주면 문제가 난 화면을 찍어 둔다.

var _main: Node
var _world: World
var _hud: Hud
var _sizes: Array = [[1920, 1080], [1600, 900], [1366, 768], [1280, 720], [1024, 768], [800, 600]]
var _out := ""
var _all := false   ## --all: 문제가 없어도 모든 화면을 찍음
var _seen := {}
var _n := {"clip": 0, "box": 0, "overlap": 0}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sizes="):
			_sizes.clear()
			for s in arg.substr(8).split(","):
				_sizes.append([int(s.get_slice("x", 0)), int(s.get_slice("x", 1))])
		elif arg == "--all":
			_all = true
		elif arg.begins_with("--out="):
			_out = arg.substr(6)
			DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _run() -> void:
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	_main.set("skip_warm", true)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	await _frames(20)
	_world = _main.get("world")
	_hud = _main.get("hud")
	_world.enemies.clear()
	_fill()
	UiProbe.on = true
	for s: Array in _sizes:
		DisplayServer.window_set_size(Vector2i(int(s[0]), int(s[1])))
		root.size = Vector2i(int(s[0]), int(s[1]))
		await _frames(3)
		Display.fit_ui(root)
		await _frames(3)
		var tag := "%dx%d" % [int(s[0]), int(s[1])]
		print("— 창 %s · UI 배율 %.2f · 화면 %s" % [tag, root.content_scale_factor, str(root.get_visible_rect().size)])
		await _scan(tag)
	print("잘림 %d · 칸 넘침 %d · 겹침 %d" % [_n["clip"], _n["box"], _n["overlap"]])
	quit(0)


## 가장 긴 것까지 다 보이게: 레벨 높임 · 모두 열기 · 장비 8칸 + 짐 가득 · 기록 읽음.
func _fill() -> void:
	var pl := _world.player
	pl.set_level(40, 0.0)
	var g := pl.growth
	g.open_all = true
	var cfg: Dictionary = _world.data.balance["gear"]
	var cls: Dictionary = _world.data.balance["classes"]
	var uid := 900
	for k: String in Gear.EQUIP_KEYS:
		var slot := "ring" if k.begins_with("ring") else k
		if slot == "offhand" and g.offhand_kind == "":
			continue   # 양손 무기: 보조 칸 잠김
		g.equip[k] = Gear.roll_item(cfg, 40, "named", _world.rng, pl.class_id, cls, uid, 3, slot, 3)
		uid += 1
	while g.bag.size() < g.bag_size():
		var gr := 1 + uid % 4
		g.bag_add(Gear.roll_item(cfg, 30 + uid % 10, "named" if gr > 1 else "normal", _world.rng, pl.class_id, cls, uid, gr, "", gr))
		uid += 1
	for k in mini(g.bag.size(), 12):   # 표시가 다 보이게: 새로 주움 · 잠금 · 빛 단
		var it: Dictionary = g.bag[k * 3 % g.bag.size()]
		if k % 3 == 0:
			it["new"] = true
		elif k % 3 == 1:
			it["locked"] = true
		else:
			it["lit"] = 1 + k
	g.add_mats({"light": 99999, "dust": 9999})
	g._recount_gear()
	pl.refresh_stats()
	for m: String in ["dungeon_01"]:
		for mk in _world.data.map(m).markers_of("record"):
			_world.texts_read[m + "/" + str(mk["id"])] = true


func _scan(tag: String) -> void:
	var win := _hud.window
	# 캐릭터 · 짐(탭 셋) · 스킬(탭 넷 × 고를 수 있는 것 전부 × 굴림)
	win.open("char")
	await _look(tag, "캐릭터", win)
	win.open("bag")
	for t: Array in InfoWindow.BAG_TABS:
		win.bag_tab = str(t[0])
		await _look(tag, "짐-" + str(t[1]), win)
	win.bag_tab = "gear"
	for k: int in [0, 9, 55]:   # 칸에 올렸을 때(장비 카드 + 낀 것 비교) — 왼쪽 위·오른쪽 위·아래 칸
		await _look(tag, "짐-장비", win)
		for c: Array in win._bag_cells:
			if int(c[1]) == k:
				win._mouse = (c[0] as Rect2).get_center()
		await _look(tag, "짐-올림-%d" % k, win)
	win._mouse = Vector2(-1, -1)
	win.bag_salv = true
	for k: int in [3, 4, 9, 15, 22]:
		win._salv_pick[k] = true
	await _look(tag, "짐-여럿부수기", win)
	win.bag_salv = false
	win._salv_pick.clear()
	win.bag_filter = "armor"
	await _look(tag, "짐-거르기-방어구", win)
	win.bag_filter = "all"
	win.open("skills")
	for t: Array in InfoWindow.BOOK_TABS:
		win.book_tab = str(t[0])
		if win.book_tab == "vessel":
			for top in 3:
				win._scroll["vessel"] = top
				await _look(tag, "스킬-그릇 룬-%d" % top, win)
			continue
		for it: Dictionary in win._book_items(win.book_tab):
			win._sel[win.book_tab] = str(it["id"])
			win._scroll_to(str(it["id"]))
			await _look(tag, "스킬-%s-%s" % [str(t[1]), str(it["id"])], win)
	win.close()
	# 메뉴: 첫 화면 · 설정 탭 · 조작
	var m := _hud.menu
	m.open()
	await _look(tag, "메뉴", m)
	m.set("_page", "settings")
	for tb: String in ["screen", "combat", "bind"]:
		m.set("_tab", tb)
		await _look(tag, "메뉴-설정-" + tb, m)
	m.set("_page", "keys")
	await _look(tag, "메뉴-조작", m)
	m.set("_page", "")
	m.close()
	# 큰 지도
	_hud.world_map.toggle_full()
	await _look(tag, "지도", _hud.world_map)
	_hud.world_map.toggle_full()
	await _frames(2)
	# 대장간: 탭마다, 낀 무기를 올려 둠
	var c := _hud.craft
	for st: String in CraftWindow.STATIONS:
		c.open("durgan", st)
		for tb: Array in CraftWindow.STATIONS[st]["tabs"]:
			c._tab = str(tb[0])
			c._click("equip", "weapon", false)
			await _look(tag, "대장간-%s" % str(tb[1]), c)
		c.close()
	await _frames(2)
	# 말 걸기 시설: 행상인 물건 보기(줄 많음 → 굴림)·두르간 보관함(금고 탭 줄)
	_world.player.growth.flags["sera_gift"] = true
	var tw := _hud.talk
	for pair: Array in [["masked", "shop", "상점"], ["vault", "stash", "보관함"], ["sera", "oath", "맹세"]]:
		_world.start_talk(str(pair[0]), _world.player.pos)
		await _frames(2)
		tw.choose_label(str(pair[1]))
		await _frames(2)
		await _look(tag, "말-" + str(pair[2]), tw)
		_world.end_talk("done")
		await _frames(2)


## 한 화면을 그려 글 네모를 모아 세 가지를 잰다.
func _look(tag: String, what: String, ctl: CanvasItem) -> void:
	ctl.queue_redraw()
	await _frames(1)
	UiProbe.clear()   # 한 장면(마지막 한 번 그린 것)만 잰다
	ctl.queue_redraw()
	await _frames(1)
	var vis := Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(1.0)
	var bad := 0
	var texts: Array = UiProbe.texts.filter(func(t: Array) -> bool: return t[0] == ctl or ctl.is_ancestor_of(t[0]))
	for t: Array in texts:
		var r: Rect2 = t[1]
		if not vis.encloses(r):
			bad += _say(tag, what, "clip", "화면 밖으로 잘림 「%s」 %s" % [_short(t[2]), str(r)])
	for b: Array in UiProbe.boxes.filter(func(t: Array) -> bool: return t[0] == ctl or ctl.is_ancestor_of(t[0])):
		var br: Rect2 = (b[1] as Rect2).grow(2.0)
		for t: Array in texts:
			var r: Rect2 = t[1]
			var start := r.position + Vector2(2, r.size.y * 0.5)
			if t[0] == b[0] and br.has_point(start) and not br.encloses(r):
				bad += _say(tag, what, "box", "%s 밖으로 넘침 「%s」" % [str(b[2]), _short(t[2])])
	for i in texts.size():
		var a: Rect2 = texts[i][1]
		for j in range(i + 1, texts.size()):
			if texts[i][0] != texts[j][0] or str(texts[i][2]) == str(texts[j][2]) \
					or a.position.distance_to((texts[j][1] as Rect2).position) < 1.5:   # 같은 자리 = 그림자·다시 그림
				continue
			var o := a.intersection(texts[j][1])
			var small := minf(a.get_area(), (texts[j][1] as Rect2).get_area())
			if o.get_area() > 0.25 * small and small > 30.0:
				bad += _say(tag, what, "overlap", "겹침 「%s」 × 「%s」" % [_short(texts[i][2]), _short(texts[j][2])])
	if (bad > 0 or _all) and _out != "" and not what.begins_with("스킬-") or (bad > 0 and _out != ""):
		var img := root.get_texture().get_image()
		img.save_png("%s/%s-%s.png" % [_out, tag, what.replace("/", "_")])


func _say(tag: String, what: String, kind: String, msg: String) -> int:
	var key := what.get_slice("-", 0) + what.get_slice("-", 1) + msg   # 같은 문제는 창 크기가 달라도 한 번만 세지 않고, 크기마다 한 번
	key = tag + key
	if _seen.has(key):
		return 0
	_seen[key] = true
	_n[kind] += 1
	print("  [%s] %s · %s" % [tag, what, msg])
	return 1


func _short(s: Variant) -> String:
	var t := str(s)
	return t if t.length() <= 28 else t.substr(0, 27) + "…"
