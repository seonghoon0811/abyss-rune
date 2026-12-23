extends RefCounted
## 직업 장치가 무리 싸움에서 하는 일(기획서 02 「세 직업의 싸움」, 시트 01 「직업_장치」).
## 그 전까지 불씨·표식·문자는 한 적에게만 피해를 더해, 무리와 싸울 때 있으나 없으나 결과가 같았다(봇, 기획서 03 2-1).
##   파수꾼 불씨 embers.flare : 불씨를 태우면 태운 수만큼 큰 불 고리가 몸에서 퍼지고, 잠깐 덜 다친다.
##   길잡이 표식 mark.chase   : 표식이 옮아갈 때 바람 줄이 그 사이를 꿰뚫고, 이어질수록 걸음이 빨라진다.
##   점등사 문자 glyph.link   : 문자 하나를 읽으면 가까운 문자들이 차례로 함께 읽히고, 사이를 잇는 빛줄이 벤다. 셋이면 안쪽까지.

var w: World
var guard_t: float = 0.0      ## 태운 뒤 덜 다치는 남은 초
var guard_n: int = 0          ## 그때 태운 불씨 수
var chase_n: int = 0          ## 이어 쫓은 수(걸음 빠르기)
var chase_t: float = 0.0
var _linking := false


func _init(world: World) -> void:
	w = world


func clear() -> void:
	guard_t = 0.0
	guard_n = 0
	chase_n = 0
	chase_t = 0.0
	_linking = false


func tick(dt: float) -> void:
	guard_t = maxf(guard_t - dt, 0.0)
	chase_t = maxf(chase_t - dt, 0.0)
	if chase_t <= 0.0:
		chase_n = 0


## 받는 피해 배(태운 뒤).
func hurt_k() -> float:
	return 1.0 - _flare().get("guard", 0.0) * float(guard_n) if guard_t > 0.0 else 1.0


## 걸음에 더하는 몫(이어 쫓기).
func move_extra() -> float:
	return float(_chase().get("speed", 0.0)) * float(chase_n) if chase_t > 0.0 else 0.0


# ------------------------------------------------------------------ 파수꾼

func _flare() -> Dictionary:
	return w.data.section("embers").get("flare", {}) if w.data.class_info().has("embers") else {}


## 불씨 n개를 태운 기술의 첫 판정에 함께: 고리는 넓이만 불씨를 따르고 피해는 불씨 하나마다 mul.
func on_burn(n: int, key: StringName) -> void:
	var f := _flare()
	if f.is_empty() or n <= 0:
		return
	guard_t = float(f.get("guard_t", 3.0))
	guard_n = n
	var r := float(f.get("r", 2.6)) + float(f.get("r_k", 0.6)) * float(n)
	var q := {"shape": "circle", "radius": r, "mul": float(f.get("mul", 0.4)) * float(n), "knock": float(f.get("knock", 0.8))}
	w.events.push(&"ember_flare", {"pos": w.player.pos, "r": r, "n": n})
	w.schedule({"t": 0.08, "p": q, "origin": w.player.pos, "dir": Vector2.RIGHT, "src": "device", "key": key, "kind": "ember_flare"})


# ------------------------------------------------------------------ 길잡이

func _chase() -> Dictionary:
	return w.data.section("mark").get("chase", {}) if w.data.class_info().has("mark") else {}


## 표식이 from에서 to로 옮아감. 바람 줄에 쓰러진 표식 적은 다음으로 또 이어진다(chase_t 안에서 max번까지만 줄이 벤다).
func on_hop(from: Vector2, to: Vector2) -> void:
	var c := _chase()
	if c.is_empty():
		return
	chase_n = mini(chase_n + 1, int(c.get("max", 5)))
	chase_t = float(c.get("t", 3.0))
	var q := {"shape": "seg", "pa": from, "pb": to, "width": float(c.get("width", 1.6)), "mul": float(c.get("mul", 1.0)), "knock": float(c.get("knock", 0.2))}
	w.events.push(&"chase_line", {"from": from, "to": to, "n": chase_n})
	w.schedule({"t": float(c.get("delay", 0.1)), "p": q, "origin": from, "dir": (to - from).normalized(), "src": "device", "key": &"mark", "kind": "chase_line"})


# ------------------------------------------------------------------ 점등사

func _link() -> Dictionary:
	return w.data.section("glyph").get("link", {}) if w.data.class_info().has("glyph") else {}


## 새기는 박자와 읽는 박자를 나눔: 문자를 새기는 기술은 다른 문자를 읽지 않고, 평타는 마지막 탄만 읽음.
func two_beat() -> bool:
	return bool(_link().get("two_beat", false))


func reads(key: StringName) -> bool:
	if not two_beat():
		return true
	if key == &"glyph" or key == &"dash_mark":
		return false
	var def: Dictionary = w.player.skills.get(key, {})
	for s: Dictionary in def.get("strikes", []):
		if str(s.get("glyph", "")) != "":
			return false
	return true


## 문자 하나가 읽히기 바로 전: 이어진 다른 문자들을 차례로 읽게 하고 사이를 빛줄로 벤다.
func on_read(z: Dictionary) -> void:
	var l := _link()
	if l.is_empty() or _linking:
		return
	var pts: Array[Vector2] = [z["pos"]]
	var rest: Array = []
	for o: Dictionary in w.combat.zones:
		if o != z and str(o["glyph"]) != "":
			rest.append(o)
	var chain: Array = []
	var found := true
	while found:   # 가까운 것부터 이어 감
		found = false
		var best: Dictionary = {}
		var bd := float(l.get("r", 9.0))
		for o: Dictionary in rest:
			var d := (o["pos"] as Vector2).distance_to(pts[pts.size() - 1])
			if d <= bd:
				bd = d
				best = o
		if not best.is_empty():
			rest.erase(best)
			chain.append(best)
			pts.append(best["pos"])
			found = true
	if chain.is_empty():
		return
	var gap := float(l.get("gap", 0.12))
	for i in chain.size():
		var q := {"shape": "seg", "pa": pts[i], "pb": pts[i + 1], "width": float(l.get("width", 1.4)), "mul": float(l.get("mul", 1.2)), "knock": 0.2}
		w.schedule({"t": gap * float(i + 1), "p": q, "origin": pts[i], "dir": Vector2.RIGHT, "src": "device", "key": &"glyph", "kind": "glyph_line"})
	if pts.size() >= 3:   # 셋이 두른 안쪽
		var mid := (pts[0] + pts[1] + pts[2]) / 3.0
		var rr := minf(maxf(maxf(mid.distance_to(pts[0]), mid.distance_to(pts[1])), mid.distance_to(pts[2])), float(l.get("in_max", 5.0)))
		w.schedule({"t": gap * 3.0, "p": {"shape": "circle", "radius": rr, "mul": float(l.get("in_mul", 2.0)), "knock": 0.8},
			"origin": mid, "dir": Vector2.RIGHT, "src": "device", "key": &"glyph", "kind": "glyph_in"})
	w.events.push(&"glyph_link", {"pts": pts, "gap": gap})
	_linking = true
	for o: Dictionary in chain:
		w.combat._burst_glyph(o, z["pos"])
	_linking = false
