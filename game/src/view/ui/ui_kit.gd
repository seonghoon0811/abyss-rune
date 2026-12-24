class_name UiKit
extends RefCounted
## 화면 틀 공용 도구(g1.3.45): 구운 쇠·청동 그림(tools/ui/build_ui_art.py), 제목 글꼴(넥슨 워헤이븐, g1.3.125), 키 표시, 세 조각 늘이기.
## 참고작(디아블로4·POE2·라스트 에포크) 화면 구성: 구슬은 장식 받침 속 유리병, 스킬 칸은 깎은 쇠 틀 + 그린 그림,
## 이름·제목·기록 글은 워헤이븐(다크 판타지 부리체), 숫자·설명은 고딕. 색은 잿빛 쇠 + 닳은 청동 + 호박빛(아트 규칙: 색은 빛에만).

const FRAME: Texture2D = preload("res://assets/ui/hud_frame.png")
const SLOT: Texture2D = preload("res://assets/ui/slot.png")
const ICONS: Texture2D = preload("res://assets/ui/icons.png")
const ICONS_MONO: Texture2D = preload("res://assets/ui/icons_mono.png")   ## 같은 그림의 밝기만(12-23 밤: 모든 스킬이 같은 주황 한 벌이라 구별 안 됨 → 기술마다 색을 입힘)
const RING: Texture2D = preload("res://assets/ui/minimap_ring.png")
const TARGET: Texture2D = preload("res://assets/ui/target_bar.png")
const RULE: Texture2D = preload("res://assets/ui/rule.png")
const PANEL: Texture2D = preload("res://assets/ui/panel.png")
const MENU_ICONS: Texture2D = preload("res://assets/ui/menu_icons.png")   ## 메뉴 단추(캐릭터·가방·스킬·지도·메뉴), 바탕 없음
const MENU_ORDER := ["char", "bag", "skills", "map", "menu"]
const BREATH: Texture2D = preload("res://assets/ui/breath_tiles.png")   ## 숨등(tools/ui/bake_vessel.py tiles): 왼쪽 = 빛 없음, 오른쪽 = 가득
const BREATH_TOP := 0.13   ## 그림 안에서 빛 심의 위·아래 끝(가득·바닥)
const BREATH_BOTTOM := 0.87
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
	"m_auto_dash_mark", "m_auto_spark", "m_auto_blades",
	"r_jat", "r_salbyeol", "r_matbaram", "r_sal", "r_chorong", "r_daenggim", "r_okmae", "r_sotdae", "r_geumeum", "r_neoul",
	"r_meari", "r_um", "w_haeneomi", "w_gatbalgi", "w_sareum", "w_gaduri", "w_eoseureum", "w_mulmaru",
	"b_neoseol", "b_chidaleum", "b_paengi", "b_kalbaram", "b_me", "b_dorikkae",
	"h_sonagi", "h_deot", "h_dolgae", "h_mulsujebi", "h_maenun", "h_jachwi"]
	## build_ui_art.ICONS 순서(g1.3.114 직업 그림 21칸, g1.3.179 룬 글자 12 · 낱말 6)
const ICON_PX := 128.0

const BONE := Color(0.9, 0.84, 0.72)
const BONE_DIM := Color(0.62, 0.58, 0.52)
const AMBER := Color(1.0, 0.74, 0.38)
const GOLD := Color(0.98, 0.8, 0.46)
const KEY_BG := Color(0.05, 0.045, 0.04, 0.94)
const KEY_EDGE := Color(0.48, 0.38, 0.24)

static var _key_box: StyleBoxFlat
static var _panel_box: StyleBoxTexture


static var _serif: Font
static var _body: Font
static var _body_b: Font

## 글자 단계(12-24 성훈 님 「글자 크기가 다 다르고 폰트도 이상」): 모든 창은 이 다섯 단계만 쓴다(1600×900 기준 px).
## 참고작 잰 값 — LE 본문 15px·POE 16px(1080p) = 900p에서 12.5~13.3px. 읽힘이 먼저라 본문은 14.
const T_TITLE := 20   ## 창 제목 — 제목체
const T_HEAD := 16    ## 탭·구획 머리·이름 — 제목체
const T_BODY := 14    ## 능력치·본문·설명 — 본문체
const T_SMALL := 12   ## 칸 아래·보조·개수 — 본문체
const T_NUM := 24     ## 큰 숫자 하나(공격력 등) — 제목체


