class_name InfoWindow
extends Control
## 캐릭터(C)·짐(I)·스킬(K) 창(g1.3.49, 디아블로4식: 게임은 멈추지 않고 화면 옆에 펼친다).
## 캐릭터 = 왼쪽, 짐·스킬 = 오른쪽(오른쪽 창이 열리면 작은 지도는 접는다 — Hud). 같은 키·Esc·× 로 닫음.
## g1.3.133 캐릭터·짐 창 다시 짓기(기준서 knowledge/claude/캐릭터-짐-창-기준서-v1.md, 성훈 님 12-21 「모바일 게임 가져다 쓴 것 같다」):
##   캐릭터 = 가운데 새긴 룬 원 + 직업 문장(쥔 무기 새김을 직업 빛으로) + 장비 칸 8(돌에 판 홈 · 부위 실루엣 새김, 이름은 풍선)
##   + 무기 = 룬 그릇(담긴 그릇 룬). g1.3.135: 3D 몸은 뺌(성훈 님 12-21 「저 쓰레기는?」 → 「몸 빼고 칸 중심으로」) —
##   주인공을 가까이 봐도 되는 모델로 다시 지은 뒤 돌려놓는다.
##   + 설정 이름 능력치(생명의 빛·온기·무기 피해…). 짐 = 장비·룬·기록 탭 + 빛 플라스크·빛 조각 줄.
## 아이템 체계는 아직 없다 → 장비·주운 룬 칸은 비어 있고 「아직 없음」이라고만 적는다(가짜 수치 금지). 수치는 지금 규칙 세계에서 읽는다.

signal closed

const W := 440.0          ## 짐·스킬 창 너비
const W_CHAR := 480.0     ## 캐릭터 창 너비(가운데 룬 원 자리)
const PAD := 34.0
const SKILL_ROWS := ["slash", "skill_q", "skill_w", "skill_e", "skill_r", "ult"]   ## 플라스크·회피는 스킬이 아니라 행동 막대에만(성훈 님 12-21 21:13)
const AUTO_ROW := 42.0
const SOCKET: Texture2D = preload("res://assets/ui/socket.png")
const GLYPHS: Texture2D = preload("res://assets/ui/equip_glyphs.png")
const CIRCLE: Texture2D = preload("res://assets/ui/rune_circle.png")
const EMBLEMS: Texture2D = preload("res://assets/ui/class_emblems.png")
const EMBLEM_ORDER := ["greatsword", "bow", "staff"]   ## build_ui_art.CLASS_EMBLEMS와 같게(한 칸 256px)
## 부위 실루엣 묶음 순서(build_ui_art.EQUIP_GLYPHS와 같게) — 4열, 한 칸 128px
const GLYPH_ORDER := ["helm", "armor", "gloves", "boots", "amulet", "ring", "greatsword", "bow", "staff", "record", "rune", "bag"]
## 장비 칸 8(성장 설계 v2 6-1): 무기(= 룬 그릇) · 투구 · 갑옷 · 장갑 · 장화 · 목걸이 · 반지 2
const EQUIP_L := [["helm", "투구"], ["armor", "갑옷"], ["gloves", "장갑"], ["boots", "장화"]]
const EQUIP_R := [["amulet", "목걸이"], ["ring", "반지"], ["ring", "반지"]]
const WEAPON_GLYPH := {"greatsword": "greatsword", "bow": "bow", "staff": "staff"}
const BAG_TABS := [["gear", "장비"], ["rune", "룬"], ["record", "기록"]]
const LINE := Color(0.36, 0.28, 0.18, 0.4)

var world: World
var bar: ActionBar
var mode := ""
var bag_tab := "gear"
var _close_hover := false
var _mouse := Vector2(-1, -1)
var _hits: Array = []        ## 이번에 그린 풍선 자리 [Rect2, 제목, 설명 줄들]
var _tab_rects: Array = []   ## [Rect2, 탭 id]
## 누를 수 있는 곳(그릴 때 모아 둠): [Rect2, 할 일 이름, 값]. 스킬 창 = 배우기·랭크·되돌리기·그릇 칸(5단계 성장 v2).
var _buttons: Array = []
var _hover_btn := -1
## 스킬 창에서 마우스가 올라간 줄의 전체 설명(QA 12-21 #14) — 그릇 칸까지 다 그린 뒤 맨 위에 그림: [정보, 키, x, y]
var _skill_hot: Array = []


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
	return W_CHAR if mode == "char" else W


