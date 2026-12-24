class_name GameMenu
extends Control
## Esc 메뉴(일시 정지) — g1.3.131 다시 지음(7단계 UI·UX 기준서 9·10장).
## 왼쪽 세로 메뉴 판: 이어 하기 · 설정 · 조작 · 야영지로 돌아가기 · 처음부터 · 게임 끝내기.
## 고른 항목 창(설정·조작)은 오른쪽에 붙는다. 바탕 장면은 잿빛으로 가라앉힘(채도 0 + 어둡게).
## 설정 = 화면 · 전투 보기 · 키(키 바꾸기 + 기본으로). 실제로 작동하는 것만 둔다. 조작표는 박아 둔 글이 아니라
## 지금 키 배치(InputMap)와 스킬 이름(balance → ActionBar.tip_info)에서 읽는다 — 스킬 이름이 바뀌면 같이 바뀜.
## 되돌릴 수 없는 일(처음부터·게임 끝내기)은 확인 창(붉은 테 단추).
## g1.3.172·173(QA 7·15): 「직업 변경」 줄(PR #2 직업 고르기 — 야영지에서만) · 설정 › 화면에 「화면」(창 / 전체 화면)·「창 크기」(모니터 크기 ~ 640×480, Display).
## 그래픽 단계 ◀ ▶는 양쪽으로(전에는 ◀도 다음 단계) — main이 last_step으로 읽는다.
## 12-23 성훈 님 카드 「가 룬 고리」: 첫 화면은 룬 돌판 열두 개가 같은 간격으로 둘러싼 고리(캐릭터 호박·모험 청록·도감 보라).
## 마우스를 올린 돌은 제 빛깔로 켜지고 가운데에 이름과 한 줄. 돌을 누르면 메뉴가 닫히고 그 창이 열린다(chosen "open:<id>").
## 아래 줄 = 이어 하기 · 환경 설정 · 조작 · 직업 변경 · 야영지로 · 처음 화면으로 · 게임 끝내기. 「너무 어둡다」(12-23) → 바탕은 흐리게만, 어둡게 누르지 않음.
## 돌판 그림 = tools/ui/menu_rune/slab.py(블렌더), assets/ui/menu_rune/<id>_on·_off.png.

signal chosen(action: String)

## 0번(이어 하기) = 가장 크게 강조(QA 12·13)
const ITEMS := [["resume", "이어 하기"], ["settings", "환경 설정"], ["keys", "조작"], ["class", "직업 변경"], ["recall", "야영지로"],
	["restart", "처음 화면으로"], ["quit", "게임 끝내기"]]
## 룬 고리: [id, 이름, 키 동작(없으면 ""), 묶음 0 캐릭터 · 1 모험 · 2 도감, 한 줄]. 각도는 RING_ANG(도, 0 = 오른쪽, 시계 방향).
const RING := [
	["char_info", "캐릭터 정보", "char_panel", 0, "능력치와 차림을 한눈에"],
	["gear", "장비 · 소지품", "bag", 0, "입은 장비와 소지품"],
	["skill", "스킬", "skill_panel", 0, "기술 고르기와 랭크"],
	["lantern", "등불", "", 0, "모은 룬으로 등불 켜기"],
	["oath", "맹세", "", 0, "맹세와 그 대가"],
	["worldmap", "월드맵", "big_map", 1, "지상과 지하 지도"],
	["quest", "퀘스트 일지", "", 1, "받은 일과 할 일"],
	["record", "기록", "", 1, "찾아낸 옛 기록"],
	["depth", "대심연 깊이", "", 1, "대심연에서 내려간 깊이"],
	["foes", "적 · 보스", "", 2, "만난 적과 보스"],
	["relic", "유물 · 장비", "", 2, "찾은 유물과 장비"],
	["rubbing", "탁본 모음", "", 2, "비석에서 뜬 탁본"],
]
const RING_ANG := [240.0, 210.0, 180.0, 150.0, 120.0, 270.0, 300.0, 330.0, 0.0, 30.0, 60.0, 90.0]
const GROUPS := [["캐릭터", 195.0, Color(1.0, 0.62, 0.25)], ["모험", 315.0, Color(0.3, 0.95, 0.78)], ["도감", 45.0, Color(0.72, 0.5, 1.0)]]
const SILVER := Color(0.93, 0.91, 0.87)
const LABEL := Color(0.86, 0.81, 0.73)
const TABS := [["screen", "화면"], ["combat", "전투 보기"], ["sound", "소리"], ["bind", "키"]]
## 키 탭에 보이는 동작(순서) — 이름은 스킬이면 tip_info에서
const BIND_ROWS := [["attack", "공격"], ["move", "이동"], ["skill_q", ""], ["skill_w", ""], ["skill_e", ""], ["skill_r", ""],
	["ult", ""], ["dash", "대시"], ["flask", "숨등"], ["recall", "귀환"], ["stand", "제자리 베기"], ["map", "겹친 지도"],
	["big_map", "큰 지도"], ["char_panel", "캐릭터 창"], ["bag", "짐 창"], ["skill_panel", "스킬 창"], ["fps", "프레임 표시"],
	["graphics", "그래픽 단계"]]
