class_name CharacterSlots
extends Control
## 캐릭터 고르기의 글과 단추(장면은 HearthStage — 인물·불·카메라). 게임을 켜면 처음 뜬다.
##  - 만든 캐릭터가 없으면 세 직업이 불가에 있다. 인물이나 아래 직업 패를 누르면 카메라가 다가가고 직업 소개(무기·전직·기술)가 열린다.
##    「이 직업으로 시작」을 눌러야 일어서서 프롤로그로 이어진다(begin). 성훈 님 12-23 18:00 「직업 소개·무기·전직·스킬 … 최종 결정 같은 클릭 버튼」
##  - 있으면 내 캐릭터들이 불가에 있다: 눌러 고르고 「이어 하기」(play). 「새 캐릭터」를 누르면 세 직업으로 바뀐다.
## 이름은 미리 채워져 있어 고치지 않아도 되고, 지우기는 두 번 눌러야 지워진다. 1~4 키로 고르고 Enter로 시작한다.

signal play(slot: int)                                               ## 있는 캐릭터 이어 하기
signal begin(slot: int, cid: String, name: String, west: bool)       ## 새 캐릭터 시작(west = 프롤로그부터)

const NAME_MAX := 12
const DEFAULT_NAMES := ["잿빛 방랑자", "이름 없는 파수", "바람길의 아이", "꺼진 등불지기", "북문의 생존자", "성채의 마지막"]
const BTN_H := 52.0
const PANEL_TEX: Texture2D = preload("res://assets/ui/frame/stone_560x780.png")   ## 대장간 창과 같은 테 두른 돌 판
const GO_TEX: Texture2D = preload("res://assets/ui/frame/hot_240x46.png")         ## 달군 쇠 단추
const SLOT_TEX: Texture2D = preload("res://assets/ui/frame/slot_112.png")
const SLOT_S_TEX: Texture2D = preload("res://assets/ui/frame/slot_64.png")
const EMBLEMS: Texture2D = preload("res://assets/ui/class_emblems.png")
const MARKS_TEX: Texture2D = preload("res://assets/ui/weapon_marks.png")          ## 준비 중인 무기 새김(tools/ui/weapon_marks.py)
const MARKS := ["sns", "ga", "da", "hx", "hvx", "jav", "orb", "tome", "chain"]
const PICS := {"gs": preload("res://assets/ui/weapon_pics/greatsword.png"), "bow": preload("res://assets/ui/weapon_pics/bow.png"),
	"staff": preload("res://assets/ui/weapon_pics/lamp_staff.png"),
	"sns": preload("res://assets/ui/weapon_pics/sns.png"), "ga": preload("res://assets/ui/weapon_pics/greataxe.png"), "da": preload("res://assets/ui/weapon_pics/dual_axe.png"),
	"hx": preload("res://assets/ui/weapon_pics/dual_crossbow.png"), "hvx": preload("res://assets/ui/weapon_pics/heavy_crossbow.png")}                ## 게임 무기 모델을 찍은 그림(tools/ui/weapon_pics.gd)
const EMBLEM_AT := {"berserker": 0, "hunter": 1, "mage": 2}
## 기술 미리 보기: 게임에서 찍은 320×180 장면 24칸(6×4)을 돌린다(tools/ui/skill_clips.py). 파일 = <직업>_<칸>.webp
const CLIPS := "res://assets/ui/skill_clips/%s_%s.webp"
const CLIP_N := 24
const CLIP_FPS := 12.0
const PANEL := Vector2(560.0, 780.0)
const PAD := 44.0
const TILE := Vector2(290.0, 92.0)