func _place() -> void:
	var vs := get_viewport_rect().size
	var h := minf(700.0, vs.y - 64.0 - 186.0)
	position = Vector2(22.0, 58.0) if mode == "char" else Vector2(vs.x - W - 22.0, 58.0)
	size = Vector2(_w(), h)


func tick() -> void:
	if visible:
		_place()
		queue_redraw()


func _close_rect() -> Rect2:
	return Rect2(_w() - 50.0, 18.0, 28.0, 28.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_mouse = mm.position
		_close_hover = _close_rect().has_point(_mouse)
		_hover_btn = _button_at(_mouse)
		queue_redraw()
	elif event is InputEventMouseButton:
		accept_event()   # 창 위 누르기·휠은 게임으로 넘기지 않는다
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if not mb.pressed:
			return
		if _close_rect().has_point(mb.position):
			close()
			return
		var bi := _button_at(mb.position)
		if bi >= 0:
			_press(str(_buttons[bi][1]), _buttons[bi][2])
			queue_redraw()
			return
		for t: Array in _tab_rects:
			if (t[0] as Rect2).has_point(mb.position):
				bag_tab = str(t[1])
				queue_redraw()
				return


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
		"learn":
			g.learn(StringName(str(arg)), pl.skills.get(StringName(str(arg)), {}))
		"rank":
			g.rank_up(StringName(str(arg)))
		"row":
			var sk := StringName(str(arg))
			if g.rank(sk) == 0:
				g.learn(sk, pl.skills.get(sk, {}))
			else:
				g.rank_up(sk)
		"reset":
			if world.in_camp():
				g.reset_training()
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
	draw_rect(r, Color(0.09, 0.065, 0.04, 0.95) if on else Color(0.04, 0.035, 0.03, 0.9))
	draw_rect(r, (UiKit.AMBER if hov else Color(0.8, 0.6, 0.32)) if on else Color(0.36, 0.28, 0.18, 0.7), false, 1.5 if hov else 1.0)
	_text_center(r.get_center().x, r.get_center().y + 5.0, label, 13, (UiKit.GOLD if on else Color(UiKit.BONE_DIM, 0.6)), UiKit.SANS)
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
	draw_rect(r.grow(-8.0), Color(0.02, 0.018, 0.016, 0.95))
	UiKit.draw_panel(self, r)
	var titles := {"char": str(world.data.section("player").get("name", "")), "bag": "짐", "skills": "스킬"}   ## g1.3.126: 직업 이름은 지금 직업에서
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
			_draw_skills()
			if not _skill_hot.is_empty():
				ActionBar.draw_info_panel(self, _skill_hot[0], str(_skill_hot[1]), float(_skill_hot[2]), float(_skill_hot[3]), -position.x + 8.0, W, 1.0)
	_draw_tip()


func _text(p: Vector2, s: String, size_px: int, col: Color, font: Font = UiKit.SANS_R) -> void:
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)