## 글꼴 파일: 프로젝트 안(res://)이면 load, 밖(비교 찍기용 절대 경로)이면 그 자리에서 읽음. "경로:굵기"면 가변 글꼴 굵기.
static func _font_from(spec: String, fallback: Font) -> Font:
	var path := spec
	var wght := 0
	var cut := spec.rfind(":")
	if cut > 1 and spec.substr(cut + 1).is_valid_int():
		path = spec.substr(0, cut)
		wght = int(spec.substr(cut + 1))
	var ff: FontFile
	if path.begins_with("res://"):
		ff = load(path) as FontFile
	else:
		ff = FontFile.new()
		if ff.load_dynamic_font(path) != OK:
			return fallback
	if fallback != null and ff.fallbacks.is_empty():
		ff.fallbacks = [fallback]
	if wght <= 0:
		return ff
	var fv := FontVariation.new()
	fv.base_font = ff
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): wght}
	return fv


## 본문체(설명·능력치 이름) / 본문 굵은(값·숫자). 찍어서 견줄 땐 ABYSS_FONT_BODY·ABYSS_FONT_BODY_B로 바꿈.
static func body() -> Font:
	if _body == null:
		var e := OS.get_environment("ABYSS_FONT_BODY")
		_body = _font_from(e, SANS_R) if e != "" else SANS_R
	return _body


static func body_b() -> Font:
	if _body_b == null:
		var e := OS.get_environment("ABYSS_FONT_BODY_B")
		_body_b = _font_from(e, SANS) if e != "" else SANS
	return _body_b


## 제목 글꼴(구역 이름·적 이름·창 제목·기록 글). 찍어서 견줄 땐 ABYSS_FONT_TITLE.
static func serif() -> Font:
	if _serif == null:
		var e := OS.get_environment("ABYSS_FONT_TITLE")
		_serif = _font_from(e if e != "" else SERIF_PATH, SANS)
	return _serif


## 숨등 그림: 빛이 찬 만큼(0~1) 아래에서부터 차오른다.
## glow(0~1) = 숨등 모양 그대로 밝아짐(빛이 막 담김·부을 때가 됨) — 네모 테를 칸 위에 긋지 않는다(g1.3.276,
## 깎인 칸 모서리와 안 맞는 얇은 네모 선이 AI 티가 났음). 빛이 찬 높이엔 숨등 안쪽 폭만큼의 밝은 빛 면을 얹어
## 칼로 자른 듯한 일자 끝 대신 빛이 고인 수면으로 읽히게.
static func draw_breath(ci: CanvasItem, r: Rect2, fill: float, tint := Color.WHITE, glow := 0.0) -> void:
	ci.draw_texture_rect_region(BREATH, r, Rect2(0, 0, 256, 256), tint)
	if fill <= 0.005:
		return
	var y := 0.0 if fill >= 0.995 else lerpf(BREATH_BOTTOM, BREATH_TOP, fill)
	ci.draw_texture_rect_region(BREATH, Rect2(r.position.x, r.position.y + r.size.y * y, r.size.x, r.size.y * (1.0 - y)),
		Rect2(256, 256 * y, 256, 256 * (1.0 - y)), tint)
	if glow > 0.0:
		var g := Color(tint.r * 1.7, tint.g * 1.6, tint.b * 1.4, clampf(glow, 0.0, 1.0) * 0.8)
		ci.draw_texture_rect_region(BREATH, Rect2(r.position.x, r.position.y + r.size.y * y, r.size.x, r.size.y * (1.0 - y)),
			Rect2(256, 256 * y, 256, 256 * (1.0 - y)), g)
	if fill < 0.995:
		# 수면: 찬 높이 위아래 얇은 띠를 가득 그림의 같은 자리로 밝게 — 숨등 안쪽 모양을 따라 휘고, 숨 쉬듯 조금 일렁임
		var h := 0.035
		var wob := 0.006 * sin(Time.get_ticks_msec() * 0.004)
		var y0 := clampf(y - h * 0.6 + wob, 0.0, 1.0)
		ci.draw_texture_rect_region(BREATH, Rect2(r.position.x, r.position.y + r.size.y * y0, r.size.x, r.size.y * h),
			Rect2(256, 256 * y0, 256, 256 * h), Color(tint.r * 1.9, tint.g * 1.8, tint.b * 1.5, 0.75))