var data: GameData
var stage: HearthStage      ## main이 넣는다
var hovered := -1           ## 올린 인물(소리도 읽는다)
var fresh := false          ## 새 캐릭터를 고르는 중인가(아니면 내 캐릭터)
var _metas: Array[Dictionary] = []
var _who: Array[int] = []   ## 불가의 자리 → 슬롯(내 캐릭터일 때)
var _cids: Array = []       ## 불가의 자리 → 직업(새 캐릭터일 때)
var _last := -1             ## 마지막으로 올린 인물(아래 단추로 마우스를 옮겨도 남는다)
var _confirm := -1          ## 지우기를 한 번 누른 슬롯
var _west := true
var _going := false         ## 이미 골랐다
var sel := -1               ## 고른 인물(새 캐릭터면 직업 소개가 열려 있다)
var _wsel := 0              ## 소개에서 고른 무기 칸(그 무기의 전직을 보인다)
var _open := 0.0            ## 소개 창이 열린 정도
var _mouse := Vector2.ZERO
var _clip_key := ""         ## 지금 도는 미리 보기(바뀌면 첫 장면부터)
var _clip_t := 0.0
var _clip_tex: Texture2D = null   ## 들고 있어야 한다(그리고 나서 놓으면 흰 판으로 그려진다)
var _hover_btn := ""
var _buttons: Array = []    ## [Rect2, 이름]
var _k: Array[float] = [0.0, 0.0, 0.0, 0.0]   ## 이름표 밝기
var _ui := 0.0              ## 글·단추 드러난 정도
var _edit: LineEdit
var _t := 0.0


func setup(d: GameData) -> void:
	data = d
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_edit = LineEdit.new()
	_edit.max_length = NAME_MAX
	_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edit.context_menu_enabled = false
	_edit.select_all_on_focus = true
	_edit.add_theme_font_override("font", UiKit.serif())
	_edit.add_theme_font_size_override("font_size", 24)
	_edit.add_theme_color_override("font_color", Ash.TEXT)
	_edit.add_theme_color_override("caret_color", Ash.EMBER)
	_edit.add_theme_color_override("selection_color", Color(0.62, 0.36, 0.12, 0.7))
	var box := StyleBoxTexture.new()   # 단추와 같은 돌 패
	box.texture = Ash.PLAQUE_TEX
	box.set_content_margin_all(8)
	_edit.add_theme_stylebox_override("normal", box)
	_edit.add_theme_stylebox_override("focus", box)
	_edit.visible = false
	_edit.text_submitted.connect(func(_s: String) -> void: _edit.release_focus())
	add_child(_edit)


func open() -> void:
	visible = true
	_going = false
	_ui = 0.0
	_metas = SaveStore.list()
	_west = true
	_show_people(_metas.all(func(m: Dictionary) -> bool: return m.is_empty()))
	_fit_screen()


func close() -> void:
	visible = false
	_edit.visible = false
	_edit.release_focus()