func _text_right(x_right: float, y: float, s: String, size_px: int, col: Color, font: Font = UiKit.SANS) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	draw_string(font, Vector2(x_right - w, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)


func _text_center(cx: float, y: float, s: String, size_px: int, col: Color, font: Font = UiKit.SANS_R) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	draw_string(font, Vector2(cx - w * 0.5, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)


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
		var title := str(h[1])
		var lines: PackedStringArray = h[2]
		var tw := 250.0
		var wrapped := PackedStringArray()
		for l in lines:
			wrapped.append_array(UiKit.wrap_words(l, UiKit.SANS_R, 13, tw - 24.0))
		var th := 38.0 + float(wrapped.size()) * 19.0
		var p := Vector2(r.end.x + 8.0, r.position.y)
		if p.x + tw > size.x - 10.0:
			p.x = r.position.x - tw - 8.0
		if p.x < 10.0:
			p.x = clampf(r.get_center().x - tw * 0.5, 10.0, size.x - tw - 10.0)
			p.y = r.end.y + 6.0
		p.y = clampf(p.y, 10.0, size.y - th - 10.0)
		var tr := Rect2(p, Vector2(tw, th))
		draw_rect(tr, Color(0.03, 0.026, 0.022, 0.97))
		draw_rect(tr, Color(0.62, 0.48, 0.28, 0.9), false, 1.0)
		_text(p + Vector2(12.0, 25.0), title, 16, UiKit.GOLD, UiKit.serif())
		for i in wrapped.size():
			_text(p + Vector2(12.0, 46.0 + float(i) * 19.0), wrapped[i], 13, Color(UiKit.BONE, 0.88))
		return


func _draw_char() -> void:
	var pl := world.player
	var ww := W_CHAR
	var ci := world.data.class_info()
	var origin := str(ci.get("origin", ""))
	var role := str(ci.get("role", ""))
	var sub := ("%s 출신 · %s · 레벨 %d" % [origin, role, pl.level]) if origin != "" else "레벨 %d" % pl.level
	if world.save_name != "":
		sub = "%s · %s" % [world.save_name, sub]
	_text_center(ww * 0.5, 97.0, sub, 14, UiKit.BONE_DIM, UiKit.SANS)
	var q := str(ci.get("quote", ""))
	if q != "":
		_text_center(ww * 0.5, 116.0, "「%s」" % q, 13, Color(UiKit.BONE_DIM, 0.7), UiKit.serif())
	var xr := Rect2(PAD + 6.0, 125.0, ww - (PAD + 6.0) * 2.0, 6.0)
	UiKit.draw_xp_bar(self, xr, pl.xp / maxf(pl.xp_next(), 1.0))
	_text_right(xr.end.x, 145.0, "경험치 %d / %d" % [roundi(pl.xp), roundi(pl.xp_next())], 12, Color(UiKit.BONE_DIM, 0.8), UiKit.SANS_R)
	# --- 가운데 = 직업 문장: 새긴 룬 원 안에 쥔 무기 새김, 직업 빛으로 은은히 숨쉰다
	var wglyph := str(WEAPON_GLYPH.get(pl.weapon, "greatsword"))
	var lc: Array = ci.get("light", [1.0, 0.6, 0.25])
	var light := Color(float(lc[0]), float(lc[1]), float(lc[2])) if lc.size() >= 3 else Color(1.0, 0.6, 0.25)
	var top := 154.0
	var s := 56.0
	var gap := 10.0
	var col_h := 4.0 * s + 3.0 * gap
	var mid := Vector2(ww * 0.5, top + col_h * 0.5)
	var rad := minf(col_h * 0.5, ww * 0.5 - PAD - s - 22.0)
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
	# --- 장비 칸 8: 왼쪽 방어구 4 · 오른쪽 장신구 3 · 아래 무기(룬 그릇)
	var empty := PackedStringArray(["비어 있음"])
	for i in EQUIP_L.size():
		var r := Rect2(PAD + 4.0, top + float(i) * (s + gap), s, s)
		_socket(r, str(EQUIP_L[i][0]), str(EQUIP_L[i][1]), empty)
	var ry0 := top + (col_h - (3.0 * s + 2.0 * gap)) * 0.5
	for i in EQUIP_R.size():
		var r := Rect2(ww - PAD - 4.0 - s, ry0 + float(i) * (s + gap), s, s)
		_socket(r, str(EQUIP_R[i][0]), str(EQUIP_R[i][1]), empty)
	# 무기 = 룬 그릇: 쥔 무기를 채운 넓은 칸 + 그 아래 그릇 홈에 담긴 그릇 룬(자동)
	var wname: String = {"hunter": "장궁", "mage": "등불 지팡이"}.get(pl.class_id, "룬 대검")
	var vessel := str(ci.get("vessel", "룬 그릇"))
	var wide := Rect2(PAD + 4.0, top + col_h + 18.0, ww - 2.0 * (PAD + 4.0), 64.0)
	draw_rect(wide, Color(0.03, 0.026, 0.022, 0.9))
	draw_rect(wide, Color(0.8, 0.6, 0.32, 0.75), false, 1.2)
	var wslot := Rect2(wide.position + Vector2(6.0, 4.0), Vector2(56.0, 56.0))
	_socket(wslot, str(WEAPON_GLYPH.get(pl.weapon, "greatsword")), wname,
		PackedStringArray(["룬을 담는 곳: %s" % vessel, "담긴 룬은 누르지 않아도 저절로 발동한다."]), 0.0)
	draw_texture_rect_region(UiKit.ICONS, wslot.grow(-6.0), UiKit.icon_region(bar.icon_key("slash")))
	_text(Vector2(wslot.end.x + 12.0, wide.position.y + 27.0), wname, 17, UiKit.GOLD, UiKit.serif())
	_text(Vector2(wslot.end.x + 12.0, wide.position.y + 48.0), "룬 그릇 · " + vessel, 12, Color(UiKit.BONE_DIM, 0.85))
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
		draw_texture_rect_region(UiKit.ICONS, rr.grow(-4.0), UiKit.icon_region(bar.icon_key("auto_" + key)))
	# --- 능력치: 설정 이름(성장 설계 v2 5장·규칙서). 근력·기민·룬 감응은 레벨이 자동으로 올린다(Growth.stat). 빛 반경·빛 번짐은 아직 없어 넣지 않는다
	var y := wide.end.y + 22.0
	UiKit.draw_title(self, ww * 0.5, y, "능력치", 17, UiKit.BONE)
	y += 30.0
	var spd := pl.speed * (1.0 + (pl.buff_speed if pl.buff_t > 0.0 else 0.0))
	var rows := [
		["생명의 빛", "%d / %d" % [roundi(pl.hp), roundi(pl.hp_max)], "버티는 힘. 다 잃으면 쓰러진다."],
		["룬빛", "%d / %d" % [roundi(pl.rune), roundi(pl.rune_max)], "스킬을 쓰는 힘. 평타로 맞히면 찬다."],
		["온기", "초당 %.1f" % pl.hp_regen_per_sec(), "생명의 빛이 저절로 차는 빠르기.%s" % (" 싸움 밖(%.0f초 동안 맞지도 때리지도 않음)에서는 ×%.0f." % [pl.calm_time, pl.calm_mul] if pl.calm_mul > 1.0 else "")],
		["룬빛 회복", "초당 %.1f" % pl.rune_regen_per_sec(), "룬빛이 저절로 차는 빠르기."],
		["무기 피해", "%d" % roundi(pl.base_dmg * pl.dmg_mul()), "평타·스킬 피해의 바탕. 스킬은 이 값의 몇 %로 친다."],
		["이동", "%.1fm/초" % spd, "걷고 뛰는 빠르기."],
		["치명 확률", "%d%%" % roundi(pl.crit * 100.0), "한 번 칠 때 치명이 터질 확률."],
		["치명 피해", "%d%%" % roundi(pl.crit_mul * 100.0), "치명이 터지면 이만큼 친다."],
	]
	# 몸 능력치 셋(레벨이 직업 몫대로 자동으로 올림 — 분배 없음, 성장 v2 5장): 한 줄 세 칸. 주 능력치는 금빛
	var g := pl.growth
	var pk := g.prime()
	var pct := roundi((g.prime_k() - 1.0) * 100.0)
	var stat_rows := [
		["근력", "str", "몸으로 치는 힘. 파수꾼의 주 능력치."],
		["기민", "agi", "재빠름. 1점마다 치명 확률이 조금 오른다. 길잡이의 주 능력치."],
		["룬 감응", "aff", "룬을 듣는 귀. 1점마다 룬빛 최대와 그릇 룬 피해가 오른다. 점등사의 주 능력치."],
	]
	var cw3 := (ww - PAD * 2.0 - 8.0) / 3.0
	for i in stat_rows.size():
		var sr: Array = stat_rows[i]
		var main := str(sr[1]) == pk
		var note := str(sr[2]) + (" 레벨마다 오르며, 지금 모든 피해 +%d%%." % pct if main else " 레벨마다 조금 오른다.")
		var cx := PAD + 4.0 + float(i) * cw3
		var rr := Rect2(cx - 2.0, y - 17.0, cw3 - 6.0, 24.0)
		var hov := rr.has_point(_mouse)
		if hov:
			draw_rect(rr, Color(1.0, 0.75, 0.4, 0.06))
		_text(Vector2(cx, y), str(sr[0]), 14, UiKit.GOLD if main else (UiKit.BONE if hov else UiKit.BONE_DIM), UiKit.SANS if main else UiKit.SANS_R)
		_text_right(cx + cw3 - 14.0, y, "%d" % g.stat(str(sr[1])), 14, UiKit.AMBER)
		_hits.append([rr, str(sr[0]), PackedStringArray([note])])
	draw_line(Vector2(PAD + 4.0, y + 8.0), Vector2(ww - PAD - 4.0, y + 8.0), Color(0.36, 0.28, 0.18, 0.45), 1.0)
	y += 26.0
	var colw := (ww - PAD * 2.0 - 24.0) * 0.5
	for i in rows.size():
		var cx := PAD + 4.0 + float(i % 2) * (colw + 24.0)
		var ry := y + floorf(float(i) / 2.0) * 22.0
		var rr := Rect2(cx - 2.0, ry - 16.0, colw + 4.0, 22.0)
		var hov := rr.has_point(_mouse)
		if hov:
			draw_rect(rr, Color(1.0, 0.75, 0.4, 0.06))
		_text(Vector2(cx, ry), str(rows[i][0]), 14, UiKit.BONE if hov else UiKit.BONE_DIM)
		_text_right(cx + colw, ry, str(rows[i][1]), 14, UiKit.AMBER)
		draw_line(Vector2(cx, ry + 7.0), Vector2(cx + colw, ry + 7.0), Color(0.36, 0.28, 0.18, 0.3), 1.0)
		_hits.append([rr, str(rows[i][0]), PackedStringArray([str(rows[i][2])])])


## 짐(g1.3.133): 장비 · 룬 · 기록 탭 + 아래 빛 플라스크·빛 조각 줄.
func _draw_bag() -> void:
	var pl := world.player
	# 탭
	var tx := PAD + 4.0
	var ty := 112.0
	var tw := (W - 2.0 * (PAD + 4.0)) / float(BAG_TABS.size())
	for i in BAG_TABS.size():
		var id := str(BAG_TABS[i][0])
		var r := Rect2(tx + float(i) * tw, ty - 22.0, tw, 32.0)
		_tab_rects.append([r, id])
		var on := id == bag_tab
		var hov := r.has_point(_mouse)
		var col := UiKit.GOLD if on else (UiKit.BONE if hov else UiKit.BONE_DIM)
		_text_center(r.get_center().x, ty, str(BAG_TABS[i][1]), 17, col, UiKit.serif())
		if on:
			var c := Vector2(r.get_center().x, ty + 10.0)
			draw_line(c - Vector2(tw * 0.32, 0.0), c + Vector2(tw * 0.32, 0.0), Color(1.0, 0.72, 0.36, 0.9), 2.0, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -4), c + Vector2(4, 0), c + Vector2(0, 4), c + Vector2(-4, 0)]), UiKit.GOLD)
	draw_line(Vector2(PAD, ty + 10.0), Vector2(W - PAD, ty + 10.0), LINE, 1.0)
	var body := Rect2(PAD, ty + 24.0, W - 2.0 * PAD, size.y - (ty + 24.0) - 96.0)
	match bag_tab:
		"gear":
			_bag_gear(body)
		"rune":
			_bag_runes(body)
		"record":
			_bag_records(body)
	# 아래 줄: 빛 플라스크 · 빛 조각
	var by := size.y - 62.0
	draw_line(Vector2(PAD, by - 26.0), Vector2(W - PAD, by - 26.0), LINE, 1.0)
	var fr := Rect2(PAD + 2.0, by - 20.0, 30.0, 30.0)
	draw_texture_rect_region(UiKit.ICONS, fr, UiKit.icon_region("flask"))
	_text(Vector2(fr.end.x + 10.0, by), "빛 플라스크", 14, UiKit.BONE_DIM)
	_text(Vector2(fr.end.x + 98.0, by), "%d / %d" % [pl.flask_charges, pl.flask_max], 15, UiKit.AMBER, UiKit.SANS)
	_hits.append([Rect2(PAD, by - 22.0, 200.0, 30.0), "빛 플라스크", PackedStringArray(["생명의 빛을 담아 둔 병. 적을 쓰러뜨리면 다시 차고, 귀환 등불에서 가득 찬다."])])
	var dc := Vector2(W - PAD - 110.0, by - 5.0)
	draw_colored_polygon(PackedVector2Array([dc + Vector2(0, -8), dc + Vector2(6, 0), dc + Vector2(0, 8), dc + Vector2(-6, 0)]), Color(1.0, 0.8, 0.45))
	_text(Vector2(dc.x + 14.0, by), "빛 조각", 14, UiKit.BONE_DIM)
	_text_right(W - PAD - 4.0, by, "%d" % pl.growth.shards, 15, UiKit.AMBER)
	_hits.append([Rect2(dc.x - 10.0, by - 22.0, 120.0, 30.0), "빛 조각", PackedStringArray(["쓰러진 몸의 룬이 흩어진 것. 야영지 화톳불에 바쳐 불을 키운다."])])


