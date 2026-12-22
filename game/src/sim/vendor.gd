class_name Vendor
extends RefCounted
## 야영지 시설 규칙(NPC 상호작용 기준서 v1 4장 · 5단계 성장 설계 v2 7장). 창(TalkWindow)은 그리고 고른 것을 World에 알리기만 하고,
## 무엇을 얼마에 파는지·살 수 있는지는 여기서 정한다. 숫자 = balance "vendor".
##
## 행상인(가면 쓴 행상인) = 그대 직업의 아직 없는 그릇 룬을 빛 조각에 판다(성장 v2 7장 「행상인 = 미확인 룬을 빛 조각에」 —
## 그릇 룬은 얻는 차례가 정해져 있으므로 다음 차례 하나만 꺼내 놓는다). 세라가 첫 룬을 건네기 전에는 팔지 않는다
## (첫 룬은 횃불지기의 몫 — 성장 v2 2-1). 장비·물건 사고팔기는 3번 장비 작업이 들어오면 여기에 더한다.


## 이 직업의 자동 칸 이름(얻는 차례 = balance 직업 auto 칸 순서).
static func auto_keys(w: World) -> Array:
	return w.data.section("auto").keys().filter(func(k: Variant) -> bool: return not str(k).begins_with("_"))


## 지금 이 직업으로 가진 그릇 룬 수.
static func owned_runes(w: World) -> int:
	var g := w.player.growth
	var n := 0
	for k: Variant in auto_keys(w):
		if g.runes.has(Growth.rune_id(g.class_id, str(k))):
			n += 1
	return n


## 다음 그릇 룬 값(가진 수가 자리). 표가 모자라면 마지막 값.
static func rune_price(w: World, owned: int) -> int:
	var t: Array = w.data.section("vendor").get("rune_price", [150])
	if t.is_empty():
		return 0
	return int(t[clampi(owned, 0, t.size() - 1)])


## 행상인이 지금 꺼내 놓는 물건들: {id, kind, name, desc, price, ok, why}. why = 못 사는 까닭("" = 살 수 있음).
static func stock(w: World) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var g := w.player.growth
	if g.open_all or not g.flags.has("sera_gift"):
		return out
	var rid := g.next_rune(auto_keys(w))
	if rid != "":
		var key := rid.get_slice(".", 1)
		var def: Dictionary = w.data.section("auto").get(key, {})
		var price := rune_price(w, owned_runes(w))
		var why := ""
		if g.shards < price:
			why = "빛 조각이 %d 모자람" % (price - g.shards)
		var fits := g.vessel.has("")
		var note := "그릇에 바로 담겨 스스로 터진다" if fits else "그릇 칸이 차 있다(다음 칸은 %s)" % _next_vessel_text(g)
		out.append({"id": "rune:" + rid, "kind": "rune", "name": str(def.get("name", key)), "desc": str(def.get("desc", "")),
			"note": note, "price": price, "ok": why == "", "why": why})
	return out


static func _next_vessel_text(g: Growth) -> String:
	for lv: Variant in g.cfg.get("vessel", []):
		if int(lv) > g.level:
			return "Lv %d" % int(lv)
	return "더 없음"


## 산다. 돌려주는 값 = "" 성공, 아니면 못 산 까닭.
static func buy(w: World, item_id: String) -> String:
	for it in stock(w):
		if str(it["id"]) != item_id:
			continue
		if not bool(it["ok"]):
			return str(it["why"])
		var g := w.player.growth
		if not g.spend_shards(int(it["price"])):
			return "빛 조각이 모자람"
		match str(it["kind"]):
			"rune":
				var rid := item_id.substr(5)
				g.give_rune(rid)
				w.events.push(&"rune_gained", {"id": rid, "key": rid.get_slice(".", 1), "name": str(it["name"]),
					"desc": str(it["desc"]), "source": "vendor", "in_vessel": g.vessel.has(rid), "pos": w.player.pos})
		w.events.push(&"bought", {"id": item_id, "name": str(it["name"]), "price": int(it["price"]), "shards": g.shards})
		return ""
	return "지금은 없는 물건"


## 잿불 바치기에서 다음 빛 단계까지 남은 양(0 = 마지막 단계까지 다 밝힘).
static func to_next_light(g: Growth) -> int:
	for need: Variant in g.cfg.get("camp_light", []):
		if g.offered < int(need):
			return int(need) - g.offered
	return 0