## 스킬 그림 한 칸(묶음 안 자리). 없는 종류면 빈 상자.
static func icon_region(kind: String) -> Rect2:
	var i := ICON_ORDER.find(kind)
	if i < 0:
		return Rect2()
	return Rect2(float(i % 3) * ICON_PX, floorf(float(i) / 3.0) * ICON_PX, ICON_PX, ICON_PX)


## 스킬 그림 색(12-23 밤): 그림은 같은 밝기판(ICONS_MONO)에 기술의 성질 색을 입힌다. 빨강은 적 공격·되돌릴 수 없는 단추 몫이라 안 씀.
## 룬 기술 = 청록, 맺음 기술 = 보라, 자동 룬 = 옅은 금. 무기 기술은 하는 일(이름·설명 말)로 — 불 = 잿불 주황, 벼락 = 옅은 보라,
## 땅·바위 = 청동, 빛·등 = 금, 그 밖(칼·바람) = 흰 쇠.
const TINT_EMBER := Color(1.0, 0.64, 0.32)
const TINT_STEEL := Color(0.84, 0.9, 0.98)
const TINT_EARTH := Color(0.78, 0.82, 0.5)     ## 땅·바위(마른 풀빛 — 잿불 주황과 갈리게)
const TINT_LIGHT := Color(1.0, 0.9, 0.56)
const TINT_BOLT := Color(0.78, 0.72, 1.0)
const TINT_RUNE := Color(0.46, 0.96, 0.86)
const TINT_WORD := Color(0.8, 0.62, 1.0)
const TINT_AUTO := Color(1.0, 0.84, 0.58)
const TINT_WIND := Color(0.66, 0.95, 0.72)    ## 바람(옅은 풀빛)
const TINT_FROST := Color(0.62, 0.84, 1.0)


static func skill_tint(def: Dictionary, kind_hint := "") -> Color:
	var k := kind_hint if kind_hint != "" else str(def.get("kind", ""))
	match k:
		"letter", "rune":
			return TINT_RUNE
		"word", "ult":
			return TINT_WORD
		"auto", "vessel":
			return TINT_AUTO
	# 12-23 3차: 설명까지 보면 잿불 직업의 기술이 거의 다 주황이 됨 → 이름에 든 성질만 보고, 없으면 이름마다 다른 색(빨강 X)
	var t := str(def.get("name", ""))
	var best := Color(0, 0, 0, 0)
	var at := 1 << 30
	for pair: Array in [[["불", "잿불", "화", "겁화", "제단", "봉화"], TINT_EMBER], [["벼락", "번개", "뇌전", "우레"], TINT_BOLT],
			[["바위", "땅", "대지", "돌", "분쇄", "파쇄", "성문"], TINT_EARTH], [["빛", "등불", "샛별", "새벽", "태양", "광", "만월", "별"], TINT_LIGHT],
			[["서리", "얼음", "빙결"], TINT_FROST], [["바람", "풍", "질풍", "폭풍"], TINT_WIND], [["암흑", "그림자", "유령"], TINT_WORD],
			[["검", "날", "도", "단죄", "추"], TINT_STEEL]]:
		for w: String in pair[0]:
			var i := t.find(w)
			if i >= 0 and i < at:   # 이름에 가장 먼저 나온 성질
				at = i
				best = pair[1]
	if best.a > 0.0:
		return best
	var pal := [TINT_STEEL, TINT_EARTH, TINT_LIGHT, TINT_WIND, TINT_FROST, TINT_BOLT, TINT_EMBER]
	return pal[absi(hash(t)) % pal.size()]


