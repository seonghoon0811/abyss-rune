class_name LanternPage
extends RefCounted
## 등불 창(룬 고리 메뉴의 읽는 창 안, 12-23): 룬 열둘 모음판 + 고른 룬의 세 단 · 빛 붓기 · 기술에 걸기. 규칙은 Lantern이 정하고 여기는 그리고 누름만 전한다.
## 왼쪽 위 = 모은 빛(찬 불씨 = 남은 빛), 왼쪽 = 룬 돌 열둘, 오른쪽 = 고른 룬.

const ART := {"burst": "burst", "sweep": "sweep", "gust": "gust", "chain": "chain", "endure": "endure", "hunt": "hunt", "riposte": "riposte",
	"lamp": "lamp", "echo": "echo", "awaken": "awaken", "bladewind": "bladewind", "runelight": "runelight"}
const SLOT_KEY := {"skill_q": "Q", "skill_w": "W", "skill_e": "E", "skill_r": "R", "ult": "F"}
const LEFT_W := 896.0
const EMBER := Color(1.0, 0.62, 0.28)
const DIM := Color(0.80, 0.77, 0.72)
const WARN := Color(0.98, 0.72, 0.55)

var world: World
var pick := "burst"
var mouse := Vector2(-1e6, -1e6)
var _btn: Array = []            ## [Rect2, 일, 값]
var _k := 1.0
var _ci: Control
var _tex := {}
var _said := ""                 ## 방금 누른 결과(오른쪽 아래 한 줄)


func open(w: World) -> void:
	world = w
	_said = ""
	var lan := world.player.growth.lantern
	pick = str(lan.ids()[0]) if not lan.ids().is_empty() else ""
	for id: String in lan.ids():   # 켤 수 있는 룬이 있으면 그것부터
		if lan.why_not(id) == "":
			pick = id
			return


