class_name UiKit
extends RefCounted
## 화면 틀 공용 도구(g1.3.45): 구운 쇠·청동 그림(tools/ui/build_ui_art.py), 제목 글꼴(넥슨 워헤이븐, g1.3.125), 키 표시, 세 조각 늘이기.
## 참고작(디아블로4·POE2·라스트 에포크) 화면 구성: 구슬은 장식 받침 속 유리병, 스킬 칸은 깎은 쇠 틀 + 그린 그림,
## 이름·제목·기록 글은 워헤이븐(다크 판타지 부리체), 숫자·설명은 고딕. 색은 잿빛 쇠 + 닳은 청동 + 호박빛(아트 규칙: 색은 빛에만).

const FRAME: Texture2D = preload("res://assets/ui/hud_frame.png")
const SLOT: Texture2D = preload("res://assets/ui/slot.png")
const ICONS: Texture2D = preload("res://assets/ui/icons.png")
const RING: Texture2D = preload("res://assets/ui/minimap_ring.png")
const TARGET: Texture2D = preload("res://assets/ui/target_bar.png")
const RULE: Texture2D = preload("res://assets/ui/rule.png")
const PANEL: Texture2D = preload("res://assets/ui/panel.png")
const MENU_ICONS: Texture2D = preload("res://assets/ui/menu_icons.png")   ## 메뉴 단추(캐릭터·가방·스킬·지도·메뉴), 바탕 없음
const MENU_ORDER := ["char", "bag", "skills", "map", "menu"]
const SANS: Font = preload("res://assets/fonts/NotoSansKR-Bold.ttf")
const SANS_R: Font = preload("res://assets/fonts/NotoSansKR-Regular.ttf")
const SERIF_PATH := "res://assets/fonts/NEXON_Warhaven_Bold.ttf"   ## g1.3.125: 명조(Noto Serif KR)가 고전문학책 같다는 지적 → 게임용 다크 판타지 부리체

## 그림 배율: 구운 그림은 화면 크기의 2배(build_ui_art.S)
const ART_SCALE := 2.0
## 스킬 그림 묶음 순서(build_ui_art.ICONS와 같게) — 3×3, 한 칸 128px
const ICON_ORDER := ["flask", "slash", "move", "skill_q", "skill_w", "skill_e", "skill_r", "ult", "dash",
	"auto_afterimage", "auto_blades", "auto_wave", "auto_burst",
	"h_shot", "h_fan", "h_flare", "h_disengage", "h_pierce", "h_dawn_rain", "h_auto_wave", "h_auto_afterimage", "h_auto_chain",
	"h_auto_dash_mark", "m_bolt", "m_frost_glyph", "m_ember_glyph", "m_lantern", "m_recital", "m_sunset", "m_blink", "m_auto_wave",
	"m_auto_dash_mark", "m_auto_spark", "m_auto_blades"]   ## build_ui_art.ICONS 순서(g1.3.114 직업 그림 21칸 더함)
const ICON_PX := 128.0

const BONE := Color(0.9, 0.84, 0.72)
const BONE_DIM := Color(0.62, 0.58, 0.52)
const AMBER := Color(1.0, 0.74, 0.38)
const GOLD := Color(0.98, 0.8, 0.46)
const KEY_BG := Color(0.05, 0.045, 0.04, 0.94)
const KEY_EDGE := Color(0.48, 0.38, 0.24)

static var _serif: FontFile
static var _key_box: StyleBoxFlat
static var _panel_box: StyleBoxTexture


## 제목 글꼴(구역 이름·적 이름·창 제목·기록 글) — 넥슨 워헤이븐 Bold. 한글 11,172자 다 있음, 없는 기호는 고딕으로 메운다.
static func serif() -> Font:
	if _serif == null:
		_serif = load(SERIF_PATH) as FontFile
		_serif.fallbacks = [SANS]
	return _serif


## 스킬 그림 한 칸(묶음 안 자리). 없는 종류면 빈 상자.
static func icon_region(kind: String) -> Rect2:
	var i := ICON_ORDER.find(kind)
	if i < 0:
		return Rect2()
	return Rect2(float(i % 3) * ICON_PX, floorf(float(i) / 3.0) * ICON_PX, ICON_PX, ICON_PX)