## 스킬 그림 한 칸을 색 입혀 그림. dim 0~1 = 어둡게(못 씀·재사용 대기).
static func draw_skill_icon(ci: CanvasItem, r: Rect2, key: String, tint: Color, dim := 1.0) -> void:
	var c := Color(tint.r * dim, tint.g * dim, tint.b * dim, tint.a)
	ci.draw_texture_rect_region(ICONS_MONO, r, icon_region(key), c)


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
	var tw := body_b().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var w := maxf(tw + 8.0, 16.0)
	if part != 2:
		_key_box.draw(ci.get_canvas_item(), Rect2(center - Vector2(w * 0.5, 8), Vector2(w, 16)))
	if part != 1:
		UiProbe.ds(ci, body_b(), Vector2(center.x - tw * 0.5, center.y + size_px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)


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
	UiProbe.ds(ci, f, Vector2(center_x - tw * 0.5, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)
	var rw := clampf(tw + 120.0, 200.0, float(RULE.get_width()) / ART_SCALE)
	var rh := float(RULE.get_height()) / ART_SCALE
	var y := baseline + size_px * 0.35
	ci.draw_texture_rect(RULE, Rect2(center_x - rw * 0.5, y, rw, rh), false)
	return y + rh


# ---------------------------------------------------------------- 공용 부품(g1.3.131, 7단계 UI·UX 기준서 6장)
# 창마다 따로 그리지 않는다. 모양: 검은 돌 바탕 + 흰빛 합금 실선 + 빛나는 룬 홈. 색은 빛에만.

const ALLOY := Color(0.72, 0.72, 0.7)          ## 흰빛 합금 실선
const ALLOY_DIM := Color(0.36, 0.36, 0.35)
const STONE := Color(0.035, 0.035, 0.04, 0.94) ## 검은 돌 바탕
const LIGHT := Color(1.0, 0.86, 0.6)           ## 룬 홈 빛(따뜻한 흰빛)
const DANGER_EDGE := Color(0.85, 0.2, 0.3)     ## 되돌릴 수 없는 일 단추 테(심연 적색 계열 — 아트 10장 「위험한 동작은 붉은 테두리」)


## 줄 단추(메뉴 항목·설정 줄): 어두운 홈 + 아래 합금 실선. 올리면 왼쪽 룬 홈에 빛이 흐르고 바탕이 옅게 밝아짐.
static func draw_row(ci: CanvasItem, r: Rect2, label: String, hover: bool, size_px: int = 19, active: bool = false) -> void:
	ci.draw_rect(r, Color(0.05, 0.05, 0.055, 0.92))
	if hover or active:
		for k in 6:
			var a := (0.13 if hover else 0.08) * (1.0 - float(k) / 6.0)
			ci.draw_rect(Rect2(r.position + Vector2(r.size.x * float(k) / 6.0, 0), Vector2(r.size.x / 6.0, r.size.y)), Color(LIGHT, a))
	# 왼쪽 룬 홈(세로 짧은 선 + 마름모 핵)
	var gx := r.position.x + 9.0
	var cy := r.get_center().y
	var gc := LIGHT if (hover or active) else ALLOY_DIM
	ci.draw_line(Vector2(gx, cy - 9.0), Vector2(gx, cy + 9.0), gc, 1.5)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(gx, cy - 4), Vector2(gx + 3, cy), Vector2(gx, cy + 4), Vector2(gx - 3, cy)]), gc)
	ci.draw_line(r.position + Vector2(0, r.size.y), r.end, Color(ALLOY_DIM, 0.8), 1.0)
	if label != "":
		UiProbe.ds(ci, serif(), r.position + Vector2(24, r.size.y * 0.5 + size_px * 0.36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px,
			LIGHT if hover else BONE)


## 고르기 「◀ 값 ▶」(줄 오른쪽 끝). 돌려줌 = [왼쪽 화살 칸, 오른쪽 화살 칸](누르기 판정용).
static func draw_choice(ci: CanvasItem, r: Rect2, value: String, hover: bool) -> Array[Rect2]:
	var w := 190.0
	var box := Rect2(r.end.x - w - 12.0, r.position.y + 6.0, w, r.size.y - 12.0)
	var left := Rect2(box.position, Vector2(26, box.size.y))
	var right := Rect2(box.end.x - 26.0, box.position.y, 26, box.size.y)
	var col := LIGHT if hover else BONE_DIM
	for pair: Array in [[left, -1.0], [right, 1.0]]:
		var ar: Rect2 = pair[0]
		var s: float = pair[1]
		var c := ar.get_center()
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-5 * s, -6), c + Vector2(5 * s, 0), c + Vector2(-5 * s, 6)]), col)
	var tw := body_b().get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	UiProbe.ds(ci, body_b(), Vector2(box.get_center().x - tw * 0.5, box.get_center().y + 5.5), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, BONE)
	return [left, right]


