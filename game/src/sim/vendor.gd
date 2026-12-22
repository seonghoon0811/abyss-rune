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
	var rid := "" if g.open_all or not g.flags.has("sera_gift") else g.next_rune(auto_keys(w))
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
	out.append_array(gear_stock(w))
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
			"gear":
				var k := int(item_id.get_slice(":", 1))
				var gi: Dictionary = (g.shop["gear"] as Array)[k]
				g.bag_add(gi)
				(g.shop["gear"] as Array).remove_at(k)
			"mat":
				var m := item_id.get_slice(":", 1)
				g.add_mats({m: int(it["n"])})
				if not g.shop.has("bought"):
					g.shop["bought"] = {}
				g.shop["bought"][m] = int((g.shop["bought"] as Dictionary).get(m, 0)) + 1
			"sealed":
				var cfg: Dictionary = w.data.balance.get("gear", {})
				var sc: Dictionary = _vc(w).get("sealed", {})
				var gr := Gear.roll_grade(cfg, w.player.level, "elite", w.rng, int(sc.get("min_grade", 2)), int(sc.get("max_grade", 4)))
				var made := Gear.roll_item(cfg, w.player.level, "elite", w.rng, w.player.class_id, w.data.balance.get("classes", {}), g.next_uid, gr,
					item_id.get_slice(":", 1), gr)
				g.next_uid += 1
				g.bag_add(made)
				it["name"] = str(made["name"])
			"rune":
				var rid := item_id.substr(5)
				g.give_rune(rid)
				w.events.push(&"rune_gained", {"id": rid, "key": rid.get_slice(".", 1), "name": str(it["name"]),
					"desc": str(it["desc"]), "source": "vendor", "in_vessel": g.vessel.has(rid), "pos": w.player.pos})
		w.events.push(&"bought", {"id": item_id, "name": str(it["name"]), "price": int(it["price"]), "shards": g.shards})
		return ""
	return "지금은 없는 물건"


# ------------------------------------------------------------------ 장비 사고팔기(g1.3.198, 설계안 「장비 손보기·상점·창고 v1」 5장)
# 진열 = 장비 몇 점(내 레벨, 룬 스민·각인된) + 재료 셋 + 봉인된 장비(부위만 고르고 등급은 열어 봐야 앎 — 디아블로 도박 문법).
# 진열은 야영지 들판으로 돌아올 때마다 바뀜(Growth.restocks). 팔기 = 빛 조각(부수기보다 빛은 많고 룬 재료는 없음), 판 것 최근 12개는 같은 값에 되삼.

static func _vc(w: World) -> Dictionary:
	return w.data.section("vendor")


## 진열이 낡았으면 새로 깖(장비 n점 — 내 레벨).
static func restock(w: World) -> void:
	var g := w.player.growth
	if int(g.shop.get("gen", -1)) == g.restocks:
		return
	var vc := _vc(w)
	var cfg: Dictionary = w.data.balance.get("gear", {})
	var gear: Array = []
	for i in int(vc.get("gear_n", 4)):
		var gr := Gear.roll_grade(cfg, w.player.level, "elite", w.rng, 2, 3)
		gear.append(Gear.roll_item(cfg, w.player.level, "elite", w.rng, w.player.class_id, w.data.balance.get("classes", {}), g.next_uid, gr, "", gr))
		g.next_uid += 1
	g.shop["gear"] = gear
	g.shop["bought"] = {}
	g.shop["gen"] = g.restocks


static func _lv_k(w: World, ilvl: int, sell := false) -> float:
	return 1.0 + float(ilvl) * float(_vc(w).get("sell_per_lv" if sell else "buy_per_lv", 0.0))


## 장비 사는 값(빛 조각).
static func gear_price(w: World, it: Dictionary) -> int:
	var t: Array = _vc(w).get("gear_price", [10, 40, 120, 400])
	return int(roundf(float(t[clampi(int(it.get("grade", 1)), 1, t.size()) - 1]) * _lv_k(w, int(it.get("ilvl", 1)))))


## 장비 파는 값(빛 조각). 빛을 부은 장비는 부은 빛의 절반을 더 얹음.
static func sell_price(w: World, it: Dictionary) -> int:
	var t: Array = _vc(w).get("sell_price", [2, 6, 15, 45])
	var base := int(roundf(float(t[clampi(int(it.get("grade", 1)), 1, t.size()) - 1]) * _lv_k(w, int(it.get("ilvl", 1)), true)))
	var refund := float((Gear.craft_cfg(w.data.balance.get("gear", {})).get("pour", {}) as Dictionary).get("refund", 0.5))
	return base + int(floorf(float((it.get("lit_spent", {}) as Dictionary).get("light", 0)) * refund))


