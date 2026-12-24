class_name Lantern
extends RefCounted
## 등불(12-23 17:51 성훈 님 카드 「이대로, 룬 돌도 하나로 합치기」): 룬 열둘을 세상에서 모아 등불에 걸고, 모은 빛을 부어 켠다.
##   얻기 : 룬마다 정해진 곳 하나에서 반드시(balance lantern.runes.<룬>.get — 무작위 없음).
##   빛   : 레벨이 정해진 자리에 닿을 때마다 하나 + 세상의 꺼진 등을 lamps_per개 밝힐 때마다 하나(lamps_max까지).
##   켜기 : 한 룬을 세 단까지, 단마다 빛 cost[단]. 다 모아도 절반쯤만 켤 수 있어 무엇을 켤지 고르게 된다. 끄면 빛이 그대로 돌아온다.
##   걸기 : 룬 하나를 기술 하나에 건다(기술마다 Growth.mod_slots칸). 켠 단만큼 그 기술의 모양이 바뀐다(ArtForge 룬 변형과 같은 길).
## 단의 효과 = balance passive.nodes(+ lantern.nodes)의 큰 칸 하나. PassiveTree·Player는 Growth.tree_node로 읽으므로 누가 켰는지 모른다.
## 상태(owned·lit·hung·lamps)는 여기 있고 Growth.to_dict가 "lantern" 칸으로 저장한다.

var cfg: Dictionary = {}
var g: WeakRef                  ## 주인 Growth
var owned: Array = []           ## 얻은 룬 id(얻은 차례)
var lit: Dictionary = {}        ## 룬 id → 켠 단(1~3)
var hung: Dictionary = {}       ## 룬 id → 건 기술 id
var lamps := 0                  ## 밝힌 꺼진 등 수(World가 넣음)


func _init(growth: Growth) -> void:
	g = weakref(growth)
	Gear.owned_runes = owned   # 같은 배열을 봄: 룬을 얻으면 바로 룬 피해 옵션이 나온다


func _growth() -> Growth:
	return g.get_ref() as Growth


func on() -> bool:
	return bool(cfg.get("on", false))


func ids() -> Array:
	return (cfg.get("runes", {}) as Dictionary).keys()


func rune(id: String) -> Dictionary:
	return (cfg.get("runes", {}) as Dictionary).get(id, {})


func has(id: String) -> bool:
	return on() and (owned.has(id) or (_growth().open_all and not rune(id).is_empty()))


func gain(id: String) -> bool:
	if owned.has(id) or rune(id).is_empty():
		return false
	owned.append(id)
	return true


# ------------------------------------------------------------------ 빛

## 이 레벨까지 레벨로 받은 빛.
func light_from_level(lv: int) -> int:
	var n := 0
	var at := 0
	for v: Variant in cfg.get("light_lv", []):
		at = int(v)
		if lv >= at:
			n += 1
	var every := int(cfg.get("light_every", 0))
	if every > 0 and lv > at:
		n += (lv - at) / every
	return n


func light_from_lamps() -> int:
	return mini(lamps / maxi(int(cfg.get("lamps_per", 12)), 1), int(cfg.get("lamps_max", 10)))


func light() -> int:
	return light_from_level(_growth().level) + light_from_lamps()


func cost(step: int) -> int:
	var c: Array = cfg.get("cost", [1, 2, 3])
	return int(c[clampi(step - 1, 0, c.size() - 1)])


func spent() -> int:
	var n := 0
	for id: String in lit:
		for s in int(lit[id]):
			n += cost(s + 1)
	return n


func left() -> int:
	return maxi(light() - spent(), 0)


func step_of(id: String) -> int:
	return int(lit.get(id, 0))


## 켤 수 없는 까닭("" = 켤 수 있음).
func why_not(id: String) -> String:
	if not has(id):
		return "미획득 룬"
	if step_of(id) >= 3:
		return "최고 단계"
	var need := cost(step_of(id) + 1) - left()
	return "빛 %d 부족" % need if need > 0 else ""


## 다음 단을 켠다.
func light_up(id: String) -> bool:
	if why_not(id) != "":
		return false
	lit[id] = step_of(id) + 1
	_growth().tree_dirty()
	return true


## 맨 위 단을 끈다(빛은 그대로 돌아옴 — 야영지·켠 등불 곁에서만 부르는 것은 창이 정함).
func dim(id: String) -> bool:
	var s := step_of(id)
	if s <= 0:
		return false
	if s == 1:
		lit.erase(id)
	else:
		lit[id] = s - 1
	_growth().tree_dirty()
	return true


func dim_all() -> void:
	lit.clear()
	_growth().tree_dirty()


# ------------------------------------------------------------------ 켜진 효과

