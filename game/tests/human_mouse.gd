extends RefCounted
## 진짜 마우스·키보드로 노는 사람 손(g1.3.398): 켜진 게임(main.tscn)의 InputRouter에 실제 입력 이벤트를 넣는다.
## override_cmd를 쓰지 않으므로 커서 밑 적 고르기·창과 입력 섞임·쥔 단추 같은 입력 쪽 문제까지 사람과 똑같이 겪는다.
##   const Mouse := preload("res://tests/human_mouse.gd")
##   var m := Mouse.new(main, seed)            # main = 켜진 main.tscn. 그림에 손 자리와 누름을 그려 준다(m.mark.visible = false로 끔)
## 두 가지로 쓴다(장마다 한 번 부르고 process_frame을 기다린다)
##  1) 봇: m.drive(want, dt)                   want = 하고 싶은 것(PlayerCmd). 손은 tests/human_hand.gd와 같은 빠르기.
##  2) 차례: m.queue([["move", 3, 0], ["wait", 0.4], ["attack", 적 id, 1.2], ["key", "skill_q"], ["wait", 0.2], ["move", -2, 1], ["key", "dash"], ["drag", 4, 2, 0.8]])
##     while m.play(dt): await process_frame   한 줄씩 차례로. move·drag 자리는 줄이 시작될 때의 주인공 기준 미터, drag = 꾹 누른 채 끌기,
##     attack의 셋째 = 누르고 있는 시간(0이면 딸깍 한 번). 줄 사이는 gap(초)만큼 쉰다.

const Hand := preload("res://tests/human_hand.gd")

