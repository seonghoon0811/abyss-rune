class_name Ash
extends RefCounted
## 창 공용 부품 「잿빛 판화, 룬의 빛」(12-22 성훈 님 결정, UI·UX 기준서 v2).
## 바탕 = 시안 C(p05 바닥 빛 고리 · o01 룬 등불 · b03 판화): 창 틀이 없다. 창을 열면 세상이 잿빛 판화로 가라앉고(veil),
##   빛이 닿는 것(고른 탭·고른 줄·작업 자리·단추)만 색을 띤다.
## 칸이 많은 곳(짐·상점·창고) = 시안 A 깨진 검은 돌판(slab): 가장자리가 깨진 돌 한 장 위에 홈 칸.
## 살린 것: 룬 도관 빛(conduit)·홈 칸(cell·socket)·R02 문양(r02). 뺀 것: 금테·번개무늬·네모 테·알약 단추.
## 글: 가장 작은 글 14, 본문 16, 어두운 바탕 위에서 밝게(TEXT·TEXT_DIM보다 어둡게 쓰지 않음 — 잠긴 것만 TEXT_OFF).
## 붉은색 = 되돌릴 수 없는 단추(꾹 누르기)에만.

const HELD_PICS := {"sns": preload("res://assets/ui/weapon_pics/sns_sword.png"), "shield": preload("res://assets/ui/weapon_pics/shield.png"),
	"greataxe": preload("res://assets/ui/weapon_pics/greataxe.png"), "dual_axe": preload("res://assets/ui/weapon_pics/dual_axe.png"), "axe": preload("res://assets/ui/weapon_pics/axe.png"),
	"crossbow": preload("res://assets/ui/weapon_pics/crossbow.png"), "dual_crossbow": preload("res://assets/ui/weapon_pics/dual_crossbow.png"), "heavy_crossbow": preload("res://assets/ui/weapon_pics/heavy_crossbow.png")}
const STONE_TEX: Texture2D = preload("res://assets/ui/ash_stone.png")
const GLOW_TEX: Texture2D = preload("res://assets/ui/ash_glow.png")
const VEIL_SHADER: Shader = preload("res://src/view/ui/ash_veil.gdshader")
## 블렌더로 구운 그림(tools/ui/bake_ui_renders.py) — 코드로 긋는 선 대신 실제 재질
const EQUIP_TEX: Texture2D = preload("res://assets/ui/equip_renders.png")   ## 장비 4×3(칸 256, InfoWindow.GLYPH_ORDER 차례 앞 9칸)
const MAT_TEX: Texture2D = preload("res://assets/ui/mat_renders.png")       ## 재료 4칸(light cinder dust carve_shard)
const ALTAR_TEX: Texture2D = preload("res://assets/ui/altar_base.png")      ## 룬 받침 1024×480
const ALTAR_GLOW: Texture2D = preload("res://assets/ui/altar_glow.png")     ## 받침 빛 홈만(흰빛 — 빛 색으로 물들임)
const SLAB_TEX: Texture2D = preload("res://assets/ui/slab_panel.png")       ## 깨진 돌판 752×1600
const PLAQUE_TEX: Texture2D = preload("res://assets/ui/plaque.png")         ## 단추 돌 패 640×140
const CRYSTAL_TEX: Texture2D = preload("res://assets/ui/crystal.png")       ## 흰 결정(빛 색으로 물들임) 192
const RULE_TEX: Texture2D = preload("res://assets/ui/rule_ornament.png")    ## 나눔 장식(합금 줄 + 가운데 R02 마디) 1024×64
const EQUIP_ORDER := ["helm", "armor", "gloves", "boots", "amulet", "ring", "greatsword", "bow", "staff"]
const MAT_ORDER := ["light", "cinder", "dust", "carve_shard"]
const ALTAR_C := Vector2(512, 212)    ## 받침 윗면 가운데(그림 픽셀)
const ALTAR_R := Vector2(337, 127)    ## 윗면 테 반지름(그림 픽셀)

const ETCH := Color(0.52, 0.5, 0.47)          ## 새김 선(무채색 — 금빛 아님)
const ETCH_D := Color(0.26, 0.25, 0.24)       ## 새김 그늘
const TEXT := Color(0.92, 0.89, 0.84)         ## 본문
const TEXT_DIM := Color(0.7, 0.67, 0.62)      ## 덜 중요한 글(이보다 어둡게 쓰지 않음)
const TEXT_OFF := Color(0.5, 0.48, 0.45)      ## 잠김·없음
const EMBER := Color(1.0, 0.68, 0.32)         ## 잿불·빛 축
const TEAL := Color(0.37, 0.95, 0.86)         ## 룬 축
const DANGER := Color(0.86, 0.3, 0.24)        ## 되돌릴 수 없는 단추에만
const BODY := 16
const SMALL := 14

static var t := 0.0                            ## 흐르는 시간(도관 빛·깜빡임)


static func tick(delta: float) -> void:
	t += delta


