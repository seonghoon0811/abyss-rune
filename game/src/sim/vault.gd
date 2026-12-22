class_name Vault
extends RefCounted
## 룬 금고 상자(g1.3.199, 설계안 「장비 손보기·상점·창고 v1」 6장): 캐릭터 모두가 함께 쓰는 창고(디아블로4·POE2 계정 보관함).
## 탭 여럿(처음 tabs_start, 빛 조각으로 tabs_max까지 늘림), 탭마다 tab_size칸. 탭 이름 바꾸기 · 정렬(부위 → 등급 → 아이템 레벨) · 이름 찾기.
## 저장 = SaveStore vault(dir/stash.json, 옛 보관함 한 판은 첫 탭들로 옮김). 숫자 = balance gear.vault.

var tabs: Array = []      ## [{"name": String, "items": Array}]
var cur := 0              ## 지금 보는 탭
var cfg: Dictionary = {}  ## balance gear.vault


func _init(c: Dictionary = {}) -> void:
	cfg = c
	while tabs.size() < tabs_start():
		_add_tab()


func tabs_start() -> int:
	return int(cfg.get("tabs_start", 4))


func tabs_max() -> int:
	return int(cfg.get("tabs_max", 8))


func tab_size() -> int:
	return int(cfg.get("tab_size", 60))


func _add_tab() -> void:
	tabs.append({"name": "금고 %d" % (tabs.size() + 1), "items": []})


func items(t: int = -1) -> Array:
	var k := cur if t < 0 else t
	return tabs[k]["items"] if k >= 0 and k < tabs.size() else []


func count() -> int:
	var n := 0
	for t: Dictionary in tabs:
		n += (t["items"] as Array).size()
	return n


## 넣기: 탭 t(−1 = 지금 탭)에 자리가 없으면 다음 빈 탭으로. 돌려줌 = 들어간 탭(-1 = 다 참).
func put(item: Dictionary, t: int = -1) -> int:
	var start := cur if t < 0 else t
	for k in tabs.size():
		var ti := (start + k) % tabs.size()
		var arr: Array = tabs[ti]["items"]
		if arr.size() < tab_size():
			arr.append(item)
			return ti
	return -1


## 꺼내기(탭 t의 j번째). 돌려줌 = 장비({} = 없음).
func take(t: int, j: int) -> Dictionary:
	var arr := items(t)
	if j < 0 or j >= arr.size():
		return {}
	return arr.pop_at(j)


## 옮기기: 탭 t의 j → 탭 t2의 j2 자리(끌어 놓기). 꽉 찬 탭으로는 못 감(같은 탭 안 자리 바꾸기는 됨).
func move(t: int, j: int, t2: int, j2: int) -> bool:
	var a := items(t)
	var b := items(t2)
	if j < 0 or j >= a.size() or t2 < 0 or t2 >= tabs.size():
		return false
	if t != t2 and b.size() >= tab_size():
		return false
	var it: Dictionary = a.pop_at(j)
	b.insert(clampi(j2, 0, b.size()), it)
	return true


## 다음 탭 값(빛 조각, {} = 더 못 늘림).
func next_tab_cost() -> Dictionary:
	if tabs.size() >= tabs_max():
		return {}
	var t: Array = cfg.get("tab_price", [300, 600, 1200, 2400])
	return {"light": int(t[clampi(tabs.size() - tabs_start(), 0, t.size() - 1)])}


func buy_tab() -> bool:
	if tabs.size() >= tabs_max():
		return false
	_add_tab()
	return true


func rename(t: int, name: String) -> bool:
	var s := name.strip_edges().left(12)
	if t < 0 or t >= tabs.size() or s == "":
		return false
	tabs[t]["name"] = s
	return true


## 정렬: 부위(무기 → … → 반지) → 등급 높은 것 → 아이템 레벨 높은 것.
func sort_tab(t: int) -> void:
	var arr := items(t)
	arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := Gear.SLOTS.find(str(a.get("slot", "")))
		var sb := Gear.SLOTS.find(str(b.get("slot", "")))
		if sa != sb:
			return sa < sb
		if int(a.get("grade", 1)) != int(b.get("grade", 1)):
			return int(a.get("grade", 1)) > int(b.get("grade", 1))
		return int(a.get("ilvl", 1)) > int(b.get("ilvl", 1)))


## 이름·바탕 이름·부위·등급 이름에 글이 든 장비 [[탭, 번호], …](모든 탭).
func find(text: String) -> Array:
	var q := text.strip_edges()
	var out: Array = []
	if q == "":
		return out
	for t in tabs.size():
		var arr: Array = tabs[t]["items"]
		for j in arr.size():
			var it: Dictionary = arr[j]
			var hay := "%s %s %s %s" % [it.get("name", ""), it.get("base_name", ""), Gear.SLOT_NAMES_KO.get(str(it.get("slot", "")), ""),
				Gear.GRADE_NAMES[clampi(int(it.get("grade", 1)), 1, 5)]]
			if hay.contains(q):
				out.append([t, j])
	return out


func to_dict() -> Dictionary:
	return {"v": 2, "cur": cur, "tabs": tabs.duplicate(true)}


## 읽기: v2 = 탭, 옛 v1 = {"items": [...]} 한 판(보관함 g1.3.186) → 앞 탭부터 채움.
static func from_dict(d: Variant, c: Dictionary) -> Vault:
	var v := Vault.new(c)
	if d is Dictionary and (d as Dictionary).get("tabs", null) is Array:
		var tl: Array = d["tabs"]
		v.tabs = []
		for t: Variant in tl:
			if t is Dictionary:
				v.tabs.append({"name": str((t as Dictionary).get("name", "금고 %d" % (v.tabs.size() + 1))),
					"items": ((t as Dictionary).get("items", []) as Array).duplicate(true)})
		while v.tabs.size() < v.tabs_start():
			v._add_tab()
		v.cur = clampi(int((d as Dictionary).get("cur", 0)), 0, v.tabs.size() - 1)
	elif d is Dictionary and (d as Dictionary).get("items", null) is Array:
		for it: Variant in d["items"]:
			if it is Dictionary and v.put(it, 0) < 0:
				if not v.buy_tab():
					break
				v.put(it, v.tabs.size() - 1)
	return v