## 불가에 앉힐 사람을 정한다. new_ones = 세 직업, 아니면 내 캐릭터.
func _show_people(new_ones: bool) -> void:
	fresh = new_ones
	hovered = -1
	_last = -1
	sel = -1
	_open = 0.0
	_confirm = -1
	_who.clear()
	_cids.clear()
	_k = [0.0, 0.0, 0.0, 0.0]
	var list: Array = []
	if fresh:
		_cids = [data.class_ids()[0], data.class_ids()[2], data.class_ids()[1]]   # 통나무 파수꾼 · 가운데 점등사 · 바닥 길잡이
		for c: String in _cids:
			list.append({"cid": c, "kind": WorldView.weapon_kind(data.default_weapon(c))})
		_edit.text = str(DEFAULT_NAMES[(maxi(SaveStore.first_empty(), 0) + randi() % 3) % DEFAULT_NAMES.size()])
	else:
		for i in _metas.size():
			var m := _metas[i]
			if m.is_empty() or bool(m.get("broken", false)):
				continue
			_who.append(i)
			var cid := str(m.get("class", data.class_ids()[0]))
			# 모닥불가 앉기·일어섬은 직업 무기 동작뿐(hearth.py) — 새 무기를 쥔 채 저장했어도 직업 무기로 앉힘
			# (저장의 weapon은 무기 id라 "hx"가 대검으로 그려지던 것도 같이 바로잡음)
			list.append({"cid": cid, "kind": WorldView.weapon_kind(str(data.class_info(cid).get("weapon", "")), false)})
	_edit.visible = false
	_edit.release_focus()
	if stage != null:
		stage.seat(list)


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_ui = move_toward(_ui, 0.0 if _going else 1.0, delta * (3.0 if _going else 1.4))
	_open = move_toward(_open, 1.0 if fresh and sel >= 0 and not _going else 0.0, delta * 3.2)
	_edit.modulate.a = _ui * smoothstep(0.5, 1.0, _open)
	_edit.editable = not _going
	for i in _k.size():
		_k[i] = lerpf(_k[i], 1.0 if i == hovered or i == sel else 0.0, 1.0 - exp(-delta * 9.0))
	if stage != null:
		stage.hover = stage.picked if _going else (hovered if hovered >= 0 else sel)
		stage.sel = sel if fresh and not _going else -1
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if _going or (stage != null and stage.busy()):
		return
	if event is InputEventMouseMotion:
		_point((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_edit.release_focus()
		_point((event as InputEventMouseButton).position)
		if _hover_btn != "":
			_on_button(_hover_btn)
		elif hovered >= 0:
			if not fresh and hovered == sel:   # 이미 고른 내 캐릭터를 한 번 더 누르면 바로 이어 하기
				_pick(sel)
			else:
				_choose(hovered)


func _point(p: Vector2) -> void:
	_mouse = p
	_hover_btn = _btn_at(p)
	hovered = -1
	if _hover_btn.begins_with("cls:"):
		hovered = int(_hover_btn.get_slice(":", 1))
	elif _hover_btn == "" and stage != null and not (_open > 0.3 and _panel().has_point(p)):
		hovered = stage.man_at(p)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hovered >= 0 or _hover_btn != "" else Control.CURSOR_ARROW


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or _going or not event.is_pressed() or event.is_echo() or (stage != null and stage.busy()):
		return
	var k := (event as InputEventKey).keycode
	if k == KEY_ESCAPE and _can_back():
		get_viewport().set_input_as_handled()
		_on_button("back")
	elif (k == KEY_ENTER or k == KEY_KP_ENTER) and sel >= 0:
		get_viewport().set_input_as_handled()
		_pick(sel)
	elif k >= KEY_1 and k < KEY_1 + _count():
		get_viewport().set_input_as_handled()
		_choose(k - KEY_1)


func _count() -> int:
	return _cids.size() if fresh else _who.size()


## 고른 내 캐릭터의 저장 칸(없으면 -1).
func _sel_slot() -> int:
	return _who[sel] if not fresh and sel >= 0 and sel < _who.size() else -1


func _any_saved() -> bool:
	return _metas.any(func(m: Dictionary) -> bool: return not m.is_empty())


func _can_back() -> bool:
	return fresh and (sel >= 0 or _any_saved())


## 인물을 고른다(아직 시작하지 않는다).
func _choose(i: int) -> void:
	if i != _last:
		_confirm = -1
		_wsel = 0
	sel = i
	_last = i


## 결정: 고른 인물이 일어선다.
func _pick(i: int) -> void:
	_going = true
	hovered = i
	_last = i
	_edit.release_focus()
	if fresh:
		var n := _edit.text.strip_edges()
		begin.emit(SaveStore.first_empty(), str(_cids[i]), n.substr(0, NAME_MAX) if n != "" else str(DEFAULT_NAMES[0]), _west)
	else:
		play.emit(_who[i])


func _on_button(b: String) -> void:
	match b.get_slice(":", 0):
		"del":
			var i := int(b.get_slice(":", 1))
			if i != _sel_slot():   # 고른 캐릭터만 지운다
				return
			if _confirm != i:
				_confirm = i
				return
			SaveStore.erase(i)
			_metas = SaveStore.list()
			_change(not _any_saved())
		"clear":   # 읽을 수 없는 칸: 파일은 지우지 않고 다른 이름으로 남긴다
			var i := int(b.get_slice(":", 1))
			if _confirm != i:
				_confirm = i
				return
			SaveStore.set_aside(i)
			_metas = SaveStore.list()
			_change(not _any_saved())
		"new":
			_change(true)
		"back":
			if sel >= 0:
				sel = -1
				_edit.release_focus()
			else:
				_change(false)
		"cls":
			_choose(int(b.get_slice(":", 1)))
		"wp":
			_wsel = int(b.get_slice(":", 1))
		"go":
			_pick(sel)
		"west":
			_west = not _west


## 불이 잦아든 사이 사람을 바꾼다.
func _change(new_ones: bool) -> void:
	_hover_btn = ""
	_ui = 0.0
	if stage != null:
		stage.swap(_show_people.bind(new_ones))
	else:
		_show_people(new_ones)


func _btn_at(p: Vector2) -> String:
	for j in range(_buttons.size() - 1, -1, -1):   # 나중에 그린 것이 위
		var b: Array = _buttons[j]
		if (b[0] as Rect2).has_point(p):
			return str(b[1])
	return ""


# ------------------------------------------------------------------ 그리기

func _draw() -> void:
	_fit_screen()
	_buttons.clear()
	var vs := size
	if stage != null and stage.active and stage.veil > 0.001:
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, stage.veil))
	var a := _ui * (1.0 - (stage.veil if stage != null else 0.0))
	if a <= 0.01:
		_edit.visible = _edit.visible and not _going
		return
	_edit.visible = fresh and _open > 0.5
	_shade(vs, a)
	draw_set_transform(Vector2.ZERO)
	if _open < 0.15:   # 소개가 열리면 창에 직업 이름이 있다
		UiKit.draw_title(self, vs.x * 0.5, 74.0, "직업 선택" if fresh else "캐릭터 선택", 36, Color(Ash.TEXT, a))
	for i in _count():
		_name_plate(i, a * (1.0 - _open) * (_k[i] if fresh else 1.0))   # 새 캐릭터는 아래 직업 패에 이름이 있다 → 올린 인물만
	if fresh:
		_draw_new(vs, a)
	else:
		_draw_saved(vs, a)