## 창 뒤 장막(전체 화면 ColorRect, 부모보다 뒤에 그림). 창 setup에서 add_child.
static func veil() -> ColorRect:
	var v := ColorRect.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.show_behind_parent = true
	var m := ShaderMaterial.new()
	m.shader = VEIL_SHADER
	v.material = m
	return v


## 장막의 빛 웅덩이 자리·색(화면 픽셀).
static func veil_pool(v: ColorRect, at: Vector2, r: Vector2, col: Color, k := 0.42, side_ink := 0.0) -> void:
	var m := v.material as ShaderMaterial
	m.set_shader_parameter("pool", at)
	m.set_shader_parameter("pool_r", r)
	m.set_shader_parameter("pool_col", col)
	m.set_shader_parameter("pool_k", k)
	m.set_shader_parameter("side_ink", side_ink)


# ------------------------------------------------------------------ 모양 바탕

static func chamfer(r: Rect2, c: float) -> PackedVector2Array:
	var p := r.position
	var e := r.end
	return PackedVector2Array([Vector2(p.x + c, p.y), Vector2(e.x - c, p.y), Vector2(e.x, p.y + c), Vector2(e.x, e.y - c),
		Vector2(e.x - c, e.y), Vector2(p.x + c, e.y), Vector2(p.x, e.y - c), Vector2(p.x, p.y + c)])


static func closed(pts: PackedVector2Array) -> PackedVector2Array:
	var q := pts.duplicate()
	q.append(pts[0])
	return q


static func fill(ci: CanvasItem, pts: PackedVector2Array, tex: Texture2D = STONE_TEX, tint := Color.WHITE) -> void:
	ci.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var uv := PackedVector2Array()
	var s := tex.get_size()
	for p in pts:
		uv.append(p / s)
	ci.draw_colored_polygon(pts, tint, uv, tex)


## 빛 번짐(등불 빛처럼 부드럽게) — 가운데 c, 반지름 r(가로·세로).
static func glow(ci: CanvasItem, c: Vector2, r: Vector2, col: Color, a := 0.5) -> void:
	ci.draw_texture_rect(GLOW_TEX, Rect2(c - r, r * 2.0), false, Color(col, a))


static func star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var s := r * 0.28
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(s, -s), c + Vector2(r, 0), c + Vector2(s, s),
		c + Vector2(0, r), c + Vector2(-s, s), c + Vector2(-r, 0), c + Vector2(-s, -s)]), col)


static func diamond(ci: CanvasItem, c: Vector2, r: float, col: Color, outline := false) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
	if outline:
		ci.draw_polyline(closed(pts), col, 1.4, true)
	else:
		ci.draw_colored_polygon(pts, col)


# ------------------------------------------------------------------ 글

## 판화에 새긴 글: 아래 검은 그늘 + 글. align: 0 왼쪽 · 1 가운데 · 2 오른쪽(at.x가 그 기준).
static func text(ci: CanvasItem, at: Vector2, s: String, size: int, col: Color, font: Font = null, align := 0, width := -1.0) -> float:
	var f := font if font != null else UiKit.body()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if width > 0.0:
		w = minf(w, width)
	var x := at.x - (w * 0.5 if align == 1 else (w if align == 2 else 0.0))
	UiProbe.ds(ci, f, Vector2(x, at.y + 1.5), s, HORIZONTAL_ALIGNMENT_LEFT, width, size, Color(0, 0, 0, 0.85 * col.a))
	UiProbe.ds(ci, f, Vector2(x, at.y), s, HORIZONTAL_ALIGNMENT_LEFT, width, size, col)
	return w


