class_name InfoWindow
extends Control
## 캐릭터(C)·가방(I)·스킬(K) 창(g1.3.49, 디아블로4식: 게임은 멈추지 않고 화면 옆에 펼친다).
## 캐릭터 = 왼쪽, 가방·스킬 = 오른쪽(오른쪽 창이 열리면 작은 지도는 접는다 — Hud). 같은 키·Esc·× 로 닫음.
## 아이템 체계는 아직 없다 → 장비 칸·가방 칸은 자리만(태그로 밝힘). 수치는 지금 규칙 세계에서 읽는다.

signal closed

const W := 440.0
const PAD := 34.0
const EQUIP_L := ["머리", "가슴", "장갑", "다리", "신발"]
const EQUIP_R := ["목걸이", "반지", "반지"]
const SKILL_ROWS := ["slash", "skill_q", "skill_w", "skill_e", "skill_r", "ult", "dash", "flask"]
const AUTO_ROW := 42.0

var world: World
var bar: ActionBar
var mode := ""
var _close_hover := false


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


func _place() -> void:
	var vs := get_viewport_rect().size
	var h := minf(700.0, vs.y - 64.0 - 186.0)
	position = Vector2(22.0, 58.0) if mode == "char" else Vector2(vs.x - W - 22.0, 58.0)
	size = Vector2(W, h)


func tick() -> void:
	if visible:
		_place()
		queue_redraw()


func _close_rect() -> Rect2:
	return Rect2(W - 50.0, 18.0, 28.0, 28.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var h := _close_rect().has_point((event as InputEventMouseMotion).position)
		if h != _close_hover:
			_close_hover = h
			queue_redraw()
	elif event is InputEventMouseButton:
		accept_event()   # 창 위 누르기·휠은 게임으로 넘기지 않는다
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _close_rect().has_point(mb.position):
			close()


func _draw() -> void:
	if mode == "":
		return
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r.grow(-8.0), Color(0.02, 0.018, 0.016, 0.95))
	UiKit.draw_panel(self, r)
	var titles := {"char": str(world.data.section("player").get("name", "")), "bag": "가방", "skills": "스킬"}   ## g1.3.126: 직업 이름을 박아 두지 않고 지금 직업 이름(balance player.name)으로
	UiKit.draw_title(self, W * 0.5, 58.0, str(titles.get(mode, "")), 28)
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
			_draw_skills()


func _text(p: Vector2, s: String, size_px: int, col: Color, font: Font = UiKit.SANS_R) -> void:
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)