## 글이 읽히게 위아래를 어둡게(가운데 장면은 그대로).
func _shade(vs: Vector2, a: float) -> void:
	for e: Array in [[0.0, 0.17, 0.62], [1.0, 0.69, 0.86]]:
		var y0 := vs.y * float(e[0])
		var y1 := vs.y * float(e[1])
		var dark := Color(0.01, 0.009, 0.008, float(e[2]) * a)
		var none := Color(dark, 0.0)
		draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(vs.x, y0), Vector2(vs.x, y1), Vector2(0, y1)]),
			PackedColorArray([dark, dark, none, none]))
	# 양옆도 어둡게: 눈이 불가의 인물에게 가게
	for e: Array in [[0.0, 0.3], [1.0, 0.7]]:
		var dark := Color(0.01, 0.009, 0.008, 0.78 * a)
		var none := Color(dark, 0.0)
		var x0 := vs.x * float(e[0])
		var x1 := vs.x * float(e[1])
		draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x0, vs.y), Vector2(x1, vs.y), Vector2(x1, 0)]),
			PackedColorArray([dark, dark, none, none]))


## 머리 위 이름표: 직업 이름 · 역할 / 내 캐릭터 이름 · 직업 · 레벨.
func _name_plate(i: int, a: float) -> void:
	if stage == null or i >= stage.men.size() or a <= 0.01:
		return
	var r := stage.screen_rect(i)
	if r.size == Vector2.ZERO:
		return
	var head := ""
	var sub := ""
	if fresh:
		var info := data.class_info(str(_cids[i]))
		head = str(info.get("name", ""))
		sub = str(info.get("role", ""))
	else:
		var m := _metas[_who[i]]
		head = str(m.get("name", ""))
		sub = "%s · 레벨 %d" % [str(data.class_info(str(m.get("class", ""))).get("name", "")), int(m.get("level", 1))]
	var k := _k[i]
	var at := Vector2(r.get_center().x, r.position.y - 40.0)
	if str(stage.men[i]["kind"]) == "lamp_staff":
		at.x += r.size.y * 0.55   # 머리 옆에 세워 든 지팡이를 비킨다
	elif str(stage.men[i]["kind"]) == "greatsword":
		at.y -= r.size.y * 0.14   # 머리 위로 솟은 검 자루를 비킨다
	if k > 0.02:
		Ash.glow(self, at + Vector2(0, -4), Vector2(150, 52), Ash.EMBER, 0.3 * k * a)
	_put(at, head, 27, Color(Ash.TEXT_DIM.lerp(Color(1.0, 0.93, 0.8), k), a), UiKit.serif())
	_put(at + Vector2(0, 25), sub, 16, Color(Ash.TEXT_DIM.lerp(Ash.EMBER, k), a * lerpf(0.85, 1.0, k)))