## 빛나는 글(고른 것·단추): 뒤에 빛 번짐 + 밝은 글.
static func glow_text(ci: CanvasItem, at: Vector2, s: String, size: int, col: Color, align := 0, k := 1.0) -> float:
	var f := UiKit.serif()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := at.x - (w * 0.5 if align == 1 else (w if align == 2 else 0.0))
	glow(ci, Vector2(x + w * 0.5, at.y - size * 0.35), Vector2(w * 0.5 + size * 1.2, size * 1.25), col, 0.34 * k)
	UiProbe.ds(ci, f, Vector2(x, at.y + 1.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.7))
	UiProbe.ds(ci, f, Vector2(x, at.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col.lerp(Color.WHITE, 0.62))
	return w


## 글자 사이를 띄운 머리글(작업대 이름·구역 이름 — 시안 C의 「두 르 간 의  잿 불  화 로」).
static func spaced(ci: CanvasItem, at: Vector2, s: String, size: int, col: Color, gap := 0.3) -> float:
	var f := UiKit.serif()
	var x := at.x
	for ch in s:
		UiProbe.ds(ci, f, Vector2(x, at.y + 1.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.8))
		UiProbe.ds(ci, f, Vector2(x, at.y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
		x += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + size * gap
	return x - at.x


## 구역 머리글: 띄운 글 + 오른쪽으로 옅어지는 새김 선.
static func heading(ci: CanvasItem, at: Vector2, w: float, label: String, size := 15) -> void:
	spaced(ci, at, label, size, Color(0.8, 0.76, 0.7), 0.14)
	ornament(ci, at + Vector2(w * 0.5, 13.0), w, 0.8)


## 옅어지는 새김 선(양끝으로 사라짐).
static func rule(ci: CanvasItem, a: Vector2, b: Vector2, k := 0.6) -> void:
	var n := 8
	for i in n:
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		var al := sin(PI * (u0 + u1) * 0.5) * k
		ci.draw_line(a.lerp(b, u0), a.lerp(b, u1), Color(ETCH, al), 1.0, true)


## 줄바꿈 글(본문). 돌려줌 = 줄 수.
static func para(ci: CanvasItem, at: Vector2, s: String, width: float, size := BODY, col := TEXT_DIM, lh := 1.5, max_lines := 99) -> int:
	var ls := UiKit.wrap_words(s, UiKit.body(), size, width)
	for i in mini(ls.size(), max_lines):
		text(ci, at + Vector2(0, float(i) * size * lh), ls[i], size, col)
	return mini(ls.size(), max_lines)


# ------------------------------------------------------------------ 조작

## 왼쪽 탭(틀 없음): 이름(워헤이븐) + 아래 설명. 고르면 빛 글 + 왼쪽 빛 마름모. 돌려줌 = 누를 자리.
static func tab(ci: CanvasItem, at: Vector2, label: String, sub: String, on: bool, hover: bool, col := EMBER, w := 300.0) -> Rect2:
	if on:
		glow_text(ci, at, label, 24, col, 0, 0.8)
		glow(ci, at + Vector2(-20, -8), Vector2(14, 14), col, 0.7)
		diamond(ci, at + Vector2(-20, -8), 6.5, col.lerp(Color.WHITE, 0.3))
	else:
		text(ci, at, label, 24, TEXT if hover else Color(0.74, 0.71, 0.66), UiKit.serif())
	if sub != "":
		text(ci, at + Vector2(0, 24), sub, SMALL, col.lerp(TEXT_DIM, 0.55) if on else TEXT_DIM)
	return Rect2(at + Vector2(-30, -28), Vector2(w, 64))


## 큰 빛 단추(시안 C 「룬 깨우기 +5」: 상자 없이 빛나는 글 + 아래 설명).
## state: 0 보통 · 1 올림 · 2 막힘. danger = 되돌릴 수 없는 일(붉은 밑줄 + 꾹 누르기, hold_k 0~1 차오름).
## 돌려줌 = 누를 자리.
static func action(ci: CanvasItem, at: Vector2, label: String, state := 0, col := EMBER, danger := false, hold_k := 0.0, sub := "", size := 30) -> Rect2:
	var f := UiKit.serif()
	var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var sw := UiKit.body().get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL).x if sub != "" else 0.0
	var hit := Rect2(at + Vector2(-16, -size - 8.0), Vector2(maxf(w, sw) + 32.0, size + 24.0 + (22.0 if sub != "" else 0.0)))
	if state == 2:
		text(ci, at, label, size, TEXT_OFF, f)
	else:
		glow_text(ci, at, label, size, col, 0, 1.25 if state == 1 else 0.85)
	var uy := at.y + 9.0
	if danger and state != 2:
		ci.draw_line(Vector2(at.x, uy), Vector2(at.x + w, uy), Color(DANGER, 0.55), 1.5, true)
		diamond(ci, Vector2(at.x - 12.0, at.y - size * 0.35), 4.0, DANGER)
	if hold_k > 0.0:
		ci.draw_line(Vector2(at.x, uy), Vector2(at.x + w * hold_k, uy), DANGER.lerp(Color.WHITE, 0.3), 3.0, true)
		glow(ci, Vector2(at.x + w * hold_k, uy), Vector2(14, 8), DANGER, 0.8)
	if sub != "":
		text(ci, at + Vector2(0, 30), sub, SMALL, Color(0.66, 0.6, 0.52) if state != 2 else TEXT_OFF)
	return hit


## 작은 글 단추(고르기·비우기): 글 + 올리면 밑줄 빛. on = 고른 것. 돌려줌 = 누를 자리.
static func link(ci: CanvasItem, at: Vector2, label: String, on: bool, hover: bool, col := EMBER, size := BODY) -> Rect2:
	var f := UiKit.body_b()
	var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if on:
		glow(ci, at + Vector2(w * 0.5, -size * 0.35), Vector2(w * 0.5 + 14.0, size), col, 0.25)
	text(ci, at, label, size, col.lerp(Color.WHITE, 0.55) if on else (TEXT if hover else TEXT_DIM), f)
	if on or hover:
		ci.draw_line(at + Vector2(0, 6), at + Vector2(w, 6), Color(col if on else ETCH, 0.8), 1.2, true)
	return Rect2(at + Vector2(-8, -size - 4.0), Vector2(w + 16.0, size + 14.0))


# ------------------------------------------------------------------ 칸

## 둥근 홈(시안 C 짐 칸): 판에 파인 동그란 구멍. state: 0 빈칸 · 1 올림 · 2 고름(빛 테) · 5 막힘.
static func socket(ci: CanvasItem, c: Vector2, r: float, state := 0, col := EMBER) -> void:
	ci.draw_circle(c, r + 2.0, Color(0, 0, 0, 0.45))
	ci.draw_circle(c, r, Color(0.02, 0.02, 0.022, 0.92))
	ci.draw_arc(c + Vector2(0, 1.5), r - 1.0, PI * 0.15, PI * 0.85, 12, Color(ETCH, 0.35), 1.2, true)   # 아래 빛받이
	ci.draw_arc(c, r - 1.0, PI * 1.1, PI * 1.9, 12, Color(0, 0, 0, 0.9), 2.5, true)                   # 위 그늘
	if state == 1:
		ci.draw_arc(c, r, 0, TAU, 28, Color(TEXT, 0.5), 1.4, true)
	elif state == 2:
		glow(ci, c, Vector2(r, r) * 1.7, col, 0.55)
		ci.draw_arc(c, r + 1.0, 0, TAU, 32, col.lerp(Color.WHITE, 0.2), 2.2, true)


## 깨진 검은 돌판(시안 A — 짐·상점·창고처럼 칸이 많은 곳): 가장자리가 불규칙하게 깨진 돌 한 장 + 그림자 + 빛받이.
static func slab(ci: CanvasItem, r: Rect2, seed := 1) -> void:
	var pts := broken(r, seed)
	for k in 4:
		var g := float(k + 1) * 5.0
		var sh := PackedVector2Array()
		for p in pts:
			sh.append(r.get_center() + (p - r.get_center()) * (1.0 + g / r.size.x) + Vector2(0, g))
		ci.draw_colored_polygon(sh, Color(0, 0, 0, 0.14))
	fill(ci, pts, STONE_TEX, Color(0.95, 0.95, 0.98))
	for k in 5:   # 가장자리 어둠
		var q := PackedVector2Array()
		var s := 1.0 - float(k + 1) * 9.0 / r.size.x
		var sy := 1.0 - float(k + 1) * 9.0 / r.size.y
		for p in pts:
			q.append(r.get_center() + (p - r.get_center()) * Vector2(s, sy))
		ci.draw_polyline(closed(q), Color(0, 0, 0, 0.2 - 0.035 * k), 9.0, true)
	# 깨진 날: 위·왼쪽은 빛받이, 아래·오른쪽은 그늘
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var nrm := Vector2(b.y - a.y, a.x - b.x).normalized()
		var lit := clampf(-nrm.dot(Vector2(0.45, 0.9).normalized()), 0.0, 1.0)
		ci.draw_line(a, b, Color(0.62, 0.6, 0.57, 0.15 + 0.45 * lit), 1.4, true)


## 깨진 돌판 윤곽 점들(같은 seed면 같은 모양).
static func broken(r: Rect2, seed := 1) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 131 + 7
	var pts := PackedVector2Array()
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for side in 4:
		var a: Vector2 = corners[side]
		var b: Vector2 = corners[(side + 1) % 4]
		var L := a.distance_to(b)
		var dir := (b - a) / L
		var nrm := Vector2(dir.y, -dir.x)   # 바깥
		var cut := rng.randf_range(10.0, 26.0)   # 모서리 깨짐
		pts.append(a + dir * cut + nrm * rng.randf_range(-3.0, 1.0))
		var n := int(L / 70.0)
		for i in range(1, n):
			var u := (float(i) + rng.randf_range(-0.3, 0.3)) / n
			pts.append(a + dir * (cut + (L - 2.0 * cut) * u) + nrm * rng.randf_range(-5.0, 2.5))
		pts.append(b - dir * rng.randf_range(8.0, 22.0) + nrm * rng.randf_range(-3.0, 1.0))
	return pts


## 돌판 위 홈 칸(깎은 네모 홈). state: 0 빈칸 · 1 올림 · 2 고름(빛 테) · 3 룬(청록) · 4 귀함 · 5 막힘.
static func cell(ci: CanvasItem, r: Rect2, state := 0, col := EMBER) -> void:
	var c := clampf(r.size.x * 0.14, 4.0, 9.0)
	ci.draw_colored_polygon(chamfer(r, c), Color(0.13, 0.12, 0.11, 0.88 if state != 5 else 0.6))   # 12-23 「너무 어두워」: 검은 칸 → 밝은 잿빛
	ci.draw_line(r.position + Vector2(c, 2.5), Vector2(r.end.x - c, r.position.y + 2.5), Color(0, 0, 0, 0.45), 3.0)   # 위 그늘
	ci.draw_line(Vector2(r.position.x + c, r.end.y - 0.5), Vector2(r.end.x - c, r.end.y - 0.5), Color(ETCH, 0.35), 1.0)   # 아래 빛받이
	match state:
		1:
			ci.draw_polyline(closed(chamfer(r, c)), Color(TEXT, 0.55), 1.3, true)
		2:
			glow(ci, r.get_center(), r.size * 0.9, col, 0.4)
			ci.draw_polyline(closed(chamfer(r.grow(1.0), c + 0.5)), col.lerp(Color.WHITE, 0.2), 2.2, true)
		3:
			ci.draw_polyline(closed(chamfer(r, c)), Color(TEAL, 0.5), 1.2, true)
		4:
			ci.draw_polyline(closed(chamfer(r, c)), Color(col, 0.55), 1.2, true)


# ------------------------------------------------------------------ 구운 그림

## 장비 그림 2판(12-23 밤, tools/ui/bake_item_icons.py): 부위·무기 종류 × 바탕 계열마다 한 장. 키 = "종류.계열"(보조는 종류만).
## 「같은 그림이 칸마다 되풀이」 지적 뒤 — 옛 그림(EQUIP_TEX 9장)은 이 묶음에 없는 것만.
const ITEMS_PATH := "res://assets/ui/items/atlas.png"
static var _items_tex: Texture2D
static var _items_idx: Dictionary = {}
static var _items_cell := 192.0
static var _items_cols := 8


static func _items_load() -> void:
	if _items_tex != null or not ResourceLoader.exists(ITEMS_PATH):
		return
	_items_tex = load(ITEMS_PATH)
	var f := FileAccess.open("res://assets/ui/items/atlas.json", FileAccess.READ)
	if f != null:
		var d: Variant = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			_items_idx = (d as Dictionary).get("keys", {})
			_items_cell = float((d as Dictionary).get("cell", 192))
			_items_cols = int((d as Dictionary).get("cols", 8))


## 장비 하나의 그림 키: 종류.계열 → 없으면 그 종류의 첫 계열(고유 유물 등 계열 없는 것) → "".
static func item_key(it: Dictionary) -> String:
	_items_load()
	var kind := str(it.get("kind", it.get("slot", "")))
	var k := kind + "." + str(it.get("fam", ""))
	if _items_idx.has(k):
		return k
	if _items_idx.has(kind):
		return kind
	for key: String in _items_idx:
		if key.begins_with(kind + "."):
			return key
	return ""


## 장비 하나를 그림(새 묶음 → 옛 그림 순). 그린 게 없으면 false.
static func item_of(ci: CanvasItem, r: Rect2, it: Dictionary, mod := Color.WHITE) -> bool:
	var held: Texture2D = HELD_PICS.get(str(it.get("kind", "")))   # 새 무기는 손에 쥔 그 모델의 그림(묶음 그림은 모델이 없던 때의 것)
	if held != null:
		var q := minf(r.size.x, r.size.y) * 0.8   # 이 그림은 여백이 거의 없어 칸 테를 넘지 않게
		ci.draw_texture_rect(held, Rect2(r.get_center() - Vector2(q, q) * 0.5, Vector2(q, q)), false, mod)
		return true
	var key := item_key(it)
	if key != "" and _items_tex != null:
		var i := int(_items_idx[key])
		var s := minf(r.size.x, r.size.y)
		ci.draw_texture_rect_region(_items_tex, Rect2(r.get_center() - Vector2(s, s) * 0.5, Vector2(s, s)),
			Rect2(float(i % _items_cols) * _items_cell, floorf(float(i) / float(_items_cols)) * _items_cell, _items_cell, _items_cell), mod)
		return true
	var g := str(it.get("kind", it.get("slot", "")))
	if str(it.get("slot", "")) == "ring":
		g = "ring"
	return item(ci, r, g, mod)


## 장비 그림(렌더). 없는 종류면 false(부르는 쪽이 옛 실루엣으로).
static func item(ci: CanvasItem, r: Rect2, glyph: String, mod := Color.WHITE) -> bool:
	if not EQUIP_ORDER.has(glyph):   # 새 부위·무기(견갑·하의·허리띠·쌍도끼 …)는 새 묶음의 첫 계열
		_items_load()
		for key: String in _items_idx:
			if key == glyph or key.begins_with(glyph + "."):
				return item_of(ci, r, {"kind": glyph, "fam": key.get_slice(".", 1)}, mod)
	var i := EQUIP_ORDER.find(glyph)
	if i < 0:
		return false
	var s := minf(r.size.x, r.size.y)
	ci.draw_texture_rect_region(EQUIP_TEX, Rect2(r.get_center() - Vector2(s, s) * 0.5, Vector2(s, s)),
		Rect2(float(i % 4) * 256.0, floorf(float(i) / 4.0) * 256.0, 256.0, 256.0), mod)
	return true


## 재료 그림(렌더).
static func mat(ci: CanvasItem, c: Vector2, s: float, kind: String, mod := Color.WHITE) -> void:
	var i := MAT_ORDER.find(kind)
	if i < 0:
		i = 3
	ci.draw_texture_rect_region(MAT_TEX, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), Rect2(float(i) * 256.0, 0, 256, 256), mod)


## 룬 받침(렌더): 가운데 c(윗면 가운데 자리), 너비 w. glow 0~1 = 홈에 도는 빛, col = 빛 색. 돌려줌 = 윗면 테 반지름(화면).
static func altar(ci: CanvasItem, c: Vector2, w: float, glow_k: float, col: Color) -> Vector2:
	var k := w / 1024.0
	var r := Rect2(c - ALTAR_C * k, Vector2(1024, 480) * k)
	glow(ci, c + Vector2(0, 30) * k, Vector2(560, 200) * k, Color(0, 0, 0), 0.9)
	ci.draw_texture_rect(ALTAR_TEX, r, false)
	if glow_k > 0.0:
		glow(ci, c, ALTAR_R * k * 1.2, col, 0.25 * glow_k)
		ci.draw_texture_rect(ALTAR_GLOW, r, false, Color(col.lerp(Color.WHITE, 0.25), minf(glow_k, 1.0)))
	return ALTAR_R * k


## 나눔 장식(렌더): 가운데 c, 너비 w.
static func ornament(ci: CanvasItem, c: Vector2, w: float, a := 1.0) -> void:
	var h := w * 64.0 / 1024.0
	ci.draw_texture_rect(RULE_TEX, Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h)), false, Color(1, 1, 1, a))