func _bag_gear(body: Rect2) -> void:
	var cols := 8
	var cell := floorf(body.size.x / float(cols))
	var rows := mini(5, int(floorf((body.size.y - 30.0) / cell)))
	var ox := body.position.x + (body.size.x - cell * float(cols)) * 0.5
	for yy in rows:
		for xx in cols:
			var r := Rect2(ox + float(xx) * cell + 2.0, body.position.y + float(yy) * cell + 2.0, cell - 4.0, cell - 4.0)
			draw_texture_rect(SOCKET, r, false, Color(1, 1, 1, 0.85))
	var ny := body.position.y + float(rows) * cell + 26.0
	_text_center(W * 0.5, ny, "아직 주운 장비가 없다", 13, Color(UiKit.BONE_DIM, 0.7))


func _bag_runes(body: Rect2) -> void:
	var y := body.position.y + 8.0
	UiKit.draw_title(self, W * 0.5, y + 6.0, "그릇에 담긴 룬", 15, UiKit.BONE)
	y += 26.0
	var vk := _vessel_keys()
	if vk.is_empty():
		_text_center(W * 0.5, y + 22.0, "그릇이 비어 있다", 13, Color(UiKit.BONE_DIM, 0.7))
		y += 44.0
	for key: String in vk:
		var ai := bar.auto_tip_info(key)
		if ai.is_empty():
			continue
		var rr := Rect2(body.position.x + 4.0, y, 44.0, 44.0)
		_socket(rr, "", str(ai.get("name", key)), PackedStringArray([str(ai.get("desc", ""))]))
		draw_texture_rect_region(UiKit.ICONS, rr.grow(-5.0), UiKit.icon_region(bar.icon_key("auto_" + key)))
		_text(Vector2(rr.end.x + 12.0, y + 20.0), str(ai.get("name", key)), 15, UiKit.GOLD, UiKit.serif())
		var first := str(ai.get("desc", "")).get_slice(". ", 0).trim_suffix(".") + "."
		var l := UiKit.wrap_words(first, UiKit.SANS_R, 12, body.end.x - rr.end.x - 16.0)
		if l.size() > 0:
			_text(Vector2(rr.end.x + 12.0, y + 38.0), l[0] + ("…" if l.size() > 1 else ""), 12, Color(UiKit.BONE, 0.8))
		y += 52.0
	y += 18.0
	UiKit.draw_title(self, W * 0.5, y, "담지 않은 룬", 15, UiKit.BONE)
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
			_socket(r, "", str(ai.get("name", "다른 직업의 룬")), PackedStringArray([str(ai.get("desc", "")) if not other else "이 몸의 그릇에는 맞지 않는다. 그 직업으로 바꾸면 담을 수 있다."]))
			if not ai.is_empty():
				draw_texture_rect_region(UiKit.ICONS, r.grow(-6.0), UiKit.icon_region(bar.icon_key("auto_" + id.get_slice(".", 1))))
			else:
				_socket(r, "rune", "", PackedStringArray(), 0.5)
		else:
			_socket(r, "rune", "", PackedStringArray(), 0.28)
	var note := "그릇 칸은 스킬 창(K)에서 바꿔 담는다" if not spare.is_empty() else ("아직 담지 않은 룬이 없다" if not g.runes.is_empty() else "아직 얻은 룬이 없다 · 탐험에서 얻는다")
	_text_center(W * 0.5, y + 76.0, note, 13, Color(UiKit.BONE_DIM, 0.6))