func _draw_new(vs: Vector2, a: float) -> void:
	if _can_back():
		_button(Rect2(48.0, 40.0, 150.0, BTN_H), "back", "뒤로", a)
	if _any_saved():
		_button(Rect2(48.0 + (166.0 if _can_back() else 0.0), 40.0, 250.0, BTN_H), "west", "프롤로그부터 시작" if _west else "야영지에서 시작", a)
	# 아래 직업 패 셋: 고르기 전에는 가운데, 소개가 열리면 왼쪽으로 비킨다
	var total := TILE.x * _cids.size() + 14.0 * (_cids.size() - 1)
	var x := lerpf((vs.x - total) * 0.5, 44.0, smoothstep(0.0, 1.0, _open))
	for i in _cids.size():
		_class_tile(Rect2(Vector2(x + (TILE.x + 14.0) * i, vs.y - 40.0 - TILE.y), TILE), i, a)
	if _open > 0.01 and _last >= 0:
		_draw_panel(str(_cids[_last]), a * smoothstep(0.0, 1.0, _open))


func _class_tile(r: Rect2, i: int, a: float) -> void:
	_buttons.append([r, "cls:%d" % i])
	var cid := str(_cids[i])
	var info := data.class_info(cid)
	var k := _k[i]
	if k > 0.02:
		Ash.glow(self, r.get_center(), r.size * Vector2(0.62, 0.95), Ash.EMBER, 0.34 * k * a)
	draw_texture_rect(Ash.PLAQUE_TEX, r, false, Color(1, 1, 1, a))
	var on := Color(1.0, 0.84, 0.6)
	draw_texture_rect_region(EMBLEMS, Rect2(r.position + Vector2(20, 15), Vector2(62, 62)),
		Rect2(int(EMBLEM_AT.get(cid, 0)) * 256, 0, 256, 256), Color(Color(0.72, 0.68, 0.62).lerp(on, k), a))
	Ash.text(self, r.position + Vector2(98, 43), str(info.get("name", "")), 25, Color(Ash.TEXT.lerp(on, k), a), UiKit.serif())
	Ash.text(self, r.position + Vector2(98, 68), str(info.get("role", "")), 16, Color(Ash.TEXT_DIM, a))


func _panel() -> Rect2:
	return Rect2(size.x - 40.0 - PANEL.x + 40.0 * (1.0 - _open), (size.y - PANEL.y) * 0.5, PANEL.x, PANEL.y)