## 결정(렌더, 빛 색으로 물들임).
static func crystal(ci: CanvasItem, c: Vector2, s: float, col: Color, on: bool) -> void:
	if on:
		glow(ci, c, Vector2(s, s) * 0.7, col, 0.7)
	ci.draw_texture_rect(CRYSTAL_TEX, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false, col.lerp(Color.WHITE, 0.25) if on else Color(col.lerp(Color(0.45, 0.44, 0.42), 0.6), 0.85))


## 빛 기둥과 오르는 불티(받침 위 — 움직임). n = 불티 수, k = 세기.
static func embers(ci: CanvasItem, base: Vector2, w: float, h: float, col: Color, n := 18, k := 1.0) -> void:
	glow(ci, base - Vector2(0, h * 0.5), Vector2(w * 0.45, h * 0.6), col, 0.16 * k)
	for i in n:
		var ph := fmod(t * (0.18 + 0.05 * float(i % 5)) + float(i) * 0.137, 1.0)
		var x := base.x + sin(float(i) * 12.9898) * w * 0.5 + sin(t * 1.3 + float(i)) * 6.0
		var y := base.y - ph * h
		var a := sin(ph * PI) * k
		ci.draw_circle(Vector2(x, y), 1.4 + float(i % 3) * 0.6, Color(col.lerp(Color.WHITE, 0.5), a))
		glow(ci, Vector2(x, y), Vector2(7, 7), col, 0.5 * a)


