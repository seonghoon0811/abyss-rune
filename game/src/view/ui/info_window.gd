class_name InfoWindow
extends Control
## 캐릭터(C)·짐(I)·스킬(K) 창(g1.3.49, 디아블로4식: 게임은 멈추지 않고 화면 옆에 펼친다).
## 캐릭터 = 왼쪽, 짐·스킬 = 오른쪽(오른쪽 창이 열리면 작은 지도는 접는다 — Hud). 같은 키·Esc·× 로 닫음.
## g1.3.133 캐릭터·짐 창 다시 짓기(기준서 knowledge/claude/캐릭터-짐-창-기준서-v1.md, 성훈 님 12-21 「모바일 게임 가져다 쓴 것 같다」):
##   캐릭터 = 가운데 새긴 룬 원 + 직업 문장(쥔 무기 새김을 직업 빛으로) + 장비 칸 8(돌에 판 홈 · 부위 실루엣 새김, 이름은 풍선)
##   + 무기 = 룬 그릇(담긴 그릇 룬). g1.3.135: 3D 몸은 뺌(성훈 님 12-21 「저 쓰레기는?」 → 「몸 빼고 칸 중심으로」) —
##   주인공을 가까이 봐도 되는 모델로 다시 지은 뒤 돌려놓는다.
##   + 설정 이름 능력치(생명의 빛·온기·무기 피해…). 짐 = 장비·룬·기록 탭 + 숨등·빛 조각 줄.
## 아이템 체계는 아직 없다 → 장비·주운 룬 칸은 비어 있고 「아직 없음」이라고만 적는다(가짜 수치 금지). 수치는 지금 규칙 세계에서 읽는다.

signal closed
signal book_requested(id: String)   ## 스킬 창 패시브 탭에서 맹세·등불 창으로(메뉴 읽는 창)

const W := 440.0          ## (옛) 짐 창 너비 — 짐은 W_BAG
const W_BAG := 560.0      ## 짐 창 너비(12-22 성훈 님 「인벤 왤캐 작고 불편」: 깨진 돌판 + 낀 장비 + 10열 칸)
const BAG_CELL := 46.0
const BAG_GAP := 4.0
const BAG_COLS := 10
const BAG_FILTERS := [["all", "전체"], ["weapon", "무기"], ["armor", "방어구"], ["jewel", "장신구"]]
const W_CHAR := 460.0     ## 캐릭터 창 너비(가운데 룬 원 자리)
const W_SKILL := 820.0    ## 스킬 창 너비(g1.3.179: 왼쪽 전체 목록 + 오른쪽 자세히 + 아래 칸 줄)
const PAD := 34.0
## 스킬 창(g1.3.179, 직업-기술-전체-목록-v1 6장): 탭 = 몸 기술 · 룬 글자 · 낱말 · 그릇 룬. 숨등·회피는 창에 없다(성훈 님 12-21 21:13).
const BOOK_TABS := [["weapon", "무기"], ["art", "무기 스킬"], ["letter", "룬 스킬"], ["word", "궁극기"], ["vessel", "자동 룬"], ["path", "전직"]]
## 아래 칸 줄: [칸 키, 키 이름, 받는 갈래]
const STRIP := [["skill_q", "Q", "art"], ["skill_w", "W", "art"], ["skill_e", "E", "letter"], ["skill_r", "R", "letter"], ["ult", "F", "word"]]
const BOOK_ROW := 50.0
const LIST_W := 384.0
const AUTO_ROW := 42.0
const SOCKET: Texture2D = preload("res://assets/ui/socket.png")
const GLYPHS: Texture2D = preload("res://assets/ui/equip_glyphs.png")
const CIRCLE: Texture2D = preload("res://assets/ui/rune_circle.png")
const EMBLEMS: Texture2D = preload("res://assets/ui/class_emblems.png")
const EMBLEM_ORDER := ["greatsword", "bow", "staff"]   ## build_ui_art.CLASS_EMBLEMS와 같게(한 칸 256px)
## 부위 실루엣 묶음 순서(build_ui_art.EQUIP_GLYPHS와 같게) — 4열, 한 칸 128px
const GLYPH_ORDER := ["helm", "armor", "gloves", "boots", "amulet", "ring", "greatsword", "bow", "staff", "record", "rune", "bag"]
## 장비 칸 8(성장 설계 v2 6-1): 무기(= 룬 그릇) · 투구 · 갑옷 · 장갑 · 장화 · 목걸이 · 반지 2
const WEAPON_GLYPH := {"greatsword": "greatsword", "bow": "bow", "staff": "staff", "dual_crossbow": "dual_crossbow", "heavy_crossbow": "heavy_crossbow",
	"sns": "sns", "greataxe": "greataxe", "dual_axe": "dual_axe"}
const BAG_TABS := [["gear", "장비"], ["rune", "룬"], ["record", "기록"]]
const LINE := Color(0.36, 0.28, 0.18, 0.4)
const PANE_BAG: Texture2D = preload("res://assets/ui/pane/bag.png")
const PANE_CHAR: Texture2D = preload("res://assets/ui/pane/char.png")   ## 캐릭터 정보 판 460×764
const PANE_SKILL: Texture2D = preload("res://assets/ui/pane/skill.png")   ## 스킬 판 820×650
const CREST: Texture2D = preload("res://assets/ui/menu_rune/char_info_on.png")   ## 룬 고리 메뉴의 「캐릭터 정보」 돌(창 머리 문장)   ## 짐 창 판 560×764(tools/ui/bake_panel_v2.py panel:560:764:52)

var world: World
var bar: ActionBar
var mode := ""
var bag_tab := "gear"
var stash_open := false   ## 두르간 「맡기기」 중: 짐 칸 왼쪽 누름 = 보관함에 넣기(Hud가 켬)
var sell_open := false    ## 행상인 「물건 보기」 중: 짐 칸 왼쪽 누름 = 팔기(Hud가 켬, 12-22)
var _close_hover := false
var _mouse := Vector2(-1, -1)
var _hits: Array = []        ## 이번에 그린 풍선 자리 [Rect2, 제목, 설명 줄들]
var _tab_rects: Array = []   ## [Rect2, 탭 id]
## 누를 수 있는 곳(그릴 때 모아 둠): [Rect2, 할 일 이름, 값]. 스킬 창 = 배우기·랭크·되돌리기·그릇 칸(5단계 성장 v2).
var _buttons: Array = []
var _hover_btn := -1
## 스킬 창 상태(g1.3.179)
var book_tab := "art"
var book_top := "active"   ## 스킬 창 큰 탭(12-23 성훈 님 A안): active = 무기 기술·룬 기술·맺음 기술·자동 룬 / passive = 무기 특성·맹세·등불
var _sel: Dictionary = {}       ## 탭 → 고른 기술 id(그릇 탭은 칸 번호)
var _path_arm := ""             ## 전직 탭: 한 번 누른 갈래(g1.3.560 — 한 번 더 눌러야 전직, PATH_ARM_MS 안에)
var _path_arm_ms := 0
const PATH_ARM_MS := 4000
var _scroll: Dictionary = {}    ## 탭 → 목록 맨 위 줄 번호
var _list_rect := Rect2()
var _rows: Array = []           ## 이번에 그린 목록 줄 [Rect2, id]
var _strip_rects: Array = []    ## 아래 칸 줄 [Rect2, 칸 키, 받는 갈래]
var _press_id := ""             ## 누르고 있는 목록 줄(끌기 시작 후보)
var _press_at := Vector2.ZERO
var _bar_zone := Rect2()        ## 목록 굴림 띠(끌어서 굴림)
var _bar_span := 0              ## 굴릴 수 있는 줄 수(목록 수 − 보이는 수)
var _bar_drag := false
var bag_filter := "all"
var bag_salv := false            ## 여럿 부수기 고르는 중
var _salv_pick: Dictionary = {}  ## 고른 짐 번호 → true
var _bag_top := 0                ## 짐 칸 맨 위 줄(굴림)
var _bag_grid := Rect2()         ## 이번에 그린 짐 칸 자리(휠)
var _bag_cells: Array = []       ## [Rect2, 짐 번호] — 끌어 놓을 자리
var _bag_eq: Array = []          ## [Rect2, 낀 칸 키] — 짐에서 끌어 놓으면 낌
var _gpress := -1                ## 누르고 있는 짐 번호(끌기 후보)
var _gdrag := false
var _drag_id := ""              ## 끌고 있는 기술 id(칸에 놓으면 끼움)


func setup(w: World, b: ActionBar) -> void:
	world = w
	bar = b
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## 같은 창을 다시 열면 닫는다(키 토글).
func open(m: String) -> void:
	if visible and mode == m:
		close()
		return
	mode = m
	visible = true
	_place()
	queue_redraw()


func close() -> void:
	if not visible:
		return
	visible = false
	mode = ""
	closed.emit()


func is_right() -> bool:
	return visible and mode != "char"


func _w() -> float:
	match mode:
		"char":
			return W_CHAR
		"skills":
			return W_SKILL
		"bag":
			return W_BAG
	return W


func _place() -> void:
	var vs := get_viewport_rect().size
	var h := minf(700.0, vs.y - 64.0 - 186.0)
	position = Vector2(22.0, 58.0) if mode == "char" else Vector2(vs.x - _w() - 22.0, 58.0)
	if mode == "char":   # 캐릭터 정보(12-23 2판): 왼쪽에 붙고 짐 창과 같은 높이
		h = vs.y - 40.0 - 96.0
		position = Vector2(18.0, 40.0)
	if mode == "bag":   # 짐: 화면 높이를 거의 다 씀(아래 메뉴 단추 줄 위까지)
		h = vs.y - 40.0 - 96.0
		position = Vector2(vs.x - _w() - 18.0, 40.0)
	size = Vector2(_w(), h)


func tick() -> void:
	if visible:
		_place()
		queue_redraw()