## 직업 소개: 이름 · 소개 → 무기 넷 → 고른 무기의 전직 둘 → 처음 기술 → 이름 짓기 → 결정.
func _draw_panel(cid: String, a: float) -> void:
	var r := _panel()
	var x := r.position.x + PAD
	var y := r.position.y
	var w := r.size.x - PAD * 2.0
	var info := data.class_info(cid)
	draw_texture_rect(PANEL_TEX, r, false, Color(1, 1, 1, a))
	_put(Vector2(r.get_center().x, y + 43.0), str(info.get("name", "")), 30, Color(1.0, 0.91, 0.78, a), UiKit.serif())
	_head(Vector2(x, y + 100.0), w, " · ".join(PackedStringArray(info.get("style", [info.get("role", "")]))), "난이도 %s" % str(info["level_name"]) if info.has("level_name") else "", a)
	Ash.para(self, Vector2(x, y + 127.0), str(info.get("card", "")), w, 16, Color(Ash.TEXT, a), 1.5, 2)
	var tip := {}
	var tip_key := ""
	var tip_y := 0.0
	# 무기
	var ws := data.class_weapons(cid)
	_wsel = clampi(_wsel, 0, maxi(ws.size() - 1, 0))
	_head(Vector2(x, y + 192.0), w, "무기", "", a)
	for i in ws.size():
		var c := Rect2(x + 120.0 * i, y + 208.0, 112.0, 112.0)
		var key := "wp:%d" % i
		_buttons.append([c, key])
		_weapon_cell(c, ws[i], i == _wsel, _hover_btn == key, a)
		if _hover_btn == key and str((ws[i]["trait"] as Dictionary).get("desc", "")) != "":
			tip = {"name": str(ws[i]["name"]), "tags": " · ".join(PackedStringArray(["무기 특성", str(ws[i]["trait"]["name"])]).slice(0, 2 if str(ws[i]["trait"]["name"]) != "" else 1)), "desc": str(ws[i]["trait"]["desc"]), "stats": PackedStringArray()}
			tip_y = c.end.y
	# 전직
	if not ws.is_empty():
		var ps := data.weapon_paths(cid, str(ws[_wsel]["id"]))
		_head(Vector2(x, y + 378.0), w, "전직 · %s" % str(ws[_wsel]["name"]), "레벨 %d" % int(ps[0].get("lv1", 15)) if not ps.is_empty() else "", a)
		for i in ps.size():
			var py := y + 411.0 + 31.0 * i
			Ash.diamond(self, Vector2(x + 7.0, py - 6.0), 4.5, Color(Ash.EMBER, a))
			Ash.text(self, Vector2(x + 22.0, py), str(ps[i]["name"]), 19, Color(Ash.TEXT, a), UiKit.serif())
			Ash.text(self, Vector2(x + 132.0, py), str(ps[i]["line"]), 16, Color(Ash.TEXT_DIM, a))
	# 기술
	_head(Vector2(x, y + 484.0), w, "기술", "", a)
	for i in ClassSelect.SKILL_KEYS.size():
		var slot := str(ClassSelect.SKILL_KEYS[i])
		var c := Rect2(x + 82.4 * i, y + 500.0, 60.0, 60.0)
		var key := "sk:%d" % i
		_buttons.append([c.grow(4.0), key])
		var tinfo := ClassSelect.info_of(data, cid, slot)
		var on := _hover_btn == key
		if on:
			Ash.glow(self, c.get_center(), c.size * 0.95, Ash.EMBER, 0.5 * a)
		draw_texture_rect(SLOT_S_TEX, c, false, Color(1, 1, 1, a))
		draw_texture_rect_region(UiKit.ICONS, c.grow(-6.0), UiKit.icon_region(ClassSelect.icon_of(data, cid, slot)), Color(1, 1, 1, a))
		if a > 0.6:
			UiKit.draw_keycap(self, c.position + Vector2(c.size.x * 0.5, c.size.y + 2.0), "LMB" if slot == "slash" else str(ClassSelect.KEY_LABEL[i]), 12)
		var ls := UiKit.wrap_words(str(tinfo.get("name", "")), UiKit.body(), 14, 80.0)
		for j in mini(ls.size(), 2):
			_put(Vector2(c.get_center().x, c.end.y + 29.0 + 17.0 * j), ls[j], 14, Color(Ash.TEXT if on else Ash.TEXT_DIM, a))
		if on:
			tip = tinfo
			tip_key = "LMB" if slot == "slash" else str(ClassSelect.KEY_LABEL[i])
			tip_y = c.end.y
	# 이름 · 결정
	Ash.text(self, Vector2(x, y + 659.0), "이름", 18, Color(Ash.TEXT_DIM, a), UiKit.serif())
	_edit.size = Vector2(w - 60.0, 46.0)
	_edit.position = Vector2(x + 60.0, y + 630.0)
	_go_button(Rect2(r.get_center().x - 150.0, y + 688.0, 300.0, 57.5), "이 직업으로 시작", a)
	if not tip.is_empty() and a > 0.6:
		var box := ActionBar.draw_info_panel(self, tip, tip_key, r.position.x - 220.0, tip_y, 12.0, r.position.x - 10.0, a)
		if tip_key != "":
			_draw_clip(cid, _hover_btn, box, a)
	else:
		_clip_key = ""