## 풍선(마우스 올림 설명): 검은 판 + 합금 1px 테 + 이름(워헤이븐) + 태그 줄 + 본문 줄들. at = 마우스, 화면 밖이면 뒤집는다.
## data = {name, tags?, lines?(PackedStringArray)}. 그린 자리를 돌려준다.
static func draw_tip(ci: CanvasItem, at: Vector2, data: Dictionary, screen: Vector2) -> Rect2:
	var name := str(data.get("name", ""))
	var tags := str(data.get("tags", ""))
	var lines: PackedStringArray = data.get("lines", PackedStringArray())
	var w := serif().get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	w = maxf(w, body().get_string_size(tags, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
	for l in lines:
		w = maxf(w, body().get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)
	w += 28.0
	var h := 14.0 + 22.0 + (18.0 if tags != "" else 0.0) + lines.size() * 20.0 + 12.0
	var p := at + Vector2(18, 18)
	if p.x + w > screen.x - 6.0:
		p.x = at.x - w - 12.0
	if p.y + h > screen.y - 6.0:
		p.y = at.y - h - 12.0
	var r := Rect2(p, Vector2(w, h))
	ci.draw_rect(r, STONE)
	ci.draw_rect(r, Color(ALLOY, 0.55), false, 1.0)
	ci.draw_line(r.position + Vector2(10, 0), r.position + Vector2(r.size.x - 10, 0), Color(LIGHT, 0.5), 1.0)
	var y := r.position.y + 14.0 + 16.0
	UiProbe.ds(ci, serif(), Vector2(r.position.x + 14, y), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GOLD)
	if tags != "":
		y += 18.0
		UiProbe.ds(ci, body(), Vector2(r.position.x + 14, y), tags, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, BONE_DIM)
	for l in lines:
		y += 20.0
		UiProbe.ds(ci, body(), Vector2(r.position.x + 14, y), l, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, BONE)
	return r


## 확인 창(가운데 작은 창): 제목 + 한 줄 + 단추 둘(왼쪽 = 하기, 붉은 테면 되돌릴 수 없음 / 오른쪽 = 그만). 키 Enter / Esc.
## 돌려줌 = [하기 단추, 그만 단추].
static func draw_confirm(ci: CanvasItem, screen: Vector2, title: String, line: String, yes: String, no: String,
		danger: bool, hover: int) -> Array[Rect2]:
	var w := 460.0
	var h := 200.0
	var r := Rect2(screen * 0.5 - Vector2(w, h) * 0.5, Vector2(w, h))
	ci.draw_rect(Rect2(Vector2.ZERO, screen), Color(0, 0, 0, 0.45))
	draw_panel(ci, r)
	draw_title(ci, r.get_center().x, r.position.y + 50.0, title, 24)
	var lw := body().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	UiProbe.ds(ci, body(), Vector2(r.get_center().x - lw * 0.5, r.position.y + 104.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, BONE)
	var by := r.end.y - 62.0
	var b_yes := Rect2(r.get_center().x - 180.0, by, 170.0, 38.0)
	var b_no := Rect2(r.get_center().x + 10.0, by, 170.0, 38.0)
	for k in 2:
		var b := b_yes if k == 0 else b_no
		var on := hover == k
		ci.draw_rect(b, Color(0.06, 0.06, 0.065, 0.95))
		if on:
			ci.draw_rect(b, Color(LIGHT, 0.1))
		var edge := DANGER_EDGE if (k == 0 and danger) else (LIGHT if on else ALLOY_DIM)
		ci.draw_rect(b, edge, false, 1.5 if (k == 0 and danger) else 1.0)
		var t := yes if k == 0 else no
		var key := "Enter" if k == 0 else "Esc"
		var tw := serif().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		UiProbe.ds(ci, serif(), Vector2(b.get_center().x - tw * 0.5 - 18.0, b.get_center().y + 6.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18,
			LIGHT if on else BONE)
		draw_keycap(ci, Vector2(b.get_center().x + tw * 0.5 + 8.0, b.get_center().y), key, 10, on)
	return [b_yes, b_no]


## 등급이 오를수록 화려하게(12-23 3차): 각인 = 바닥에서 옅은 빛, 고대 유물 이상 = 칸 안 빛 번짐 + 네 귀 불씨. 그림 밑에 깐다.
static func grade_aura(ci: CanvasItem, r: Rect2, grade: int) -> void:
	if grade < 3:
		return
	var gc := Gear.grade_color(grade)
	var k := 0.16 if grade == 3 else (0.3 if grade == 4 else 0.42)
	Ash.glow(ci, r.get_center() + Vector2(0, r.size.y * 0.12), r.size * Vector2(0.55, 0.5), gc, k)
	if grade >= 4:
		for c: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			var cc := c.lerp(r.get_center(), 0.12)
			Ash.glow(ci, cc, Vector2(5, 5), gc.lerp(Color.WHITE, 0.4), 0.8)