## 메뉴 단추 그림 한 칸.
static func menu_icon_region(kind: String) -> Rect2:
	var i := MENU_ORDER.find(kind)
	return Rect2(float(maxi(i, 0)) * ICON_PX, 0, ICON_PX, ICON_PX)


## 경험치 줄(가는 홈 + 호박빛 채움 + 10칸 눈금). 막대 윗입술·캐릭터 창이 같이 쓴다.
static func draw_xp_bar(ci: CanvasItem, r: Rect2, k: float, flash: float = 0.0) -> void:
	ci.draw_rect(r.grow(1.0), Color(0.01, 0.008, 0.006, 0.95))
	var f := clampf(k, 0.0, 1.0)
	if f > 0.0:
		var fr := Rect2(r.position, Vector2(r.size.x * f, r.size.y))
		ci.draw_rect(fr, Color(0.62, 0.36, 0.1))
		ci.draw_rect(Rect2(fr.position, Vector2(fr.size.x, r.size.y * 0.45)), Color(1.0, 0.78, 0.42, 0.85))
		ci.draw_rect(Rect2(fr.end.x - 2.0, r.position.y - 1.0, 2.0, r.size.y + 2.0), Color(1.0, 0.9, 0.7, 0.9))
	if flash > 0.0:
		ci.draw_rect(r.grow(2.0), Color(1.0, 0.82, 0.5, 0.5 * flash))
	for t in range(1, 10):
		var x := r.position.x + r.size.x * float(t) / 10.0
		ci.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(0, 0, 0, 0.55), 1.0)
	ci.draw_rect(r.grow(1.0), Color(0.42, 0.32, 0.2, 0.9), false, 1.0)