## 기술 설명 위에 그 기술을 실제로 쓰는 장면.
func _draw_clip(cid: String, key: String, box: Rect2, a: float) -> void:
	key = cid + key
	if key != _clip_key:
		_clip_key = key
		_clip_t = _t
		var path := CLIPS % [cid, str(ClassSelect.SKILL_KEYS[int(key.get_slice(":", 1))])]
		_clip_tex = load(path) if ResourceLoader.exists(path) else null
	if _clip_tex == null:
		return
	var w := box.size.x
	var h := (w - 24.0) * 9.0 / 16.0 + 24.0
	var r := Rect2(box.position.x, box.position.y - h + 6.0, w, h)
	var i := int((_t - _clip_t) * CLIP_FPS) % CLIP_N
	UiKit.draw_panel(self, r)
	draw_texture_rect_region(_clip_tex, r.grow(-12.0), Rect2(float(i % 6) * 320.0, float(i / 6) * 180.0, 320.0, 180.0), Color(1, 1, 1, a))


func _head(at: Vector2, w: float, label: String, right: String, a: float) -> void:
	Ash.text(self, at, label, 18, Color(1.0, 0.82, 0.58, a), UiKit.serif())
	if right != "":
		Ash.text(self, at + Vector2(w, 0), right, 16, Color(Ash.TEXT_DIM, a), null, 2)


func _weapon_cell(c: Rect2, wp: Dictionary, on: bool, hot: bool, a: float) -> void:
	var ready := bool(wp["ready"])
	if on or hot:
		Ash.glow(self, c.get_center(), c.size * 0.72, Ash.EMBER, (0.55 if on else 0.3) * a)
	draw_texture_rect(SLOT_TEX, c, false, Color(1, 1, 1, a))
	var id := str(wp["id"])
	if ready and PICS.has(id):
		Ash.glow(self, c.get_center(), c.size * 0.45, Ash.EMBER, 0.28 * a)
		draw_texture_rect(PICS[id], c.grow(-11.0), false, Color(1, 1, 1, a))
	else:
		var m := MARKS.find(id)
		if m >= 0:
			draw_texture_rect_region(MARKS_TEX, Rect2(c.position + Vector2(20, 10), Vector2(72, 72)), Rect2(m * 128, 0, 128, 128), Color(0.62, 0.58, 0.53, (0.8 if on or hot else 0.5) * a))
		_put(Vector2(c.get_center().x, c.end.y - 13.0), "준비 중", 14, Color(Ash.TEXT_DIM, a * 0.9))
	if on:
		draw_rect(c.grow(-3.0), Color(Ash.EMBER, 0.9 * a), false, 2.0)
	_put(Vector2(c.get_center().x, c.end.y + 23.0), str(wp["name"]), 16, Color(Ash.TEXT if on or hot or ready else Ash.TEXT_DIM, a))


