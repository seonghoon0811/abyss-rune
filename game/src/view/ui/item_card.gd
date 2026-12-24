class_name ItemCard
extends RefCounted
## 장비 풍선 카드(g1.3.186 — 짐 창·캐릭터 창·대장간·보관함이 함께 씀). 7단계 UI 기준서 풍선 문법(검은 돌 + 합금 1px 테) 위에
## 디아블로4·POE2 장비 풍선 순서를 따른다: 이름(등급 색) → 등급·부위 · 아이템 레벨 → (각인된) 바탕 이름 → 바탕 수치(크게)
## → 룬 줄(룬 모양 ◆ + 한 줄 + 단계 Ⅰ~Ⅴ) → 고유 룬 → 끼면 바뀌는 것(▲▼ 한 줄, 최대 넷) → 누르는 법.
## 비교는 숫자를 두 번 늘어놓지 않는다(12-21 「중복 수치 풍선」 지적): 지금 낀 것은 옆에 따로 카드 하나, 이 카드엔 바뀌는 합만.

const W := 300.0
const PAD := 14.0
const SLOT_NAMES := {"weapon": "무기", "offhand": "보조", "helm": "투구", "shoulder": "견갑", "armor": "상의", "gloves": "장갑", "pants": "하의", "boots": "장화", "amulet": "목걸이", "belt": "허리띠", "ring": "반지"}
const STAT_NAMES := {"wdmg": "무기 공격력", "dmg": "피해 증가", "atk": "기본 공격 피해", "skill": "스킬 피해", "vessel": "자동 룬 피해",
	"hp": "생명력", "hp_pct": "생명력", "guard": "받는 피해 감소", "regen": "생명력 회복", "rune": "최대 룬빛", "rune_regen": "룬빛 회복",
	"crit": "치명타 확률", "crit_mul": "치명타 피해", "speed": "이동 속도", "cd": "재사용 대기시간 감소", "kill_hp": "처치 시 생명력",
	"area": "스킬 범위", "elite_dmg": "정예·보스 피해", "crowd_dmg": "다수 적 피해", "flask": "숨등 회복량",
	"after_hit_guard": "피격 후 받는 피해 감소", "dash_cd": "회피 재사용 대기시간 감소", "after_dash_dmg": "회피 후 피해",
	"burn_up": "불씨 소모 피해", "payback": "방어 직후 스킬 피해", "ember_wide": "불씨당 스킬 범위", "wound_dmg": "상처 폭발 피해", "mark_dmg": "표식 대상 피해",
	"spread_dmg": "확산 표식 대상 피해", "scatter": "표식 전이 거리", "letter_dmg": "문자 폭발 피해", "letter_r": "문자 범위", "ember_guard": "불씨당 받는 피해 감소", "prey_rune": "사냥감 처치 시 룬빛",
	"recall_dmg": "창 회수 피해", "orbit_dmg": "궤도 구슬 피해", "reread_dmg": "재낭독 문자 피해", "trace_dmg": "자취 피해",
	"armor": "방어력", "aspd": "공격 속도", "tenacity": "행동 불가 시간 감소", "dot_res": "지속 피해 감소", "rune_burst": "폭발의 룬 피해", "rune_chain": "연쇄의 룬 피해",
	"rune_echo": "메아리의 룬 피해", "rune_bladewind": "칼바람의 룬 피해", "rune_lamp": "숨등의 룬 피해", "rune_runelight": "룬빛의 룬 피해"}
const PCT := ["wdmg", "dmg", "atk", "skill", "vessel", "hp_pct", "guard", "rune_regen", "aspd", "crit", "crit_mul", "speed", "cd",
	"area", "elite_dmg", "crowd_dmg", "flask", "after_hit_guard", "tenacity", "dot_res", "dash_cd", "after_dash_dmg",
	"burn_up", "payback", "ember_wide", "wound_dmg", "mark_dmg", "spread_dmg", "scatter", "letter_dmg", "letter_r", "ember_guard",
	"recall_dmg", "orbit_dmg", "reread_dmg", "trace_dmg", "rune_burst", "rune_chain", "rune_echo", "rune_bladewind", "rune_lamp", "rune_runelight"]