## 키 표시(칸 아래 작은 검은 쇠 단추). text = "LMB"/"RMB"이면 글자 대신 쥐 모양(누르는 쪽 단추만 호박빛).
## part: 0 = 다, 1 = 바탕·쥐 모양만, 2 = 글자만(여러 개를 그릴 때 그리기 호출을 묶으려고 나눠 그린다).
static func draw_keycap(ci: CanvasItem, center: Vector2, text: String, size_px: int = 11, lit: bool = true, part: int = 0) -> void:
	if _key_box == null:
		_key_box = StyleBoxFlat.new()
		_key_box.bg_color = KEY_BG
		_key_box.border_color = KEY_EDGE
		_key_box.set_border_width_all(1)
		_key_box.set_corner_radius_all(3)
		_key_box.shadow_color = Color(0, 0, 0, 0.6)
		_key_box.shadow_size = 2
		_key_box.anti_aliasing = true
	var col := Color(0.96, 0.88, 0.7) if lit else BONE_DIM
	if text == "LMB" or text == "RMB":
		if part != 2:
			_draw_mouse(ci, center, text == "LMB", col)
		return
	var tw := SANS.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var w := maxf(tw + 8.0, 16.0)
	if part != 2:
		_key_box.draw(ci.get_canvas_item(), Rect2(center - Vector2(w * 0.5, 8), Vector2(w, 16)))
	if part != 1:
		ci.draw_string(SANS, Vector2(center.x - tw * 0.5, center.y + size_px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)


## 쥐 모양(둥근 몸 + 가운데 줄 + 누르는 단추 채움). 몸 12×17.
static func _draw_mouse(ci: CanvasItem, c: Vector2, left: bool, col: Color) -> void:
	var hw := 6.0
	var top := c.y - 9.0
	var bot := c.y + 8.0
	var body := PackedVector2Array()
	for k in 13:   # 위 반원
		var a := PI + PI * float(k) / 12.0
		body.append(Vector2(c.x + cos(a) * hw, top + hw + sin(a) * hw))
	for k in 13:   # 아래 반원
		var a := PI * float(k) / 12.0
		body.append(Vector2(c.x + cos(a) * hw, bot - hw + sin(a) * hw))
	ci.draw_colored_polygon(body, KEY_BG)
	var split := top + 7.0
	var btn := PackedVector2Array([Vector2(c.x, split), Vector2(c.x, top + 0.8)])
	var side := -1.0 if left else 1.0
	for k in 7:   # 위 모서리 4분의 1 원(꼭대기 → 옆)
		var t := float(k) / 6.0
		var a := -PI * 0.5 + side * t * PI * 0.5
		btn.append(Vector2(c.x + cos(a) * (hw - 1.0), top + hw + sin(a) * (hw - 1.0)))
	btn.append(Vector2(c.x + side * (hw - 1.0), split))
	ci.draw_colored_polygon(btn, Color(AMBER, 0.95) if col != BONE_DIM else BONE_DIM)
	body.append(body[0])
	ci.draw_polyline(body, KEY_EDGE.lerp(col, 0.5), 1.2, true)
	ci.draw_line(Vector2(c.x, top), Vector2(c.x, split), KEY_EDGE.lerp(col, 0.5), 1.0, true)
	ci.draw_line(Vector2(c.x - hw, split), Vector2(c.x + hw, split), KEY_EDGE.lerp(col, 0.5), 1.0, true)


## 가로로 늘이는 세 조각 그림: 양 끝 cap(화면 px)은 그대로, 가운데만 늘린다. 높이는 rect에 맞춰 같은 비율로.
static func draw_3slice(ci: CanvasItem, tex: Texture2D, rect: Rect2, cap: float, modulate := Color.WHITE) -> void:
	var th := float(tex.get_height())
	var tw := float(tex.get_width())
	var k := rect.size.y / (th / ART_SCALE)   # 화면 높이 / 그림 본래 화면 높이
	var cap_src := cap * ART_SCALE
	var cap_dst := cap * k
	ci.draw_texture_rect_region(tex, Rect2(rect.position, Vector2(cap_dst, rect.size.y)), Rect2(0, 0, cap_src, th), modulate)
	ci.draw_texture_rect_region(tex, Rect2(rect.position + Vector2(cap_dst, 0), Vector2(rect.size.x - cap_dst * 2.0, rect.size.y)),
		Rect2(cap_src, 0, tw - cap_src * 2.0, th), modulate)
	ci.draw_texture_rect_region(tex, Rect2(rect.end.x - cap_dst, rect.position.y, cap_dst, rect.size.y), Rect2(tw - cap_src, 0, cap_src, th), modulate)


## 창 틀(메뉴·큰 지도·안내): 9조각 쇠 틀 + 거의 검은 바탕.
static func panel_box() -> StyleBoxTexture:
	if _panel_box == null:
		_panel_box = StyleBoxTexture.new()
		_panel_box.texture = PANEL
		_panel_box.set_texture_margin_all(30.0 * ART_SCALE)
		# 그림은 2배로 구웠으니 화면에서는 절반 두께로 그린다
		_panel_box.set_expand_margin_all(0.0)
		_panel_box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		_panel_box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return _panel_box


## 창 틀 그리기. StyleBoxTexture는 그림 여백을 화면에 1:1로 쓰므로, 틀을 반 크기로 그리려고 변환을 건다.
static func draw_panel(ci: CanvasItem, rect: Rect2) -> void:
	var k := 1.0 / ART_SCALE
	ci.draw_set_transform(rect.position, 0.0, Vector2(k, k))
	panel_box().draw(ci.get_canvas_item(), Rect2(Vector2.ZERO, rect.size * ART_SCALE))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 어절(띄어쓰기) 단위 줄바꿈. 엔진 줄바꿈은 한글 글자 사이에서도 끊어 "이\n어"처럼 되므로 직접 나눈다.
static func wrap_words(text: String, font: Font, size_px: int, width: float) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	for word in text.split(" ", false):
		var trial := word if cur.is_empty() else cur + " " + word
		if cur.is_empty() or font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x <= width:
			cur = trial
		else:
			out.append(cur)
			cur = word
	if not cur.is_empty():
		out.append(cur)
	return out


## 제목 + 아래 장식 줄(가운데 맞춤). 돌려준 값 = 줄 아래 y.
static func draw_title(ci: CanvasItem, center_x: float, baseline: float, text: String, size_px: int, col := BONE) -> float:
	var f := serif()
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	ci.draw_string_outline(f, Vector2(center_x - tw * 0.5, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 6, Color(0, 0, 0, 0.85))
	ci.draw_string(f, Vector2(center_x - tw * 0.5, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)
	var rw := clampf(tw + 120.0, 200.0, float(RULE.get_width()) / ART_SCALE)
	var rh := float(RULE.get_height()) / ART_SCALE
	var y := baseline + size_px * 0.35
	ci.draw_texture_rect(RULE, Rect2(center_x - rw * 0.5, y, rw, rh), false)
	return y + rh