static func gear_stock(w: World) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var g := w.player.growth
	restock(w)
	var gear: Array = g.shop["gear"]
	for k in gear.size():
		var it: Dictionary = gear[k]
		var p := gear_price(w, it)
		var why := "빛 조각이 %d 모자람" % (p - g.shards) if g.shards < p else ("짐이 가득 참" if g.bag.size() >= g.bag_size() else "")
		out.append({"id": "gear:%d" % k, "kind": "gear", "name": str(it["name"]), "item": it, "desc": "%s %s" % [Gear.GRADE_NAMES[int(it["grade"])], Gear.SLOT_NAMES_KO.get(str(it["slot"]), "")],
			"note": "아이템 레벨 %d" % int(it["ilvl"]), "price": p, "ok": why == "", "why": why})
	var mats: Dictionary = _vc(w).get("mats", {})
	var bought: Dictionary = g.shop.get("bought", {})
	for m: String in mats:
		var md: Dictionary = mats[m]
		if w.player.level < int(md.get("min_lv", 0)):
			continue
		var p := int(md.get("price", 0))
		var left := int(md.get("limit", -1)) - int(bought.get(m, 0)) if md.has("limit") else -1
		var why := "이번 진열분은 다 팔림" if left == 0 else ("빛 조각이 %d 모자람" % (p - g.shards) if g.shards < p else "")
		out.append({"id": "mat:" + m, "kind": "mat", "n": int(md.get("n", 1)), "name": "%s %d" % [Gear.MAT_NAMES.get(m, m), int(md.get("n", 1))],
			"desc": "재료", "note": "남은 수 %d" % left if left >= 0 else "", "price": p, "left": left, "ok": why == "", "why": why})
	var sc: Dictionary = _vc(w).get("sealed", {})
	if not sc.is_empty():
		var p := int(roundf(float(sc.get("price", 80)) * _lv_k(w, w.player.level)))
		for s: String in Gear.SLOTS:
			var why := "빛 조각이 %d 모자람" % (p - g.shards) if g.shards < p else ("짐이 가득 참" if g.bag.size() >= g.bag_size() else "")
			out.append({"id": "sealed:" + s, "kind": "sealed", "name": "봉인된 %s" % Gear.SLOT_NAMES_KO.get(s, s),
				"desc": "열어 봐야 등급을 앎", "note": "아이템 레벨 %d" % w.player.level, "price": p, "ok": why == "", "why": why})
	return out


## 짐 칸 i를 판다. 돌려줌 = 받은 빛 조각(-1 = 못 팖).
static func sell(w: World, bag_i: int) -> int:
	var g := w.player.growth
	if bag_i < 0 or bag_i >= g.bag.size():
		return -1
	var it: Dictionary = g.bag[bag_i]
	if bool(it.get("locked", false)):
		return -1
	var p := sell_price(w, it)
	g.bag.remove_at(bag_i)
	g.add_shards(p)
	var bb: Array = g.shop["buyback"]
	bb.append({"item": it, "price": p})
	while bb.size() > int(_vc(w).get("buyback_n", 12)):
		bb.remove_at(0)
	w.events.push(&"sold", {"name": str(it.get("name", "")), "price": p, "shards": g.shards})
	return p


## 되사기 k(판 값 그대로).
static func buy_back(w: World, k: int) -> String:
	var g := w.player.growth
	var bb: Array = g.shop["buyback"]
	if k < 0 or k >= bb.size():
		return "되살 물건이 없음"
	if g.bag.size() >= g.bag_size():
		return "짐이 가득 참"
	var p := int(bb[k]["price"])
	if not g.spend_shards(p):
		return "빛 조각이 %d 모자람" % (p - g.shards)
	var it: Dictionary = bb[k]["item"]
	bb.remove_at(k)
	g.bag_add(it)
	w.events.push(&"bought", {"id": "buyback", "name": str(it.get("name", "")), "price": p, "shards": g.shards})
	return ""


## 잿불 바치기에서 다음 빛 단계까지 남은 양(0 = 마지막 단계까지 다 밝힘).
static func to_next_light(g: Growth) -> int:
	for need: Variant in g.cfg.get("camp_light", []):
		if g.offered < int(need):
			return int(need) - g.offered
	return 0