const SKILL_SLOT := {"skill_q": "skill_q", "skill_w": "skill_w", "skill_e": "skill_e", "skill_r": "skill_r", "ult": "ult",
	"dash": "dash", "flask": "flask", "attack": "slash"}
const SHAKE_STEPS := [0.0, 0.25, 0.5, 0.75, 1.0]
const GREY_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, 3.0).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 g = mix(vec3(l), c, 0.35) * vec3(1.0, 0.94, 0.86);
	float v = 1.0 - 0.45 * smoothstep(0.25, 0.85, length((SCREEN_UV - 0.5) * vec2(1.6, 1.0)));
	COLOR = vec4(g * 0.62 * v, 1.0);
}
"""

var graphics_label := ""
var fps_mode := 0              ## hud가 알려 준다(0 한 줄 · 1 자세히 · 2 끔)
var class_label := ""          ## 지금 직업 이름(「직업 변경」 줄 오른쪽)
var window_label := ""         ## 설정 › 화면 「화면」 값(main이 Display에서 채움)
var size_label := ""           ## 「창 크기」 값
var disabled := {}             ## 고를 수 없는 설정 줄(전체 화면일 때 창 크기 · 웹판 화면·창 크기)
var last_step := 1             ## 마지막 ◀(-1) ▶(+1) — main이 그래픽 단계·화면·창 크기를 바꿀 때 읽는다
var _hover := -1
var _page := ""                ## "" · settings · keys
var _tab := "screen"
var _panel := Rect2()
var _page_rect := Rect2()
var _rows: Array = []          ## 설정 줄: [Rect2, key, 왼쪽 화살, 오른쪽 화살]
var _row_hover := -1
var _tab_rects: Array[Rect2] = []
var _capture := ""             ## 키를 기다리는 동작("" = 아님)
var _confirm := ""             ## 확인 창: restart · quit
var _confirm_btns: Array[Rect2] = []
var _confirm_hover := -1
var _reset_rect := Rect2()
var _world: World
var _bar: ActionBar
var _grey := ColorRect.new()
var _ring_hover := -1
var _ring_pick := 0               ## 켜진 돌(마우스를 올리거나 ← → 로 옮김, 떠나도 남음) — Enter로 연다
var _tex := {}                     ## id → [off, on]
var _glow: Texture2D
var _k := 1.0                      ## 1600×900 기준 배율
var book := MenuBook.new()         ## 고리에서 연 읽는 창(기록·퀘스트·맹세·등불·깊이·도감 셋) — 메뉴 안에서 열림(멈춘 채)
const BOOK_IDS := ["record", "quest", "oath", "lantern", "depth", "foes", "relic", "rubbing"]


func setup(world: World = null, bar: ActionBar = null) -> void:
	_world = world
	_bar = bar
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var sh := Shader.new()
	sh.code = GREY_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	_grey.material = m
	_grey.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grey.show_behind_parent = true
	add_child(_grey)
	book.setup(world, self)
	add_child(book)
	for it: Array in RING:
		var id := str(it[0])
		_tex[id] = [load("res://assets/ui/menu_rune/%s_off.png" % id), load("res://assets/ui/menu_rune/%s_on.png" % id)]
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 0.75))
	gr.set_color(1, Color(1, 1, 1, 0.0))
	gr.add_point(0.45, Color(1, 1, 1, 0.25))
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	_glow = gt


func open() -> void:
	visible = true
	_fit_screen()
	_ring_hover = -1
	_page = ""
	_capture = ""
	_confirm = ""
	queue_redraw()


## 고리의 읽는 창 열기(메뉴는 멈춘 채 그대로).
func open_book(id: String) -> void:
	_page = ""
	book.open(id)
	queue_redraw()


func close() -> void:
	visible = false
	book.close()
	_capture = ""
	_confirm = ""


## Esc를 메뉴가 먼저 받나: 키 기다리는 중·확인 창·열린 항목 창이 있으면 그것부터 닫는다(창 규칙 3). 다 닫혔으면 false.
func back() -> bool:
	if book.visible:
		book.close()
	elif _capture != "":
		_capture = ""
	elif _confirm != "":
		_confirm = ""
	elif _page != "":
		_page = ""
	else:
		return false
	queue_redraw()
	return true


func _input(event: InputEvent) -> void:
	if not visible:
		return
	# 키 바꾸기: 다음 키·쥐 단추 하나를 받는다(Esc = 그만)
	if _capture != "":
		var b := ""
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var k := event as InputEventKey
			if k.physical_keycode == KEY_ESCAPE:
				_capture = ""
				queue_redraw()
				get_viewport().set_input_as_handled()
				return
			b = "key:" + OS.get_keycode_string(k.physical_keycode)
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			var names := {MOUSE_BUTTON_LEFT: "left", MOUSE_BUTTON_RIGHT: "right", MOUSE_BUTTON_MIDDLE: "middle"}
			var mb := (event as InputEventMouseButton).button_index
			if names.has(mb):
				b = "mouse:" + str(names[mb])
		if b != "":
			_bind(_capture, b)
			_capture = ""
			queue_redraw()
			get_viewport().set_input_as_handled()
		return
	# 룬 고리 키: ← → (위·아래도) 로 돌 옮기기, Enter로 열기
	if _page == "" and _confirm == "" and not book.visible and event is InputEventKey and (event as InputEventKey).pressed:
		var kk := (event as InputEventKey).keycode
		var step := 0
		if kk == KEY_RIGHT or kk == KEY_DOWN:
			step = 1
		elif kk == KEY_LEFT or kk == KEY_UP:
			step = -1
		if step != 0:
			# 화면에서 시계 방향 차례로
			var order: Array = range(RING.size())
			order.sort_custom(func(a: int, b: int) -> bool: return fposmod(float(RING_ANG[a]) - 270.0, 360.0) < fposmod(float(RING_ANG[b]) - 270.0, 360.0))
			_ring_pick = int(order[(order.find(_ring_pick) + step + order.size()) % order.size()])
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if kk == KEY_ENTER or kk == KEY_KP_ENTER:
			chosen.emit("open:" + str(RING[_ring_pick][0]))
			get_viewport().set_input_as_handled()
			return
	if _confirm != "" and event is InputEventKey and (event as InputEventKey).pressed:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_ENTER or kc == KEY_KP_ENTER:
			_do_confirm()
			get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var p := (event as InputEventMouseMotion).position
		var h := _item_at(p)
		var gh := _ring_at(p)
		if gh != _ring_hover:
			_ring_hover = gh
			if gh >= 0:
				_ring_pick = gh
			queue_redraw()
		var rh := -1
		for i in _rows.size():
			if (_rows[i][0] as Rect2).has_point(p):
				rh = i
		var ch := -1
		for i in _confirm_btns.size():
			if _confirm_btns[i].has_point(p):
				ch = i
		if h != _hover or rh != _row_hover or ch != _confirm_hover:
			_hover = h
			_row_hover = rh
			_confirm_hover = ch
			queue_redraw()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_click((event as InputEventMouseButton).position)
		queue_redraw()


func _click(p: Vector2) -> void:
	if _confirm != "":
		if _confirm_btns.size() == 2:
			if _confirm_btns[0].has_point(p):
				_do_confirm()
			elif _confirm_btns[1].has_point(p):
				_confirm = ""
		return
	var g := _ring_at(p)
	if g >= 0:
		chosen.emit("open:" + str(RING[g][0]))
		return
	var i := _item_at(p)
	if i >= 0:
		var action := str(ITEMS[i][0])
		match action:
			"settings", "keys":
				_page = "" if _page == action else action
			"restart", "quit":
				_confirm = action
			_:
				chosen.emit(action)
		return
	for t in _tab_rects.size():
		if _tab_rects[t].has_point(p):
			_tab = str(TABS[t][0])
			return
	if _page == "settings" and _tab == "bind" and _reset_rect.has_point(p):
		Settings.keys.clear()
		_apply_keys()
		return
	for row: Array in _rows:
		if not (row[0] as Rect2).has_point(p):
			continue
		var key := str(row[1])
		if key.begins_with("bind:"):
			_capture = key.substr(5)
			return
		var step := -1 if (row[2] as Rect2).has_point(p) else 1
		_change(key, step)
		return


func _do_confirm() -> void:
	var a := _confirm
	_confirm = ""
	chosen.emit(a)


## 설정 한 줄 값을 바꾼다(◀ = -1, ▶·줄 누르기 = +1).
func _change(key: String, step: int) -> void:
	match key:
		"graphics", "window", "resolution":
			if disabled.get(key, false):
				return
			last_step = step
			chosen.emit(key)
			return
		"fps":
			fps_mode = posmod(fps_mode + step, 3)
			chosen.emit("fps")
			return
		"brightness":
			Settings.brightness = clampi(Settings.brightness + step, 0, 2)
			chosen.emit("brightness")
		"shake":
			var i := SHAKE_STEPS.find(Settings.shake)
			i = clampi((i if i >= 0 else 4) + step, 0, SHAKE_STEPS.size() - 1)
			Settings.shake = float(SHAKE_STEPS[i])
		"damage_numbers":
			Settings.damage_numbers = posmod(Settings.damage_numbers + step, 3)
		"orb_numbers":
			Settings.orb_numbers = posmod(Settings.orb_numbers + step, 3)
		"enemy_outline":
			Settings.enemy_outline = not Settings.enemy_outline
		"vol_master", "vol_music", "vol_amb", "vol_sfx", "vol_voice":
			Settings.set_vol(key, Settings.get_vol(key) + 0.1 * step)
			chosen.emit("sound")
	Settings.save_all()


## 동작에 키 하나를 준다. 다른 동작이 같은 키를 쓰고 있으면 서로 맞바꾼다.
func _bind(action: String, binding: String) -> void:
	var old := _binding_of(action)
	for row: Array in BIND_ROWS:
		var other := str(row[0])
		if other != action and _binding_of(other) == binding:
			Settings.keys[other] = old
	# 메뉴 키(Esc)는 바꾸지 않는다 — 다른 동작에 Esc를 주면 메뉴를 못 엶
	if binding == "key:Escape":
		return
	Settings.keys[action] = binding
	_apply_keys()


func _apply_keys() -> void:
	Settings.save_all()
	if _world != null:
		InputRouter.build_input_map(Settings.merged_input(_world.data.input))


## 지금 그 동작의 첫 키 표기("key:Q").
func _binding_of(action: String) -> String:
	if Settings.keys.has(action):
		return str(Settings.keys[action])
	if _world != null:
		var list: Array = (_world.data.input.get("actions", {}) as Dictionary).get(action, [])
		if not list.is_empty():
			return str(list[0])
	return ""


## "key:Space" → "Space", "mouse:left" → "LMB"(키 표시가 쥐 모양으로 그림).
static func key_label(binding: String) -> String:
	if binding == "mouse:left":
		return "LMB"
	if binding == "mouse:right":
		return "RMB"
	if binding.begins_with("mouse:"):
		return {"middle": "휠 누름", "wheel_up": "휠 위", "wheel_down": "휠 아래"}.get(binding.substr(6), binding.substr(6))
	return binding.get_slice(":", 1)


func _action_name(action: String, fallback: String) -> String:
	if fallback != "":
		return fallback
	if _bar != null and _world != null and SKILL_SLOT.has(action):
		var info: Dictionary = _bar.tip_info(str(SKILL_SLOT[action]), _world.player)
		if not info.is_empty():
			return str(info["name"])
	return action


## 「이어 하기」: 가장 크게 — 룬 빛 바탕 + 흰빛 합금 테 + Esc 키(QA 12·13). 다른 줄보다 높고, 아래 줄들과 틈을 둔다.
func _draw_resume(r: Rect2, hover: bool) -> void:
	draw_rect(r, Color(0.07, 0.065, 0.06, 0.95))
	for k in 8:
		var a := (0.2 if hover else 0.14) * (1.0 - absf(float(k) - 3.5) / 4.5)
		draw_rect(Rect2(r.position + Vector2(r.size.x * float(k) / 8.0, 0), Vector2(r.size.x / 8.0, r.size.y)), Color(UiKit.LIGHT, a))
	draw_rect(r, UiKit.LIGHT if hover else Color(UiKit.ALLOY, 0.9), false, 1.5)
	var t := "이어 하기"
	var tw := UiKit.serif().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	UiProbe.ds(self, UiKit.serif(), Vector2(r.get_center().x - tw * 0.5 - 16, r.get_center().y + 8.5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24,
		UiKit.LIGHT if hover else UiKit.GOLD)
	UiKit.draw_keycap(self, Vector2(r.get_center().x + tw * 0.5 + 12, r.get_center().y), "Esc", 11, true)


func _item_rect(i: int) -> Rect2:
	var vs := size
	var w := 150.0 * _k
	var x0 := vs.x * 0.5 - w * ITEMS.size() * 0.5
	return Rect2(x0 + i * w, vs.y - 64.0 * _k, w, 40.0 * _k)


## 돌 i의 가운데(화면 좌표)
func _ring_pos(i: int) -> Vector2:
	var a := deg_to_rad(float(RING_ANG[i]))
	return _ring_center() + Vector2(cos(a) * 335.0, sin(a) * 305.0) * _k


func _ring_center() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.5 - 15.0 * _k)


func _ring_at(p: Vector2) -> int:
	if _page != "" or _confirm != "" or book.visible:
		return -1
	for i in RING.size():
		if p.distance_to(_ring_pos(i) + Vector2(0, 8) * _k) < 62.0 * _k:
			return i
	return -1


func _item_at(p: Vector2) -> int:
	if _confirm != "":
		return -1
	for i in ITEMS.size():
		if _item_rect(i).has_point(p):
			return i
	return -1


func _draw() -> void:
	_fit_screen()
	var vs := size
	_k = minf(vs.x / 1600.0, vs.y / 900.0)
	_grey.position = Vector2.ZERO
	_grey.size = vs
	if book.visible:
		return
	if _page == "":
		_draw_ring()
	else:
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.35))
	_draw_sys_row()
	_rows.clear()
	_tab_rects.clear()
	if _page != "":
		_page_rect = Rect2(vs.x * 0.5 - 360.0, vs.y * 0.5 - 30.0 * _k - 330.0, 720.0, 660.0)
		UiKit.draw_panel(self, _page_rect)
		if _page == "settings":
			_draw_settings(_page_rect)
		else:
			_draw_keys(_page_rect)
	if _confirm != "":
		var quit := _confirm == "quit"
		_confirm_btns = UiKit.draw_confirm(self, vs, "게임 끝내기" if quit else "처음 화면으로",
			"지금까지 저장하고 캐릭터 고르기 화면으로" if not quit else "지금까지 저장하고 끝냄",
			"끝내기" if quit else "처음 화면으로", "그만", true, _confirm_hover)
	else:
		_confirm_btns.clear()


## 은빛 글: 그림자 한 겹 + 은빛
func _silver(pos: Vector2, t: String, px: int, col := SILVER, center := true) -> void:
	var f := UiKit.serif()
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := pos - Vector2(w * 0.5 if center else 0.0, 0)
	draw_string(f, at + Vector2(0, 2), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0, 0, 0, 0.85))
	UiProbe.ds(self, f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _draw_ring() -> void:
	var k := _k
	var c := _ring_center()
	# 묶음 이름(금빛 작은 글): 고리 돌 사이 틈 바로 바깥 — 멀리 떠 있지 않게(12-23 코디 지적)
	for g: Array in GROUPS:
		var a := deg_to_rad(float(g[1]))
		var gp := c + Vector2(cos(a) * 440.0, sin(a) * 400.0) * k
		_silver(gp, "  ".join(str(g[0]).split("")), int(17 * k), (g[2] as Color).lerp(Color(0.92, 0.9, 0.86), 0.45))   # 묶음 색(돌 빛과 같은 갈래)
	for i in RING.size():
		var it: Array = RING[i]
		var id := str(it[0])
		var on := i == _ring_pick
		var gcol: Color = GROUPS[int(it[3])][2]
		var p := _ring_pos(i)
		var s := (172.0 if on else 128.0) * k
		if on:
			var gs := 300.0 * k
			draw_texture_rect(_glow, Rect2(p - Vector2(gs, gs) * 0.5, Vector2(gs, gs)), false, Color(gcol, 0.9))
		var tex: Texture2D = (_tex[id] as Array)[1 if on else 0]
		draw_texture_rect(tex, Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), false)
		var label := str(it[1])
		var px := int((24 if on else 19) * k)
		var ly := p.y + s * 0.42 + 6.0 * k
		var f := UiKit.serif()
		var lw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var key := str(it[2])
		var kl := key_label(_binding_of(key)) if key != "" else ""
		var kw := (22.0 * k) if kl != "" else 0.0
		var x0 := p.x - (lw + kw) * 0.5
		_silver(Vector2(x0, ly), label, px, SILVER if on else LABEL, false)
		if kl != "":
			UiKit.draw_keycap(self, Vector2(x0 + lw + 16.0 * k, ly - 6.0 * k), kl, int(11 * k), on)
	# 가운데: 지금 고른 돌의 이름과 한 줄
	var pick: Array = RING[_ring_pick]
	var who := str(_world.data.section("player").get("name", "")) if _world != null else ""
	if who != "":
		_silver(c + Vector2(0, -60) * k, "  ".join(who.split("")), int(14 * k), Color(0.86, 0.7, 0.45))
	_silver(c + Vector2(0, 2) * k, str(pick[1]), int(44 * k))
	var lc := Color(0.86, 0.7, 0.45, 0.6)
	draw_line(c + Vector2(-130, 22) * k, c + Vector2(-10, 22) * k, lc, 1.0)
	draw_line(c + Vector2(10, 22) * k, c + Vector2(130, 22) * k, lc, 1.0)
	var d := 4.0 * k
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, 22 * k - d), c + Vector2(d, 22 * k), c + Vector2(0, 22 * k + d), c + Vector2(-d, 22 * k)]), Color(0.9, 0.74, 0.48))
	UiProbe.ds(self, UiKit.SANS_R, c + Vector2(-200, 56) * k, str(pick[4]), HORIZONTAL_ALIGNMENT_CENTER, 400.0 * k, int(16 * k), Color(0.85, 0.8, 0.72))


## 아래 줄(글만, 마름모로 나눔). 되돌릴 수 없는 일은 붉은 점.
func _draw_sys_row() -> void:
	var f := UiKit.serif()
	for i in ITEMS.size():
		var r := _item_rect(i)
		var a := str(ITEMS[i][0])
		var hov := i == _hover or a == _page
		var px := int(17 * _k)
		_silver(Vector2(r.get_center().x, r.get_center().y + 6.0 * _k), str(ITEMS[i][1]), px, SILVER if hov else LABEL)
		if a == "restart" or a == "quit":
			draw_circle(Vector2(r.get_center().x - f.get_string_size(str(ITEMS[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5 - 10.0 * _k, r.get_center().y), 2.5 * _k, Color(UiKit.DANGER_EDGE, 0.9))
		if a == "resume":
			UiKit.draw_keycap(self, Vector2(r.get_center().x, r.get_center().y - 18.0 * _k), "Esc", int(10 * _k), hov)
		if i < ITEMS.size() - 1:
			var m := Vector2(r.end.x, r.get_center().y)
			var d := 3.0 * _k
			draw_colored_polygon(PackedVector2Array([m + Vector2(0, -d), m + Vector2(d, 0), m + Vector2(0, d), m + Vector2(-d, 0)]), Color(0.6, 0.5, 0.38))


func _draw_settings(pr: Rect2) -> void:
	UiKit.draw_title(self, pr.get_center().x, pr.position.y + 50, "설정", 26)
	# 탭: 제목 아래 가운데
	var tw := 150.0
	var tx := pr.get_center().x - tw * TABS.size() * 0.5
	for t in TABS.size():
		var r := Rect2(tx + t * tw, pr.position.y + 78, tw - 8, 36)
		_tab_rects.append(r)
		var on := str(TABS[t][0]) == _tab
		draw_rect(r, Color(0.05, 0.05, 0.055, 0.9))
		if on:
			draw_rect(r, Color(UiKit.LIGHT, 0.1))
			draw_line(Vector2(r.position.x + 8, r.end.y - 1), Vector2(r.end.x - 8, r.end.y - 1), UiKit.LIGHT, 2.0)
		var s := str(TABS[t][1])
		var sw := UiKit.serif().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		UiProbe.ds(self, UiKit.serif(), Vector2(r.get_center().x - sw * 0.5, r.get_center().y + 6.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18,
			UiKit.LIGHT if on else UiKit.BONE_DIM)
	var y := pr.position.y + 132.0
	var list: Array = []
	match _tab:
		"screen":
			list = [["graphics", "그래픽 단계", graphics_label.replace("그래픽 ", "")],
				["brightness", "밝기", str(Settings.LABELS["brightness"][Settings.brightness])],
				["window", "화면", window_label],
				["resolution", "창 크기", size_label],
				["fps", "프레임 표시", ["한 줄", "자세히", "끔"][fps_mode] + " · F3"]]
		"combat":
			list = [["shake", "화면 흔들림", "%d%%" % roundi(Settings.shake * 100.0)],
				["damage_numbers", "피해 숫자", str(Settings.LABELS["damage_numbers"][Settings.damage_numbers])],
				["orb_numbers", "그릇 숫자", str(Settings.LABELS["orb_numbers"][Settings.orb_numbers])],
				["enemy_outline", "적 공격 테두리 강조", str(Settings.LABELS["enemy_outline"][1 if Settings.enemy_outline else 0])]]
		"sound":
			for vk: Array in [["vol_master", "전체 소리"], ["vol_music", "배경음"], ["vol_amb", "환경음(바람·불·물)"],
					["vol_sfx", "효과음(전투·상호작용)"], ["vol_voice", "목소리"]]:
				var v := Settings.get_vol(str(vk[0]))
				list.append([vk[0], vk[1], "끔" if v <= 0.0 else "%d%%" % roundi(v * 100.0)])
		"bind":
			_draw_bind_rows(pr, y)
			return
	for i in list.size():
		var r := Rect2(pr.position.x + 30, y + i * 50, pr.size.x - 60, 42)
		var on := _row_hover == _rows.size()
		UiKit.draw_row(self, r, str(list[i][1]), on, 18)
		var arrows: Array[Rect2] = UiKit.draw_choice(self, r, str(list[i][2]), on)
		_rows.append([r, str(list[i][0]), arrows[0], arrows[1]])
	# 아직 없는 설정은 칸을 만들지 않고 한 줄로만(기준서 10장 — 작동 안 하는 칸 금지)
	if _tab == "screen" or _tab == "combat":
		var note := "어둠 강도 · 스킬 효과 투명도 · 깜빡임 줄이기 · UI 크기 — 기능이 생기면 추가"
		UiProbe.ds(self, UiKit.SANS_R, Vector2(pr.position.x + 34, pr.end.y - 30), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(UiKit.BONE_DIM, 0.8))


func _draw_bind_rows(pr: Rect2, y0: float) -> void:
	var col_w := (pr.size.x - 72.0) * 0.5
	var per := ceili(BIND_ROWS.size() / 2.0)
	for i in BIND_ROWS.size():
		var c := i / per
		var r := Rect2(pr.position.x + 30 + c * (col_w + 12), y0 + (i % per) * 46, col_w, 40)
		var action := str(BIND_ROWS[i][0])
		var on := _row_hover == _rows.size()
		var waiting := _capture == action
		UiKit.draw_row(self, r, _action_name(action, str(BIND_ROWS[i][1])), on, 16, waiting)
		var kx := r.end.x - 44.0
		if waiting:
			var s := "키를 누르세요 · Esc 그만"
			var sw := UiKit.SANS_R.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			UiProbe.ds(self, UiKit.SANS_R, Vector2(r.end.x - sw - 10, r.get_center().y + 4), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiKit.LIGHT)
		else:
			UiKit.draw_keycap(self, Vector2(kx, r.get_center().y), key_label(_binding_of(action)), 12, true)
			if Settings.keys.has(action):
				draw_circle(Vector2(kx - 30, r.get_center().y), 2.5, UiKit.LIGHT)   # 바꾼 키 표시
		_rows.append([r, "bind:" + action, Rect2(), Rect2()])
	_reset_rect = Rect2(pr.end.x - 30 - 200, pr.end.y - 58, 200, 36)
	UiKit.draw_row(self, _reset_rect, "기본으로(로스트아크식)", _reset_rect.has_point(get_local_mouse_position()), 15)


## 조작표: 지금 키 배치 + 스킬 이름(데이터에서 읽음). 누르면 설정 › 키 탭으로.
func _draw_keys(pr: Rect2) -> void:
	UiKit.draw_title(self, pr.get_center().x, pr.position.y + 50, "조작", 26)
	var y := pr.position.y + 104.0
	var col_w := (pr.size.x - 72.0) * 0.5
	var per := ceili(BIND_ROWS.size() / 2.0)
	for i in BIND_ROWS.size():
		var c := i / per
		var x := pr.position.x + 36 + c * (col_w + 12)
		var yy := y + (i % per) * 50
		var action := str(BIND_ROWS[i][0])
		UiKit.draw_keycap(self, Vector2(x + 34, yy), key_label(_binding_of(action)), 12, true)
		UiProbe.ds(self, UiKit.serif(), Vector2(x + 84, yy + 6), _action_name(action, str(BIND_ROWS[i][1])), HORIZONTAL_ALIGNMENT_LEFT, col_w - 90, 17,
			UiKit.BONE)
	var tail := "Esc 메뉴 · 휠 확대·축소 · Shift 제자리 · 키 바꾸기 = 설정 › 키"
	UiProbe.ds(self, UiKit.SANS_R, Vector2(pr.position.x + 36, pr.end.y - 30), tail, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiKit.BONE_DIM)


## 화면 전체를 덮는다(부모가 CanvasLayer라 앵커만으로는 크기가 늦게 맞는 경우가 있어 직접 맞춘다).
func _fit_screen() -> void:
	var vs := get_viewport_rect().size
	if size != vs or position != Vector2.ZERO:
		position = Vector2.ZERO
		size = vs