## 결정 단추(달군 쇠).
func _go_button(r: Rect2, label: String, a: float) -> void:
	_buttons.append([r, "go"])
	var hot := _hover_btn == "go"
	Ash.glow(self, r.get_center(), r.size * Vector2(0.62, 1.1), Ash.EMBER, (0.6 if hot else 0.26 + 0.06 * sin(_t * 2.2)) * a)
	draw_texture_rect(GO_TEX, r, false, Color(1.45, 1.35, 1.25, a) if hot else Color(1.12, 1.1, 1.06, a))
	_put(Vector2(r.get_center().x, r.get_center().y + 8.5), label, 23, Color(1.0, 0.95, 0.86, a), UiKit.serif())


func _draw_saved(vs: Vector2, a: float) -> void:
	var y := vs.y - 96.0
	if SaveStore.first_empty() >= 0:
		_button(Rect2(vs.x - 48.0 - 210.0, y, 210.0, BTN_H), "new", "새 캐릭터", a)
	var broken := _metas.find_custom(func(m: Dictionary) -> bool: return bool(m.get("broken", false)))
	var slot := _sel_slot()
	if slot >= 0:
		var m := _metas[slot]
		var pt := int(m.get("play_time", 0.0))
		var dt := Time.get_datetime_dict_from_unix_time(int(m.get("saved_at", 0)) + _tz_bias())
		_put(Vector2(vs.x * 0.5, y - 48.0), str(m.get("place", "")), 21, Color(Ash.TEXT, a), UiKit.serif())
		_put(Vector2(vs.x * 0.5, y - 21.0), "플레이 %d시간 %d분 · %d월 %d일 %02d:%02d 저장" % [pt / 3600, (pt / 60) % 60, dt["month"], dt["day"], dt["hour"], dt["minute"]], 16, Color(Ash.TEXT_DIM, a))
		_go_button(Rect2(vs.x * 0.5 - 150.0, y - 3.0, 300.0, 57.5), "이어 하기", a)
	elif broken >= 0:
		_put(Vector2(vs.x * 0.5, y + 32.0), "%d번 캐릭터의 저장 파일을 읽을 수 없습니다" % (broken + 1), 17, Color(Ash.TEXT_DIM, a))
		var again := _confirm == broken
		_button(Rect2(48.0, y, 320.0 if again else 200.0, BTN_H), "clear:%d" % broken, "한 번 더 누르면 빈 칸으로" if again else "%d번 칸 비우기" % (broken + 1), a, again)
	if slot >= 0:
		var sure := _confirm == slot
		_button(Rect2(48.0, y, 320.0 if sure else 170.0, BTN_H), "del:%d" % slot, "한 번 더 누르면 영구 삭제" if sure else "캐릭터 삭제", a, sure)


func _button(r: Rect2, key: String, label: String, a: float, danger := false) -> void:
	_buttons.append([r, key])
	if a > 0.6:
		Ash.plaque(self, r, label, 1 if _hover_btn == key else 0, Ash.EMBER, danger, 0.0, 21)


func _put(at: Vector2, t: String, px: int, c: Color, font: Font = null) -> void:
	var f := font if font != null else UiKit.body()
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string_outline(f, Vector2(at.x - w * 0.5, at.y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0, 0, 0, 0.7 * c.a))
	UiProbe.ds(self, f, Vector2(at.x - w * 0.5, at.y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)


## 저장 시각은 UTC 초 → 이 컴퓨터 시간대로 보여 준다.
func _tz_bias() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60


func _fit_screen() -> void:
	var vs := get_viewport_rect().size
	if size != vs or position != Vector2.ZERO:
		position = Vector2.ZERO
		size = vs