func _text_right(x_right: float, y: float, s: String, size_px: int, col: Color, font: Font = UiKit.SANS) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	draw_string(font, Vector2(x_right - w, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)


func _text_center(cx: float, y: float, s: String, size_px: int, col: Color, font: Font = UiKit.SANS_R) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	draw_string(font, Vector2(cx - w * 0.5, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)


## 빈 장비·가방 칸: 어두운 홈 + 가는 청동 테.
func _empty_slot(r: Rect2) -> void:
	draw_rect(r, Color(0.035, 0.03, 0.026, 0.95))
	draw_rect(r.grow(-3.0), Color(0, 0, 0, 0.35), false, 2.0)
	draw_rect(r, Color(0.36, 0.28, 0.18, 0.9), false, 1.0)


func _draw_char() -> void:
	var pl := world.player
	_text_center(W * 0.5, 96.0, "레벨 %d · 룬 방랑자" % pl.level, 15, UiKit.BONE_DIM, UiKit.SANS)
	var xr := Rect2(PAD + 6.0, 110.0, W - (PAD + 6.0) * 2.0, 7.0)
	UiKit.draw_xp_bar(self, xr, pl.xp / maxf(pl.xp_next(), 1.0))
	_text_center(W * 0.5, 136.0, "경험치 %d / %d" % [roundi(pl.xp), roundi(pl.xp_next())], 13, UiKit.BONE_DIM)
	# 장비 인형(디아블로4 배치): 왼쪽 5칸 · 오른쪽 3칸 · 가운데 아래 무기. 가운데 흐린 투구 그림
	var s := 50.0
	var top := 156.0
	draw_texture_rect_region(UiKit.MENU_ICONS, Rect2(W * 0.5 - 85.0, top + 30.0, 170.0, 170.0), UiKit.menu_icon_region("char"), Color(1, 1, 1, 0.1))
	for i in EQUIP_L.size():
		var r := Rect2(PAD + 8.0, top + float(i) * (s + 6.0), s, s)
		_empty_slot(r)
		_text(r.position + Vector2(s + 8.0, s * 0.5 + 5.0), EQUIP_L[i], 12, Color(UiKit.BONE_DIM, 0.7))
	for i in EQUIP_R.size():
		var r := Rect2(W - PAD - 8.0 - s, top + float(i) * (s + 6.0), s, s)
		_empty_slot(r)
		_text_right(r.position.x - 8.0, r.position.y + s * 0.5 + 5.0, EQUIP_R[i], 12, Color(UiKit.BONE_DIM, 0.7), UiKit.SANS_R)
	# 무기: 쥐고 있는 대검(채워진 칸)
	var wr := Rect2(W - PAD - 8.0 - s, top + 3.0 * (s + 6.0) + 10.0, s, s * 2.0 + 6.0)
	draw_rect(wr, Color(0.06, 0.045, 0.03, 0.95))
	draw_texture_rect_region(UiKit.ICONS, Rect2(wr.position.x + 2.0, wr.get_center().y - s * 0.5 + 2.0, s - 4.0, s - 4.0), UiKit.icon_region(bar.icon_key("slash")))
	draw_rect(wr, Color(0.8, 0.6, 0.32), false, 1.5)
	var wname: Array = {"hunter": ["유리 그릇 장궁", "활 · 무기"], "mage": ["등불 지팡이", "지팡이 · 무기"]}.get(pl.class_id, ["룬 새긴 대검", "두손 · 무기"])
	_text_right(wr.position.x - 8.0, wr.get_center().y - 2.0, str(wname[0]), 14, UiKit.GOLD, UiKit.serif())
	_text_right(wr.position.x - 8.0, wr.get_center().y + 17.0, str(wname[1]), 12, Color(UiKit.BONE_DIM, 0.8), UiKit.SANS_R)
	# 능력치(두 줄씩, 값 호박빛)
	var y := top + 5.0 * (s + 6.0) + 26.0
	UiKit.draw_title(self, W * 0.5, y, "능력치", 17, UiKit.BONE)
	y += 30.0
	var spd := pl.speed * (1.0 + (pl.buff_speed if pl.buff_t > 0.0 else 0.0))
	var rows := [
		["체력", "%d / %d" % [roundi(pl.hp), roundi(pl.hp_max)]], ["공격력", "%d" % roundi(pl.base_dmg * pl.dmg_mul())],
		["치명타 확률", "%d%%" % roundi(pl.crit * 100.0)], ["치명타 피해", "%d%%" % roundi(pl.crit_mul * 100.0)],
		["이동 속도", "%.1fm/초" % spd], ["룬빛 최대", "%d" % roundi(pl.rune_max)],
		["체력 회복", "초당 %.1f%s" % [pl.hp_regen_per_sec(), " (싸움 밖 ×%.0f)" % pl.calm_mul if pl.calm_mul > 1.0 else ""]],
		["룬빛 회복", "초당 %.1f" % pl.rune_regen_per_sec()], ["처치", "%d" % world.kills],
	]
	var colw := (W - PAD * 2.0 - 20.0) * 0.5
	for i in rows.size():
		var cx := PAD + 4.0 + float(i % 2) * (colw + 20.0)
		var ry := y + floorf(float(i) / 2.0) * 26.0
		_text(Vector2(cx, ry), str(rows[i][0]), 14, UiKit.BONE_DIM)
		_text_right(cx + colw, ry, str(rows[i][1]), 14, UiKit.AMBER)
		draw_line(Vector2(cx, ry + 8.0), Vector2(cx + colw, ry + 8.0), Color(0.36, 0.28, 0.18, 0.35), 1.0)
	var fy := minf(y + 5.0 * 26.0 + 22.0, size.y - 30.0)
	_text_center(W * 0.5, fy, "장비 칸 · 아이템 단계에서 채움", 12, Color(UiKit.BONE_DIM, 0.6))


func _draw_bag() -> void:
	var cols := 8
	var cell := (W - PAD * 2.0 - 8.0) / float(cols)
	var top := 100.0
	var rows := int(floorf((size.y - top - 80.0) / cell))
	for yy in rows:
		for xx in cols:
			_empty_slot(Rect2(PAD + 4.0 + float(xx) * cell + 2.0, top + float(yy) * cell + 2.0, cell - 4.0, cell - 4.0))
	var by := top + float(rows) * cell + 30.0
	var dc := Vector2(PAD + 14.0, by - 5.0)
	draw_colored_polygon(PackedVector2Array([dc + Vector2(0, -8), dc + Vector2(6, 0), dc + Vector2(0, 8), dc + Vector2(-6, 0)]), Color(1.0, 0.8, 0.45))
	_text(Vector2(PAD + 28.0, by), "빛 조각", 14, UiKit.BONE_DIM)
	_text_right(W - PAD - 4.0, by, "0", 15, UiKit.AMBER)
	_text_center(W * 0.5, by + 30.0, "가방 칸 · 아이템 단계에서 채움", 12, Color(UiKit.BONE_DIM, 0.6))


func _draw_skills() -> void:
	var pl := world.player
	var y := 96.0
	var auto_h := 30.0 + float(bar.auto_keys().size()) * AUTO_ROW   # 아래 '자동 스킬' 묶음 자리
	var row_h := minf(66.0, (size.y - y - 20.0 - auto_h) / float(SKILL_ROWS.size()))
	var ic := minf(46.0, row_h - 12.0)
	var m := get_local_mouse_position()
	var hot_info: Dictionary = {}
	var hot_key := ""
	var hot_y := 0.0
	for kind: String in SKILL_ROWS:
		var info := bar.tip_info(kind, pl)
		if info.is_empty():
			continue
		var row := Rect2(PAD - 6.0, y, W - PAD * 2.0 + 12.0, row_h)
		if row.has_point(m):
			draw_rect(row, Color(1.0, 0.62, 0.25, 0.1))
			hot_info = info
			hot_y = y
		var ir := Rect2(PAD, y + (row_h - ic) * 0.5, ic, ic)
		draw_texture_rect_region(UiKit.ICONS, ir.grow(-3.0), UiKit.icon_region(bar.icon_key(kind)))
		draw_texture_rect(UiKit.SLOT, ir, false)
		var tx := ir.end.x + 14.0
		var key := ""
		for sl: Array in ActionBar.SLOTS:
			if str(sl[1]) == kind:
				key = str(sl[0])
		if hot_info == info:
			hot_key = key
		_text(Vector2(tx, y + 22.0), str(info["name"]), 17, UiKit.GOLD, UiKit.serif())
		UiKit.draw_keycap(self, Vector2(W - PAD - 16.0, y + 16.0), key, 11, true)
		var tags := str(info["tags"])
		_text(Vector2(tx, y + 41.0), tags, 12, UiKit.BONE_DIM, UiKit.SANS)
		# 설명은 첫 문장만(한 줄). 자세한 수치는 막대 칸 툴팁
		var first := str(info["desc"]).get_slice(". ", 0).trim_suffix(".") + "."
		var lines := UiKit.wrap_words(first, UiKit.SANS_R, 12, W - tx - PAD)
		if lines.size() > 0 and row_h >= 60.0:
			_text(Vector2(tx, y + 58.0), lines[0] + ("…" if lines.size() > 1 else ""), 12, Color(UiKit.BONE, 0.85))
		draw_line(Vector2(PAD, y + row_h - 1.0), Vector2(W - PAD, y + row_h - 1.0), Color(0.36, 0.28, 0.18, 0.4), 1.0)
		y += row_h
	# 자동 스킬(g1.3.54): 누르지 않아도 늘 도는 검·룬 계열 4종 — 그림·이름·설명 첫 문장
	UiKit.draw_title(self, W * 0.5, y + 20.0, "자동 스킬 · 늘 켜짐", 15, UiKit.BONE)
	y += 30.0
	for key: String in bar.auto_keys():
		var ai := bar.auto_tip_info(key)
		if ai.is_empty():
			continue
		var ar := Rect2(PAD + 8.0, y + 5.0, 30.0, 30.0)
		draw_rect(ar.grow(2.0), Color(0.02, 0.02, 0.02, 0.9))
		draw_texture_rect_region(UiKit.ICONS, ar, UiKit.icon_region(bar.icon_key("auto_" + key)))
		draw_rect(ar.grow(2.0), UiKit.KEY_EDGE, false, 1.0)
		var ax := ar.end.x + 14.0
		_text(Vector2(ax, y + 18.0), str(ai["name"]), 15, UiKit.GOLD, UiKit.serif())
		var first2 := str(ai["desc"]).get_slice(". ", 0).trim_suffix(".") + "."
		var l2 := UiKit.wrap_words(first2, UiKit.SANS_R, 12, W - ax - PAD)
		if l2.size() > 0:
			_text(Vector2(ax, y + 35.0), l2[0] + ("…" if l2.size() > 1 else ""), 12, Color(UiKit.BONE, 0.85))
		y += AUTO_ROW
	# 줄에 마우스를 올리면 전체 설명(QA 12-21 #14 — 첫 문장만 보여 무슨 효과인지 몰랐다)
	if not hot_info.is_empty():
		ActionBar.draw_info_panel(self, hot_info, hot_key, m.x, hot_y + 4.0, -position.x + 8.0, W, 1.0)



