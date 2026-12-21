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
const SKILL_ROWS := ["slash", "skill_q", "skill_w", "skill_e", "skill_r", "ult", "dash", "flask"]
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
		for t: Array in _tab_rects:
			if (t[0] as Rect2).has_point(mb.position):
				bag_tab = str(t[1])
				queue_redraw()
				return


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_mouse = Vector2(-1, -1)
		queue_redraw()


func _draw() -> void:
	if mode == "":
		return
	_hits.clear()
	_tab_rects.clear()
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
	for l: String in [role, str(ci.get("verb", ""))]:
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
	var wname: String = {"hunter": "유리 그릇 장궁", "mage": "등불 지팡이"}.get(pl.class_id, "룬 새긴 대검")
	var vessel := str(ci.get("vessel", "룬 그릇"))
	var wide := Rect2(PAD + 4.0, top + col_h + 18.0, ww - 2.0 * (PAD + 4.0), 64.0)
	draw_rect(wide, Color(0.03, 0.026, 0.022, 0.9))
	draw_rect(wide, Color(0.8, 0.6, 0.32, 0.75), false, 1.2)
	var wslot := Rect2(wide.position + Vector2(6.0, 4.0), Vector2(56.0, 56.0))
	_socket(wslot, str(WEAPON_GLYPH.get(pl.weapon, "greatsword")), wname,
		PackedStringArray(["%s의 무기 · 그릇: %s" % [str(ci.get("name", "")), vessel], "그릇에 담긴 룬은 누르지 않아도 스스로 터진다."]), 0.0)
	draw_texture_rect_region(UiKit.ICONS, wslot.grow(-6.0), UiKit.icon_region(bar.icon_key("slash")))
	_text(Vector2(wslot.end.x + 12.0, wide.position.y + 27.0), wname, 17, UiKit.GOLD, UiKit.serif())
	_text(Vector2(wslot.end.x + 12.0, wide.position.y + 48.0), "그릇 · " + vessel, 12, Color(UiKit.BONE_DIM, 0.85))
	# 그릇 룬 홈: 오른쪽 끝에서 왼쪽으로
	var keys := bar.auto_keys()
	var rs := 38.0
	for k in keys.size():
		var key: String = keys[keys.size() - 1 - k]
		var rr := Rect2(wide.end.x - 10.0 - rs - float(k) * (rs + 6.0), wide.get_center().y - rs * 0.5, rs, rs)
		var ai := bar.auto_tip_info(key)
		var lines := PackedStringArray([str(ai.get("desc", ""))])
		_socket(rr, "", str(ai.get("name", key)), lines)
		draw_circle(rr.get_center(), rs * 0.44, Color(light, 0.12))
		draw_texture_rect_region(UiKit.ICONS, rr.grow(-4.0), UiKit.icon_region(bar.icon_key("auto_" + key)))
	# --- 능력치: 설정 이름(성장 설계 v2 5장·규칙서). 아직 없는 능력치(근력·기민·룬 감응·빛 반경·빛 번짐)는 넣지 않는다
	var y := wide.end.y + 30.0
	UiKit.draw_title(self, ww * 0.5, y, "능력치", 17, UiKit.BONE)
	y += 32.0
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
	var colw := (ww - PAD * 2.0 - 24.0) * 0.5
	for i in rows.size():
		var cx := PAD + 4.0 + float(i % 2) * (colw + 24.0)
		var ry := y + floorf(float(i) / 2.0) * 25.0
		var rr := Rect2(cx - 2.0, ry - 17.0, colw + 4.0, 24.0)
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
	_text_right(W - PAD - 4.0, by, "0", 15, UiKit.AMBER)
	_hits.append([Rect2(dc.x - 10.0, by - 22.0, 120.0, 30.0), "빛 조각", PackedStringArray(["쓰러진 몸의 룬이 흩어진 것."])])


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
	for key: String in bar.auto_keys():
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
	UiKit.draw_title(self, W * 0.5, y, "주운 룬", 15, UiKit.BONE)
	y += 22.0
	for i in 6:
		var r := Rect2(body.position.x + 4.0 + float(i) * 60.0, y, 52.0, 52.0)
		if r.end.x > body.end.x:
			break
		_socket(r, "rune", "", PackedStringArray(), 0.28)
	_text_center(W * 0.5, y + 76.0, "아직 주운 룬이 없다", 13, Color(UiKit.BONE_DIM, 0.6))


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