## 깨진 돌판(렌더) — 짐·상점·창고 자리.
static func slab_tex(ci: CanvasItem, r: Rect2) -> void:
	for k in 3:
		var g := float(k + 1) * 6.0
		ci.draw_texture_rect(SLAB_TEX, Rect2(r.position + Vector2(g * 0.4, g), r.size), false, Color(0, 0, 0, 0.22))
	ci.draw_texture_rect(SLAB_TEX, r, false)


## 돌 패 단추(렌더 패 + 글). state: 0 보통 · 1 올림 · 2 막힘. danger = 붉은 안쪽 테(되돌릴 수 없음), hold_k = 꾹 누르기 차오름.
static func plaque(ci: CanvasItem, r: Rect2, label: String, state := 0, col := EMBER, danger := false, hold_k := 0.0, size := 24) -> void:
	if state == 1:
		glow(ci, r.get_center(), r.size * 0.75, col, 0.35)
	ci.draw_texture_rect(PLAQUE_TEX, r, false, Color(1, 1, 1, 0.55) if state == 2 else Color.WHITE)
	var inner := r.grow_individual(-r.size.x * 0.03, -r.size.y * 0.13, -r.size.x * 0.03, -r.size.y * 0.13)
	if hold_k > 0.0:
		ci.draw_rect(Rect2(inner.position, Vector2(inner.size.x * hold_k, inner.size.y)), Color(DANGER, 0.35))
	if state != 2:
		glow(ci, r.get_center(), Vector2(r.size.x * 0.4, r.size.y * 0.5), col, 0.18 if state == 0 else 0.32)
	if danger and state != 2:
		ci.draw_polyline(closed(chamfer(inner.grow(-3.0), 8.0)), Color(DANGER, 0.85), 1.6, true)
	var f := UiKit.serif()
	var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var tc := TEXT_OFF if state == 2 else col.lerp(Color.WHITE, 0.7 if state == 1 else 0.55)
	UiProbe.ds(ci, f, Vector2(r.get_center().x - w * 0.5, r.get_center().y + size * 0.36 + 1.5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.8))
	UiProbe.ds(ci, f, Vector2(r.get_center().x - w * 0.5, r.get_center().y + size * 0.36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tc)


# ------------------------------------------------------------------ 빛

## 빛 도관(룬 홈을 따라 흐르는 빛) — on=false면 빈 새김 홈.
static func conduit(ci: CanvasItem, pts: PackedVector2Array, col: Color, on := true, k := 1.0) -> void:
	ci.draw_polyline(pts, Color(0, 0, 0, 0.75), 5.0, true)
	if not on:
		ci.draw_polyline(pts, Color(ETCH_D, 0.9), 1.4, true)
		return
	ci.draw_polyline(pts, Color(col, 0.12 * k), 12.0, true)
	ci.draw_polyline(pts, Color(col, 0.3 * k), 6.0, true)
	ci.draw_polyline(pts, Color(col, 0.95 * k), 2.4, true)
	ci.draw_polyline(pts, Color(1, 0.96, 0.88, 0.75 * k), 1.0, true)
	# 흐르는 빛 한 점
	var L := 0.0
	for i in pts.size() - 1:
		L += pts[i].distance_to(pts[i + 1])
	if L < 8.0:
		return
	var s := fmod(t * 90.0 + pts[0].x * 0.3, L)
	for i in pts.size() - 1:
		var d := pts[i].distance_to(pts[i + 1])
		if s <= d:
			glow(ci, pts[i].lerp(pts[i + 1], s / maxf(d, 0.01)), Vector2(9, 9), col, 0.9 * k)
			return
		s -= d


## 도관 마디(R02 이음): 작은 고리 + 마름모. lit 0~1.
static func node(ci: CanvasItem, c: Vector2, r: float, lit := 0.0, col := EMBER) -> void:
	ci.draw_circle(c, r + 2.0, Color(0, 0, 0, 0.85))
	ci.draw_arc(c, r, 0, TAU, 20, ETCH.lerp(col, lit), 1.3, true)
	diamond(ci, c, r * 0.55, ETCH_D.lerp(col, lit))
	if lit > 0.01:
		glow(ci, c, Vector2(r, r) * 2.6, col, 0.5 * lit)


## 바닥 빛 고리(시안 C · p05): 원근 타원 둘 + 단계 홈(steps개, 깨우기 단 aw는 마름모) + 안쪽 R02 바닥 새김.
## lit = 켜진 단계 수, next = 다음 단 깜빡임, col = 빛 색. k = 고리 빛 세기(0이면 꺼진 새김).
static func ring(ci: CanvasItem, c: Vector2, rx: float, _ry: float, steps: int, lit: int, aw: Array, col: Color, k := 1.0, next := true, _seed := 4) -> void:
	var tr := altar(ci, c, rx * 1024.0 / ALTAR_R.x, k, col)
	var dc := c + Vector2(0, tr.y * 0.32)          # 아랫단 윗면(단계 홈 자리)
	var drx := tr.x * 1.1
	var dry := tr.y * 1.12
	for i in range(1, steps + 1):
		var a := -PI * 0.5 + TAU * float(i) / float(steps)
		var p := dc + Vector2(cos(a) * drx, sin(a) * dry)
		var on := i <= lit
		var nx := next and i == lit + 1
		if not (on or nx):
			continue
		var pc := col.lerp(Color.WHITE, 0.35) if on else Color(col.lerp(Color.WHITE, 0.6), 0.5 + 0.45 * sin(t * 4.0))
		glow(ci, p, Vector2(16, 11), col, 0.8 if on else 0.5)
		if aw.has(i):
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -5), p + Vector2(8, 0), p + Vector2(0, 5), p + Vector2(-8, 0)]), pc)
		else:
			ci.draw_colored_polygon(_ellipse(p, 4.5, 2.6, 12), pc)