## 켜진 단의 효과 id → 정의.
func nodes_on(tree_nodes: Dictionary) -> Dictionary:
	var out := {}
	if not on():
		return out
	var extra: Dictionary = cfg.get("nodes", {})
	for id: String in lit:
		var ts: Array = rune(id).get("steps", [])
		for i in mini(int(lit[id]), ts.size()):
			var nid := str(ts[i])
			var nd: Dictionary = extra.get(nid, tree_nodes.get(nid, {}))
			if not nd.is_empty():
				out[nid] = nd
	return out


# ------------------------------------------------------------------ 기술에 걸기

## 이 기술에 건 룬들(건 차례가 아니라 룬 차례 — 언제나 같은 모양이 되게).
func hung_on(skill: String) -> Array:
	return ids().filter(func(r: String) -> bool: return str(hung.get(r, "")) == skill and has(r))


## 룬을 기술에 건다. 다른 기술에 걸려 있었으면 옮겨 온다. 칸이 찼거나 안 가진 룬이면 false. skill = "" 이면 거둠.
func hang(id: String, skill: String) -> bool:
	if skill == "":
		return hung.erase(id)
	if not has(id) or str(hung.get(id, "")) == skill:
		return false
	if hung_on(skill).size() >= _growth().mod_slots():
		return false
	hung[id] = skill
	return true


## 건 룬이 주는 것 가운데 피해인 것(장비 「○○의 룬 피해」가 곱해짐). 나머지는 수·넓이·시간.
const HANG_DMG := ["pop", "ember", "bolt", "blade"]


## 건 룬마다 장비 룬 피해 배(장비가 바뀌면 기술을 다시 지을지 Player가 봄).
func rune_gear() -> Array:
	var out: Array = []
	for r: String in hung:
		out.append([r, _growth().rune_dmg(r)])
	return out


## 걸린 룬이 이 기술에 입히는 변형({mod, val}). 켠 단이 높을수록 세다(안 켜도 1단 세기).
func stones(skill: String) -> Array:
	var out: Array = []
	if not on():
		return out
	for r: String in hung_on(skill):
		var s := clampi(step_of(r), 1, 3)
		var hv: Dictionary = rune(r).get("hang", {})
		for m: String in hv:
			out.append({"id": "lantern_" + r, "kind": "rune_mod", "mod": m, "val": float((hv[m] as Array)[s - 1]) * (_growth().rune_dmg(r) if m in HANG_DMG else 1.0), "lv": _growth().level})
	return out


## 스킬에 장착했을 때의 효과 글: hang_text의 {값}을 지금 단(안 켰으면 1단) 수치로. {pop%} = 퍼센트 · {pop*2%} = 곱한 퍼센트 · {more} = 그대로.
func hang_line(id: String) -> String:
	var hv: Dictionary = rune(id).get("hang", {})
	var s := clampi(step_of(id), 1, 3)
	var out := str(rune(id).get("hang_text", ""))
	for m: RegExMatch in _val_re().search_all(out):
		var v := float((hv.get(m.get_string(1), [0, 0, 0]) as Array)[s - 1])
		if m.get_string(2) != "":
			v *= float(m.get_string(2))
		out = out.replace(m.get_string(0), "%d%%" % roundi(v * 100.0) if m.get_string(3) != "" else str(roundi(v)))
	return out


static func _val_re() -> RegEx:
	return RegEx.create_from_string("\\{([a-z]+)(?:\\*([0-9.]+))?(%?)\\}")


# ------------------------------------------------------------------ 저장

func to_dict() -> Dictionary:
	return {"owned": owned.duplicate(), "lit": lit.duplicate(), "hung": hung.duplicate()}


## glyphs = 저장에 있던 룬 기술 글자. 옛 저장은 같은 자리에서 이미 받은 글자를 보고 그 자리의 룬을 준다(비석·제단은 한 번뿐이라).
func load_dict(d: Dictionary, glyphs: Array) -> void:
	owned.clear()
	for r: Variant in d.get("owned", []):
		if not rune(str(r)).is_empty() and not owned.has(str(r)):
			owned.append(str(r))
	for r: String in ids():
		if glyphs.has(str(rune(r).get("same_place", "-"))):
			gain(r)
	lit = {}
	var ld: Dictionary = d.get("lit", {})
	for k: Variant in ld:
		if has(str(k)):
			lit[str(k)] = clampi(int(ld[k]), 1, 3)
	hung = {}
	var hd: Dictionary = d.get("hung", {})
	for k: Variant in hd:
		if has(str(k)):
			hung[str(k)] = str(hd[k])


## 받은 빛보다 많이 켠 저장(값을 고쳤거나 손댄 것)은 모두 끈다. 등 수를 넣은 뒤에 부를 것.
func fit() -> void:
	if spent() > light():
		dim_all()