## 읽은 지하 기록(World.records_read) — 제목 · 읽은 곳 · 첫 줄. 올리면 전문.
func _bag_records(body: Rect2) -> void:
	var y := body.position.y + 6.0
	var keys: Array = world.records_read.keys()
	if keys.is_empty():
		_text_center(W * 0.5, y + 40.0, "아직 읽은 기록이 없다", 14, Color(UiKit.BONE_DIM, 0.7))
		_text_center(W * 0.5, y + 62.0, "지하의 묘비·벽 글에 다가가면 읽는다", 12, Color(UiKit.BONE_DIM, 0.5))
		return
	_text_right(body.end.x, y + 2.0, "%d개" % keys.size(), 12, Color(UiKit.BONE_DIM, 0.7), UiKit.SANS_R)
	y += 10.0
	for key: String in keys:
		var rec := _record(key)
		if y + 58.0 > body.end.y:
			_text_center(W * 0.5, y + 14.0, "… %d개 더" % (keys.size() - keys.find(key)), 12, Color(UiKit.BONE_DIM, 0.6))
			break
		var row := Rect2(body.position.x, y, body.size.x, 56.0)
		var gr := Rect2(row.position + Vector2(2.0, 6.0), Vector2(44.0, 44.0))
		_socket(gr, "record", "", PackedStringArray(), 0.6)
		_text(Vector2(gr.end.x + 12.0, y + 22.0), str(rec["title"]), 15, UiKit.GOLD, UiKit.serif())
		_text_right(body.end.x, y + 22.0, str(rec["place"]), 11, Color(UiKit.BONE_DIM, 0.7), UiKit.SANS_R)
		var l := UiKit.wrap_words(str(rec["text"]), UiKit.SANS_R, 12, body.end.x - gr.end.x - 14.0)
		if l.size() > 0:
			_text(Vector2(gr.end.x + 12.0, y + 42.0), l[0] + ("…" if l.size() > 1 else ""), 12, Color(UiKit.BONE, 0.75))
		draw_line(Vector2(body.position.x, y + 56.0), Vector2(body.end.x, y + 56.0), Color(0.36, 0.28, 0.18, 0.3), 1.0)
		_hits.append([row, str(rec["title"]), PackedStringArray([str(rec["text"]), "— " + str(rec["place"])])])
		y += 60.0