const UP := Color(0.55, 0.92, 0.5)
const DOWN := Color(1.0, 0.45, 0.4)


## 카드 줄들: [{t: 글, c: 색, s: 글자 크기, f: "serif"|"sans"|"sans_r", r?: 오른쪽 글, gap?: 위 띄움, rule?: true}]
static func rows(w: World, it: Dictionary, cmp: Variant = null, header := "", hint := "") -> Array[Dictionary]:
	var cfg: Dictionary = w.data.balance.get("gear", {})
	var grade := int(it.get("grade", 1))
	var col := Gear.grade_color(grade)
	var out: Array[Dictionary] = []
	if header != "":
		out.append({"t": header, "c": UiKit.BONE_DIM, "s": 12, "f": "sans_r"})
	out.append({"t": str(it.get("name", "")), "c": col.lightened(0.1), "s": 20, "f": "serif"})
	var slot := str(it.get("slot", ""))
	var kind := str(SLOT_NAMES.get(slot, slot))
	if slot == "weapon":
		kind = str(((w.data.balance.get("classes", {}) as Dictionary).get(str(it.get("cls", "")), {}) as Dictionary).get("name", "")) + " 무기"
	out.append({"t": "%s %s" % [Gear.GRADE_NAMES[clampi(grade, 1, 5)], kind], "c": Color(col, 0.85), "s": 13, "f": "sans_r",
		"r": "아이템 레벨 %d" % int(it.get("ilvl", 1))})
	if str(it.get("title", "")) != "" or it.has("unique"):
		out.append({"t": str(it.get("base_name", "")), "c": UiKit.BONE_DIM, "s": 13, "f": "sans_r"})
	var fam := Gear.family(cfg, str(it.get("kind", slot)), str(it.get("fam", ""))) if str(it.get("fam", "")) != "" else {}
	if not fam.is_empty():   # 바탕 계열(g1.3.221): 누가 쓰던 것인지
		out.append({"t": "%s 계열 · %s" % [str(fam.get("name", "")), str(fam.get("from", ""))], "c": Color(UiKit.BONE_DIM, 0.8), "s": 12, "f": "sans_r"})
	out.append({"rule": true})
	var bs := Gear.base_of(it)
	for k: String in bs:
		out.append({"t": Gear.base_text(k, float(bs[k])), "c": UiKit.BONE, "s": 16, "f": "sans"})
	var sk_names := {}
	for k: StringName in w.player.skills:
		sk_names[str(k)] = str(w.player.skills[k].get("name", str(k)))
	var lines: Array = it.get("lines", [])
	if not lines.is_empty():
		out.append({"rule": true})
	for i in lines.size():
		var l: Dictionary = lines[i]
		var forged := int(it.get("forged_line", -1)) == i
		out.append({"t": "◆ " + Gear.line_text(cfg, Gear.line_shown(it, l), sk_names), "c": Color(0.78, 0.86, 1.0) if grade < 4 else Color(1.0, 0.84, 0.66),
			"s": 14, "f": "sans_r", "r": ("새김 " if forged else "") + Gear.TIER_NAMES[clampi(int(l["tier"]), 1, Gear.TIER_NAMES.size() - 1)]})
	if it.has("unique"):
		out.append({"gap": 4.0, "t": "✦ " + str(it["unique"].get("text", "")), "c": Gear.grade_color(4).lightened(0.25), "s": 14, "f": "sans_r"})
		if str(it["unique"].get("lore", "")) != "":
			out.append({"gap": 4.0, "t": str(it["unique"]["lore"]), "c": Color(0.72, 0.62, 0.5, 0.9), "s": 12, "f": "serif"})
	if int(it.get("upgrades", 0)) > 0:
		out.append({"t": "대장간에서 %d번 깊게 팜" % int(it["upgrades"]), "c": UiKit.BONE_DIM, "s": 12, "f": "sans_r"})
	if cmp != null:
		var g := w.player.growth
		if not g.can_equip(it):
			out.append({"gap": 4.0, "t": "장착 불가: 다른 직업 무기", "c": DOWN, "s": 13, "f": "sans_r"})
		else:
			var ch := changes(it, cmp as Dictionary, sk_names)
			if not ch.is_empty():
				out.append({"rule": true})
				out.append({"t": "끼면", "c": UiKit.BONE_DIM, "s": 12, "f": "sans_r"})
				for c: Dictionary in ch:
					out.append({"t": str(c["t"]), "c": UP if bool(c["up"]) else DOWN, "s": 14, "f": "sans"})
	if hint != "":
		out.append({"gap": 6.0, "t": hint, "c": Color(UiKit.BONE_DIM, 0.85), "s": 12, "f": "sans_r"})
	return out