func _close_rect() -> Rect2:
	if mode == "bag" or mode == "char" or mode == "skills":
		return Rect2(_w() - 74.0, 30.0, 28.0, 28.0)
	return Rect2(_w() - 50.0, 18.0, 28.0, 28.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_mouse = mm.position
		_close_hover = _close_rect().has_point(_mouse)
		_hover_btn = _button_at(_mouse)
		if _gpress >= 0 and not _gdrag and mm.position.distance_to(_press_at) > 6.0:
			_gdrag = true
		if _bar_drag:
			if (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
				_bar_to(mm.position.y)
			else:
				_bar_drag = false
		if _press_id != "" and _drag_id == "" and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 \
				and mm.position.distance_to(_press_at) > 6.0 and _can_drag(_press_id):
			_drag_id = _press_id
		queue_redraw()
	elif event is InputEventMouseButton:
		accept_event()   # 창 위 누르기·휠은 게임으로 넘기지 않는다
		var mb := event as InputEventMouseButton
		if mode == "skills" and mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			if _list_rect.has_point(mb.position):
				_scroll[book_tab] = int(_scroll.get(book_tab, 0)) + (1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
				queue_redraw()
		if mode == "bag" and mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			if bag_tab == "record":
				_scroll["record"] = int(_scroll.get("record", 0)) + (1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
				queue_redraw()
			elif _bag_grid.has_point(mb.position):
				_bag_top += 1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
				queue_redraw()
			return
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			# 짐 칸 오른쪽 누름 = 끼기(12-22 — 참고작 공통). 맡기는 중이면 보관함에.
			var ri := _button_at(mb.position)
			if ri >= 0 and str(_buttons[ri][1]) == "gear_equip":
				_press("gear_equip", _buttons[ri][2])
				queue_redraw()
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if not mb.pressed:
			if _gpress >= 0:
				_bag_release(mb.position, mb.ctrl_pressed)
				return
			_release(mb.position)
			return
		if _close_rect().has_point(mb.position):
			close()
			return
		var bi := _button_at(mb.position)
		if bi >= 0 and str(_buttons[bi][1]) == "gear_equip":   # 짐 칸: 놓을 때 정함(끌기·누르기)
			_gpress = int(_buttons[bi][2])
			_gdrag = false
			_press_at = mb.position
			return
		if bi >= 0:
			_press(str(_buttons[bi][1]), _buttons[bi][2])
			queue_redraw()
			return
		for t: Array in _tab_rects:
			if (t[0] as Rect2).has_point(mb.position):
				if mode == "skills" and str(t[1]).begins_with("top_"):
					book_top = str(t[1]).substr(4)
				elif mode == "skills":
					book_tab = str(t[1])
				else:
					bag_tab = str(t[1])
				queue_redraw()
				return
		if mode == "skills":
			_book_press(mb.position, mb.double_click)


## 스킬 창 목록 줄·칸 줄을 눌렀을 때: 줄 = 고르기(끌기 후보), 줄 두 번 = 배우기·랭크 올리기(지적 9), 칸 = 그 칸의 기술을 고름.
func _book_press(p: Vector2, twice := false) -> void:
	if _bar_span > 0 and _bar_zone.has_point(p):   # 굴림 띠를 잡아 끌기
		_bar_drag = true
		_bar_to(p.y)
		return
	for rw: Array in _rows:
		if (rw[0] as Rect2).has_point(p):
			if twice and book_tab != "word" and not world.player.growth.open_all and world.player.growth.train_pts() > 0:
				_press("row", rw[1])
			_sel[book_tab] = rw[1]
			_press_id = str(rw[1])
			_press_at = p
			queue_redraw()
			return
	for sr: Array in _strip_rects:
		if (sr[0] as Rect2).has_point(p):
			var def: Dictionary = world.player.skills.get(StringName(str(sr[1])), {})
			if not def.is_empty():
				book_tab = str(sr[2])
				book_top = "active"
				_sel[book_tab] = str(def.get("id", ""))
				_scroll_to(str(def.get("id", "")))
			queue_redraw()
			return


## 끌던 기술을 놓았다: 칸 위면 끼운다(받는 갈래가 같을 때만).
func _release(p: Vector2) -> void:
	var id := _drag_id
	_press_id = ""
	_drag_id = ""
	if id == "":
		return
	var def: Dictionary = _pool().get(id, {})
	for sr: Array in _strip_rects:
		if (sr[0] as Rect2).has_point(p) and str(sr[2]) == str(def.get("kind", "")):
			world.player.equip_skill(StringName(str(sr[1])), id)
	queue_redraw()


func _button_at(p: Vector2) -> int:
	for i in _buttons.size():
		if (_buttons[i][0] as Rect2).has_point(p):
			return i
	return -1


## 스킬 창 단추를 눌렀을 때: 규칙 세계의 성장 상태를 바로 고친다(게임은 멈추지 않는다 — 디아블로4 스킬 창처럼).
func _press(action: String, arg: Variant) -> void:
	var pl := world.player
	var g := pl.growth
	match action:
		"learn":   # arg = 기술 id(g1.3.179 — 칸이 아니라 목록의 기술)
			if _to_path_tab(_pool().get(str(arg), {})):
				return
			g.learn(StringName(str(arg)), _pool().get(str(arg), {}))
			pl.rebuild_skills()
		"path_pick":   # arg = 갈래 id(g1.3.560): 한 번 = 고름(단추가 「한 번 더」로), 4초 안에 한 번 더 = 대표 기술을 배워 전직
			var pid := str(arg)
			if _path_arm == pid and Time.get_ticks_msec() - _path_arm_ms <= PATH_ARM_MS:
				_path_arm = ""
				var adv1 := str(g.path_def(pid).get("adv1", ""))
				if g.learn(StringName(adv1), _pool().get(adv1, {})):
					pl.rebuild_skills()
					world.events.push(&"path_chosen", {"path": pid, "name": str(g.path_def(pid).get("name", pid)), "skill": adv1})
			else:
				_path_arm = pid
				_path_arm_ms = Time.get_ticks_msec()
		"rank":
			g.rank_up(StringName(str(arg)), _pool().get(str(arg), {}))
			pl.rebuild_skills()   # 랭크가 진화 문턱에 닿으면 진화가 켜짐(g1.3.194)
		"equip":   # arg = [칸 키, 기술 id]
			pl.equip_skill(StringName(str(arg[0])), str(arg[1]))
		"row":   # g1.3.166 지적 9(줄을 눌러 바로 찍기) — 새 스킬 창에선 목록 줄 두 번 누르기: 안 배웠으면 배우기, 배웠으면 랭크 올리기
			var sk := StringName(str(arg))
			var def: Dictionary = _pool().get(str(arg), {})
			if g.rank(sk) == 0:
				if _to_path_tab(def):
					return
				if g.item_blocked(def) == "":
					g.learn(sk, def)
					pl.rebuild_skills()
			elif g.rank(sk) < g.rank_max():
				g.rank_up(sk, def)
				pl.rebuild_skills()
		"weapon_hold":   # arg = 소지품의 무기 번호(uid): 그 무기로 바꿔 쥐기(12-24)
			var wi := world.bag_find(int(arg))
			if wi >= 0:
				_equip_try(wi)
			elif int(arg) < 0:   # 첫 무기 장비가 없을 때: 무기 칸을 비워 첫 무기로
				var ww := world.unequip_gear("weapon")
				if ww != "":
					world.events.push(&"gear_denied", {"why": ww})
		"gear_equip":   # arg = 짐 번호(장비)
			if stash_open:
				world.stash_put(int(arg))
			elif sell_open:
				var ii := int(arg)
				if ii >= 0 and ii < g.bag.size() and world.sell(ii) < 0:
					world.events.push(&"gear_denied", {"why": "잠근 장비는 팔 수 없다" if bool((g.bag[ii] as Dictionary).get("locked", false)) else "팔 수 없다"})
			elif int(arg) >= 0 and int(arg) < g.bag.size():
				_equip_try(int(arg))
		"unequip":
			var uw := world.unequip_gear(str(arg))
			if uw != "":   # 못 뺀 까닭 — 말없이 안 되면 고장처럼 보임
				world.events.push(&"gear_denied", {"why": uw})
		"bag_filter":
			bag_filter = str(arg)
		"bag_sort":
			world.bag_sort()
			_salv_pick.clear()
		"bag_salv":
			bag_salv = not bag_salv
			_salv_pick.clear()
		"bag_salv_do":
			var got := g.salvage_many(_salv_pick.keys())
			_salv_pick.clear()
			bag_salv = false
			if not got.is_empty():
				world.events.push(&"forged", {"where": "bag", "what": "salvage", "got": got})   # 부수는 소리(12-22 점검: 듣는 곳 없는 사건이었음)
		"book":   # 패시브 탭 → 메뉴의 맹세·등불 창
			book_requested.emit(str(arg))
			return
		"reset":
			if world.in_camp():
				g.reset_training()
				pl.rebuild_skills()
		"vessel":
			# 그릇 칸 하나를 누르면 가진 룬 중 다음 것(담기지 않은 것)으로 바꿔 담는다 · 끝에서 빈 칸
			var i := int(arg)
			var mine: Array = g.runes.filter(func(id: Variant) -> bool: return str(id).get_slice(".", 0) == pl.class_id)
			var cur := str(g.vessel[i])
			var cands: Array = mine.filter(func(id: Variant) -> bool: return not g.vessel.has(id))
			cands.append("")
			var start := 0
			if cur != "":
				cands.insert(0, cur)
				start = 1
			g.set_vessel(i, str(cands[start % cands.size()]))


## 단추 하나(쇠 테 + 글자). on = 누를 수 있음.
func _button(r: Rect2, label: String, action: String, arg: Variant, on := true) -> void:
	var hov := on and _buttons.size() == _hover_btn
	Pane.button(self, r, label, on, hov)
	if on:
		_buttons.append([r, action, arg])
	else:
		_buttons.append([Rect2(), "", null])


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_mouse = Vector2(-1, -1)
		queue_redraw()


func _draw() -> void:
	if mode == "":
		return
	_hits.clear()
	_tab_rects.clear()
	_buttons.clear()
	var ww := _w()
	var r := Rect2(Vector2.ZERO, size)
	if mode == "bag":
		_draw_bag()
		_draw_tip()
		return
	if mode == "char":
		_draw_sheet()
		_draw_tip()
		return
	if mode == "skills":   # 12-23 2판: 구운 판 + 머리(검은 판 + 가는 주황 테 버림)
		draw_texture_rect(PANE_SKILL, Rect2(Vector2.ZERO, size), false)
		Pane.header(self, size.x, "스킬", _close_rect(), _close_hover)
		_draw_book()
		_draw_tip()
		if _drag_id != "":
			var dr2 := Rect2(_mouse - Vector2(24, 24), Vector2(48, 48))
			UiKit.draw_skill_icon(self, dr2, _icon_of(_pool().get(_drag_id, {})), Color(UiKit.skill_tint(_pool().get(_drag_id, {})), 0.85))
		return
	draw_rect(r.grow(-8.0), Color(0.02, 0.018, 0.016, 0.95))
	UiKit.draw_panel(self, r)
	var titles := {"char": str(world.data.section("player").get("name", "")), "bag": "소지품", "skills": "스킬"}   ## g1.3.126: 직업 이름은 지금 직업에서
	UiKit.draw_title(self, ww * 0.5, 58.0, str(titles.get(mode, "")), 30 if mode == "char" else 28)
	var cr := _close_rect()
	var xc := UiKit.AMBER if _close_hover else UiKit.BONE_DIM
	draw_line(cr.position + Vector2(8, 8), cr.end - Vector2(8, 8), xc, 2.0, true)
	draw_line(Vector2(cr.end.x - 8, cr.position.y + 8), Vector2(cr.position.x + 8, cr.end.y - 8), xc, 2.0, true)
	match mode:
		"char":
			_draw_char()
		"bag":
			_draw_bag()
		"skills":
			_draw_book()
	_draw_tip()
	if _drag_id != "":   # 끌고 있는 기술 그림(받는 칸은 _draw_strip이 밝힘)
		var dr := Rect2(_mouse - Vector2(24, 24), Vector2(48, 48))
		UiKit.draw_skill_icon(self, dr, _icon_of(_pool().get(_drag_id, {})), Color(UiKit.skill_tint(_pool().get(_drag_id, {})), 0.85))
		draw_texture_rect(UiKit.SLOT, dr, false, Color(1, 1, 1, 0.85))


func _text(p: Vector2, s: String, size_px: int, col: Color, font: Font = UiKit.body()) -> void:
	UiProbe.ds(self, font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)


func _text_right(x_right: float, y: float, s: String, size_px: int, col: Color, font: Font = UiKit.body_b()) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	UiProbe.ds(self, font, Vector2(x_right - w, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)


func _text_center(cx: float, y: float, s: String, size_px: int, col: Color, font: Font = UiKit.body()) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	UiProbe.ds(self, font, Vector2(cx - w * 0.5, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)


func _glyph_region(kind: String) -> Rect2:
	var i := maxi(GLYPH_ORDER.find(kind), 0)
	return Rect2(float(i % 4) * 128.0, floorf(float(i) / 4.0) * 128.0, 128.0, 128.0)


## 돌에 판 홈 칸 + 새긴 부위 실루엣(흐리게). 마우스가 올라가면 테가 밝아지고 풍선 자리를 남긴다.
func _socket(r: Rect2, glyph: String, title: String, lines: PackedStringArray, glyph_a := 0.9) -> bool:
	draw_texture_rect(SOCKET, r, false)
	if glyph != "":
		draw_texture_rect_region(GLYPHS, r.grow(-r.size.x * 0.1), _glyph_region(glyph), Color(1, 1, 1, glyph_a))
	var hov := r.has_point(_mouse)
	if hov:
		draw_rect(r.grow(-1.0), Color(1.0, 0.78, 0.45, 0.55), false, 1.5)
	if title != "":
		_hits.append([r, title, lines])
	return hov


## 마우스 아래 칸의 풍선(이름 · 설명). 창 안에 들어오게 자리를 맞춘다.
func _draw_tip() -> void:
	for h: Array in _hits:
		var r := h[0] as Rect2
		if not r.has_point(_mouse):
			continue
		if h.size() > 5:   # 장비: 카드(+ 지금 낀 것 카드) — 창 밖 화면까지 써서 그린다
			ItemCard.draw_pair(self, r, Rect2(-position, get_viewport_rect().size), world, h[5], h[6], str(h[7]), Rect2(Vector2.ZERO, size))
			return
		var title := str(h[1])
		var lines: PackedStringArray = h[2]
		var tw := 250.0 if h.size() <= 3 else 290.0
		var wrapped := PackedStringArray()
		for l in lines:
			wrapped.append_array(UiKit.wrap_words(l, UiKit.body(), UiKit.T_BODY, tw - 24.0))
		var th := 38.0 + float(wrapped.size()) * 19.0
		var p := Vector2(r.end.x + 8.0, r.position.y)
		if p.x + tw > size.x - 10.0:
			p.x = r.position.x - tw - 8.0
		if p.x < 10.0:
			p.x = clampf(r.get_center().x - tw * 0.5, 10.0, size.x - tw - 10.0)
			p.y = r.end.y + 6.0
		p.y = clampf(p.y, 10.0, size.y - th - 10.0)
		var tr := Rect2(p, Vector2(tw, th))
		Pane.tip(self, tr)
		var tcol: Color = h[3] if h.size() > 3 else UiKit.GOLD
		_text(p + Vector2(12.0, 25.0), title, UiKit.T_HEAD, tcol, UiKit.serif())
		for i in wrapped.size():
			var ln := wrapped[i]
			var lc := Color(UiKit.BONE, 0.88)
			if ln.begins_with("▲"):
				lc = Color(0.55, 0.95, 0.5)
			elif ln.begins_with("▼"):
				lc = Color(1.0, 0.45, 0.4)
			elif ln.begins_with("◆"):
				lc = Color(0.75, 0.85, 1.0)
			elif ln.begins_with("✦"):
				lc = Gear.grade_color(4).lightened(0.2)
			_text(p + Vector2(12.0, 46.0 + float(i) * 19.0), ln, UiKit.T_BODY, lc)
		return


## 캐릭터 정보(12-23 밤 2판): 주인공 모델·무기 문장 없이(성훈 님 「검 들고 있는 거 붙이지 마」), 로아 캐릭터 정보처럼
## 숫자를 촘촘히 — 위 = 이름·직업·레벨, 가운데 = 능력치 네 묶음(공격 · 생존 · 룬빛과 기술 · 움직임) 두 줄로,
## 아래 = 무기와 자동 룬 자리. 0인 줄은 흐리게(장비·맹세로 채울 곳이 보이게).
func _draw_sheet() -> void:
	var pl := world.player
	var g := pl.growth
	Ash.t = float(Time.get_ticks_msec()) * 0.001
	draw_texture_rect(PANE_CHAR, Rect2(Vector2.ZERO, size), false)
	Pane.header(self, size.x, "캐릭터 정보", _close_rect(), _close_hover)
	var ci := world.data.class_info()
	# 머리: 문장 돌 + 이름 · 직업 · 레벨
	var crest := Rect2(36.0, 70.0, 86.0, 86.0)
	draw_texture_rect(CREST, crest, false)
	var nx := crest.end.x + 14.0
	var nm := world.save_name if world.save_name != "" else str(ci.get("name", ""))
	Pane.text(self, Vector2(nx, 96.0), nm, UiKit.T_TITLE, Pane.GOLD, UiKit.serif())
	var origin := str(ci.get("origin", ""))
	var role := str(ci.get("role", ""))
	var sub := str(ci.get("name", ""))
	if origin != "":
		sub += " · %s 출신" % origin
	if role != "":
		sub += " · " + role
	Pane.text(self, Vector2(nx, 118.0), sub, UiKit.T_BODY, Pane.DIM)
	var xw := size.x - 36.0 - nx
	Pane.text(self, Vector2(nx, 144.0), "레벨 %d" % pl.level, UiKit.T_BODY, Pane.CREAM, UiKit.body_b())
	Pane.text(self, Vector2(nx + xw, 144.0), "%d / %d" % [roundi(pl.xp), roundi(pl.xp_next())], UiKit.T_SMALL, Pane.DIM, null, 2)
	UiKit.draw_xp_bar(self, Rect2(nx, 152.0, xw, 4.0), pl.xp / maxf(pl.xp_next(), 1.0))
	var q := str(ci.get("quote", ""))
	if q != "":
		Pane.text(self, Vector2(size.x * 0.5, 186.0), "「%s」" % q, UiKit.T_HEAD, Color(Pane.DIM, 0.9), UiKit.serif(), 1)
	# 능력치 네 묶음 — 두 줄(왼: 공격·움직임 / 오른: 생존·룬빛과 기술)
	var spd := pl.speed * (1.0 + (pl.buff_speed if pl.buff_t > 0.0 else 0.0))
	var pc := func(k: String) -> String: return "%d%%" % roundi(g.gear(k) * 100.0)
	var spd_pct := roundi((spd / maxf(pl._speed_base, 0.01) - 1.0) * 100.0)
	var T := func(k: String, v: String) -> Array: return [Terms.name_of(k), v, Terms.tip_of(k)]
	var groups := [
		["공격", [
			T.call("power", "%d" % roundi(pl.base_dmg * pl.dmg_mul())),
			T.call("wdmg", "%d" % roundi(pl.base_dmg)),
			T.call("dmg", pc.call("dmg")),
			T.call("atk", pc.call("atk")),
			T.call("skill", pc.call("skill")),
			T.call("vessel", pc.call("vessel")),
			T.call("crit", "%d%%" % roundi(pl.crit * 100.0)),
			T.call("crit_mul", "%d%%" % roundi(pl.crit_mul * 100.0)),
			T.call("elite_dmg", pc.call("elite_dmg")),
			T.call("crowd_dmg", pc.call("crowd_dmg")),
		]],
		["방어", [
			T.call("hp", "%d" % roundi(pl.hp_max)),
			T.call("guard", pc.call("guard")),
			T.call("after_hit_guard", pc.call("after_hit_guard")),
		]],
		["회복·자원", [
			T.call("regen", "%.1f/초" % pl.hp_regen_per_sec()),
			T.call("kill_hp", "%d" % roundi(g.gear("kill_hp"))),
			T.call("lamp", "%d / %d" % [floori(pl.light), roundi(pl.light_cap)]),
			T.call("flask", pc.call("flask")),
			T.call("rune", "%d" % roundi(pl.rune_max)),
			T.call("rune_regen", "%.1f/초" % pl.rune_regen_per_sec()),
		]],
		["기타", [
			T.call("speed", "%+d%%" % spd_pct),
			T.call("cd", pc.call("cd")),
			T.call("dash_cd", pc.call("dash_cd")),
			T.call("area", pc.call("area")),
		]],
	]
	var cw := (size.x - 72.0 - 24.0) * 0.5
	var cols := [[groups[0], groups[1]], [groups[2], groups[3]]]
	var y_end := 0.0
	for c in 2:
		var x := 36.0 + float(c) * (cw + 24.0)
		var y := 220.0
		for grp: Array in cols[c]:
			Pane.text(self, Vector2(x, y), str(grp[0]), UiKit.T_HEAD, Pane.GOLD, UiKit.serif())
			Pane.rule(self, Vector2(x, y + 8.0), Vector2(x + cw, y + 8.0), false)
			y += 30.0
			for row: Array in grp[1]:
				var v := str(row[1])
				var zero := v == "0%" or v == "0"
				var rr := Rect2(x - 4.0, y - 17.0, cw + 8.0, 22.0)
				var hov := rr.has_point(_mouse)
				if hov:
					draw_rect(rr, Color(1.0, 0.86, 0.6, 0.06))
				Pane.text(self, Vector2(x, y), str(row[0]), UiKit.T_BODY, Pane.CREAM if hov else (Color(Pane.DIM, 0.75) if zero else Pane.DIM))
				Pane.text(self, Vector2(x + cw, y), v, UiKit.T_BODY, Color(Pane.DIM, 0.6) if zero else Pane.NUM, UiKit.body_b(), 2)
				_hits.append([rr, str(row[0]), PackedStringArray([str(row[2])])])
				y += 21.0
			y += 14.0
		y_end = maxf(y_end, y)
	# 아래: 무기와 자동 룬 자리
	var wy := maxf(y_end + 4.0, size.y - 150.0)
	Pane.text(self, Vector2(36.0, wy), "무기와 자동 룬", UiKit.T_HEAD, Pane.GOLD, UiKit.serif())
	Pane.rule(self, Vector2(36.0, wy + 8.0), Vector2(size.x - 36.0, wy + 8.0), false)
	var weq: Dictionary = g.equip.get("weapon", {})
	var wname: String = str(weq["name"]) if not weq.is_empty() else {"hunter": "장궁", "mage": "등불 지팡이"}.get(pl.class_id, "대검")
	var wr := Rect2(36.0, wy + 22.0, 62.0, 62.0)
	if weq.is_empty():
		Pane.well(self, wr, 0)
	else:
		_bag_item_bg(wr, weq, wr.has_point(_mouse))
		_bag_item_art(wr, weq, 1.0)
		_hits.append([wr, wname, PackedStringArray(), Gear.grade_color(int(weq["grade"])), true, weq, null, "짐 창(I)에서 바꿈"])
	Pane.text(self, Vector2(wr.end.x + 12.0, wy + 44.0), wname, UiKit.T_HEAD, Gear.grade_color(int(weq.get("grade", 1))).lightened(0.1) if not weq.is_empty() else Pane.CREAM, UiKit.serif())
	Pane.text(self, Vector2(wr.end.x + 12.0, wy + 64.0), "자동 룬 그릇 · " + str(ci.get("vessel", "룬 그릇")), UiKit.T_BODY, Pane.DIM)
	var keys := _vessel_keys()
	var rs := 38.0
	for k in keys.size():
		var key: String = keys[keys.size() - 1 - k]
		var rr2 := Rect2(size.x - 36.0 - rs - float(k) * (rs + 6.0), wy + 34.0, rs, rs)
		var ai := bar.auto_tip_info(key)
		Pane.well(self, rr2, 1 if rr2.has_point(_mouse) else 0)
		UiKit.draw_skill_icon(self, rr2.grow(-5.0), bar.icon_key("auto_" + key), UiKit.TINT_AUTO)
		_hits.append([rr2, str(ai.get("name", key)), PackedStringArray([str(ai.get("desc", ""))])])


func _draw_char() -> void:
	var pl := world.player
	var ww := W_CHAR
	var ci := world.data.class_info()
	var origin := str(ci.get("origin", ""))
	var role := str(ci.get("role", ""))
	var sub := ("%s 출신 · %s · 레벨 %d" % [origin, role, pl.level]) if origin != "" else "레벨 %d" % pl.level
	if world.save_name != "":
		sub = "%s · %s" % [world.save_name, sub]
	_text_center(ww * 0.5, 97.0, sub, 14, UiKit.BONE_DIM, UiKit.body_b())
	var q := str(ci.get("quote", ""))
	if q != "":
		_text_center(ww * 0.5, 116.0, "「%s」" % q, 13, Color(UiKit.BONE_DIM, 0.7), UiKit.serif())
	var xr := Rect2(PAD + 6.0, 125.0, ww - (PAD + 6.0) * 2.0, 6.0)
	UiKit.draw_xp_bar(self, xr, pl.xp / maxf(pl.xp_next(), 1.0))
	_text_right(xr.end.x, 145.0, "경험치 %d / %d" % [roundi(pl.xp), roundi(pl.xp_next())], UiKit.T_SMALL, Color(UiKit.BONE_DIM, 0.8), UiKit.body())
	# --- 가운데 = 직업 문장: 새긴 룬 원 안에 쥔 무기 새김, 직업 빛으로 은은히 숨쉰다
	var wglyph := str(WEAPON_GLYPH.get(pl.weapon, "greatsword"))
	var lc: Array = ci.get("light", [1.0, 0.6, 0.25])
	var light := Color(float(lc[0]), float(lc[1]), float(lc[2])) if lc.size() >= 3 else Color(1.0, 0.6, 0.25)
	# g1.3.187 장비 칸 다시 짜기(디아블로4·POE2 종이 인형 자리): 부위 모양대로 크기가 다르다 — 무기 2×4 · 갑옷 2×3 ·
	# 투구·장갑·장화 2×2 · 목걸이·반지 1×1. 왼쪽 = 투구·갑옷·장갑, 오른쪽 = 무기(룬 그릇)·장화, 가운데 아래 = 목걸이·반지 둘.
	# 칸 = 검은 돌 홈 + 흰빛 합금 실선(7단계 UI 기준서 — 쇠·청동·리벳 금지), 빈 칸은 부위 실루엣을 흐리게.
	var top := 154.0
	var u := 30.0          # 한 칸 단위(px)
	var gap := 10.0
	var cw := 2.0 * u      # 2칸 너비
	var col_h := 2.0 * u + 3.0 * u + 2.0 * u + 2.0 * gap   # 왼쪽 줄 = 투구 + 갑옷 + 장갑
	var xl := PAD + 4.0
	var xrt := ww - PAD - 4.0 - cw
	var jew := 40.0
	var mid := Vector2(ww * 0.5, top + (col_h - jew - gap) * 0.5)
	var rad := minf((col_h - jew - gap) * 0.5, (xrt - xl - cw) * 0.5 - 14.0)
	var breath := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.0016)
	for k in 6:   # 빛 번짐(가운데가 가장 밝고 바깥으로 꺼짐)
		draw_circle(mid, rad * (1.0 - float(k) * 0.14), Color(light, 0.018 + 0.006 * breath))
	draw_texture_rect(CIRCLE, Rect2(mid - Vector2(rad, rad), Vector2(rad, rad) * 2.0), false, Color(light, 0.42 + 0.1 * breath))
	draw_arc(mid, rad * 0.56, 0.0, TAU, 64, Color(light, 0.22), 1.2, true)
	var gr := Rect2(mid - Vector2(rad, rad) * 0.56, Vector2(rad, rad) * 1.12)
	var ei := maxi(EMBLEM_ORDER.find(wglyph), 0)
	var bright := light.lerp(Color(1.0, 0.95, 0.85), 0.3)
	draw_texture_rect_region(EMBLEMS, gr, Rect2(float(ei) * 256.0, 0.0, 256.0, 256.0), Color(bright, 0.82 + 0.18 * breath))
	var emblem := Rect2(mid - Vector2(rad, rad) * 0.62, Vector2(rad, rad) * 1.24)
	var etip := PackedStringArray()
	for l: String in [str(ci.get("verb", "")), str(ci.get("card", ""))]:
		if l != "":
			etip.append(l)
	_hits.append([emblem, str(ci.get("name", "")), etip])
	var empty := PackedStringArray(["빈 칸"])
	var y0 := top
	for e: Array in [["helm", "helm", "투구", 2.0], ["armor", "armor", "갑옷", 3.0], ["gloves", "gloves", "장갑", 2.0]]:
		var r := Rect2(xl, y0, cw, float(e[3]) * u)
		_equip_socket(r, str(e[0]), str(e[1]), str(e[2]), empty)
		y0 = r.end.y + gap
	var wname: String = {"hunter": "장궁", "mage": "등불 지팡이"}.get(pl.class_id, "대검")
	var weq: Dictionary = pl.growth.equip.get("weapon", {})
	if not weq.is_empty():
		wname = str(weq["name"])
	var vessel := str(ci.get("vessel", "룬 그릇"))
	var wr := Rect2(xrt, top, cw, 4.0 * u)
	if weq.is_empty():
		_slot_bg(wr, Color(light, 0.0))
		var gs := cw * 0.9
		draw_texture_rect_region(GLYPHS, Rect2(wr.get_center() - Vector2(gs, gs) * 0.5, Vector2(gs, gs)), _glyph_region(wglyph), Color(light.lerp(Color.WHITE, 0.3), 0.55 + 0.15 * breath))
		_hits.append([wr, wname, PackedStringArray(["%s의 무기 · 자동 룬 그릇: %s" % [str(ci.get("name", "")), vessel], "그릇에 담긴 자동 룬은 키를 누르지 않아도 자동으로 발동합니다.", "장착한 무기 없음 (기본 수치만 적용)"])])
	else:
		_equip_socket(wr, "weapon", wglyph, "무기", PackedStringArray())
	_equip_socket(Rect2(xrt, wr.end.y + gap, cw, 2.0 * u), "boots", "boots", "장화", empty)
	var jy := top + col_h - jew
	var jx := ww * 0.5 - (3.0 * jew + 2.0 * gap) * 0.5
	for e: Array in [["ring1", "ring", "반지"], ["amulet", "amulet", "목걸이"], ["ring2", "ring", "반지"]]:
		_equip_socket(Rect2(jx, jy, jew, jew), str(e[0]), str(e[1]), str(e[2]), empty)
		jx += jew + gap
	# 무기 = 룬 그릇: 무기 이름 + 그릇 이름 + 그 홈에 담긴 그릇 룬(자동)
	var wide := Rect2(PAD + 4.0, top + col_h + 16.0, ww - 2.0 * (PAD + 4.0), 56.0)
	draw_rect(wide, Color(0.03, 0.03, 0.034, 0.9))
	draw_rect(wide, Color(UiKit.ALLOY_DIM, 0.8), false, 1.0)
	_text(Vector2(wide.position.x + 14.0, wide.position.y + 24.0), wname, UiKit.T_HEAD, Gear.grade_color(int(weq.get("grade", 3))) if not weq.is_empty() else UiKit.GOLD, UiKit.serif())
	_text(Vector2(wide.position.x + 14.0, wide.position.y + 44.0), "자동 룬 그릇 · " + vessel, UiKit.T_SMALL, Color(UiKit.BONE_DIM, 0.85))
	# 그릇 룬 홈: 오른쪽 끝에서 왼쪽으로
	var keys := _vessel_keys()
	var rs := 38.0
	for k in keys.size():
		var key: String = keys[keys.size() - 1 - k]
		var rr := Rect2(wide.end.x - 10.0 - rs - float(k) * (rs + 6.0), wide.get_center().y - rs * 0.5, rs, rs)
		var ai := bar.auto_tip_info(key)
		var lines := PackedStringArray([str(ai.get("desc", ""))])
		_socket(rr, "", str(ai.get("name", key)), lines)
		draw_circle(rr.get_center(), rs * 0.44, Color(light, 0.12))
		UiKit.draw_skill_icon(self, rr.grow(-4.0), bar.icon_key("auto_" + key), UiKit.TINT_AUTO)
	# --- 능력치: 설정 이름(성장 설계 v2 5장·규칙서). 근력·기민·룬 감응은 레벨이 자동으로 올린다(Growth.stat). 빛 반경·빛 번짐은 아직 없어 넣지 않는다
	var y := wide.end.y + 22.0
	UiKit.draw_title(self, ww * 0.5, y, "능력치", 17, UiKit.BONE)
	y += 30.0
	var spd := pl.speed * (1.0 + (pl.buff_speed if pl.buff_t > 0.0 else 0.0))
	var spd_pct := roundi((spd / maxf(pl._speed_base, 0.01) - 1.0) * 100.0)
	var rows := [
		[Terms.name_of("hp"), "%d / %d" % [roundi(pl.hp), roundi(pl.hp_max)], Terms.tip_of("hp")],
		[Terms.name_of("rune"), "%d / %d" % [roundi(pl.rune), roundi(pl.rune_max)], Terms.tip_of("rune")],
		[Terms.name_of("regen"), "%.1f/초" % pl.hp_regen_per_sec(), Terms.tip_of("regen")],
		[Terms.name_of("rune_regen"), "%.1f/초" % pl.rune_regen_per_sec(), Terms.tip_of("rune_regen")],
		[Terms.name_of("power"), "%d" % roundi(pl.base_dmg * pl.dmg_mul()), Terms.tip_of("power")],
		[Terms.name_of("speed"), "%+d%%" % spd_pct, Terms.tip_of("speed")],
		[Terms.name_of("crit"), "%d%%" % roundi(pl.crit * 100.0), Terms.tip_of("crit")],
		[Terms.name_of("crit_mul"), "%d%%" % roundi(pl.crit_mul * 100.0), Terms.tip_of("crit_mul")],
	]
	var colw := (ww - PAD * 2.0 - 24.0) * 0.5
	for i in rows.size():
		var cx := PAD + 4.0 + float(i % 2) * (colw + 24.0)
		var ry := y + floorf(float(i) / 2.0) * 22.0
		var rr := Rect2(cx - 2.0, ry - 16.0, colw + 4.0, 22.0)
		var hov := rr.has_point(_mouse)
		if hov:
			draw_rect(rr, Color(1.0, 0.75, 0.4, 0.06))
		_text(Vector2(cx, ry), str(rows[i][0]), UiKit.T_BODY, UiKit.BONE if hov else UiKit.BONE_DIM)
		_text_right(cx + colw, ry, str(rows[i][1]), UiKit.T_BODY, UiKit.AMBER)
		draw_line(Vector2(cx, ry + 7.0), Vector2(cx + colw, ry + 7.0), Color(0.36, 0.28, 0.18, 0.3), 1.0)
		_hits.append([rr, str(rows[i][0]), PackedStringArray([str(rows[i][2])])])


## 짐 = 장비·소지품 창(12-23 밤 2판 — 성훈 님 「모바일 중국산 양산겜 UI」 뒤, 참고작 PC 창 결로 다시).
## 구운 판(돌 + 합금 테, assets/ui/pane/bag.png) 한 장에: 위 왼쪽 = 낀 장비(부위마다 칸 크기가 다름 — 무기 2×4 · 갑옷 2×3 ·
## 투구·장갑·장화 2×2 · 목걸이·반지 1×1, 캐릭터 모델 없이 칸 배치가 몸), 위 오른쪽 = 능력치 줄(작고 촘촘하게),
## 가운데 = 거르기·정리·부수기, 아래 = 10열 짐 칸(46px), 맨 아래 = 빛 조각 · 짐 수.
## 등급은 칸을 칠하지 않고 안쪽 테 한 줄 + 바닥 옅은 빛(Pane.well). 오른쪽 누름 = 끼기, 끌기 = 옮기기, Ctrl 누름 = 잠그기.
func _draw_bag() -> void:
	var pl := world.player
	var g := pl.growth
	_bag_cells.clear()
	_bag_eq.clear()
	Ash.t = float(Time.get_ticks_msec()) * 0.001
	draw_texture_rect(PANE_BAG, Rect2(Vector2.ZERO, size), false)
	var tx := Pane.header(self, size.x, "소지품", _close_rect(), _close_hover) + 30.0
	if bag_tab == "record":
		bag_tab = "gear"
	for t: Array in BAG_TABS:
		if str(t[0]) == "record":   # 기록은 메뉴의 「기록」 창으로 옮김(12-23)
			continue
		var on := str(t[0]) == bag_tab
		var probe := Rect2(Vector2(tx - 8.0, 30.0), Vector2(60.0, 30.0))
		var lr := Pane.tab(self, Vector2(tx, 49.0), str(t[1]), on, probe.has_point(_mouse), 16)
		_tab_rects.append([lr, str(t[0])])
		tx += lr.size.x + 14.0
	var body := Rect2(30.0, 76.0, size.x - 60.0, size.y - 76.0 - 30.0)
	match bag_tab:
		"gear":
			_bag_gear(body)
		"rune":
			_bag_runes(body)
	# 맨 아래 줄: 빛 조각 · (부수기 중이면 고른 것) · 짐 수
	var by := size.y - 40.0
	Pane.rule(self, Vector2(34.0, by - 26.0), Vector2(size.x - 34.0, by - 26.0), false)
	if bag_tab == "gear" and bag_salv:
		_bag_salv_bar(Rect2(34.0, by - 20.0, size.x - 68.0, 30.0))
	else:
		Ash.mat(self, Vector2(48.0, by - 5.0), 26.0, "light", Color.WHITE)
		var sw := Pane.text(self, Vector2(66.0, by), "%d" % g.shards, UiKit.T_BODY, Pane.NUM, UiKit.body_b())
		Pane.text(self, Vector2(72.0 + sw, by), "빛 조각", UiKit.T_BODY, Pane.DIM)
		_hits.append([Rect2(34.0, by - 20.0, 140.0, 28.0), "빛 조각", PackedStringArray([Terms.tip_of("shards")])])
	if bag_tab == "gear" and not bag_salv:
		var full := g.bag.size() >= g.bag_size()
		Pane.text(self, Vector2(size.x - 36.0, by), "%d / %d" % [g.bag.size(), g.bag_size()], UiKit.T_BODY, Ash.DANGER if full else Pane.CREAM, UiKit.body_b(), 2)
		Pane.text(self, Vector2(size.x - 100.0, by), "칸", UiKit.T_BODY, Pane.DIM, null, 2)
	if _gdrag and _gpress >= 0 and _gpress < g.bag.size():   # 끌고 있는 장비
		var dr := Rect2(_mouse - Vector2(BAG_CELL, BAG_CELL) * 0.6, Vector2(BAG_CELL, BAG_CELL) * 1.2)
		_bag_item_art(dr, g.bag[_gpress], 0.85)


## 낀 장비 자리(창 안 좌표 기준 왼쪽 위에서). 칸 크기 = 부위 모양.
## 낀 장비 12칸(12-23 성훈 님 장비 12칸, UI·UX 기획서 v2 몸 배치): 왼쪽 = 투구·견갑·상의·장갑 / 오른쪽 = 무기·보조·하의·장화 /
## 가운데 = 목걸이 · 숨등 · 아래 줄 반지·허리띠·반지. 사람 모양(모델)은 두지 않음 — 칸 크기·자리가 부위를 말한다.
const DOLL := {
	"helm": Rect2(0, 0, 60, 60), "shoulder": Rect2(0, 66, 60, 60), "armor": Rect2(0, 132, 60, 80), "gloves": Rect2(0, 218, 60, 60),
	"weapon": Rect2(208, 0, 60, 110), "offhand": Rect2(208, 116, 60, 60), "pants": Rect2(208, 182, 60, 60), "boots": Rect2(208, 248, 60, 60),
	"amulet": Rect2(114, 18, 40, 40), "ring1": Rect2(72, 240, 40, 40), "belt": Rect2(114, 240, 40, 40), "ring2": Rect2(156, 240, 40, 40),
}
const DOLL_H := 308.0
const DOLL_NAMES := {"weapon": "무기", "offhand": "보조", "helm": "투구", "shoulder": "견갑", "armor": "상의", "gloves": "장갑", "pants": "하의",
	"boots": "장화", "amulet": "목걸이", "belt": "허리띠", "ring1": "반지", "ring2": "반지"}


## 장비 탭: 낀 장비 + 능력치 줄 + 거르기 줄 + 짐 칸.
func _bag_gear(body: Rect2) -> void:
	var pl := world.player
	var g := pl.growth
	var o := body.position + Vector2(8.0, 10.0)
	var glyphs := {"weapon": str(WEAPON_GLYPH.get(pl.weapon, "greatsword")), "ring1": "ring", "ring2": "ring"}
	# 낀 장비 자리를 먼저 보게: 등불빛 웅덩이(따뜻한 빛) + 살짝 밝은 판 — 회색 그림이 회색 돌에 묻히지 않게(12-23 3차)
	var dc := o + Vector2(135, DOLL_H * 0.5)
	Ash.glow(self, dc, Vector2(190, 175), Color(1.0, 0.72, 0.42), 0.2)
	draw_colored_polygon(Ash.chamfer(Rect2(o - Vector2(4, 4), Vector2(276, DOLL_H + 4)), 10.0), Color(1.0, 0.9, 0.75, 0.035))
	for k: String in DOLL:
		var r: Rect2 = DOLL[k]
		_bag_equip_cell(Rect2(o + r.position, r.size), k, str(glyphs.get(k, k)), str(DOLL_NAMES[k]))
	if g.offhand_kind == "":   # 양손 무기: 보조 칸 잠김(낀 것이 있어도 힘을 안 씀)
		var orr := Rect2(o + DOLL["offhand"].position, DOLL["offhand"].size)
		draw_colored_polygon(Ash.chamfer(orr.grow(-3.0), 6.0), Color(0.03, 0.028, 0.026, 0.6))
		Pane.text(self, orr.get_center() + Vector2(0, 5), "보조", UiKit.T_SMALL, Pane.DIM, UiKit.body_b(), 1)
		_hits.append([orr, "보조 무기 칸", PackedStringArray(["두 손 무기를 쥐고 있어 비어 있습니다. 한손 무기(검과 방패·쌍도끼·쌍석궁)를 쥐면 쓸 수 있습니다."])])
	# 숨등(가운데): 담긴 빛
	var lr := Rect2(o + Vector2(98, 82), Vector2(72, 72))
	Pane.well(self, lr, 1 if lr.has_point(_mouse) else 0)
	UiKit.draw_breath(self, lr.grow(-12.0), pl.light / maxf(pl.light_cap, 1.0))
	Pane.text(self, Vector2(lr.get_center().x, lr.end.y + 20.0), "숨등 %d" % floori(pl.light), UiKit.T_BODY, Pane.CREAM, UiKit.body_b(), 1)
	_hits.append([lr, "숨등 %d / %d" % [floori(pl.light), roundi(pl.light_cap)], PackedStringArray([Terms.tip_of("lamp")])])
	# 능력치 줄(오른쪽)
	var sx := o.x + 276.0
	var sw := body.end.x - 6.0 - sx
	var ci := world.data.class_info()
	Pane.text(self, Vector2(sx, o.y + 16.0), str(ci.get("name", "")), UiKit.T_HEAD, Pane.GOLD, UiKit.serif())
	Pane.text(self, Vector2(sx + sw, o.y + 16.0), "레벨 %d" % pl.level, UiKit.T_BODY, Pane.CREAM, UiKit.body_b(), 2)
	var xr := Rect2(sx, o.y + 26.0, sw, 4.0)
	UiKit.draw_xp_bar(self, xr, pl.xp / maxf(pl.xp_next(), 1.0))
	_hits.append([xr.grow(6.0), "경험치", PackedStringArray(["%d / %d" % [roundi(pl.xp), roundi(pl.xp_next())]])])
	var dmg := roundi(pl.base_dmg * pl.dmg_mul())
	Pane.text(self, Vector2(sx, o.y + 62.0), "공격력", UiKit.T_BODY, Pane.DIM)
	Pane.text(self, Vector2(sx + sw, o.y + 64.0), "%d" % dmg, UiKit.T_NUM, Pane.NUM, UiKit.serif(), 2)
	_hits.append([Rect2(sx - 4.0, o.y + 38.0, sw + 8.0, 32.0), "공격력", PackedStringArray([Terms.tip_of("power")])])
	Pane.rule(self, Vector2(sx, o.y + 76.0), Vector2(sx + sw, o.y + 76.0), false)
	var spd := pl.speed * (1.0 + (pl.buff_speed if pl.buff_t > 0.0 else 0.0))
	var spd_pct := roundi((spd / maxf(pl._speed_base, 0.01) - 1.0) * 100.0)
	# 묶음마다 작은 머리 + 줄(12-24 「뭐가 뭔지 모르겠다」 — 공격·방어·회복, 쓸모없는 줄(레벨로 오른 피해)은 뺌)
	var bag_groups := [
		["공격", [["crit", "%d%%" % roundi(pl.crit * 100.0)], ["crit_mul", "%d%%" % roundi(pl.crit_mul * 100.0)]]],
		["방어", [["hp", "%d" % roundi(pl.hp_max)], ["guard", "%d%%" % roundi(g.gear("guard") * 100.0)]]],
		["회복·자원", [["regen", "%.1f/초" % pl.hp_regen_per_sec()], ["rune", "%d" % roundi(pl.rune_max)], ["rune_regen", "%.1f/초" % pl.rune_regen_per_sec()]]],
		["기타", [["speed", "%+d%%" % spd_pct]]],
	]
	var ry := o.y + 96.0
	for grp: Array in bag_groups:
		Pane.text(self, Vector2(sx, ry), str(grp[0]), UiKit.T_SMALL, Color(Pane.GOLD, 0.8), UiKit.body_b())
		ry += 19.0
		for row: Array in grp[1]:
			var k := str(row[0])
			var rr := Pane.stat(self, sx, ry, sw, Terms.name_of(k), str(row[1]), _mouse, UiKit.T_BODY)
			_hits.append([rr, Terms.name_of(k), PackedStringArray([Terms.tip_of(k)])])
			ry += 19.0
		ry += 4.0
	# 거르기 · 정리 · 부수기
	var ty := o.y + DOLL_H + 40.0
	Pane.rule(self, Vector2(body.position.x + 4.0, o.y + DOLL_H + 12.0), Vector2(body.end.x - 4.0, o.y + DOLL_H + 12.0))
	var fx := body.position.x + 6.0
	for f: Array in BAG_FILTERS:
		var on := bag_filter == str(f[0])
		var probe := Rect2(Vector2(fx - 6.0, ty - 20.0), Vector2(56.0, 28.0))
		var fr := Pane.tab(self, Vector2(fx, ty), str(f[1]), on, probe.has_point(_mouse), 15)
		_buttons.append([fr, "bag_filter", str(f[0])])
		fx += fr.size.x + 8.0
	var rx := body.end.x - 6.0
	for e: Array in [["분해" if not bag_salv else "분해 끝내기", "bag_salv"], ["정렬", "bag_sort"]]:
		var lw := UiKit.body_b().get_string_size(str(e[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_BODY).x
		var at := Vector2(rx - lw, ty)
		var probe2 := Rect2(at + Vector2(-8, -20), Vector2(lw + 16.0, 28.0))
		var br := Pane.tab(self, at, str(e[0]), str(e[1]) == "bag_salv" and bag_salv, probe2.has_point(_mouse), 15)
		_buttons.append([br, str(e[1]), null])
		rx -= lw + 26.0
	# 짐 칸(넘치면 휠로 줄 단위 굴림)
	var gy := ty + 14.0
	var bottom := body.end.y - 34.0
	var step := BAG_CELL + BAG_GAP
	var vis_rows := maxi(int(floorf((bottom - gy + BAG_GAP) / step)), 1)
	var nrows := ceili(float(g.bag_size()) / float(BAG_COLS))
	_bag_top = clampi(_bag_top, 0, maxi(nrows - vis_rows, 0))
	var gw := float(BAG_COLS) * step - BAG_GAP
	var gx := body.get_center().x - gw * 0.5
	_bag_grid = Rect2(gx, gy, gw, float(mini(vis_rows, nrows)) * step)
	for row in mini(vis_rows, nrows):
		for col in BAG_COLS:
			var i := (row + _bag_top) * BAG_COLS + col
			if i >= g.bag_size():
				break
			var r := Rect2(gx + float(col) * step, gy + float(row) * step, BAG_CELL, BAG_CELL)
			_bag_cells.append([r, i])
			if i < g.bag.size() and (g.bag[i] as Dictionary).has("slot"):
				_bag_cell(r, g.bag[i], i)
			else:
				Pane.well(self, r, 2 if (_gdrag and r.has_point(_mouse)) else 0)
	if nrows > vis_rows:   # 넘치면 오른쪽에 굴림 막대(「▼ 10칸 더」 글 대신 — 12-24 창 글 점검)
		var tr := Rect2(_bag_grid.end.x + 5.0, _bag_grid.position.y, 4.0, _bag_grid.size.y)
		draw_rect(tr, Color(0, 0, 0, 0.45))
		var th := tr.size.y * float(vis_rows) / float(nrows)
		var ty0 := tr.position.y + (tr.size.y - th) * float(_bag_top) / float(maxi(nrows - vis_rows, 1))
		draw_rect(Rect2(tr.position.x, ty0, tr.size.x, th), Color(Pane.LINE, 0.9))


## 여럿 부수기 중 아래 줄: 고른 수 · 받는 것 · 부수기 단추(되돌릴 수 없음 = 빨강).
func _bag_salv_bar(r: Rect2) -> void:
	var g := world.player.growth
	var n := _salv_pick.size()
	var gain := {}
	for i: Variant in _salv_pick:
		if int(i) < g.bag.size():
			var y := Gear.salvage_yield(world.data.balance.get("gear", {}), g.bag[int(i)])
			for k2: String in y:
				gain[k2] = int(gain.get(k2, 0)) + int(y[k2])
	var by := r.position.y + 20.0
	Pane.text(self, Vector2(r.position.x + 4.0, by), "고른 장비 %d개" % n if n > 0 else "분해할 장비를 고르세요", UiKit.T_BODY, Pane.CREAM)
	var gx2 := r.position.x + 120.0
	for k2: String in ["light", "dust"]:
		if int(gain.get(k2, 0)) > 0:
			Ash.mat(self, Vector2(gx2 + 10.0, by - 5.0), 22.0, k2, Color.WHITE)
			Pane.text(self, Vector2(gx2 + 24.0, by), "+%d" % int(gain[k2]), UiKit.T_BODY, Pane.NUM, UiKit.body_b())
			gx2 += 64.0
	if n > 0:
		var pr := Rect2(Vector2(r.end.x - 130.0, r.position.y - 2.0), Vector2(130.0, 32.0))
		var hov := pr.has_point(_mouse)
		Ash.plaque(self, pr, "분해", 1 if hov else 0, Ash.DANGER, true, 0.0, 16)
		_buttons.append([pr, "bag_salv_do", null])


## 끼운 칸 하나: 빈 칸이면 부위 실루엣을 흐리게, 끼었으면 렌더 그림 + 등급 빛. 누르면 짐으로.
func _bag_equip_cell(r: Rect2, key: String, glyph: String, label: String) -> void:
	var it: Dictionary = world.player.growth.equip.get(key, {})
	var hov := r.has_point(_mouse)
	_bag_eq.append([r, key])
	var g := world.player.growth
	var takes := false
	if _gdrag and _gpress >= 0 and _gpress < g.bag.size():   # 끌고 있는 장비가 들어갈 수 있는 칸만 밝힘
		var dit: Dictionary = g.bag[_gpress]
		takes = g.can_equip(dit) and Gear.slot_of_key(key) == str(dit.get("slot", ""))
	if it.is_empty():
		Pane.well(self, r, 2 if takes else (1 if hov else 0))
		var gs := minf(r.size.x, r.size.y) * 0.62
		# 빈 칸: 그 부위 그림을 잿빛 그림자로(견갑·하의·허리띠·보조도 제 모양 — 투구 그림 되풀이 X)
		var eg := Rect2(r.get_center() - Vector2(gs, gs) * 0.62, Vector2(gs, gs) * 1.24)
		if GLYPH_ORDER.has(glyph) or not Ash.item(self, eg, glyph, Color(0.3, 0.29, 0.28, 0.42)):
			_glyph_in(Rect2(r.get_center() - Vector2(gs, gs) * 0.5, Vector2(gs, gs)), glyph, Color(0.78, 0.74, 0.68, 0.22))
		_hits.append([r, label, PackedStringArray()])
		return
	_bag_item_bg(r, it, hov, takes)
	_bag_item_art(r, it, 1.0)
	_rune_grooves(r, it)
	_buttons.append([r, "unequip", key])
	_hits.append([r, str(it["name"]), PackedStringArray(), Gear.grade_color(int(it["grade"])), true, it, null, "클릭: 장착 해제"])


## 룬 줄 홈(12-24 룬 특색 — 룬 특색 스레드 방향 ②): 장비에 붙은 룬 줄 하나 = 칸 아래 테에 판 홈 하나.
## 안 깨어난 줄 = 재가 찬 식은 홈, 깨어난 줄(빛 붓기 +5/+10/+15) = 홈 바닥이 탐. 테두리 빛 없이 홈 바닥에서만.
func _rune_grooves(r: Rect2, it: Dictionary) -> void:
	var n := (it.get("lines", []) as Array).size()
	if n <= 0:
		return
	var aw := 0
	var steps: Array = (Gear.craft_cfg(world.data.balance.get("gear", {})).get("pour", {}) as Dictionary).get("awaken", [5, 10, 15])
	for st: Variant in steps:
		if int(it.get("lit", 0)) >= int(st):
			aw += 1
	var gw := 9.0
	var gh := 4.0
	var gap := 4.0
	var tw := float(n) * gw + float(n - 1) * gap
	var x0 := r.get_center().x - tw * 0.5
	var y0 := r.end.y - gh - 4.0
	for i in n:
		var g := Rect2(x0 + float(i) * (gw + gap), y0, gw, gh)
		draw_rect(g.grow(1.0), Color(0, 0, 0, 0.75))                       # 판 홈 그늘
		draw_line(g.position + Vector2(-1, g.size.y + 1.5), g.end + Vector2(1, 1.5), Color(0.75, 0.68, 0.56, 0.35), 1.0)   # 아래 빛받이
		if i < aw:
			draw_rect(g, Color(0.55, 0.22, 0.05))
			draw_rect(Rect2(g.position + Vector2(1, gh * 0.45), Vector2(gw - 2.0, gh * 0.55)), Color(1.0, 0.72, 0.32))   # 홈 바닥 속빛
		else:
			draw_rect(g, Color(0.16, 0.15, 0.14))                             # 재가 찬 식은 홈


## 소지품 i를 낀다(무기 종류가 다르면 바꿔 쥐기 시작). 못 끼면 까닭을 알린다 — 말없이 안 되면 고장처럼 보임(12-22 점검).
func _equip_try(i: int, key := "") -> void:
	var it: Dictionary = world.player.growth.bag[i]
	var why := world.equip_gear(i, key)
	if why != "":
		world.events.push(&"gear_denied", {"why": why if why != "낄 수 없습니다" else _equip_why(it, key)})


## 이 장비를 (key 칸에) 못 끼는 까닭 — 화면 알림 글.
func _equip_why(it: Dictionary, key := "") -> String:
	var g := world.player.growth
	if str(it.get("slot", "")) == "weapon" and str(it.get("cls", g.class_id)) != g.class_id:
		return "장착 불가: 다른 직업 무기"
	if key != "" and Gear.slot_of_key(key) != str(it.get("slot", "")):
		return "장착 불가: %s 칸 장비가 아님" % str(Gear.SLOT_NAMES_KO.get(Gear.slot_of_key(key), key))
	return "장착 불가"


## 짐 칸 하나: 그림 + 표시들. 마우스를 올리면 새로 주움 표시를 지움.
func _bag_cell(r: Rect2, it: Dictionary, i: int) -> void:
	var g := world.player.growth
	var hov := r.has_point(_mouse) and not _gdrag
	if _gdrag and i == _gpress:
		Pane.well(self, r, 0)
		_bag_cells.append([r, i])
		_buttons.append([r, "gear_equip", i])
		return
	var pass_f := _bag_pass(it)
	_bag_item_bg(r, it, hov or (_gdrag and r.has_point(_mouse)))
	_bag_item_art(r, it, 1.0 if pass_f else 0.25)
	if not pass_f:   # 거르기에서 빠진 칸은 등급 빛까지 어둡게
		draw_colored_polygon(Ash.chamfer(r.grow(-3.0), 6.0), Color(0.03, 0.028, 0.026, 0.72))
	var grade := int(it.get("grade", 1))
	if int(it.get("lit", 0)) > 0:   # 빛 단(강화) — 왼쪽 위
		Ash.text(self, r.position + Vector2(4.0, 13.0), "+%d" % int(it["lit"]), UiKit.T_SMALL, Ash.TEXT.lerp(Gear.grade_color(grade), 0.3))
	if bool(it.get("new", false)):   # 새로 주움 — 오른쪽 위 불씨
		var p := Vector2(r.end.x - 7.0, r.position.y + 7.0)
		Ash.glow(self, p, Vector2(10, 10), Ash.EMBER, 0.6 + 0.3 * sin(Ash.t * 4.0))
		draw_circle(p, 3.0, Ash.EMBER.lerp(Color.WHITE, 0.4))
		if hov:
			it.erase("new")
	if bool(it.get("locked", false)):   # 잠금 — 오른쪽 아래 작은 자물 룬
		var p2 := Vector2(r.end.x - 9.0, r.end.y - 9.0)
		draw_rect(Rect2(p2 - Vector2(5, 2), Vector2(10, 8)), Ash.TEXT_DIM)
		draw_arc(p2 + Vector2(0, -2), 3.5, PI, TAU, 8, Ash.TEXT_DIM, 1.6)
	if str(it.get("slot", "")) == "weapon" and str(it.get("cls", "")) != world.player.class_id:
		draw_rect(r.grow(-3.0), Color(0, 0, 0, 0.55))   # 다른 직업 무기: 어둡게
	if bag_salv and _salv_pick.has(i):
		draw_rect(r.grow(-2.0), Color(Ash.DANGER, 0.22))
		draw_polyline(Ash.closed(Ash.chamfer(r.grow(1.0), 6.0)), Ash.DANGER, 2.0, true)
	if pass_f:   # 거르기에서 빠진(어둡게 한) 칸은 누르기·끌기를 받지 않음
		_buttons.append([r, "gear_equip", i])
	if pass_f:
		var cmp: Dictionary = g.equip.get(g.equip_key_for(it), {}) if g.can_equip(it) else {}
		if cmp.is_empty() and str(it.get("slot", "")) == "ring":   # 반지 칸 하나가 비면 낀 다른 반지와 비교(12-22 점검)
			cmp = g.equip.get("ring1", g.equip.get("ring2", {}))
		var hint := "클릭: 보관함에 넣기" if stash_open else ("클릭: 판매 (빛 조각 %d)" % Vendor.sell_price(world, it) if sell_open else ("클릭: 분해할 장비로 고르기" if bag_salv else "우클릭: 장착    Ctrl+클릭: 잠금"))
		_hits.append([r, str(it["name"]), PackedStringArray(), Gear.grade_color(grade), true, it, cmp, hint])


## 거르기를 지나는가.
func _bag_pass(it: Dictionary) -> bool:
	var sl := str(it.get("slot", ""))
	match bag_filter:
		"weapon":
			return sl == "weapon"
		"armor":
			return sl in ["helm", "armor", "gloves", "boots"]
		"jewel":
			return sl in ["amulet", "ring"]
	return true


## 장비 칸 바탕: 판에 파인 칸 + 등급(안쪽 테 한 줄 + 바닥 옅은 빛 — 칸을 칠하지 않음).
func _bag_item_bg(r: Rect2, it: Dictionary, hov: bool, takes := false) -> void:
	var grade := int(it.get("grade", 1))
	var gc := Gear.grade_color(grade) if grade >= 2 else Color(0, 0, 0, 0)
	Pane.well(self, r, 2 if takes else (1 if hov else 0), gc, grade >= 4)
	UiKit.grade_aura(self, r, grade)


## 장비 그림: 렌더 그림(없으면 옛 실루엣).
func _bag_item_art(r: Rect2, it: Dictionary, a: float) -> void:
	var glyph := str(it.get("kind", it.get("slot", "")))
	if str(it.get("slot", "")) == "ring":
		glyph = "ring"
	# 렌더 그림은 둘레 여백이 있어 칸보다 조금 크게(그림이 칸을 채우게) · 긴 칸(무기)은 높이에 맞춤
	var s2 := minf(r.size.y, r.size.x * 1.42) if r.size.y > r.size.x * 1.4 else r.size.x * 1.24   # 칸 밖으로 넘쳐 옆 글을 덮지 않게(12-23 3차)
	var ir := Rect2(r.get_center() - Vector2(s2, s2) * 0.5, Vector2(s2, s2))
	if not Ash.item_of(self, ir, it, Color(1, 1, 1, a)):
		_glyph_in(r, glyph if GLYPH_ORDER.has(glyph) else str(it.get("slot", "helm")), Color(Gear.grade_color(int(it.get("grade", 1))).lightened(0.25), 0.95 * a))


## 짐 칸을 놓았을 때: 끌었으면 옮기기, 아니면 누르기(부수기 고르기 · Ctrl 잠그기 · 끼기/맡기기).
func _bag_release(p: Vector2, ctrl: bool) -> void:
	var i := _gpress
	var dragged := _gdrag
	_gpress = -1
	_gdrag = false
	var g := world.player.growth
	if i < 0 or i >= g.bag.size():
		queue_redraw()
		return
	if dragged:
		for e: Array in _bag_eq:   # 낀 칸에 놓으면 끼기
			if (e[0] as Rect2).has_point(p):
				_equip_try(i, str(e[1]))
				queue_redraw()
				return
		for c: Array in _bag_cells:
			if (c[0] as Rect2).has_point(p):
				g.bag_move(i, mini(int(c[1]), g.bag.size() - 1))
				break
	elif bag_salv:
		if _salv_pick.has(i):
			_salv_pick.erase(i)
		elif not bool((g.bag[i] as Dictionary).get("locked", false)):
			_salv_pick[i] = true
	elif ctrl:
		world.gear_lock("bag:%d" % i)   # 잠그는 소리까지(World 길)
	else:
		_press("gear_equip", i)
	queue_redraw()


## 장비 칸 홈(g1.3.187): 검은 돌을 판 홈 + 흰빛 합금 실선 + 안쪽 그늘. lit = 든 장비 등급 색(테·바탕이 그 빛으로 물듦).
func _slot_bg(r: Rect2, lit: Color) -> void:
	draw_rect(r, Color(0.022, 0.022, 0.026, 0.96))
	for k in 3:   # 안쪽 그늘(홈 깊이)
		draw_rect(r.grow(-1.0 - float(k) * 2.0), Color(0, 0, 0, 0.25), false, 2.0)
	if lit.a > 0.0:
		for k in 5:   # 아래에서 위로 옅어지는 등급 빛
			var h := r.size.y * (1.0 - float(k) / 5.0)
			draw_rect(Rect2(r.position.x + 2.0, r.end.y - h, r.size.x - 4.0, h - 2.0), Color(lit, 0.035))
	draw_rect(r, Color(UiKit.ALLOY_DIM.lerp(lit, 0.6) if lit.a > 0.0 else UiKit.ALLOY_DIM, 0.95), false, 1.0)
	# 위쪽 가운데 짧은 빛선(룬 홈 도관 — 기준서의 흰빛 합금 테 장식)
	draw_line(Vector2(r.get_center().x - r.size.x * 0.22, r.position.y), Vector2(r.get_center().x + r.size.x * 0.22, r.position.y),
		Color(UiKit.LIGHT if lit.a <= 0.0 else lit, 0.55), 1.5)


## 부위 실루엣을 칸 가운데 정사각으로(긴 칸에서도 찌그러지지 않게).
func _glyph_in(r: Rect2, glyph: String, col: Color) -> void:
	var gs := minf(r.size.x, r.size.y) * 0.8
	draw_texture_rect_region(GLYPHS, Rect2(r.get_center() - Vector2(gs, gs) * 0.5, Vector2(gs, gs)), _glyph_region(glyph), col)


## 장비 칸 그림: 홈 + 등급 색 테 + 부위 실루엣(등급 색으로 새김) + 고대 유물이면 테 둘레 빛.
func _item_draw(r: Rect2, it: Dictionary) -> void:
	var grade := int(it.get("grade", 1))
	var col := Gear.grade_color(grade)
	_slot_bg(r, col)
	if not Ash.item_of(self, r.grow(r.size.x * 0.12), it):
		var glyph := str(it.get("kind", it.get("slot", "")))
		if not GLYPH_ORDER.has(glyph):
			glyph = str(it.get("slot", "helm"))
		_glyph_in(r, glyph, Color(col.lightened(0.25), 0.95))
	draw_rect(r.grow(-1.5), Color(col, 0.9), false, 1.5 if grade < 4 else 2.5)
	if grade >= 4:
		draw_rect(r.grow(1.5), Color(col, 0.35), false, 2.0)
	if str(it.get("slot", "")) == "weapon" and str(it.get("cls", "")) != world.player.class_id:
		draw_rect(r.grow(-3.0), Color(0, 0, 0, 0.55))   # 다른 직업 무기: 어둡게


## 짐 칸 하나(누르면 끼기 · 풍선 = 설명 + 낀 것과 비교).
func _item_cell(r: Rect2, it: Dictionary, i: int) -> void:
	_item_draw(r, it)
	if r.has_point(_mouse):
		draw_rect(r.grow(-1.0), Color(1.0, 0.85, 0.55, 0.7), false, 1.5)
	_buttons.append([r, "gear_equip", i])
	var g := world.player.growth
	var cmp: Dictionary = g.equip.get(g.equip_key_for(it), {}) if g.can_equip(it) else {}
	var hint := "클릭: 보관함에 넣기" if stash_open else "클릭: 장착    우클릭: 분해 (빛 조각 %d)%s" % [
		Gear.salvage_value(world.data.balance.get("gear", {}), it), "  Shift" if int(it.get("grade", 1)) >= 4 else ""]
	_hits.append([r, str(it["name"]), PackedStringArray(), Gear.grade_color(int(it["grade"])), true, it, cmp, hint])


## 캐릭터 창 장비 칸: 끼었으면 그 장비(누르면 짐으로), 비었으면 부위 실루엣.
func _equip_socket(r: Rect2, key: String, glyph: String, label: String, empty: PackedStringArray) -> void:
	var it: Dictionary = world.player.growth.equip.get(key, {})
	if it.is_empty():
		_slot_bg(r, Color(0, 0, 0, 0))
		_glyph_in(r, glyph, Color(1, 1, 1, 0.5 if r.has_point(_mouse) else 0.28))
		if r.has_point(_mouse):
			draw_rect(r.grow(-1.0), Color(1.0, 0.86, 0.6, 0.6), false, 1.2)
		_hits.append([r, label, empty])
		return
	_item_draw(r, it)
	if r.has_point(_mouse):
		draw_rect(r.grow(-1.0), Color(1.0, 0.85, 0.55, 0.7), false, 1.5)
	_buttons.append([r, "unequip", key])
	_hits.append([r, str(it["name"]), PackedStringArray(), Gear.grade_color(int(it["grade"])), true, it, null, "왼쪽 누름 · 짐으로 빼기"])


func _bag_runes(body: Rect2) -> void:
	var y := body.position.y + 8.0
	UiKit.draw_title(self, size.x * 0.5, y + 6.0, "담아 둔 자동 룬", 15, UiKit.BONE)
	y += 26.0
	var vk := _vessel_keys()
	if vk.is_empty():
		y += 44.0
	for key: String in vk:
		var ai := bar.auto_tip_info(key)
		if ai.is_empty():
			continue
		var rr := Rect2(body.position.x + 4.0, y, 44.0, 44.0)
		_socket(rr, "", str(ai.get("name", key)), PackedStringArray([str(ai.get("desc", ""))]))
		UiKit.draw_skill_icon(self, rr.grow(-5.0), bar.icon_key("auto_" + key), UiKit.TINT_AUTO)
		_text(Vector2(rr.end.x + 12.0, y + 20.0), str(ai.get("name", key)), UiKit.T_HEAD, UiKit.GOLD, UiKit.serif())
		var first := str(ai.get("desc", "")).get_slice(". ", 0).trim_suffix(".") + "."
		var l := UiKit.wrap_words(first, UiKit.body(), UiKit.T_SMALL, body.end.x - rr.end.x - 16.0)
		if l.size() > 0:
			_text(Vector2(rr.end.x + 12.0, y + 38.0), l[0] + ("…" if l.size() > 1 else ""), UiKit.T_SMALL, Color(UiKit.BONE, 0.8))
		y += 52.0
	y += 18.0
	UiKit.draw_title(self, size.x * 0.5, y, "담지 않은 룬", 15, UiKit.BONE)
	y += 22.0
	var g := world.player.growth
	var spare: Array = g.runes.filter(func(id: Variant) -> bool: return not g.vessel.has(id))
	for i in 6:
		var r := Rect2(body.position.x + 4.0 + float(i) * 60.0, y, 52.0, 52.0)
		if r.end.x > body.end.x:
			break
		if i < spare.size():
			var id := str(spare[i])
			var ai := bar.auto_tip_info(id.get_slice(".", 1)) if id.get_slice(".", 0) == world.player.class_id else {}
			var other := id.get_slice(".", 0) != world.player.class_id
			_socket(r, "", str(ai.get("name", "다른 직업의 룬")), PackedStringArray([str(ai.get("desc", "")) if not other else "이 몸에는 맞지 않는다. 그 직업으로 바꾸면 담을 수 있다."]))
			if not ai.is_empty():
				UiKit.draw_skill_icon(self, r.grow(-6.0), bar.icon_key("auto_" + id.get_slice(".", 1)), UiKit.TINT_AUTO)
			else:
				_socket(r, "rune", "", PackedStringArray(), 0.5)
		else:
			_socket(r, "rune", "", PackedStringArray(), 0.28)


## 기록: 지금 하는 일의 일지 · 맡은 부탁 · 그날의 조각 · 찾은 글(새로 읽은 것부터 — RecordBook). 올리면 전문.
func _bag_records(body: Rect2) -> void:
	var y := body.position.y + 6.0
	y = _bag_journal(body, y)
	y = _bag_favors(body, y)
	y = _bag_frags(body, y)
	var list := RecordBook.newest(world)
	if list.is_empty():
		return
	_text(Vector2(body.position.x + 2.0, y + 14.0), "찾은 글", UiKit.T_HEAD, UiKit.GOLD, UiKit.serif())
	_text_right(body.end.x, y + 14.0, "%d개" % list.size(), UiKit.T_SMALL, Color(UiKit.BONE_DIM, 0.7), UiKit.body())
	y += 24.0
	var vis := maxi(int((body.end.y - y - 18.0) / 60.0), 1)
	var top := clampi(int(_scroll.get("record", 0)), 0, maxi(list.size() - vis, 0))   # 휠로 넘긴다
	_scroll["record"] = top
	for i in range(top, mini(top + vis, list.size())):
		var rec: Dictionary = list[i]
		var row := Rect2(body.position.x, y, body.size.x, 56.0)
		var gr := Rect2(row.position + Vector2(2.0, 6.0), Vector2(44.0, 44.0))
		_socket(gr, "record", "", PackedStringArray(), 0.6)
		_text(Vector2(gr.end.x + 12.0, y + 22.0), str(rec["title"]), UiKit.T_HEAD, UiKit.GOLD, UiKit.serif())
		_text_right(body.end.x, y + 22.0, str(rec["place"]), UiKit.T_SMALL, Color(UiKit.BONE_DIM, 0.7), UiKit.body())
		var l := UiKit.wrap_words(str(rec["text"]), UiKit.body(), UiKit.T_SMALL, body.end.x - gr.end.x - 14.0)
		if l.size() > 0:
			_text(Vector2(gr.end.x + 12.0, y + 42.0), l[0] + ("…" if l.size() > 1 else ""), UiKit.T_SMALL, Color(UiKit.BONE, 0.75))
		draw_line(Vector2(body.position.x, y + 56.0), Vector2(body.end.x, y + 56.0), Color(0.36, 0.28, 0.18, 0.3), 1.0)
		_hits.append([row, str(rec["title"]), PackedStringArray([str(rec["text"]), str(rec["place"])])])
		y += 60.0
	if list.size() > vis:
		_text_center(size.x * 0.5, y + 14.0, "%d~%d / %d" % [top + 1, top + vis, list.size()], 12, Color(UiKit.BONE_DIM, 0.6))


## 방랑자의 일지 맨 위 한 편(지금 하는 일, 없으면 마지막에 끝낸 일). 올리면 온 글. 돌려주는 것 = 다음 줄 높이.
func _bag_journal(body: Rect2, y: float) -> float:
	var list := RecordBook.journal(world)
	if list.is_empty():
		return y
	var e: Dictionary = list[0]
	var top := y
	_text(Vector2(body.position.x + 2.0, y + 14.0), str(e["title"]), UiKit.T_HEAD, UiKit.GOLD, UiKit.serif())
	y += 34.0
	var last := str(e["text"]).get_slice("\n\n", str(e["text"]).get_slice_count("\n\n") - 1)
	for l in UiKit.wrap_words(last, UiKit.body(), UiKit.T_BODY, body.size.x - 14.0):
		_text(Vector2(body.position.x + 10.0, y), l, UiKit.T_BODY, Color(UiKit.BONE, 0.85))
		y += 19.0
	_hits.append([Rect2(body.position.x, top, body.size.x, y - top), str(e["title"]), PackedStringArray(str(e["text"]).split("\n\n"))])
	draw_line(Vector2(body.position.x, y - 6.0), Vector2(body.end.x, y - 6.0), Color(0.36, 0.28, 0.18, 0.5), 1.0)
	return y + 6.0


## 맡은 부탁(g1.3.354): 이름과 지금 할 일 한 줄. 돌아가면 끝나는 것은 밝게. 돌려주는 것 = 다음 줄 높이.
func _bag_favors(body: Rect2, y: float) -> float:
	var list := world.quests.favor_list()
	if list.is_empty():
		return y
	_text(Vector2(body.position.x + 2.0, y + 14.0), "맡은 부탁", UiKit.T_HEAD, UiKit.GOLD, UiKit.serif())
	y += 38.0
	for f in list:
		var on := bool(f["ready"])
		_text(Vector2(body.position.x + 10.0, y), str(f["title"]), UiKit.T_HEAD, UiKit.BONE if on else Color(UiKit.BONE, 0.85), UiKit.serif())
		_text_right(body.end.x, y, str(f["text"]), UiKit.T_SMALL, UiKit.AMBER if on else UiKit.BONE_DIM, UiKit.body())
		y += 23.0
	draw_line(Vector2(body.position.x, y - 8.0), Vector2(body.end.x, y - 8.0), Color(0.36, 0.28, 0.18, 0.5), 1.0)
	return y + 4.0


## 「그날의 조각」 여덟 칸(g1.3.312, q_m04 뒤에 열림). 찾은 칸은 금빛 번호, 빈칸은 흐린 홈. 올리면 글. 돌려주는 것 = 다음 줄 높이.
func _bag_frags(body: Rect2, y: float) -> float:
	var list := RecordBook.pieces(world)
	if list.is_empty():
		return y
	var got := 0
	for f in list:
		got += 1 if f["got"] else 0
	_text(Vector2(body.position.x + 2.0, y + 14.0), "그날의 조각", UiKit.T_HEAD, UiKit.GOLD, UiKit.serif())
	_text_right(body.end.x, y + 14.0, "%d / %d" % [got, list.size()], UiKit.T_SMALL, Color(UiKit.BONE_DIM, 0.8), UiKit.body())
	var gap := 6.0
	var s := minf(44.0, (body.size.x - gap * (list.size() - 1)) / list.size())
	var x := body.position.x + (body.size.x - s * list.size() - gap * (list.size() - 1)) * 0.5
	for i in list.size():
		var f: Dictionary = list[i]
		var r := Rect2(x + (s + gap) * i, y + 26.0, s, s)
		_socket(r, "record" if f["got"] else "", str(f["title"]), PackedStringArray([str(f["text"])] if str(f["side"]) == "" else [str(f["text"]), str(f["side"])]), 0.95)
		if f["got"]:
			draw_rect(r.grow(-2.0), Color(UiKit.GOLD, 0.75), false, 1.5)
	var end := y + 26.0 + s + 12.0
	draw_line(Vector2(body.position.x, end), Vector2(body.end.x, end), Color(0.36, 0.28, 0.18, 0.5), 1.0)
	return end + 10.0


# ------------------------------------------------------------------ 스킬 창(g1.3.179)
## 직업-기술-전체-목록-v1 6장: 탭(몸 기술 · 룬 글자 · 낱말 · 그릇 룬) · 왼쪽 = 그 갈래 전체 목록(잠긴 것도 이름·그림·여는 법)
## · 오른쪽 = 고른 기술 자세히(배우기·랭크·칸에 끼우기) · 아래 = 칸 줄 Q W │ E R │ F(목록에서 끌어 놓기).
## 참고작 대조: 디아4·로아 = 전체 목록을 먼저 보고 칸에 끼움 · 라스트 에포크 = 목록 + 자세히. 숨등·회피는 창에 없음.

## 이 직업의 기술 목록(id → 정의, GameData.skill_pool).
func _pool() -> Dictionary:
	return world.data.skill_pool(world.player.class_id)


## 정의의 그림 이름(ActionBar.def_icon → 없으면 직업 앞머리 + fx).
## 목록 줄의 그림 색: 갈래(룬·맺음)는 갈래 색, 무기 기술은 하는 일 색.
func _tint_of(it: Dictionary) -> Color:
	match book_tab:
		"letter":
			return UiKit.TINT_RUNE
		"word":
			return UiKit.TINT_WORD
	return UiKit.skill_tint(it.get("def", {}))


func _icon_of(def: Dictionary) -> String:
	var ic := ActionBar.def_icon(def)
	if ic != "":
		return ic
	var ci: Dictionary = ActionBar.CLASS_ICON.get(world.player.class_id, {})
	var key := str(ci.get("pre", "")) + str(def.get("fx", ""))
	return key if UiKit.ICON_ORDER.has(key) else "skill_q"


## 탭 하나의 목록 줄: [{id, def, name, rune, gloss, icon, lore, where, pair}]. 몸 기술 = 직업 목록(열리는 레벨 차례),
## 룬 글자 = 공용 글자 12(runes.json 차례, 이 직업의 글씨체가 있으면 그 정의), 낱말 = 공용 낱말 6.
func _book_items(tab: String) -> Array:
	var pool := _pool()
	var out: Array = []
	match tab:
		"art":
			var arts: Array = pool.values().filter(func(d: Dictionary) -> bool: return str(d.get("kind", "")) == "art")
			arts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("lv", 1)) < int(b.get("lv", 1)))
			for d: Dictionary in arts:
				out.append({"id": str(d["id"]), "def": d, "name": str(d.get("name", "")), "rune": str(d.get("rune", "")),
					"gloss": str(d.get("gloss", "")), "icon": _icon_of(d)})
		"letter":
			var letters: Dictionary = world.data.runes.get("letters", {})
			for lid: String in letters:
				if lid.begins_with("_"):
					continue
				var lt: Dictionary = letters[lid]
				var def: Dictionary = {}
				for d: Dictionary in pool.values():
					if str(d.get("kind", "")) == "letter" and str(d.get("letter", "")) == lid:
						def = d
				out.append({"id": str(def.get("id", lid)), "letter": lid, "def": def, "name": str(def.get("name", lt.get("name", lid))),
					"rune": str(lt.get("name", lid)), "gloss": str(lt.get("gloss", "")), "icon": "r_" + lid,
					"lore": str(lt.get("desc", "")), "where": str(lt.get("where", ""))})
		"word":
			var words: Dictionary = world.data.runes.get("words", {})
			for wid: String in words:
				if wid.begins_with("_"):
					continue
				var wd: Dictionary = words[wid]
				var def: Dictionary = pool.get(wid, {})
				out.append({"id": wid, "def": def, "name": str(def.get("name", wd.get("name", wid))), "rune": str(wd.get("name", wid)),
					"gloss": str(wd.get("gloss", "")), "icon": "w_" + wid, "lore": str(wd.get("desc", "")), "pair": wd.get("pair", [])})
	return out


## 그 기술이 끼워진 칸 키 이름(Q·W·E·R·F, 없으면 "").
func _slot_of(id: String) -> String:
	for st: Array in STRIP:
		var def: Dictionary = world.player.skills.get(StringName(str(st[0])), {})
		if str(def.get("id", "")) == id and id != "":
			return str(st[1])
	return ""


## 끌어서 칸에 놓을 수 있나: 몸 기술·룬 글자이고, 배웠거나(모두 열기) 이 직업의 글씨체가 있을 때.
func _can_drag(id: String) -> bool:
	var def: Dictionary = _pool().get(id, {})
	var k := str(def.get("kind", ""))
	if k != "art" and k != "letter":
		return false
	return world.player.growth.rank(StringName(id), def) > 0


## 목록을 그 기술이 보이는 줄까지 굴린다.
func _scroll_to(id: String) -> void:
	var items := _book_items(book_tab)
	for i in items.size():
		if str(items[i]["id"]) == id:
			var vis := maxi(int(floorf(_list_rect.size.y / BOOK_ROW)), 1)
			var top := int(_scroll.get(book_tab, 0))
			if i < top:
				_scroll[book_tab] = i
			elif i >= top + vis:
				_scroll[book_tab] = i - vis + 1


## 줄 하나의 상태 글과 색: 배움(랭크·칸) / 배울 수 있음 / 잠김(까닭).
func _item_state(it: Dictionary) -> Array:
	var g := world.player.growth
	var def: Dictionary = it["def"]
	var id := str(it["id"])
	if def.is_empty():
		if it.has("where"):
			return ["얻는 곳 · " + str(it["where"]), Color(UiKit.BONE_DIM, 0.75), false]
		var pr: Array = it.get("pair", [])
		return ["%s + %s" % _pair_names(pr), Color(UiKit.BONE_DIM, 0.75), false]
	var kind := str(def.get("kind", ""))
	var sl := _slot_of(id)
	if kind == "word":
		var pr: Array = def.get("pair", [])
		var on := g.rank(StringName(id), def) > 0
		var head := "%s + %s" % _pair_names(pr)
		if sl != "":
			return [head + " · F 장착", UiKit.AMBER, true]
		return [head + (" · 두 룬 기술을 E·R에" if on else " · 두 룬 기술을 배우면"), UiKit.BONE_DIM if on else Color(UiKit.BONE_DIM, 0.75), on]
	var r := g.rank(StringName(id), def)
	if r > 0:
		var t := "랭크 %d / %d" % [r, g.rank_max()] if not g.open_all else "모두 열기"
		if sl != "":
			t += " · %s 장착" % sl
		return [t, UiKit.BONE, true]
	var why := g.item_blocked(def)
	if why == "필요: 룬 기술 획득" and it.has("where"):
		return ["얻는 곳 · " + str(it["where"]), Color(UiKit.BONE_DIM, 0.75), false]
	if why != "":
		return [why, Color(UiKit.BONE_DIM, 0.75), false]
	return ["습득 가능 · 단련 점 1" if g.train_pts() > 0 else "습득 가능 · 단련 점 부족", UiKit.AMBER if g.train_pts() > 0 else UiKit.BONE_DIM, true]


func _pair_names(pr: Array) -> Array:
	var letters: Dictionary = world.data.runes.get("letters", {})
	var a := str((letters.get(str(pr[0]) if pr.size() > 0 else "", {}) as Dictionary).get("name", "?"))
	var b := str((letters.get(str(pr[1]) if pr.size() > 1 else "", {}) as Dictionary).get("name", "?"))
	return [a, b]


func _draw_book() -> void:
	var pl := world.player
	var g := pl.growth
	_rows.clear()
	_strip_rects.clear()
	# 큰 탭(액티브·패시브) + 오른쪽 단련 점·되돌리기
	var ty := 100.0
	var tx0 := PAD + 4.0
	for t: Array in [["active", "액티브"], ["passive", "패시브"]]:
		var on0 := book_top == str(t[0])
		var w0 := UiKit.serif().get_string_size(str(t[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_TITLE).x
		var r0 := Rect2(tx0 - 10.0, ty - 24.0, w0 + 20.0, 36.0)
		_tab_rects.append([r0, "top_" + str(t[0])])
		_text(Vector2(tx0, ty), str(t[1]), UiKit.T_TITLE, Pane.GOLD if on0 else (Pane.CREAM if r0.has_point(_mouse) else Pane.DIM), UiKit.serif())
		if on0:
			draw_rect(Rect2(tx0 - 2.0, ty + 7.0, w0 + 4.0, 2.0), Pane.GOLD)
		tx0 += w0 + 34.0
	if not g.open_all:
		var bx := W_SKILL - PAD - 132.0
		_button(Rect2(bx, ty - 17.0, 132.0, 24.0), "되돌리기" if world.in_camp() else "되돌리기 · 야영지에서", "reset", null, world.in_camp() and g.spent() > 0)
		_text_right(bx - 14.0, ty, "%d" % g.train_pts(), UiKit.T_HEAD, UiKit.GOLD if g.train_pts() > 0 else UiKit.BONE, UiKit.serif())
		_text_right(bx - 34.0, ty - 1.0, "단련 점", UiKit.T_BODY, UiKit.BONE_DIM)
	Pane.rule(self, Vector2(PAD, ty + 16.0), Vector2(W_SKILL - PAD, ty + 16.0), false)
	if book_top == "passive":
		_draw_passive(Rect2(PAD, ty + 30.0, W_SKILL - PAD * 2.0, size.y - 116.0 - ty - 30.0))
		_draw_strip(Rect2(PAD, size.y - 102.0, W_SKILL - PAD * 2.0, 78.0))
		return
	# 작은 탭(액티브 안 네 갈래)
	ty += 40.0
	var sx := PAD + 4.0
	for i in BOOK_TABS.size():
		var id := str(BOOK_TABS[i][0])
		var r := Pane.tab(self, Vector2(sx, ty), str(BOOK_TABS[i][1]), id == book_tab, false, 15)
		var hov := r.has_point(_mouse)
		if hov and id != book_tab:
			Pane.tab(self, Vector2(sx, ty), str(BOOK_TABS[i][1]), false, true, 15)
		_tab_rects.append([r, id])
		sx += r.size.x + 18.0
	if g.open_all:
		_text_right(W_SKILL - PAD, ty, "모두 열기(시험)", UiKit.T_SMALL, UiKit.BONE_DIM)
	var top := ty + 18.0
	var bottom := size.y - 116.0
	_list_rect = Rect2(PAD - 6.0, top, LIST_W, bottom - top)
	var det := Rect2(PAD + LIST_W + 10.0, top, W_SKILL - PAD * 2.0 - LIST_W - 4.0, bottom - top)
	if book_tab == "vessel":
		_draw_vessel_tab(_list_rect, det)
	elif book_tab == "weapon":
		_draw_weapon_tab(Rect2(_list_rect.position, Vector2(det.end.x - _list_rect.position.x, _list_rect.size.y)))
	elif book_tab == "path":
		_draw_path_tab(Rect2(_list_rect.position, Vector2(det.end.x - _list_rect.position.x, _list_rect.size.y)))
	else:
		var items := _book_items(book_tab)
		if not _sel.has(book_tab) and not items.is_empty():
			var first := str(items[0]["id"])
			for st: Array in STRIP:   # 처음 = 그 갈래 첫 칸에 끼운 기술
				if str(st[2]) == book_tab:
					first = str((pl.skills.get(StringName(str(st[0])), {}) as Dictionary).get("id", first))
					break
			_sel[book_tab] = first
		_draw_list(_list_rect, items)
		var cur: Dictionary = {}
		for it: Dictionary in items:
			if str(it["id"]) == str(_sel.get(book_tab, "")):
				cur = it
		if not cur.is_empty():
			_draw_detail(det, cur)
	_draw_strip(Rect2(PAD, size.y - 102.0, W_SKILL - PAD * 2.0, 78.0))


## 그림 한 장(한 번 불러 붙잡아 둠 — 그리는 동안만 쥐면 GL 호환 그리기에서 흰 판으로 나옴).
var _tex_cache := {}


func _tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]


## 패시브 탭(12-23 성훈 님 스킬 창 A안): 늘 켜진 것들 — 위 = 지금 쥔 무기의 특성, 아래 왼쪽 = 켠 맹세, 오른쪽 = 등불에 켜진 빛.
## 맹세·등불은 메뉴의 제 창에서 고르고(단추로 그 창을 엶), 여기는 한눈에 보는 자리.
func _draw_passive(r: Rect2) -> void:
	var pl := world.player
	var g := pl.growth
	var wid := world.data.weapon(pl.class_id)
	var tr := world.data.weapon_trait(pl.class_id, wid)
	var wname := ""
	for w: Dictionary in world.data.class_weapons(pl.class_id):
		if str(w["id"]) == wid:
			wname = str(w["name"])
	# 1) 무기 특성
	var a := Rect2(r.position, Vector2(r.size.x, 124.0))
	Pane.tip(self, a)
	var wr := Rect2(a.position + Vector2(16.0, 16.0), Vector2(92.0, 92.0))
	Pane.well(self, wr, 0)
	var weq: Dictionary = world.player.growth.equip.get("weapon", {})
	if not (not weq.is_empty() and Ash.item_of(self, wr.grow(4.0), weq)):   # 낀 무기 그림(새 묶음) → 없으면 종류 그림
		if not Ash.item(self, wr.grow(4.0), wid):
			Ash.item(self, wr.grow(4.0), str(world.data.class_info().get("weapon", "greatsword")))
	var x := wr.end.x + 18.0
	Pane.text(self, Vector2(x, a.position.y + 32.0), "무기 특성", UiKit.T_BODY, Pane.DIM, UiKit.body_b())
	Pane.text(self, Vector2(x + 70.0, a.position.y + 32.0), wname, UiKit.T_BODY, Pane.CREAM, UiKit.body_b())
	Pane.text(self, Vector2(x, a.position.y + 58.0), str(tr.get("name", "")), UiKit.T_TITLE, Pane.GOLD, UiKit.serif())
	var dy := a.position.y + 82.0
	for l in UiKit.wrap_words(str(tr.get("desc", "무기를 쥐면 그 무기의 특성이 늘 켜진다.")), UiKit.body(), 14, a.end.x - x - 18.0):
		if dy > a.end.y - 8.0:
			break
		_text(Vector2(x, dy), l, UiKit.T_BODY, UiKit.BONE)
		dy += 19.0
	# 2) 맹세
	var gap := 12.0
	var hw := (r.size.x - gap) * 0.5
	var b := Rect2(Vector2(r.position.x, a.end.y + gap), Vector2(hw, r.end.y - a.end.y - gap))
	Pane.tip(self, b)
	Pane.text(self, b.position + Vector2(18.0, 30.0), "맹세", UiKit.T_HEAD, Pane.GOLD, UiKit.serif())
	Pane.text(self, Vector2(b.end.x - 18.0, b.position.y + 30.0), "켠 맹세 %d / %d" % [g.oaths.size(), g.oath_slots()], UiKit.T_BODY, Pane.CREAM, UiKit.body_b(), 2)
	Pane.rule(self, b.position + Vector2(18.0, 42.0), Vector2(b.end.x - 18.0, b.position.y + 42.0), false)
	var defs: Dictionary = g.cfg.get("oaths", {})
	var oids: Array = defs.keys().filter(func(k: Variant) -> bool: return not str(k).begins_with("_"))
	var ocols := 6
	var ocell := minf((b.size.x - 36.0) / float(ocols), (b.size.y - 136.0) / 2.0)
	var on_names := PackedStringArray()
	for i2 in oids.size():
		var oid := str(oids[i2])
		var od: Dictionary = defs[oid]
		var on := g.oaths.has(oid)
		var orr := Rect2(Vector2(b.position.x + 18.0 + float(i2 % ocols) * ocell, b.position.y + 54.0 + float(i2 / ocols) * ocell), Vector2(ocell - 6.0, ocell - 6.0))
		var ot := _tex("res://assets/ui/oath_rune/%s_%s.png" % [oid, "on" if on else "off"])
		if ot != null:
			draw_texture_rect(ot, orr, false, Color.WHITE if on else Color(1.7, 1.62, 1.55))   # 꺼진 돌도 문양이 읽히게(어둡게 두지 않음)
		if on:
			on_names.append(str(od.get("name", oid)))
		if orr.has_point(_mouse):
			_hits.append([orr, str(od.get("name", oid)) + (" · 켜짐" if on else ""), PackedStringArray([str(od.get("desc", ""))])])
	var ny := b.position.y + 54.0 + ocell * 2.0 + 14.0
	var nline := ("켠 맹세 · " + " · ".join(on_names)) if not on_names.is_empty() else "켠 맹세가 없다 · 잿불 야영지의 세라에게서 켠다"
	for l in UiKit.wrap_words(nline, UiKit.body(), UiKit.T_BODY, b.size.x - 36.0):
		if ny > b.end.y - 50.0:
			break
		_text(Vector2(b.position.x + 18.0, ny), l, UiKit.T_BODY, Pane.CREAM if not on_names.is_empty() else Pane.DIM)
		ny += 18.0
	_button(Rect2(b.get_center().x - 90.0, b.end.y - 50.0, 180.0, 34.0), "맹세 창 열기", "book", "oath")
	# 3) 등불
	var c := Rect2(Vector2(b.end.x + gap, b.position.y), Vector2(hw, b.size.y))
	Pane.tip(self, c)
	var lit_all := 0
	var lits: Array[int] = []
	var runes: Dictionary = g.lantern.cfg.get("runes", {})
	var rids: Array = runes.keys().filter(func(k: Variant) -> bool: return not str(k).begins_with("_"))
	for rid: String in rids:
		var n := int(g.lantern.lit.get(rid, 0))
		lits.append(n)
		lit_all += n
	Pane.text(self, c.position + Vector2(18.0, 30.0), "등불", UiKit.T_HEAD, Pane.GOLD, UiKit.serif())
	Pane.text(self, Vector2(c.end.x - 18.0, c.position.y + 30.0), "켜진 빛 %d / %d" % [lit_all, rids.size() * 3], UiKit.T_BODY, Pane.CREAM, UiKit.body_b(), 2)
	Pane.rule(self, c.position + Vector2(18.0, 42.0), Vector2(c.end.x - 18.0, c.position.y + 42.0), false)
	var cols := 6
	var cell := minf((c.size.x - 36.0) / float(cols), (c.size.y - 112.0) / 2.0)
	for i: int in rids.size():
		var cr := Rect2(Vector2(c.position.x + 18.0 + float(i % cols) * cell, c.position.y + 54.0 + float(i / cols) * cell), Vector2(cell - 6.0, cell - 6.0))
		var on := lits[i] > 0
		var tp := "res://assets/ui/lantern_rune/%s_%s.png" % [str(LanternPage.ART.get(rids[i], rids[i])), "on" if on else "off"]
		if _tex(tp) != null:
			draw_texture_rect(_tex(tp), cr, false, Color.WHITE if on else Color(1.7, 1.62, 1.55))
		for d in 3:   # 단 셋 = 점 셋
			draw_circle(Vector2(cr.get_center().x - 8.0 + float(d) * 8.0, cr.end.y - 2.0), 2.4, Pane.GOLD if d < lits[i] else Color(0.3, 0.27, 0.23))
		if cr.has_point(_mouse):
			_hits.append([cr, "%s의 룬" % str(runes[rids[i]]["name"]), PackedStringArray(["켜진 단 %d / 3" % lits[i]])])
	var lit_names := PackedStringArray()
	for i in lits.size():
		if lits[i] > 0:
			lit_names.append("%s %d단" % [str(runes[rids[i]]["name"]), lits[i]])
	var ly := c.position.y + 54.0 + cell * 2.0 + 14.0
	var lline := ("켜진 룬 · " + " · ".join(lit_names)) if not lit_names.is_empty() else "켜진 룬이 없다 · 룬을 얻어 등불에 걸고 모은 빛을 부어 켠다"
	for l in UiKit.wrap_words(lline, UiKit.body(), UiKit.T_BODY, c.size.x - 36.0):
		if ly > c.end.y - 50.0:
			break
		_text(Vector2(c.position.x + 18.0, ly), l, UiKit.T_BODY, Pane.CREAM if not lit_names.is_empty() else Pane.DIM)
		ly += 18.0
	_button(Rect2(c.get_center().x - 90.0, c.end.y - 50.0, 180.0, 34.0), "등불 창 열기", "book", "lantern")


func _draw_list(lr: Rect2, items: Array) -> void:
	var vis := maxi(int(floorf(lr.size.y / BOOK_ROW)), 1)
	var top := clampi(int(_scroll.get(book_tab, 0)), 0, maxi(items.size() - vis, 0))
	_scroll[book_tab] = top
	var y := lr.position.y
	for i in range(top, mini(items.size(), top + vis)):
		var it: Dictionary = items[i]
		var id := str(it["id"])
		var row := Rect2(lr.position.x, y, lr.size.x - 10.0, BOOK_ROW - 4.0)
		_rows.append([row, id])
		UiProbe.box(self, row, "스킬 목록 줄")
		var sel := id == str(_sel.get(book_tab, ""))
		var hov := row.has_point(_mouse)
		if sel:
			draw_rect(row, Color(1.0, 0.86, 0.6, 0.09))
			draw_rect(Rect2(row.position, Vector2(3.0, row.size.y)), Pane.GOLD)
		elif hov:
			draw_rect(row, Color(1.0, 0.86, 0.6, 0.05))
		var st := _item_state(it)
		var lit := bool(st[2])
		var ir := Rect2(row.position + Vector2(8.0, (row.size.y - 40.0) * 0.5), Vector2(40.0, 40.0))
		Pane.well(self, ir, 0)
		if lit:   # 성질 색 옅은 빛을 칸 바닥에(그림이 모두 같은 주황 선으로 보이지 않게)
			Ash.glow(self, ir.get_center(), ir.size * 0.5, _tint_of(it), 0.22)
		UiKit.draw_skill_icon(self, ir.grow(-4.0), str(it["icon"]), _tint_of(it), 1.0 if lit else 0.4)
		var sl := _slot_of(id)
		if sl != "":
			UiKit.draw_keycap(self, ir.end - Vector2(4.0, 4.0), sl, 10, true)
		var tx := ir.end.x + 12.0
		var nm := str(it["name"])
		_text(Vector2(tx, row.position.y + 20.0), nm, UiKit.T_HEAD, UiKit.GOLD if lit else Color(UiKit.GOLD, 0.5), UiKit.serif())
		# 오른쪽(12-23 3차 — 줄 오른쪽 절반이 비었음): 룬빛·재사용 + 랭크 점, 성질 색 마름모
		var rx := row.end.x - 10.0
		var d2: Dictionary = it.get("def", {})
		var costs := PackedStringArray()
		if float(d2.get("cost", 0)) > 0.0:
			costs.append("룬빛 %d" % roundi(float(d2["cost"])))
		if float(d2.get("cd", 0)) > 0.0:
			costs.append("%s초" % str(snappedf(float(d2["cd"]), 0.1)))
		var cw := 0.0
		if not costs.is_empty():
			var ct := " · ".join(costs)
			cw = UiKit.body().get_string_size(ct, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_SMALL).x
			_text(Vector2(rx - cw, row.position.y + 20.0), ct, UiKit.T_SMALL, Color(Pane.DIM, 0.95 if lit else 0.6))
			Ash.diamond(self, Vector2(rx - cw - 10.0, row.position.y + 15.0), 4.0, Color(_tint_of(it), 0.9 if lit else 0.45))
		if not d2.is_empty() and book_tab != "word":
			var rk := world.player.growth.rank(StringName(id), d2)
			var rm := world.player.growth.rank_max()
			for d in rm:
				var pc := Vector2(rx - float(rm - 1 - d) * 11.0 - 4.0, row.position.y + 34.0)
				var pts := PackedVector2Array([pc + Vector2(0, -4), pc + Vector2(4, 0), pc + Vector2(0, 4), pc + Vector2(-4, 0)])
				if d < rk:
					draw_colored_polygon(pts, Pane.GOLD)
				else:
					pts.append(pts[0])
					draw_polyline(pts, Color(Pane.DIM, 0.5), 1.0, true)
			cw = maxf(cw, float(rm) * 11.0 + 8.0)
		var l2 := UiKit.wrap_words(str(st[0]), UiKit.body(), UiKit.T_SMALL, row.end.x - tx - 6.0 - cw - 10.0)
		if l2.size() > 0:
			_text(Vector2(tx, row.position.y + 38.0), l2[0] + ("…" if l2.size() > 1 else ""), UiKit.T_SMALL, st[1] as Color)
		y += BOOK_ROW
	# 굴림 띠(넘치면) — 휠 또는 띠를 잡아 끌어 굴림
	_bar_span = maxi(items.size() - vis, 0)
	_bar_zone = Rect2(lr.end.x - 10.0, lr.position.y, 12.0, float(vis) * BOOK_ROW - 4.0)
	if items.size() > vis:
		var bar_r := Rect2(lr.end.x - 7.0, lr.position.y, 5.0, float(vis) * BOOK_ROW - 4.0)
		draw_rect(bar_r, Color(0.36, 0.28, 0.18, 0.4))
		var k0 := float(top) / float(items.size())
		var k1 := float(top + vis) / float(items.size())
		var hot := _bar_drag or _bar_zone.has_point(_mouse)
		draw_rect(Rect2(bar_r.position.x, bar_r.position.y + bar_r.size.y * k0, 5.0, bar_r.size.y * (k1 - k0)), Color(1.0, 0.78, 0.45, 1.0 if hot else 0.8))
	_text(Vector2(lr.position.x + 4.0, lr.end.y + 2.0), "%d개" % items.size(), UiKit.T_SMALL, Color(UiKit.BONE_DIM, 0.6))
	_more_marks(lr, top, items.size() - top - vis)


## 고른 기술 자세히: 큰 그림 · 이름 「글자」 · 뜻 · 하는 일 · 수치 · (글자) 얻는 곳 · (낱말) 두 글자 · 랭크·배우기·끼우기.
func _draw_detail(dr: Rect2, it: Dictionary) -> void:
	var pl := world.player
	var g := pl.growth
	var def: Dictionary = it["def"]
	var id := str(it["id"])
	Pane.tip(self, dr)
	UiProbe.box(self, dr, "스킬 설명판")
	var x0 := dr.position.x + 14.0
	var xr := dr.end.x - 14.0
	var st := _item_state(it)
	var lit := bool(st[2])
	var big := Rect2(Vector2(x0, dr.position.y + 14.0), Vector2(68.0, 68.0))
	Pane.well(self, big, 0)
	UiKit.draw_skill_icon(self, big.grow(-6.0), str(it["icon"]), _tint_of(it), 1.0 if lit else 0.45)
	var tx := big.end.x + 14.0
	_text(Vector2(tx, dr.position.y + 38.0), str(it["name"]), UiKit.T_TITLE, UiKit.GOLD, UiKit.serif())
	var kind_line := ""
	match book_tab:
		"art":
			kind_line = "무기 스킬 · Q·W 장착 · 레벨 %d 해금" % int(def.get("lv", 1))
		"letter":
			kind_line = "룬 스킬 · E·R 장착"
		"word":
			kind_line = "궁극기 · E·R의 두 룬 스킬 조합으로 F 해금"
	_text(Vector2(tx, dr.position.y + 62.0), kind_line, UiKit.T_BODY, Color(_tint_of(it), 0.95))
	var y := dr.position.y + 98.0
	draw_line(Vector2(x0, y - 8.0), Vector2(xr, y - 8.0), LINE, 1.0)
	var ww := xr - x0
	var btn_top := dr.end.y - (62.0 if g.open_all else 96.0)   # 모두 열기면 단추 한 줄뿐 — 아래가 비지 않게
	# 글자·낱말의 뜻(공용) — 이 직업 정의가 없어도 보인다
	if str(it.get("lore", "")) != "":
		for l in UiKit.wrap_words(str(it["lore"]), UiKit.body(), UiKit.T_BODY, ww):
			_text(Vector2(x0, y + 10.0), l, UiKit.T_BODY, Color(UiKit.BONE, 0.7), UiKit.body())
			y += 18.0
		y += 6.0
	if book_tab == "letter":
		var found := g.open_all or g.glyphs.has(str(it.get("letter", "")))
		_text(Vector2(x0, y + 10.0), ("찾음 · " if found else "얻는 곳 · ") + str(it.get("where", "")), UiKit.T_SMALL, UiKit.AMBER if found else UiKit.BONE_DIM, UiKit.body_b())
		y += 22.0
	if book_tab == "word":
		y = _draw_pair(Vector2(x0, y + 2.0), it.get("pair", [])) + 8.0
	if def.is_empty():
		_text(Vector2(x0, y + 14.0), "미획득 %s" % ("룬 스킬" if book_tab == "letter" else "궁극기"), UiKit.T_BODY, Color(UiKit.BONE_DIM, 0.8))
		return
	var tip := ActionBar.skill_tip(def, "ult" if book_tab == "word" else "skill")
	for l in UiKit.wrap_words(str(tip.get("desc", "")), UiKit.body(), 14, ww):
		if y + 20.0 > btn_top:
			break
		_text(Vector2(x0, y + 12.0), l, UiKit.T_BODY, UiKit.BONE)
		y += 20.0
	y += 4.0
	var tags := str(tip.get("tags", "")).replace("룬 기술 「%s」 · " % str(def.get("rune", "")), "")
	for l in UiKit.wrap_words(tags, UiKit.body_b(), UiKit.T_SMALL, ww):
		if y + 18.0 > btn_top:
			break
		_text(Vector2(x0, y + 12.0), l, UiKit.T_SMALL, Color(UiKit.AMBER, 0.85), UiKit.body_b())
		y += 17.0
	var r := g.rank(StringName(id), def)
	var stats: PackedStringArray = tip.get("stats", PackedStringArray())
	if r > 1:
		stats.insert(0, "랭크 %d: 이 기술 피해 +%d%%" % [r, roundi((g.rank_k(StringName(id), def) - 1.0) * 100.0)])
	# 진화(랭크를 올리면) 줄 자리를 먼저 남겨 둠: 수치 줄보다 갈림 길이 더 중요(12-23 2차 — 자리가 없어 안 보였음)
	var evd: Dictionary = def.get("evo", {})
	var n_ev := 0
	for ek: Variant in evd:
		if evd[ek] is Dictionary and str((evd[ek] as Dictionary).get("name", "")) != "":
			n_ev += 1
	var ev_room := (36.0 + 18.0 * float(mini(n_ev, 4))) if n_ev > 0 else 0.0
	for sline in stats:
		for l in UiKit.wrap_words(sline, UiKit.body(), UiKit.T_SMALL, ww):
			if y + 17.0 > btn_top - ev_room:
				break
			_text(Vector2(x0, y + 12.0), l, UiKit.T_SMALL, UiKit.BONE_DIM)
			y += 17.0
	# 랭크를 올리면 갈리는 길(진화): 남은 자리에 랭크 차례로 — 닿은 줄은 밝게, 고른 갈래는 금빛 마름모
	var ev: Dictionary = def.get("evo", {})
	if not ev.is_empty() and y + 44.0 < btn_top:
		y += 8.0
		Pane.rule(self, Vector2(x0, y), Vector2(xr, y), false)
		_text(Vector2(x0, y + 20.0), "랭크를 올리면", UiKit.T_HEAD, Pane.GOLD, UiKit.serif())
		y += 28.0
		var keys: Array = ev.keys().filter(func(k: Variant) -> bool: return ev[k] is Dictionary and str((ev[k] as Dictionary).get("name", "")) != "")
		keys.sort_custom(func(a2: Variant, b2: Variant) -> bool: return int((ev[a2] as Dictionary).get("rank", 0)) * 10 + str(a2).length() < int((ev[b2] as Dictionary).get("rank", 0)) * 10 + str(b2).length())
		var on_keys := g.evo_keys(id, def)
		var pick := str(g.evo.get(id, ""))
		for k: Variant in keys:
			var e: Dictionary = ev[k]
			if y + 18.0 > btn_top - 4.0:
				break
			var br := Growth.evo_branch(str(k), e)
			var reach := r >= int(e.get("rank", 99))
			var lit2 := on_keys.has(k)
			var mark := "공통" if br == "" else ("갈래 " + br.to_upper())
			if br != "" and br == pick:
				Ash.diamond(self, Vector2(x0 + 4.0, y + 7.0), 3.0, Pane.GOLD)
			var head := "랭크 %d · %s · %s" % [int(e.get("rank", 0)), mark, str(e["name"])]
			_text(Vector2(x0 + 14.0, y + 12.0), head, UiKit.T_SMALL, Pane.GOLD if lit2 else (UiKit.BONE if reach else Color(UiKit.BONE_DIM, 0.75)), UiKit.body_b())
			var hw := UiKit.body_b().get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_SMALL).x
			var dl := UiKit.wrap_words(str(e.get("desc", "")), UiKit.body(), 12, xr - x0 - hw - 26.0)
			if dl.size() > 0:
				_text(Vector2(x0 + 22.0 + hw, y + 12.0), dl[0] + ("…" if dl.size() > 1 else ""), UiKit.T_SMALL, Color(UiKit.BONE_DIM, 0.85 if reach else 0.6))
			y += 18.0
	# 아래: 랭크 점 · 배우기 / 올리기 · 칸에 끼우기
	draw_line(Vector2(x0, btn_top), Vector2(xr, btn_top), LINE, 1.0)
	var by := btn_top + 12.0
	if book_tab == "word":
		var on := _slot_of(id) != ""
		_text(Vector2(x0, by + 17.0), "F 장착 중" if on else "조건: E·R에 %s · %s 장착" % _pair_names(def.get("pair", [])), UiKit.T_BODY, UiKit.AMBER if on else UiKit.BONE_DIM)
		_text(Vector2(x0, by + 38.0), "랭크 = 두 룬 기술 랭크의 낮은 쪽 · 지금 %d" % r, UiKit.T_SMALL, Color(UiKit.BONE_DIM, 0.8))
		return
	var why := g.item_blocked(def)
	if not g.open_all:   # 1줄: 랭크 점 · 랭크 글 · 배우기 / 랭크 올리기
		for d in g.rank_max():
			draw_circle(Vector2(x0 + 6.0 + float(d) * 14.0, by + 13.0), 5.0, UiKit.AMBER if d < r else Color(0.25, 0.2, 0.14))
		_text(Vector2(x0 + 76.0, by + 18.0), ("랭크 %d / %d" % [r, g.rank_max()]) if r > 0 else "미습득", UiKit.T_SMALL, UiKit.BONE_DIM)
		if r > 0:
			_button(Rect2(xr - 140.0, by, 140.0, 26.0), "랭크 올리기 · 1점", "rank", id, g.train_pts() > 0 and r < g.rank_max())
		else:
			_button(Rect2(xr - 140.0, by, 140.0, 26.0), "배우기 · 1점", "learn", id, g.train_pts() > 0 and why == "")
	var ey := by + 34.0 if not g.open_all else by
	var keys: Array = STRIP.filter(func(s2: Array) -> bool: return str(s2[2]) == book_tab)
	var ex := x0
	for s2: Array in keys:   # 2줄: 칸에 끼우기
		var here := _slot_of(id) == str(s2[1])
		_button(Rect2(ex, ey, 84.0, 26.0), ("%s 장착 중" if here else "%s에 장착") % str(s2[1]), "equip", [str(s2[0]), id], r > 0 and not here)
		ex += 90.0
	var note := "" if r > 0 else why   # 누를 수 없는 까닭만 남김
	if why == "필요: 룬 기술 획득":
		note = "글자를 찾으면 배울 수 있다"
	var nl := UiKit.wrap_words(note, UiKit.body(), UiKit.T_SMALL, xr - ex - 4.0)
	for i in mini(nl.size(), 2):
		_text(Vector2(ex + 4.0, ey + 11.0 + float(i) * 14.0 + (7.0 if nl.size() == 1 else 0.0)), nl[i], UiKit.T_SMALL, Color(UiKit.BONE_DIM, 0.75))


## 낱말의 두 글자: [그림 이름 · 가졌나/배웠나] + [그림 이름] = 낱말. 돌려주는 값 = 다음 y.
func _draw_pair(p: Vector2, pr: Array) -> float:
	var g := world.player.growth
	var letters: Dictionary = world.data.runes.get("letters", {})
	var x := p.x
	for i in mini(pr.size(), 2):
		var lid := str(pr[i])
		var r := g.rank(StringName(lid))
		var have := g.open_all or g.glyphs.has(lid)
		var ir := Rect2(Vector2(x, p.y), Vector2(34.0, 34.0))
		UiKit.draw_skill_icon(self, ir, "r_" + lid, UiKit.TINT_RUNE, 1.0 if have else 0.4)
		var nm := str((letters.get(lid, {}) as Dictionary).get("name", lid))
		_text(Vector2(ir.end.x + 6.0, p.y + 15.0), nm, UiKit.T_HEAD, UiKit.GOLD if have else Color(UiKit.GOLD, 0.5), UiKit.serif())
		_text(Vector2(ir.end.x + 6.0, p.y + 31.0), "배움" if r > 0 else ("찾음" if have else "못 찾음"), UiKit.T_SMALL, UiKit.AMBER if r > 0 else UiKit.BONE_DIM)
		x = ir.end.x + 6.0 + maxf(UiKit.serif().get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_HEAD).x, 32.0) + 14.0
		if i == 0:
			_text(Vector2(x, p.y + 23.0), "+", UiKit.T_HEAD, UiKit.BONE_DIM, UiKit.body_b())
			x += 22.0
	return p.y + 40.0


## 아래 칸 줄: Q W │ E R │ F. 칸마다 그림 · 키 · 큰 이름 · 글자 · 상태. 끌고 있으면 받는 칸이 빛난다.
func _draw_strip(sr: Rect2) -> void:
	var pl := world.player
	var g := pl.growth
	Pane.rule(self, Vector2(sr.position.x, sr.position.y - 8.0), Vector2(sr.end.x, sr.position.y - 8.0))
	var drag_kind := str((_pool().get(_drag_id, {}) as Dictionary).get("kind", "")) if _drag_id != "" else ""
	var gap := 18.0
	var cw := (sr.size.x - gap * 2.0) / 5.0
	var x := sr.position.x
	var groups := {"art": "무기 스킬", "letter": "룬 스킬", "word": "궁극기"}
	var last_kind := ""
	for i in STRIP.size():
		var key := str(STRIP[i][0])
		var kname := str(STRIP[i][1])
		var kind := str(STRIP[i][2])
		if last_kind != "" and kind != last_kind:   # 갈래 사이 틈 + 새긴 마름모
			var c := Vector2(x + gap * 0.5, sr.position.y + 34.0)
			draw_line(c - Vector2(0, 26), c + Vector2(0, 26), Color(0, 0, 0, 0.5), 1.0)
			draw_line(c - Vector2(-1, 26), c + Vector2(1, 26), Color(Pane.LINE, 0.35), 1.0)
			Ash.diamond(self, c, 3.0, Color(Pane.LINE, 0.8))
			x += gap
		if kind != last_kind:
			_text(Vector2(x + 2.0, sr.position.y + 8.0), str(groups[kind]), UiKit.T_SMALL, Color(UiKit.BONE_DIM, 0.7), UiKit.body_b())
		last_kind = kind
		var cell := Rect2(x, sr.position.y + 12.0, cw - 6.0, sr.size.y - 12.0)
		_strip_rects.append([cell, key, kind])
		var def: Dictionary = pl.skills.get(StringName(key), {})
		var open := g.slot_open(StringName(key))
		var usable := not def.is_empty() and pl.skill_usable(StringName(key))
		var ir := Rect2(cell.position + Vector2(2.0, 6.0), Vector2(50.0, 50.0))
		if drag_kind != "" and drag_kind == kind:
			Pane.well(self, ir, 3 if cell.has_point(_mouse) else 2)
		elif cell.has_point(_mouse):
			draw_rect(cell, Color(1.0, 0.86, 0.6, 0.05))
			Pane.well(self, ir, 1)
		else:
			Pane.well(self, ir, 0)
		if not def.is_empty():
			UiKit.draw_skill_icon(self, ir.grow(-5.0), _icon_of(def), UiKit.skill_tint(def), 1.0 if usable else 0.4)
		UiKit.draw_keycap(self, Vector2(ir.position.x + 9.0, ir.position.y + 3.0), kname, 10, open)
		var tx := ir.end.x + 8.0
		var nm := str(def.get("name", "빈 칸"))
		var lw := cell.end.x - tx
		var fs := 14
		while fs > 11 and UiKit.serif().get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > lw:
			fs -= 1
		_text(Vector2(tx, ir.position.y + 17.0), nm, fs, UiKit.GOLD if usable else Color(UiKit.GOLD, 0.55), UiKit.serif())
		var state := ""
		if not open:
			state = "레벨 %d에 열림" % g.unlock_level(StringName(key))
		elif not usable and not def.is_empty():
			state = g.blocked_reason(StringName(key), def)
			if state == "":
				state = "미습득"
		elif kind == "word":
			state = "E + R"
		_text(Vector2(tx, ir.position.y + 36.0), state, UiKit.T_SMALL, Color(UiKit.BONE_DIM, 0.8))
		x += cw


## 그릇 룬 탭: 왼쪽 = 그릇 칸(누르면 가진 룬 중 다음 것으로 바꿔 담음) · 오른쪽 = 담긴 룬 설명.
## 전직 대표 기술을 목록에서 바로 배우려 하면(아직 전직 전) 말없이 갈래가 정해지지 않게 전직 탭으로 데려간다(g1.3.560).
func _to_path_tab(def: Dictionary) -> bool:
	var g := world.player.growth
	if str(def.get("path", "")) == "" or g.path != "" or g.open_all:
		return false
	book_tab = "path"
	_path_arm = ""
	queue_redraw()
	return true


## 쥔 무기의 전직 갈래 [[id, 정의]…](balance growth.paths 차례).
func _weapon_paths() -> Array:
	var pl := world.player
	var wid := world.data.weapon(pl.class_id)
	var out: Array = []
	var ps: Dictionary = (world.data.balance.get("growth", {}) as Dictionary).get("paths", {})
	for pid: String in ps:
		if ps[pid] is Dictionary and str(ps[pid].get("cls", "")) == pl.class_id and str(ps[pid].get("weapon", "")) == wid:
			out.append([pid, ps[pid]])
	return out


## 전직 탭(g1.3.560, 성훈 님 12-24 「아직 안된거 전부 수정」 — 「전직은 열리지 않습니다」): 쥔 무기의 두 갈래를 나란히 —
## 하는 일·키우는 것·레벨 15 대표 기술·레벨 45 둘째 기술 · 조건(레벨·단련 점·준비 중) · 「이 길로 전직」을 한 번 더 눌러 확정.
## 전직 = 대표 기술을 배우는 순간(Growth.learn). 야영지 룬 횃불 되돌리기로 언제든 다시 고름. 무기마다 따로(World.set_weapon).
func _draw_path_tab(r: Rect2) -> void:
	_bar_span = 0
	var pl := world.player
	var g := pl.growth
	var paths := _weapon_paths()
	var w0 := str(world.data.class_info().get("weapon", ""))
	var wname := str(world.data.kit(pl.class_id).get("name", GameData.WEAPON_NAMES.get(w0, w0)))
	var head := "%s 전직 · %s" % [wname, ("「%s」" % str(g.path_def().get("name", g.path))) if g.path != "" else "아직 고르지 않음"]
	_text(Vector2(r.position.x + 4.0, r.position.y + 18.0), head, 15, Pane.GOLD if g.path != "" else UiKit.BONE, UiKit.serif())
	if paths.is_empty():
		_text(Vector2(r.position.x + 4.0, r.position.y + 50.0), "이 무기에는 아직 전직 갈래가 없다.", 13, UiKit.BONE_DIM)
		return
	var foot := 40.0
	var top := r.position.y + 30.0
	var gap := 12.0
	var cw := (r.size.x - gap * float(paths.size() - 1)) / float(paths.size())
	var arts: Dictionary = (world.data.class_info().get("arts", {}) as Dictionary).duplicate()
	arts.merge(world.data.class_info().get("arts_soon", {}))   # 연출 전이라 받는 판에서 빠진 갈래 기술 — 이름만
	for i in paths.size():
		var pid := str(paths[i][0])
		var pd: Dictionary = paths[i][1]
		var card := Rect2(Vector2(r.position.x + float(i) * (cw + gap), top), Vector2(cw, r.end.y - top - foot))
		_path_card(card, pid, pd, arts)
	var note := "전직은 레벨 %d에 대표 기술을 배우는 순간 정해진다 · 야영지 룬 횃불에서 단련을 되돌리면 언제든 무료로 다시 고른다 · 무기마다 따로" % int((paths[0][1] as Dictionary).get("lv1", 15))
	_text(Vector2(r.position.x + 4.0, r.end.y - 14.0), note, 12, UiKit.BONE_DIM)


## 무기 탭(12-24, 성훈 님 「새 무기 다섯이 아직 꺼져 있다」): 이 직업의 무기 넷을 나란히 — 그림·특성·가진 장비·바꿔 쥐기.
## 손에 쥔 무기 = 무기 칸에 낀 장비라, 단추는 소지품에서 그 종류 가운데 가장 좋은 것을 낀다(World.equip_gear, 3초).
func _draw_weapon_tab(r: Rect2) -> void:
	_bar_span = 0
	var list := world.data.class_weapons(world.player.class_id)
	var foot := 26.0
	var gap := 10.0
	var h := (r.size.y - foot - gap * float(list.size() - 1)) / maxf(float(list.size()), 1.0)
	for i in list.size():
		_weapon_row(Rect2(r.position.x, r.position.y + float(i) * (h + gap), r.size.x, minf(h, 112.0)), list[i])
	_text(Vector2(r.position.x + 4.0, r.end.y - 8.0), "무기 스킬·전직: 무기별 구성 · 룬 스킬·궁극기: 모든 무기 공용", 13, UiKit.BONE_DIM)


## 소지품에서 이 무기 종류 가운데 점수가 가장 높은 것({} = 없음).
func _best_weapon(wid: String) -> Dictionary:
	var g := world.player.growth
	var best := {}
	for it: Dictionary in g.bag:
		if world.weapon_of(it) == wid and (best.is_empty() or Gear.score(g.gear_cfg, it) > Gear.score(g.gear_cfg, best)):
			best = it
	return best


func _weapon_row(r: Rect2, w: Dictionary) -> void:
	var g := world.player.growth
	var id := str(w["id"])
	var ready := bool(w["ready"])
	var held := ready and id == world.data.weapon()
	Pane.tip(self, r)
	UiProbe.box(self, r, "무기")
	if held:
		draw_rect(r.grow(-3.0), Color(Pane.GOLD, 0.55), false, 2.0)
	var a := 1.0 if ready else 0.45
	var ic := Rect2(r.position + Vector2(12.0, (r.size.y - 84.0) * 0.5), Vector2(84.0, 84.0))
	Pane.well(self, ic, 0)
	if CharacterSlots.PICS.has(id):
		draw_texture_rect(CharacterSlots.PICS[id], ic.grow(-5.0), false, Color(1, 1, 1, a))
	else:
		var m := CharacterSlots.MARKS.find(id)
		if m >= 0:
			draw_texture_rect_region(CharacterSlots.MARKS_TEX, ic.grow(-10.0), Rect2(m * 128, 0, 128, 128), Color(1, 1, 1, a))
	var bw := 168.0
	var x0 := ic.end.x + 16.0
	var ww := r.end.x - bw - 34.0 - x0
	var tr: Dictionary = w["trait"]
	_text(Vector2(x0, r.position.y + 28.0), str(w["name"]), 20, Color(Pane.GOLD if held else Pane.CREAM, a), UiKit.serif())
	var nw := UiKit.serif().get_string_size(str(w["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	_text(Vector2(x0 + nw + 12.0, r.position.y + 27.0), str(tr.get("name", "")), 13, Color(UiKit.AMBER, 0.9 * a), UiKit.body_b())
	var y := r.position.y + 50.0
	for l in _clip_lines(str(tr.get("desc", "")), 13, ww, 2 if r.size.y < 96.0 else 3):
		_text(Vector2(x0, y), l, 13, Color(UiKit.BONE, 0.85 * a))
		y += 18.0
	_hits.append([Rect2(ic.position, Vector2(r.end.x - bw - 20.0 - ic.position.x, ic.size.y)), str(w["name"]), PackedStringArray([str(tr.get("name", "")), str(tr.get("desc", ""))]), UiKit.GOLD, 0])
	# 오른쪽: 가진 장비 + 단추
	var br := Rect2(r.end.x - bw - 14.0, r.end.y - 44.0, bw, 30.0)
	var tx := br.get_center().x
	var it: Dictionary = g.equip.get("weapon", {}) if held else _best_weapon(id)
	if not ready:
		Pane.text(self, Vector2(tx, r.get_center().y + 5.0), "준비 중", 15, UiKit.BONE_DIM, UiKit.serif(), 1)
		return
	if not it.is_empty():
		var nm := str(it.get("name", ""))
		while nm.length() > 1 and UiKit.body_b().get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x > bw + 6.0:
			nm = nm.substr(0, nm.length() - 2) + "…"
		Pane.text(self, Vector2(tx, r.position.y + 28.0), nm, 13, Gear.grade_color(int(it.get("grade", 1))).lightened(0.2), UiKit.body_b(), 1)
	if held:
		Pane.text(self, Vector2(tx, br.get_center().y + 3.0 if not it.is_empty() else r.get_center().y + 5.0), "장착 중", 15, Pane.GOLD, UiKit.serif(), 1)
	elif world.swap_to == id:
		_button(br, "교체 중 · %.1f초" % maxf(world.swap_t, 0.0), "", null, false)
		queue_redraw()
	elif it.is_empty() and id != world.data.default_weapon():
		Pane.text(self, Vector2(tx, br.get_center().y - 6.0), "보유한 %s 없음" % str(w["name"]), 13, UiKit.BONE_DIM, UiKit.body(), 1)
	elif not world.player.is_calm():
		_button(br, "전투 중 교체 불가", "", null, false)
		queue_redraw()
	else:
		_button(br, "무기 교체", "weapon_hold", int(it.get("uid", -1)))


## 글을 너비 w에 n줄까지. 넘치면 n줄 안에서 끝나는 문장까지만, 그런 문장이 없으면 마지막 줄 끝을 「…」로(다 읽기 = 풍선).
func _clip_lines(text: String, fs: int, w: float, n: int) -> PackedStringArray:
	var all := UiKit.wrap_words(text, UiKit.body(), fs, w)
	if all.size() <= n:
		return all
	var sentences := text.split(". ")
	var keep := ""
	for i in sentences.size():
		var cand := ". ".join(sentences.slice(0, i + 1))
		if not cand.ends_with("."):
			cand += "."
		if UiKit.wrap_words(cand, UiKit.body(), fs, w).size() > n:
			break
		keep = cand
	if keep != "":
		return UiKit.wrap_words(keep, UiKit.body(), fs, w)
	var out := all.slice(0, n)
	var last := out[n - 1]
	while last.length() > 1 and UiKit.body().get_string_size(last + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		last = last.substr(0, last.length() - 1)
	out[n - 1] = last + "…"
	return out


func _path_card(card: Rect2, pid: String, pd: Dictionary, arts: Dictionary) -> void:
	var pl := world.player
	var g := pl.growth
	var chosen := g.path == pid
	var other := g.path != "" and not chosen
	Pane.tip(self, card)
	UiProbe.box(self, card, "전직 갈래")
	if chosen:
		draw_rect(card.grow(-3.0), Color(Pane.GOLD, 0.55), false, 2.0)
	var dim := 0.5 if other else 1.0
	var x0 := card.position.x + 16.0
	var ww := card.size.x - 32.0
	var y := card.position.y + 34.0
	_text(Vector2(x0, y), str(pd.get("name", pid)), 22, Color(Pane.GOLD, dim), UiKit.serif())
	if chosen:
		_text_right(card.end.x - 16.0, y - 2.0, "전직함", 14, Pane.GOLD, UiKit.serif())
	y += 24.0
	for l in UiKit.wrap_words(str(pd.get("line", "")), UiKit.body(), 14, ww):
		_text(Vector2(x0, y), l, 14, Color(UiKit.BONE, dim))
		y += 19.0
	var axes: Array = pd.get("axes", [])
	if not axes.is_empty():
		_text(Vector2(x0, y), "키우는 것 · " + " · ".join(PackedStringArray(axes.map(func(a: Variant) -> String: return str(a)))), 12, Color(UiKit.AMBER, 0.85 * dim), UiKit.body_b())
		y += 14.0
	Pane.rule(self, Vector2(x0, y), Vector2(card.end.x - 16.0, y), false)
	y += 10.0
	var btn_h := 30.0
	# 대표 기술 = 그림 + 설명 두 줄, 둘째 기술 = 한 줄(이름·레벨). 줄에 마우스를 올리면 다 읽힌다(풍선).
	for step: Array in [["adv1", "lv1", "대표 기술"], ["adv2", "lv2", "둘째 기술"]]:
		var first := str(step[0]) == "adv1"
		var sid := str(pd.get(str(step[0]), ""))
		var def: Dictionary = _pool().get(sid, arts.get(sid, {}))
		var lv := int(pd.get(str(step[1]), 15))
		var known := g.rank(StringName(sid), def) > 0
		var isz := 48.0 if first else 38.0
		var ic := Rect2(Vector2(x0, y), Vector2(isz, isz))
		Pane.well(self, ic, 0)
		if not def.is_empty():
			UiKit.draw_skill_icon(self, ic.grow(-4.0), _icon_of(def), UiKit.skill_tint(def), (1.0 if known else 0.55) * dim)
		var tx := ic.end.x + 12.0
		var soon := bool(def.get("soon", false))
		var tag := "레벨 %d · %s%s" % [lv, str(step[2]), " · 배움" if known else (" · 준비 중" if soon else "")]
		_text(Vector2(tx, y + (15.0 if first else 13.0)), tag, 12, Color(UiKit.AMBER if known else UiKit.BONE_DIM, dim), UiKit.body_b())
		_text(Vector2(tx, y + (37.0 if first else 32.0)), str(def.get("name", sid)), 17 if first else 15, Color(Pane.CREAM, dim), UiKit.serif())
		var desc := str(ActionBar.skill_tip(def, "skill").get("desc", "")) if not def.is_empty() and not soon else ""
		if soon:
			desc = "동작·이펙트를 만드는 중인 기술 — 다 붙으면 열린다"
		var row := Rect2(Vector2(x0, y), Vector2(ww, isz))
		y += isz + 4.0
		if first:
			var lines := _clip_lines(desc, 13, ww, 3)
			for l in lines:
				_text(Vector2(x0, y + 13.0), l, 13, Color(UiKit.BONE, 0.85 * dim))
				y += 18.0
			row.size.y = y - row.position.y
			y += 8.0
		if desc != "":
			_hits.append([row, str(def.get("name", sid)), PackedStringArray([tag, desc]), UiKit.GOLD, 0])
	# 아래: 고르기 단추 또는 지금 상태
	var br := Rect2(Vector2(x0, card.end.y - btn_h - 16.0), Vector2(ww, btn_h))
	var adv1 := str(pd.get("adv1", ""))
	var lv1 := int(pd.get("lv1", 15))
	var ready := _pool().has(adv1)
	if chosen:
		var adv2 := str(pd.get("adv2", ""))
		var msg := "둘째 기술은 레벨 %d에 「무기 기술」 탭에서 배운다" % int(pd.get("lv2", 45))
		if g.rank(StringName(adv2), _pool().get(adv2, {})) > 0:
			msg = "두 기술을 모두 배웠다 · Q·W 칸에 끌어 끼운다"
		elif g.level >= int(pd.get("lv2", 45)) and _pool().has(adv2):
			msg = "둘째 기술을 배울 수 있다 · 「무기 기술」 탭"
		_text(Vector2(x0, br.position.y + 20.0), msg, 13, Pane.CREAM)
	elif other:
		_text(Vector2(x0, br.position.y + 20.0), "다른 갈래로 전직함 · 바꾸려면 야영지 룬 횃불에서 되돌리기", 13, UiKit.BONE_DIM)
	elif g.open_all:
		_text(Vector2(x0, br.position.y + 20.0), "모두 열기(시험) — 고르지 않고 다 씀", 13, UiKit.BONE_DIM)
	elif not ready:
		_text(Vector2(x0, br.position.y + 20.0), "준비 중인 전직", 13, UiKit.BONE_DIM)
	elif g.level < lv1:
		_button(br, "레벨 %d에 고를 수 있다 · 지금 %d" % [lv1, g.level], "", null, false)
	elif g.train_pts() <= 0:
		_button(br, "단련 점이 있어야 전직한다", "", null, false)
	else:
		var armed := _path_arm == pid and Time.get_ticks_msec() - _path_arm_ms <= PATH_ARM_MS
		_button(br, "한 번 더 누르면 「%s」로 전직" % str(pd.get("name", pid)) if armed else "이 길로 전직", "path_pick", pid)
		if armed:
			queue_redraw()   # 확정 시간이 지나면 단추 글이 돌아오게


func _draw_vessel_tab(lr: Rect2, det: Rect2) -> void:
	_bar_span = 0
	var pl := world.player
	var g := pl.growth
	var vessel_name := str(world.data.class_info().get("vessel", "그릇"))
	_text(Vector2(lr.position.x + 4.0, lr.position.y + 16.0), "자동 룬 칸 · %s" % vessel_name, UiKit.T_HEAD, UiKit.BONE, UiKit.serif())
	var y := lr.position.y + 28.0
	var keys: Array = []
	if g.open_all:
		for k: String in bar.auto_keys():
			keys.append([-1, Growth.rune_id(pl.class_id, k)])
	else:
		for i in g.vessel.size():
			keys.append([i, str(g.vessel[i])])
	if keys.is_empty():
		_text(Vector2(lr.position.x + 4.0, y + 24.0), "자동 룬 칸이 닫혀 있다 · 레벨 %d에 첫 칸이 열린다" % int((g.cfg.get("vessel", [3]) as Array)[0]), UiKit.T_BODY, UiKit.BONE_DIM)
	var hot := ""
	# 칸 높이 = 글 줄 수에 맞춤(12-22 「여긴 왜 잘려?」) · 넘치면 휠로 줄 단위 굴림 + 아래에 더 있음 표시
	var rw := lr.size.x - 10.0
	var foot := 0.0 if g.open_all else 34.0
	var top := clampi(int(_scroll.get("vessel", 0)), 0, maxi(keys.size() - 1, 0))
	var shown := 0
	for i in range(top, keys.size()):
		var kv: Array = keys[i]
		var rr := Rect2(lr.position.x, y, rw, _vessel_row_h(str(kv[1]), rw))
		if rr.end.y > lr.end.y - foot and shown > 0:
			break
		if rr.has_point(_mouse):
			hot = str(kv[1])
		_vessel_row(rr, int(kv[0]), str(kv[1]))
		UiProbe.box(self, rr, "자동 룬 줄")
		y += rr.size.y + 4.0
		shown += 1
	_scroll["vessel"] = mini(top, maxi(keys.size() - shown, 0)) if top + shown >= keys.size() else top
	_more_marks(lr, top, keys.size() - top - shown)
	if not g.open_all:
		var spare := g.runes.filter(func(id: Variant) -> bool: return str(id).get_slice(".", 0) == pl.class_id and not g.vessel.has(id)).size()
		var more := ""
		for lv: Variant in g.cfg.get("vessel", []):
			if int(lv) > g.level:
				more = " · 다음 칸 레벨 %d" % int(lv)
				break
		_text(Vector2(lr.position.x + 4.0, y + 20.0), "담지 않은 룬 %d%s" % [spare, more], UiKit.T_BODY, UiKit.BONE)
	# 오른쪽: 마우스가 올라간(없으면 첫) 그릇 룬의 전체 설명
	if hot == "" and not keys.is_empty():
		hot = str(keys[0][1])
	draw_rect(det, Color(0.03, 0.026, 0.022, 0.7))
	draw_rect(det, Color(0.48, 0.36, 0.2, 0.45), false, 1.0)
	var ai := bar.auto_tip_info(hot.get_slice(".", 1)) if hot != "" else {}
	var x0 := det.position.x + 14.0
	if ai.is_empty():
		_text(Vector2(x0, det.position.y + 30.0), "자동 룬은 누르지 않아도 저절로 터진다.", UiKit.T_BODY, UiKit.BONE_DIM)
		_text(Vector2(x0, det.position.y + 50.0), "탐험(첫 거점·네임드·보스)과 세라에게서 얻는다.", UiKit.T_BODY, UiKit.BONE_DIM)
		return
	var big := Rect2(Vector2(x0, det.position.y + 14.0), Vector2(68.0, 68.0))
	UiKit.draw_skill_icon(self, big.grow(-4.0), bar.icon_key("auto_" + hot.get_slice(".", 1)), UiKit.TINT_AUTO)
	draw_texture_rect(UiKit.SLOT, big, false)
	_text(Vector2(big.end.x + 14.0, det.position.y + 42.0), str(ai.get("name", "")), UiKit.T_TITLE, UiKit.GOLD, UiKit.serif())
	_text(Vector2(big.end.x + 14.0, det.position.y + 64.0), "자동 룬 · 저절로 터짐", UiKit.T_SMALL, UiKit.BONE_DIM)
	var yy := det.position.y + 104.0
	for l in UiKit.wrap_words(str(ai.get("desc", "")), UiKit.body(), 14, det.size.x - 28.0):
		_text(Vector2(x0, yy), l, UiKit.T_BODY, UiKit.BONE)
		yy += 20.0
	for sline: String in ai.get("stats", PackedStringArray()):
		for l in UiKit.wrap_words(sline, UiKit.body(), UiKit.T_SMALL, det.size.x - 28.0):
			yy += 17.0
			_text(Vector2(x0, yy), l, UiKit.T_SMALL, UiKit.BONE_DIM)


## 그릇 칸 한 줄: 룬 그림 + 이름 + 설명 첫 문장. i >= 0이면 눌러서 바꿔 담는 칸.
func _vessel_row(rr: Rect2, i: int, id: String) -> void:
	var key := id.get_slice(".", 1) if id != "" else ""
	var ai := bar.auto_tip_info(key) if key != "" else {}
	if i >= 0:
		_button(rr, "", "vessel", i, true)
	elif rr.has_point(_mouse):
		draw_rect(rr, Color(1.0, 0.62, 0.25, 0.06))
	var ar := Rect2(rr.position + Vector2(6.0, minf(10.0, (rr.size.y - 32.0) * 0.5)), Vector2(32.0, 32.0))
	draw_rect(ar.grow(2.0), Color(0.02, 0.02, 0.02, 0.9))
	if not ai.is_empty():
		UiKit.draw_skill_icon(self, ar, bar.icon_key("auto_" + key), UiKit.TINT_AUTO)
	draw_rect(ar.grow(2.0), UiKit.KEY_EDGE, false, 1.0)
	var ax := ar.end.x + 12.0
	if ai.is_empty():
		_text(Vector2(ax, rr.position.y + 25.0), "빈 칸", UiKit.T_BODY, Color(UiKit.BONE_DIM, 0.7))
		return
	_text(Vector2(ax, rr.position.y + 18.0), str(ai["name"]), UiKit.T_HEAD, UiKit.GOLD, UiKit.serif())
	var first2 := str(ai["desc"]).get_slice(". ", 0).trim_suffix(".") + "."
	var l2 := UiKit.wrap_words(first2, UiKit.body(), UiKit.T_BODY, rr.end.x - ax - 6.0)
	for li in mini(l2.size(), VROW_LINES):
		_text(Vector2(ax, rr.position.y + 38.0 + 17.0 * float(li)), l2[li] + ("…" if li == VROW_LINES - 1 and l2.size() > VROW_LINES else ""), UiKit.T_BODY, Color(UiKit.BONE, 0.85))


const VROW_LINES := 3


## 굴림 띠를 끈 자리(y) → 목록 맨 위 줄.
func _bar_to(y: float) -> void:
	var k := clampf((y - _bar_zone.position.y) / maxf(_bar_zone.size.y, 1.0), 0.0, 1.0)
	_scroll[book_tab] = roundi(k * float(_bar_span))
	queue_redraw()


## 굴리는 목록 위·아래에 「더 있음」 표시(희미해지는 끝 + 화살과 남은 수).
func _more_marks(lr: Rect2, above: int, below: int) -> void:
	if below > 0:   # 끝이 흐려져 아래에 더 있음을 보임
		for k in 5:
			draw_rect(Rect2(lr.position.x, lr.end.y - 5.0 * float(k + 1), lr.size.x - 10.0, 5.0), Color(0.02, 0.018, 0.015, 0.12))
	var parts := PackedStringArray()
	if above > 0:
		parts.append("▲ %d" % above)
	if below > 0:
		parts.append("▼ %d" % below)
	if not parts.is_empty():   # 목록 바로 아래 줄(목록 줄과 겹치지 않게)
		_text_right(lr.end.x - 12.0, lr.end.y + 4.0, "  ".join(parts), UiKit.T_BODY, UiKit.AMBER)


## 그릇 룬 줄 높이: 이름 + 설명 줄 수(최대 3)에 맞춤. 빈 칸은 44.
func _vessel_row_h(id: String, w: float) -> float:
	var key := id.get_slice(".", 1) if id != "" else ""
	var ai := bar.auto_tip_info(key) if key != "" else {}
	if ai.is_empty():
		return 44.0
	var first2 := str(ai["desc"]).get_slice(". ", 0).trim_suffix(".") + "."
	var n := mini(UiKit.wrap_words(first2, UiKit.body(), UiKit.T_BODY, w - 50.0 - 6.0).size(), VROW_LINES)
	return 30.0 + 17.0 * float(maxi(n, 1)) + 8.0


## 지금 그릇에 담긴 그릇 룬 키(자동 스킬 키). 모두 열기(시험 도구)면 이 직업의 자동 스킬 전부.
func _vessel_keys() -> Array:
	var g := world.player.growth
	if g.open_all:
		return bar.auto_keys()
	var out: Array = []
	for id: Variant in g.vessel:
		if str(id) != "" and str(id).get_slice(".", 0) == world.player.class_id:
			out.append(str(id).get_slice(".", 1))
	return out