func _record(key: String) -> Dictionary:
	var out := {"title": "기록", "place": "", "text": ""}
	var mid := key.get_slice("/", 0)
	var rid := key.get_slice("/", 1)
	var m := world.data.map(mid)
	if m == null:
		return out
	out["place"] = m.name
	for mk in m.markers_of("record"):
		if str(mk.get("id", "")) == rid:
			out["title"] = str(mk.get("title", "기록"))
			out["text"] = str(mk.get("text", ""))
	return out


func _draw_skills() -> void:
	var pl := world.player
	var g := pl.growth
	var y := 84.0
	# 맨 위: 단련 점 · 되돌리기(야영지에서만, 무료 — 성장 v2 2-3)
	if not g.open_all:
		_text(Vector2(PAD + 4.0, y + 18.0), "단련 점", 14, UiKit.BONE_DIM)
		_text(Vector2(PAD + 64.0, y + 18.0), "%d" % g.train_pts(), 17, UiKit.GOLD if g.train_pts() > 0 else UiKit.BONE, UiKit.serif())
		_button(Rect2(W - PAD - 132.0, y + 2.0, 132.0, 24.0), "되돌리기" if world.in_camp() else "되돌리기 · 야영지에서", "reset", null,
			world.in_camp() and g.spent() > 0)
		y += 32.0
	var vrow := 38.0
	var auto_h := 34.0 + float(maxi(g.vessel_slots(), 1)) * vrow + 22.0
	var row_h := minf(62.0, (size.y - y - 20.0 - auto_h) / float(SKILL_ROWS.size()))
	var ic := minf(44.0, row_h - 12.0)
	var m := get_local_mouse_position()
	var hot_info: Dictionary = {}
	var hot_key := ""
	var hot_y := 0.0
	_skill_hot = []
	for kind: String in SKILL_ROWS:
		var info := bar.tip_info(kind, pl)
		if info.is_empty():
			continue
		var sk := StringName(kind)
		var usable := not pl.skills.has(sk) or pl.skill_usable(sk)
		var row := Rect2(PAD - 6.0, y, W - PAD * 2.0 + 12.0, row_h)
		if row.has_point(m):
			draw_rect(row, Color(1.0, 0.62, 0.25, 0.1))
			hot_info = info
			hot_y = y
		var ir := Rect2(PAD, y + (row_h - ic) * 0.5, ic, ic)
		draw_texture_rect_region(UiKit.ICONS, ir.grow(-3.0), UiKit.icon_region(bar.icon_key(kind)), Color.WHITE if usable else Color(0.3, 0.3, 0.3))
		draw_texture_rect(UiKit.SLOT, ir, false)
		var tx := ir.end.x + 14.0
		var key := ""
		for sl: Array in ActionBar.SLOTS:
			if str(sl[1]) == kind:
				key = str(sl[0])
		if hot_info == info:
			hot_key = key
			_skill_hot = [hot_info, hot_key, m.x, hot_y + 4.0]
		_text(Vector2(tx, y + 21.0), str(info["name"]), 16, UiKit.GOLD if usable else Color(UiKit.GOLD, 0.55), UiKit.serif())
		UiKit.draw_keycap(self, Vector2(tx + UiKit.serif().get_string_size(str(info["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 18.0, y + 15.0), key, 10, usable)
		var line2 := str(info["tags"])
		if pl.skills.has(sk) and not g.open_all:
			# 오른쪽: 배우기 · 랭크(점 다섯) · 닫힌 까닭
			var why := g.blocked_reason(sk, pl.skills[sk])
			var bx := W - PAD - 92.0
			if g.rank(sk) > 0:
				for d in g.rank_max():
					var dc := Vector2(bx + 6.0 + float(d) * 11.0, y + 16.0)
					draw_circle(dc, 4.0, UiKit.AMBER if d < g.rank(sk) else Color(0.25, 0.2, 0.14))
				_button(Rect2(W - PAD - 30.0, y + 4.0, 26.0, 24.0), "+", "rank", kind, g.train_pts() > 0 and g.rank(sk) < g.rank_max())
				var up := roundi((g.rank_k(sk) - 1.0) * 100.0)
				line2 = ("랭크 %d · 피해 +%d%% · " % [g.rank(sk), up] if up > 0 else "랭크 %d · " % g.rank(sk)) + line2
			elif why == "":
				_button(Rect2(W - PAD - 92.0, y + 4.0, 88.0, 24.0), "배우기 · 1점", "learn", kind, g.train_pts() > 0)
			else:
				_text_right(W - PAD - 4.0, y + 20.0, why, 12, Color(UiKit.BONE_DIM, 0.8), UiKit.SANS)
			# g1.3.166(성훈 님 지적 9번 「찍기 단추가 너무 작음」): 줄 어디를 눌러도 배우기·랭크 올리기(작은 단추가 먼저)
			if g.train_pts() > 0 and ((g.rank(sk) == 0 and why == "") or (g.rank(sk) > 0 and g.rank(sk) < g.rank_max())):
				_buttons.append([row, "row", kind])
		var l2 := UiKit.wrap_words(line2, UiKit.SANS, 12, W - tx - PAD)
		if l2.size() > 0:
			_text(Vector2(tx, y + 40.0), l2[0] + ("…" if l2.size() > 1 else ""), 12, UiKit.BONE_DIM, UiKit.SANS)
		draw_line(Vector2(PAD, y + row_h - 1.0), Vector2(W - PAD, y + row_h - 1.0), Color(0.36, 0.28, 0.18, 0.4), 1.0)
		y += row_h
	# 그릇(자동 칸 — 성장 v2 2장): 레벨이 여는 칸에 탐험으로 얻은 그릇 룬을 담는다. 칸을 누르면 가진 룬 중 다음 것으로 바꿔 담음
	var vessel_name := str(world.data.class_info().get("vessel", "그릇"))
	UiKit.draw_title(self, W * 0.5, y + 22.0, "룬 그릇 · %s" % vessel_name if not g.open_all else "그릇 룬 · 모두 열기", 15, UiKit.BONE)
	y += 34.0
	if g.open_all:
		for k: String in bar.auto_keys():
			_vessel_row(y, -1, Growth.rune_id(pl.class_id, k), vrow)
			y += vrow
		return
	if g.vessel_slots() == 0:
		_text_center(W * 0.5, y + 18.0, "그릇이 닫혀 있다 · 레벨 %d에 첫 칸이 열린다" % int((g.cfg.get("vessel", [3]) as Array)[0]), 13, UiKit.BONE_DIM)
		return
	for i in g.vessel.size():
		_vessel_row(y, i, str(g.vessel[i]), vrow)
		y += vrow
	var spare := g.runes.filter(func(id: Variant) -> bool: return str(id).get_slice(".", 0) == pl.class_id and not g.vessel.has(id)).size()
	var nxt: Array = g.cfg.get("vessel", [])
	var more := ""
	for lv: Variant in nxt:
		if int(lv) > g.level:
			more = " · 다음 칸 레벨 %d" % int(lv)
			break
	_text_center(W * 0.5, y + 14.0, "담지 않은 룬 %d%s" % [spare, more], 12, Color(UiKit.BONE_DIM, 0.8))


## 그릇 칸 한 줄: 룬 그림 + 이름 + 설명 첫 문장. i >= 0이면 눌러서 바꿔 담는 칸.
func _vessel_row(y: float, i: int, id: String, h: float) -> void:
	var key := id.get_slice(".", 1) if id != "" else ""
	var ai := bar.auto_tip_info(key) if key != "" else {}
	var ar := Rect2(PAD + 8.0, y + 4.0, 30.0, 30.0)
	if i >= 0:
		_button(Rect2(PAD, y, W - PAD * 2.0, h - 4.0), "", "vessel", i, true)
	draw_rect(ar.grow(2.0), Color(0.02, 0.02, 0.02, 0.9))
	if not ai.is_empty():
		draw_texture_rect_region(UiKit.ICONS, ar, UiKit.icon_region(bar.icon_key("auto_" + key)))
	draw_rect(ar.grow(2.0), UiKit.KEY_EDGE, false, 1.0)
	var ax := ar.end.x + 14.0
	if ai.is_empty():
		_text(Vector2(ax, y + 23.0), "빈 칸 · 눌러서 가진 룬을 담기", 13, Color(UiKit.BONE_DIM, 0.7))
		return
	_text(Vector2(ax, y + 17.0), str(ai["name"]), 15, UiKit.GOLD, UiKit.serif())
	var first2 := str(ai["desc"]).get_slice(". ", 0).trim_suffix(".") + "."
	var l2 := UiKit.wrap_words(first2, UiKit.SANS_R, 12, W - ax - PAD)
	if l2.size() > 0:
		_text(Vector2(ax, y + 33.0), l2[0] + ("…" if l2.size() > 1 else ""), 12, Color(UiKit.BONE, 0.85))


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