## 끼면 바뀌는 능력치 합(▲▼). 차이가 큰 넷만(무게 = balance gear.score_w 없이 비율 그대로 — 같은 단위끼리만 비교됨).
static func changes(it: Dictionary, cmp: Dictionary, sk_names: Dictionary) -> Array[Dictionary]:
	var a := Gear.stats_of(it)
	var b := Gear.stats_of(cmp) if not cmp.is_empty() else {}
	var keys := {}
	for k: String in a:
		keys[k] = true
	for k: String in b:
		keys[k] = true
	var out: Array[Dictionary] = []
	for k: String in keys:
		var d := float(a.get(k, 0.0)) - float(b.get(k, 0.0))
		if absf(d) < 0.0005:
			continue
		out.append({"t": ("▲ " if d > 0.0 else "▼ ") + stat_text(k, d, sk_names), "up": d > 0.0, "mag": absf(d) * (100.0 if PCT.has(k.get_slice(":", 0)) else 1.0)})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["mag"]) > float(y["mag"]))
	return out.slice(0, 4)


static func stat_text(k: String, d: float, sk_names: Dictionary) -> String:
	var base_k := k.get_slice(":", 0)
	if base_k == "rank":
		return "%s 레벨 %+d" % [str(sk_names.get(k.get_slice(":", 1), k.get_slice(":", 1))), roundi(d)]
	var nm := str(STAT_NAMES.get(base_k, base_k))
	if base_k == "hp_pct":
		nm += "(%)"
	if PCT.has(base_k):
		return "%s %s%%" % [nm, _num(d * 100.0)]
	return "%s %s" % [nm, _num(d)]


## +23 · +6.4 · −2.5 (정수면 소수점 없이)
static func _num(v: float) -> String:
	var s := ("%+.1f" % v)
	if s.ends_with(".0"):
		s = s.trim_suffix(".0")
	return s.replace("-", "−")


static func _font(f: String) -> Font:
	match f:
		"serif":
			return UiKit.serif()
		"sans":
			return UiKit.body_b()
	return UiKit.body()


## 글이 카드 폭을 넘으면 어절로 나눈 줄들(오른쪽 글이 있으면 그만큼 좁게).
static func _wrapped(r: Dictionary) -> PackedStringArray:
	var width := W - PAD * 2.0
	if r.has("r"):
		width -= UiKit.body().get_string_size(str(r["r"]), HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_SMALL).x + 10.0
	return UiKit.wrap_words(str(r["t"]), _font(str(r["f"])), int(r["s"]), width)


static func height(rs: Array[Dictionary]) -> float:
	var h := PAD
	for r in rs:
		if r.has("rule"):
			h += 11.0
			continue
		h += float(r.get("gap", 0.0)) + float(_wrapped(r).size()) * (float(r["s"]) + 7.0)
	return h + PAD - 4.0