func _text(at: Vector2, s: String, px: float, c: Color, f: Font = null, w := 0.0, align := 0) -> float:
	var font: Font = f if f != null else UiKit.body()
	var size := int(px * _k)
	var tw := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := at.x + (0.0 if align == 0 else ((w - tw) * 0.5 if align == 1 else w - tw))
	UiProbe.ds(_ci, font, Vector2(x, at.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
	return tw


func _para(at: Vector2, s: String, px: float, c: Color, w: float) -> float:
	var y := at.y
	for line: String in UiKit.wrap_words(s, UiKit.body(), int(px * _k), w):
		_text(Vector2(at.x, y), line, px, c)
		y += px * 1.5 * _k
	return y


func _img(id: String, on: bool) -> Texture2D:
	var p := "res://assets/ui/lantern_rune/%s_%s.png" % [ART.get(id, id), "on" if on else "off"]
	if not _tex.has(p):
		_tex[p] = load(p) if ResourceLoader.exists(p) else null
	return _tex[p]


func draw(ci: Control, k: float) -> void:
	_ci = ci
	_k = k
	_btn.clear()
	var g := world.player.growth
	var lan := g.lantern
	_draw_light(lan)
	var cw := 216.0 * k
	var ch := 190.0 * k
	var all := lan.ids()
	for i in all.size():
		var at := Vector2((i % 4) * (cw + 10 * k), 116 * k + (i / 4) * (ch + 10 * k))
		_draw_card(str(all[i]), Rect2(at, Vector2(cw, ch)), lan)
	if pick != "":
		_draw_pick(Vector2((LEFT_W + 36) * k, 0), ci.size.x - (LEFT_W + 36) * k, lan)


## 모은 빛: 불씨 한 알 = 빛 하나. 켜는 데 쓴 것은 꺼진 테, 남은 것은 타는 불씨.
func _draw_light(lan: Lantern) -> void:
	var all := lan.light()
	var left := lan.left()
	var x := _text(Vector2(0, 28 * _k), "남은 빛 %d" % left, 24, Pane.GOLD, UiKit.serif())
	_text(Vector2(x + 14 * _k, 27 * _k), "모은 빛 %d 가운데 %d을 켜는 데 썼다" % [all, lan.spent()] if all > 0 else "레벨 4가 되면 첫 빛이 모인다", 15, DIM)
	for i in all:
		var c := Vector2((9 + (i % 36) * 18) * _k, 52 * _k)
		if i < left:
			Ash.glow(_ci, c, Vector2(15, 15) * _k, EMBER, 0.75)
			Ash.diamond(_ci, c, 5.5 * _k, EMBER.lerp(Color.WHITE, 0.35))
		else:
			Ash.diamond(_ci, c, 4.5 * _k, Color(DIM, 0.55), true)
	var per := maxi(int(lan.cfg.get("lamps_per", 12)), 1)
	var how := "빛은 레벨이 오르거나 꺼진 등을 %d개 밝힐 때마다 모인다" % per
	if lan.light_from_lamps() < int(lan.cfg.get("lamps_max", 10)):
		how += "  ·  다음 빛까지 %d / %d" % [lan.lamps % per, per]
	_text(Vector2(0, 88 * _k), how, 15, DIM)


func _draw_card(id: String, r: Rect2, lan: Lantern) -> void:
	var got := lan.has(id)
	var step := lan.step_of(id)
	var can := lan.why_not(id) == ""
	Pane.tip(_ci, r)
	var sel := id == pick
	var hov := r.has_point(mouse)
	if step > 0:
		Ash.glow(_ci, r.position + Vector2(r.size.x * 0.5, 72 * _k), Vector2(104, 84) * _k, EMBER, 0.14 + 0.1 * step)
	if sel or hov:
		_ci.draw_polyline(Ash.closed(Ash.chamfer(r.grow(-2.0), 7.0)), Pane.GOLD if sel else Color(Pane.HOVER, 0.7), 1.8 if sel else 1.2, true)
	var t := _img(id, step > 0)
	if t != null:
		var im := Vector2(108, 123) * _k   # 그림 둘레의 빈 칸을 덜어 내고 돌만 크게
		_ci.draw_texture_rect_region(t, Rect2(r.position + Vector2((r.size.x - im.x) * 0.5, 12 * _k), im), Rect2(47, 32, 176, 200),
			Color(1.12, 1.12, 1.12) if got else Color(0.5, 0.48, 0.46, 0.8))
	_text(r.position + Vector2(0, 152 * _k), str(lan.rune(id)["name"]), 18, (Pane.GOLD if step > 0 else Color(0.95, 0.93, 0.89)) if got else Color(DIM, 0.75), UiKit.serif(), r.size.x, 1)
	for s in 3:
		var c := r.position + Vector2(r.size.x * 0.5 + (s - 1) * 20 * _k, 170 * _k)
		if s < step:
			Ash.glow(_ci, c, Vector2(12, 12) * _k, EMBER, 0.7)
			Ash.diamond(_ci, c, 5.5 * _k, EMBER.lerp(Color.WHITE, 0.3))
		else:
			Ash.diamond(_ci, c, 5.0 * _k, EMBER if s == step and can else Color(DIM, 0.6), true)
	_btn.append([r, "pick", id])


func _draw_pick(o: Vector2, w: float, lan: Lantern) -> void:
	var g := world.player.growth
	var rn := lan.rune(pick)
	var got := lan.has(pick)
	var step := lan.step_of(pick)
	var nodes: Dictionary = g.tree_cfg.get("nodes", {})
	var extra: Dictionary = lan.cfg.get("nodes", {})
	_text(o + Vector2(0, 28 * _k), "%s의 룬" % str(rn["name"]), 26, Pane.GOLD if got else DIM, UiKit.serif())
	var y := _para(o + Vector2(0, 56 * _k), str(rn.get("desc", "")), 15, DIM, w)
	if not got:
		y = _para(Vector2(o.x, y + 4 * _k), "얻는 곳  " + str(rn.get("where", "")).replace(" — ", " · "), 16, WARN, w)
	y += 4 * _k
	Pane.rule(_ci, Vector2(o.x, y), Vector2(o.x + w, y), false)
	for s in 3:   # 세 단
		var nid := str((rn["steps"] as Array)[s])
		var nd: Dictionary = extra.get(nid, nodes.get(nid, {}))
		var on := s < step
		var c := Vector2(o.x + 9 * _k, y + 22 * _k)
		if on:
			Ash.glow(_ci, c, Vector2(16, 16) * _k, EMBER, 0.7)
		Ash.diamond(_ci, c, 6.0 * _k, EMBER.lerp(Color.WHITE, 0.3) if on else Color(DIM, 0.7), not on)
		_text(Vector2(o.x + 26 * _k, y + 28 * _k), str(nd.get("name", "")), 18, Color(0.95, 0.93, 0.89) if on or s == step else DIM, UiKit.serif())
		_text(Vector2(o.x, y + 27 * _k), "켜짐" if on else "빛 %d" % lan.cost(s + 1), 14, EMBER if on else DIM, UiKit.body_b(), w, 2)
		y = _para(Vector2(o.x + 26 * _k, y + 52 * _k), str(nd.get("text", "")), 15, Color(0.93, 0.91, 0.86) if on or s == step else DIM, w - 30 * _k) - 10 * _k
	y += 12 * _k
	if got:
		var why := lan.why_not(pick)
		var bw := (w - 10 * _k) * 0.5
		var up := Rect2(Vector2(o.x, y), Vector2(bw, 48 * _k))
		var label := "빛 %d 부어 켜기" % lan.cost(step + 1) if step < 3 else "모두 켜졌다"
		_button(up, label, "light", why == "")
		_button(Rect2(Vector2(o.x + bw + 10 * _k, y), Vector2(bw, 48 * _k)), "한 단 끄기", "dim", step > 0 and world.in_camp())
		y += 72 * _k
		var line := _said if _said != "" else (why if why != "" and step < 3 else ("끄는 것은 야영지에서, 빛은 그대로 돌아온다" if step > 0 else ""))
		_text(Vector2(o.x, y), line, 14, WARN if _said == "" and why != "" and step < 3 else DIM)
		y += 12 * _k
	Pane.rule(_ci, Vector2(o.x, y), Vector2(o.x + w, y), false)
	_text(Vector2(o.x, y + 28 * _k), "기술에 걸기", 19, Color(0.95, 0.93, 0.89), UiKit.serif())
	_text(Vector2(o.x, y + 27 * _k), "기술마다 %d칸" % g.mod_slots() if g.mod_slots() > 0 else "레벨 7에 열린다", 14, DIM, UiKit.body_b(), w, 2)
	y = _para(Vector2(o.x, y + 52 * _k), "걸면 " + str(rn.get("hang_text", "")), 15, DIM, w)
	var cw := (w - 4 * 8 * _k) / 5.0
	var i := 0
	for key: String in SLOT_KEY:
		var sid := str(g.skill_slots.get(key, ""))
		var def: Dictionary = world.player.skills.get(StringName(key), {})
		var r := Rect2(Vector2(o.x + i * (cw + 8 * _k), y - 6 * _k), Vector2(cw, 104 * _k))
		_draw_skill(r, key, sid, def, lan, got)
		i += 1
	y += 128 * _k
	Pane.rule(_ci, Vector2(o.x, y), Vector2(o.x + w, y), false)   # 켜 둔 것 모두
	_text(Vector2(o.x, y + 28 * _k), "지금 켜진 힘", 19, Color(0.95, 0.93, 0.89), UiKit.serif())
	var on: PackedStringArray = []
	for id: String in lan.ids():
		for s2 in lan.step_of(id):
			var n2 := str((lan.rune(id)["steps"] as Array)[s2])
			on.append(str((extra.get(n2, nodes.get(n2, {})) as Dictionary).get("name", "")))
	_para(Vector2(o.x, y + 54 * _k), " · ".join(on) if not on.is_empty() else "아직 켠 룬이 없다", 15, EMBER.lerp(Color.WHITE, 0.45) if not on.is_empty() else DIM, w)


func _draw_skill(r: Rect2, key: String, sid: String, def: Dictionary, lan: Lantern, got: bool) -> void:
	var g := world.player.growth
	var here := str(lan.hung.get(pick, "")) == sid and sid != ""
	var usable := sid != "" and not def.is_empty()
	var full := lan.hung_on(sid).size() >= g.mod_slots()
	var can := got and usable and (here or not full)
	Pane.tip(_ci, r)
	if here:
		Ash.glow(_ci, r.position + Vector2(r.size.x * 0.5, 30 * _k), Vector2(44, 34) * _k, EMBER, 0.5)
	if here or (can and r.has_point(mouse)):
		_ci.draw_polyline(Ash.closed(Ash.chamfer(r.grow(-2.0), 6.0)), Pane.GOLD if here else Color(Pane.HOVER, 0.8), 1.6, true)
	if usable:
		var ic := ActionBar.def_icon(def)
		if ic == "":
			var cls: Dictionary = ActionBar.CLASS_ICON.get(world.player.class_id, {})
			ic = str(cls.get("pre", "")) + str(def.get("fx", ""))
		if not UiKit.ICON_ORDER.has(ic):
			ic = key if UiKit.ICON_ORDER.has(key) else "skill_q"
		var im := 44.0 * _k
		_ci.draw_texture_rect_region(UiKit.ICONS, Rect2(r.position + Vector2((r.size.x - im) * 0.5, 11 * _k), Vector2(im, im)), UiKit.icon_region(ic),
			Color.WHITE if can else Color(1, 1, 1, 0.35))
	_text(r.position + Vector2(11 * _k, 23 * _k), str(SLOT_KEY[key]), 12, Pane.GOLD if can else DIM, UiKit.body_b())
	var n := lan.hung_on(sid)   # 이미 건 룬 이름
	var names := "·".join(n.map(func(x: String) -> String: return str(lan.rune(x)["name"])))
	_text(r.position + Vector2(0, 72 * _k), str(def.get("name", "")) if usable else "잠김", 12, Color(0.93, 0.91, 0.86) if can else DIM, UiKit.body(), r.size.x, 1)
	if usable:
		_text(r.position + Vector2(0, 90 * _k), names if names != "" else "빈칸", 13, EMBER if names != "" else DIM, UiKit.body(), r.size.x, 1)
	if can:
		_btn.append([r, "hang", sid])


func _button(r: Rect2, label: String, act: String, can: bool) -> void:
	Ash.plaque(_ci, r, label, (1 if r.has_point(mouse) else 0) if can else 2, EMBER, false, 0.0, int(18 * _k))
	if can:
		_btn.append([r, act, pick])


## 누름. 무엇이든 바뀌었으면 true.
func click(p: Vector2) -> bool:
	for b: Array in _btn:
		if not (b[0] as Rect2).has_point(p):
			continue
		var pl := world.player
		var lan := pl.growth.lantern
		var nm := str(lan.rune(pick).get("name", ""))
		match str(b[1]):
			"pick":
				pick = str(b[2])
				_said = ""
			"light":
				if lan.light_up(pick):
					_said = "%s의 룬이 %d단으로 켜졌다" % [nm, lan.step_of(pick)]
					world.events.push(&"lantern_lit", {"id": pick, "name": nm, "step": lan.step_of(pick), "pos": pl.pos})
					_apply()
			"dim":
				if lan.dim(pick):
					_said = "빛이 돌아왔다"
					world.events.push(&"lantern_dim", {"id": pick})
					_apply()
			"hang":
				var sid := str(b[2])
				if pl.act == Player.Act.SKILL:
					_said = "기술을 쓰는 동안에는 걸 수 없다"
				elif str(lan.hung.get(pick, "")) == sid:
					lan.hang(pick, "")
					_said = "룬을 거두었다"
					_apply()
				elif lan.hang(pick, sid):
					_said = "%s에 걸었다" % str((pl.skills.values().filter(func(d: Dictionary) -> bool: return str(d.get("id", "")) == sid) + [{}])[0].get("name", "기술"))
					world.events.push(&"lantern_hang", {"id": pick, "skill": sid})
					_apply()
		return true
	return false


func _apply() -> void:
	world.player.rebuild_skills()
	world.player.tree_changed()
