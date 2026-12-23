class_name CharacterSlots
extends Control
## 캐릭터 고르기의 글과 단추(장면은 HearthStage — 인물·불·카메라). 게임을 켜면 처음 뜬다.
##  - 만든 캐릭터가 없으면 세 직업이 불가에 있다: 누르면 그 자리에서 바로 시작(begin).
##  - 있으면 내 캐릭터들이 불가에 있다: 누르면 저장한 곳에서 이어 하기(play). 「새 캐릭터」를 누르면 세 직업으로 바뀐다.
## 이름은 미리 채워져 있어 고치지 않아도 되고, 지우기는 두 번 눌러야 지워진다. 1~4 키로도 고른다.

signal play(slot: int)                                               ## 있는 캐릭터 이어 하기
signal begin(slot: int, cid: String, name: String, west: bool)       ## 새 캐릭터 시작(west = 프롤로그부터)

const NAME_MAX := 12
const DEFAULT_NAMES := ["잿빛 방랑자", "이름 없는 파수", "바람길의 아이", "꺼진 등불지기", "북문의 생존자", "성채의 마지막"]
const BTN_H := 52.0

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
			var w := str((SaveStore.read(i).get("growth", {}) as Dictionary).get("weapon", ""))
			list.append({"cid": cid, "kind": WorldView.weapon_kind(w if w != "" else data.default_weapon(cid))})
	_edit.visible = fresh
	_edit.release_focus()
	if stage != null:
		stage.seat(list)


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_ui = move_toward(_ui, 0.0 if _going else 1.0, delta * (3.0 if _going else 1.4))
	_edit.modulate.a = _ui
	_edit.editable = not _going
	for i in _k.size():
		_k[i] = lerpf(_k[i], 1.0 if i == hovered or (hovered < 0 and i == _last and not fresh) else 0.0, 1.0 - exp(-delta * 9.0))
	if stage != null:
		stage.hover = hovered if not _going else stage.picked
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
			_pick(hovered)


func _point(p: Vector2) -> void:
	_hover_btn = _btn_at(p)
	hovered = stage.man_at(p) if _hover_btn == "" and stage != null else -1
	if hovered >= 0:
		if hovered != _last:
			_confirm = -1
		_last = hovered
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hovered >= 0 or _hover_btn != "" else Control.CURSOR_ARROW


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or _going or not event.is_pressed() or event.is_echo() or (stage != null and stage.busy()):
		return
	var k := (event as InputEventKey).keycode
	if k == KEY_ESCAPE and fresh and _any_saved():
		get_viewport().set_input_as_handled()
		_on_button("back")
	elif k >= KEY_1 and k < KEY_1 + _count():
		get_viewport().set_input_as_handled()
		hovered = k - KEY_1
		_pick(hovered)


func _count() -> int:
	return _cids.size() if fresh else _who.size()


func _any_saved() -> bool:
	return _metas.any(func(m: Dictionary) -> bool: return not m.is_empty())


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
			if _confirm != i:
				_confirm = i
				return
			SaveStore.erase(i)
			_metas = SaveStore.list()
			_change(not _any_saved())
		"new":
			_change(true)
		"back":
			_change(false)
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
	for b: Array in _buttons:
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
	_edit.visible = fresh
	_shade(vs, a)
	draw_set_transform(Vector2.ZERO)
	UiKit.draw_title(self, vs.x * 0.5, 74.0, "새 캐릭터" if fresh else "캐릭터 선택", 36, Color(Ash.TEXT, a))
	for i in _count():
		_name_plate(i, a)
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


## 머리 위 이름표: 직업 이름 · 역할 / 내 캐릭터 이름 · 직업 · 레벨.
func _name_plate(i: int, a: float) -> void:
	if stage == null or i >= stage.men.size():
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
	var cx := vs.x * 0.5
	var y := vs.y - 96.0
	if _last >= 0:
		_put(Vector2(cx, y - 34.0), "「%s」" % str(data.class_info(str(_cids[_last])).get("quote", "")), 20, Color(Ash.TEXT, a * maxf(_k[_last], 0.55)), UiKit.serif())
	_edit.size = Vector2(330.0, BTN_H)
	_edit.position = Vector2(cx - 165.0, y)
	Ash.text(self, Vector2(cx - 183.0, y + 33.0), "이름", 18, Color(Ash.TEXT_DIM, a), UiKit.serif(), 2)
	if _any_saved():
		_button(Rect2(48.0, y, 170.0, BTN_H), "back", "뒤로", a)
		_button(Rect2(vs.x - 48.0 - 270.0, y, 270.0, BTN_H), "west", "프롤로그부터 시작" if _west else "야영지에서 시작", a)


func _draw_saved(vs: Vector2, a: float) -> void:
	var y := vs.y - 96.0
	if SaveStore.first_empty() >= 0:
		_button(Rect2(vs.x - 48.0 - 210.0, y, 210.0, BTN_H), "new", "새 캐릭터", a)
	var broken := _metas.find_custom(func(m: Dictionary) -> bool: return bool(m.get("broken", false)))
	var slot := _who[_last] if _last >= 0 and _last < _who.size() else -1
	if slot >= 0:
		var m := _metas[slot]
		var pt := int(m.get("play_time", 0.0))
		var dt := Time.get_datetime_dict_from_unix_time(int(m.get("saved_at", 0)) + _tz_bias())
		_put(Vector2(vs.x * 0.5, y + 14.0), str(m.get("place", "")), 21, Color(Ash.TEXT, a), UiKit.serif())
		_put(Vector2(vs.x * 0.5, y + 42.0), "플레이 %d시간 %d분 · %d월 %d일 %02d:%02d 저장" % [pt / 3600, (pt / 60) % 60, dt["month"], dt["day"], dt["hour"], dt["minute"]], 16, Color(Ash.TEXT_DIM, a))
	elif broken >= 0:
		slot = broken
		_put(Vector2(vs.x * 0.5, y + 32.0), "%d번 캐릭터의 저장 파일을 읽을 수 없습니다" % (broken + 1), 17, Color(Ash.TEXT_DIM, a))
	if slot >= 0:
		var sure := _confirm == slot
		_button(Rect2(48.0, y, 320.0 if sure else 170.0, BTN_H), "del:%d" % slot, "한 번 더 누르면 영구 삭제" if sure else "캐릭터 삭제", a, sure)


func _button(r: Rect2, key: String, label: String, a: float, danger := false) -> void:
	_buttons.append([r, key])
	if a > 0.6:
		Ash.plaque(self, r, label, 1 if _hover_btn == key else 0, Ash.EMBER, danger, 0.0, 21)


func _put(at: Vector2, t: String, px: int, c: Color, font: Font = null) -> void:
	var f := font if font != null else UiKit.SANS_R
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