## 그린다. at = 왼쪽 위. 돌려줌 = 그린 자리.
static func draw(ci: CanvasItem, at: Vector2, rs: Array[Dictionary], grade: int) -> Rect2:
	var r := Rect2(at, Vector2(W, height(rs)))
	UiProbe.box(ci, r, "장비 카드")
	var col := Gear.grade_color(grade)
	Pane.tip(ci, r)
	# 이름 띠: 위에서 등급 색이 옅게 번지다 사라짐(디아블로4 풍선 머리 색 띠 자리 — 여기선 빛만, 테 안쪽에)
	for k in 8:
		ci.draw_rect(Rect2(r.position + Vector2(5, 5 + k * 6.0), Vector2(W - 10.0, 6.0)), Color(col, 0.09 * (1.0 - float(k) / 8.0)))
	var y := r.position.y + PAD
	for row in rs:
		if row.has("rule"):
			Pane.rule(ci, Vector2(r.position.x + PAD, y + 5.0), Vector2(r.end.x - PAD, y + 5.0), false)
			y += 11.0
			continue
		y += float(row.get("gap", 0.0))
		var lines := _wrapped(row)
		var fs := int(row["s"])
		for i in lines.size():
			y += fs + 7.0
			UiProbe.ds(ci, _font(str(row["f"])), Vector2(r.position.x + PAD, y - 6.0), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, row["c"])
			if i == 0 and row.has("r"):
				var rt := str(row["r"])
				var rw := UiKit.body().get_string_size(rt, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_SMALL).x
				UiProbe.ds(ci, UiKit.body(), Vector2(r.end.x - PAD - rw, y - 6.0), rt, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.T_SMALL, UiKit.BONE_DIM)
	return r


## 마우스 올린 장비 카드 + (있으면) 지금 낀 것 카드를 나란히. anchor = 올린 칸, area = 그릴 수 있는 곳(화면),
## avoid = 덮지 않을 창(디아블로4처럼 풍선은 창 바깥 옆에 — 칸·능력치를 가리지 않게). 오른쪽에 자리가 없으면 창 왼쪽.
static func draw_pair(ci: CanvasItem, anchor: Rect2, area: Rect2, w: World, it: Dictionary, cmp: Variant, hint: String, avoid := Rect2()) -> void:
	var main_rows := rows(w, it, cmp if cmp != null else null, "", hint)
	var cmp_rows: Array[Dictionary] = []
	if cmp is Dictionary and not (cmp as Dictionary).is_empty():
		cmp_rows = rows(w, cmp, null, "지금 낀 것")
	var total := W + (W + 8.0 if not cmp_rows.is_empty() else 0.0)
	var right_edge := maxf(anchor.end.x, avoid.end.x) if avoid.has_area() else anchor.end.x
	var left_edge := minf(anchor.position.x, avoid.position.x) if avoid.has_area() else anchor.position.x
	var x := right_edge + 10.0
	if x + total > area.end.x - 6.0:
		x = left_edge - total - 10.0
	x = clampf(x, area.position.x + 6.0, maxf(area.end.x - total - 6.0, area.position.x + 6.0))
	var hm := height(main_rows)
	var y := clampf(anchor.position.y, area.position.y + 6.0, maxf(area.end.y - hm - 6.0, area.position.y + 6.0))
	var mx := x + (W + 8.0 if not cmp_rows.is_empty() else 0.0)
	draw(ci, Vector2(mx, y), main_rows, int(it.get("grade", 1)))
	if not cmp_rows.is_empty():
		var hc := height(cmp_rows)
		var yc := clampf(anchor.position.y, area.position.y + 6.0, maxf(area.end.y - hc - 6.0, area.position.y + 6.0))
		draw(ci, Vector2(x, yc), cmp_rows, int((cmp as Dictionary).get("grade", 1)))