class Mark extends Control:
	var at := Vector2.ZERO
	var rings: Array = []   # [자리, 지난 시간, 색]
	var held := ""
	var keys: Array = []    # [글자, 남은 시간]

	func _draw() -> void:
		for r: Array in rings:
			var c: Color = r[2]
			c.a = 1.0 - float(r[1]) / 0.35
			draw_arc(r[0], 8.0 + 60.0 * float(r[1]), 0.0, TAU, 32, c, 3.0, true)
		var pts := PackedVector2Array([at, at + Vector2(0, 22), at + Vector2(6, 17), at + Vector2(15, 16)])
		draw_colored_polygon(pts, Color(1, 0.55, 0.35) if held == "attack" else (Color(0.5, 0.85, 1) if held == "move" else Color.WHITE))
		pts.append(at)
		draw_polyline(pts, Color.BLACK, 1.5, true)
		for i in keys.size():
			draw_string(ThemeDB.fallback_font, at + Vector2(20, 8 + 20 * i), str(keys[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.95, 0.6))

var hand: Hand
var mark := Mark.new()
var gap := Vector2(0.15, 0.4)     ## 차례의 줄 사이 쉬는 시간(가장 짧게, 가장 길게)
var log_rows: PackedStringArray = ["t,x,y,act,held,cursor_x,cursor_y,got_x,got_y,keys"]   ## 장마다 한 줄(발 기록과 맞춰 보는 용)

var _main: Node
var _rig: CameraRig
var _w: World
var _win: Window
var _btn := ""          # 지금 진짜로 눌린 마우스 단추
var _up: Dictionary = {} # 눌린 키 → 뗄 때까지
var _lift := 0.0
var _off := Vector2.ZERO
var _t := 0.0
var _steps: Array = []
var _i := 0
var _step_t := -1.0
var _fresh := true
var _wait := 0.0
var _spot := Vector2.ZERO
var _rng := RandomNumberGenerator.new()


func _init(main: Node, seed_value := 1) -> void:
	_main = main
	_rig = main.get("rig")
	_w = main.get("world")
	_win = main.get_window()
	hand = Hand.new(seed_value)
	_rng.seed = seed_value + 501
	(main.get("router") as InputRouter).override_cmd = null
	var layer := CanvasLayer.new()
	layer.layer = 120
	main.add_child(layer)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(mark)


## 하고 싶은 것 → 손 → 진짜 입력.
func drive(want: PlayerCmd, dt: float) -> void:
	_w = _main.get("world")
	_feed(hand.act(_w, want, dt), dt)


func queue(steps: Array) -> void:
	_steps = steps
	_i = 0
	_step_t = -1.0
	_wait = 0.0


## 적어 둔 차례를 한 장만큼 한다. 다 했으면 false.
func play(dt: float) -> bool:
	_w = _main.get("world")
	var cmd := PlayerCmd.new()
	cmd.cursor = _spot if _spot != Vector2.ZERO else _w.player.pos + Vector2(2, 0)
	if _i >= _steps.size():
		_feed(hand.raw(_w, cmd, dt), dt)
		return false
	var s: Array = _steps[_i]
	var kind := str(s[0])
	if _wait > 0.0:
		_wait -= dt
		_feed(hand.raw(_w, cmd, dt), dt)
		return true
	if _step_t < 0.0:
		_step_t = 0.0
		_fresh = true
		if kind in ["move", "drag", "aim"]:
			_spot = _w.player.pos + Vector2(float(s[1]), float(s[2]))
			hand.point(_spot)
	var over := false
	if kind == "equip":   # [칸, 기술 id] 스킬 창에서 끼우는 셈(기술 이어 찍기)
		if _w.player.act == Player.Act.SKILL:   # 앞 기술의 몸짓이 남아 있으면 끝날 때까지 기다렸다 끼운다(기술 중에는 못 바꿈)
			_feed(hand.raw(_w, cmd, dt), dt)
			return true
		if not _w.player.equip_skill(StringName(str(s[1])), str(s[2])):
			print("못 끼움 ", s)
		_w.player.skill_cd[StringName(str(s[1]))] = 0.0   # 같은 칸에 여러 기술을 이어 찍을 때 앞 기술의 대기를 물려받지 않게
		over = true
	elif kind == "far":   # 마지막으로 누른 데서 지금 얼마나 먼가
		print("누른 데서 %.1fm" % _spot.distance_to(_w.player.pos))
		over = true
	elif kind == "aim":   # 누르지 않고 커서만 옮긴다(기술을 겨눌 때)
		over = hand.there()
	elif kind == "wait":
		_step_t += dt
		over = _step_t >= float(s[1])
	elif kind == "key":
		cmd.presses[StringName(str(s[1]))] = true
		over = true
	else:
		if kind == "attack":
			var e := _w.enemy_by_id(int(s[1]))
			if e == null or not e.targetable():
				over = true
			else:
				_spot = e.pos
				hand.follow(_spot, _fresh)   # 처음 한 번만 새로 겨눈다(매 장 다시 겨누면 영영 닿지 못한다)
				_fresh = false
				cmd.target_id = e.id
		if not over and hand.there():
			if kind == "attack":
				cmd.attack_held = true
			else:
				cmd.move_held = true
			_step_t += dt
			over = _step_t > maxf(float(s[2]) if kind == "attack" and s.size() > 2 else (float(s[3]) if kind == "drag" else 0.0), 0.08)
	_feed(hand.raw(_w, cmd, dt), dt)
	if over:
		_i += 1
		_step_t = -1.0
		_wait = 0.0 if kind == "wait" else _rng.randf_range(gap.x, gap.y)
	return true


func _feed(out: PlayerCmd, dt: float) -> void:
	_t += dt
	if not _win.has_focus():
		_win.grab_focus()
	# 적을 겨눌 땐 발밑이 아니라 몸통을 가리킨다(사람은 보이는 몸을 누른다)
	var e := _w.enemy_by_id(out.target_id) if out.target_id >= 0 else null
	_lift = move_toward(_lift, 0.9 if e != null else 0.0, dt * 6.0)
	var px := _rig.camera.unproject_position(Vector3(out.cursor.x, _lift, out.cursor.y))
	px = px.clamp(Vector2(4, 4), _win.get_visible_rect().size - Vector2(4, 4))
	Input.warp_mouse(_win.get_final_transform() * px + _off)
	# 창 관리자가 없는 가상 화면은 창 자리를 잘못 알아 커서가 통째로 밀린다(12-23, 160×90) → 어긋난 만큼 되민다
	var slip := _win.get_final_transform() * (px - _win.get_mouse_position())
	if slip.length() > 3.0:
		_off += slip
		Input.warp_mouse(_win.get_final_transform() * px + _off)
	var mm := InputEventMouseMotion.new()
	mm.position = _win.get_final_transform() * px
	mm.global_position = mm.position
	Input.parse_input_event(mm)
	var b := "attack" if out.attack_held else ("move" if out.move_held else "")
	if b != _btn:
		if _btn != "":
			_click(_btn, false, mm.position)
		if b != "":
			_click(b, true, mm.position)
			mark.rings.append([px, 0.0, Color(1, 0.55, 0.35) if b == "attack" else Color(0.5, 0.85, 1)])
		_btn = b
	for k: StringName in out.presses:
		_press(k, true)
		_up[k] = 0.09
		mark.keys.append([OS.get_keycode_string(_code(k)), 0.5])
	for k: StringName in _up.keys():
		_up[k] = float(_up[k]) - dt
		if float(_up[k]) <= 0.0 and not out.holds.has(k):
			_press(k, false)
			_up.erase(k)
	Input.flush_buffered_events()
	var got: Vector2 = (_main.get("router") as InputRouter).get("_last_cursor")   # 게임이 바로 앞 장에 받은 자리(손의 자리와 어긋나면 입력 쪽 문제)
	var p := _w.player
	log_rows.append("%.3f,%.3f,%.3f,%s,%s,%.2f,%.2f,%.2f,%.2f,%s" % [_t, p.pos.x, p.pos.y, p.act, _btn, out.cursor.x, out.cursor.y, got.x, got.y, " ".join(out.presses.keys())])
	mark.at = px
	mark.held = _btn
	for r: Array in mark.rings:
		r[1] = float(r[1]) + dt
	mark.rings = mark.rings.filter(func(r: Array) -> bool: return float(r[1]) < 0.35)
	for r: Array in mark.keys:
		r[1] = float(r[1]) - dt
	mark.keys = mark.keys.filter(func(r: Array) -> bool: return float(r[1]) > 0.0)
	mark.queue_redraw()


func _click(b: String, down: bool, at: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT if b == "attack" else MOUSE_BUTTON_RIGHT
	ev.pressed = down
	ev.position = at
	ev.global_position = at
	Input.parse_input_event(ev)


func _code(action: StringName) -> Key:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			return (ev as InputEventKey).physical_keycode
	return KEY_NONE


func _press(action: StringName, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = _code(action)
	ev.pressed = down
	Input.parse_input_event(ev)