static func _ellipse(c: Vector2, rx: float, ry: float, n: int) -> PackedVector2Array:
	var e := PackedVector2Array()
	for i in n + 1:
		var a := TAU * float(i) / float(n)
		e.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return e


## R02 룬 문양(고리로 감싼 핵 + 네 꼭짓점 별 + 십자 줄기 끝 마름모 + 대각 굽은 갈고리 가지). seed마다 다른 모양.
## squash < 1 = 바닥에 누운 원근(세로를 눌러 그림).
static func r02(ci: CanvasItem, c: Vector2, size: float, col: Color, seed: int, glow_on := true, ring_on := true, squash := 1.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + 17
	var sq := Vector2(1.0, squash)
	var h := size * 0.5
	var ringr := h * (0.22 + rng.randf() * 0.08)
	var sw := maxf(1.2, size / 30.0)
	var lines: Array = []
	var hooks: Array = []
	var dias: Array = []
	var lens := [0.92, 0.6 + rng.randf() * 0.28, 0.8 + rng.randf() * 0.12, 0.6 + rng.randf() * 0.28]
	for i in 4:
		if i > 0 and rng.randf() < 0.22:
			continue
		var d := Vector2.from_angle(-PI * 0.5 + PI * 0.5 * i)
		var L := minf(h * lens[i], h * 0.92)
		lines.append([c + d * ringr * sq, c + d * L * sq])
		dias.append([c + d * L * sq, d])
		if rng.randf() < 0.55:
			var m := ringr + (L - ringr) * (0.45 + rng.randf() * 0.2)
			var s := Vector2(-d.y, d.x) * h * 0.11
			lines.append([c + (d * m + s) * sq, c + (d * m - s) * sq])
	for i in 4:
		if rng.randf() < 0.45:
			continue
		var d := Vector2.from_angle(-PI * 0.25 + PI * 0.5 * i)
		var r1 := h * (0.55 + rng.randf() * 0.2)
		var sg := 1.0 if rng.randf() < 0.5 else -1.0
		var p1 := d * ringr
		var p2 := d * r1
		var hk := p2 + Vector2(-d.y, d.x) * sg * h * 0.16 + d * h * 0.04
		hooks.append(PackedVector2Array([c + p1 * sq, c + ((p1 + p2) * 0.5 + Vector2(-d.y, d.x) * sg * h * 0.05) * sq, c + p2 * sq, c + hk * sq]))
	var ringpts := _ellipse(c, ringr, ringr * squash, 28)
	var passes := [[sw * 4.0, 0.12], [sw * 2.2, 0.25], [sw, 1.0]] if glow_on else [[sw, 1.0]]
	for ps: Array in passes:
		var w: float = ps[0]
		var cc := Color(col, col.a * float(ps[1]))
		if ring_on:
			ci.draw_polyline(ringpts, cc, w, true)
		for l: Array in lines:
			ci.draw_line(l[0], l[1], cc, w, true)
		for hk: PackedVector2Array in hooks:
			ci.draw_polyline(hk, cc, w, true)
	var sr := ringr * 0.62
	var s2 := sr * 0.28
	var spts := PackedVector2Array()
	for p: Vector2 in [Vector2(0, -sr), Vector2(s2, -s2), Vector2(sr, 0), Vector2(s2, s2), Vector2(0, sr), Vector2(-s2, s2), Vector2(-sr, 0), Vector2(-s2, -s2)]:
		spts.append(c + p * sq)
	ci.draw_colored_polygon(spts, col)
	for dd: Array in dias:
		var p: Vector2 = dd[0]
		var d: Vector2 = dd[1]
		var k := h * 0.07
		var s := Vector2(-d.y, d.x)
		ci.draw_colored_polygon(PackedVector2Array([p + d * k * 1.4 * sq, p + s * k * 0.7 * sq, p - d * k * 0.6 * sq, p - s * k * 0.7 * sq]), col)


## 재료 그림 넷(빛 조각·꺼지지 않는 불씨·룬 먼지·각인 파편) — 빛 축 호박빛, 룬 축 청록.
static func mat_icon(ci: CanvasItem, c: Vector2, s: float, kind: String) -> void:
	match kind:
		"light":
			var pts := PackedVector2Array([c + Vector2(0, -s * 0.44), c + Vector2(s * 0.18, -s * 0.08), c + Vector2(s * 0.08, s * 0.44),
				c + Vector2(-s * 0.12, s * 0.2), c + Vector2(-s * 0.17, -s * 0.14)])
			glow(ci, c, Vector2(s, s) * 0.55, EMBER, 0.35)
			ci.draw_colored_polygon(pts, Color(1.0, 0.7, 0.3))
			ci.draw_line(c + Vector2(0, -s * 0.44), c + Vector2(0, s * 0.2), Color(1, 0.95, 0.8, 0.8), 1.2)
		"cinder":
			ci.draw_circle(c + Vector2(0, s * 0.08), s * 0.3, Color(0.1, 0.08, 0.07))
			ci.draw_arc(c + Vector2(0, s * 0.08), s * 0.2, PI * 1.1, PI * 1.9, 8, Color(1.0, 0.55, 0.2), 2.0)
			ci.draw_circle(c + Vector2(0, -s * 0.14), s * 0.09, Color(1.0, 0.82, 0.48))
			glow(ci, c + Vector2(0, -s * 0.14), Vector2(s, s) * 0.3, EMBER, 0.5)
		"dust":
			glow(ci, c, Vector2(s, s) * 0.5, TEAL, 0.2)
			for i in 13:
				var p := c + Vector2(float((i * 37) % 40 - 20) / 46.0, float((i * 53) % 45 - 18) / 50.0) * s
				ci.draw_circle(p, s * (0.03 + float(i % 3) * 0.018), TEAL.lerp(Color.WHITE, float(i % 4) * 0.12))
		_:
			var q := PackedVector2Array([c + Vector2(-s * 0.3, -s * 0.32), c + Vector2(s * 0.3, -s * 0.24), c + Vector2(s * 0.24, s * 0.34), c + Vector2(-s * 0.22, s * 0.28)])
			ci.draw_colored_polygon(q, Color(0.13, 0.13, 0.14))
			ci.draw_polyline(closed(q), Color(0.34, 0.34, 0.36), 1.0)
			ci.draw_arc(c, s * 0.1, 0, TAU, 14, TEAL, 1.5, true)
			for k in 4:
				var d := Vector2.from_angle(PI * 0.5 * k)
				ci.draw_line(c + d * s * 0.13, c + d * s * 0.22, TEAL, 1.4)
