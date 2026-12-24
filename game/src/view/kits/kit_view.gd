class_name KitView
extends RefCounted
## 새 무기 그림 묶음(12-24): 무기 종류(Player.weapon — balance classes.*.kits.*.kind) → 그 무기 파일의 DATA.
## 무기마다 파일을 나눈 것은 여러 스레드(파수꾼 무기 셋 · 쇠뇌 둘)가 같은 표를 고치다 합칠 때 부딪히지 않게.
## DATA가 비어 있으면(아직 동작 전) 예전처럼 직업 무기를 빌려 그린다 — 그런 무기는 kits.*.wip라 받는 판에 안 나온다.
##
## DATA 칸(모두 골라 씀 — 없는 칸은 직업 것):
##   model  = {"main": 무기 칸, "off": 무기 칸} — 무기 칸 = {"scene", "side" "r"·"l", "rot" 손 틀 기준 회전(도), "off" 손 틀 기준 밀기(m)}
##            · "edge" [날 안쪽, 날 끝](무기 기준 m — 휘두른 자국·불티·룬 불이 붙는 자리)
##            (CharacterModel.CLASS_WEAPONS 꼴, 손 틀 = CharacterModel._hand_frame: X 손가락 방향 · Y 주먹 구멍 새끼→검지 · Z 그 둘의 곱)
##   moves  = 이 무기 동작만 든 묶음(.res AnimationLibrary) — 굽기 = motion_forge.write(clips, out=임시.glb) →
##            godot -s res://tools/anim/kit_moves.gd -- 임시.glb assets/characters/moves_<무기>.res. CharacterModel이 주인공 동작 묶음에 더함
##   loco   = {"idle", "walk", "run"} 서기·걷기·뛰기, stops = {뛰기 이름: [[위상, 멈춤 동작], …]}(CharacterModel.STOPS 꼴)
##   combo  = [평타 세 칸], dash = 피하기 한 칸, skills = {기술 id: 한 칸} — 칸 = ActorView.CLASS_CLIPS 꼴(anim·from·hit·warp·until·loop…)
##   slam   = true면 평타 마지막 타가 땅을 내려찍음(땅 갈라짐·충격 고리)
##   hurt   = {"stagger", "knock", "rise"} 맞아 비틀·넘어짐·일어남(쓰러짐도 knock)
##   thrown = {기술 id: "main"·"off"·"both"} 던지는 무기(날아다니는 동안 손에서 숨김), ride = {기술 id: {"from", "pos", "rot"}} 발밑에 까는 보조 무기
##            기술 칸에 hold = [a, b](def.charge로 멈춘 동안 되풀이) · end = 칸(def.spin_end에 들면 이어 틂)도 씀
##   loops  = 되풀이 동작 이름, stride = {걷기·뛰기 이름: 1배로 틀 때 땅 빠르기 m/s}(test_character가 다시 잼)
const FILES := {
	"sns": preload("res://src/view/kits/sns.gd"),
	"greataxe": preload("res://src/view/kits/greataxe.gd"),
	"dual_axe": preload("res://src/view/kits/dual_axe.gd"),
	"dual_crossbow": preload("res://src/view/kits/dual_crossbow.gd"),
	"heavy_crossbow": preload("res://src/view/kits/heavy_crossbow.gd"),
}
static var _cache: Dictionary = {}


## 무기 종류의 DATA(없거나 아직 비었으면 {}).
static func of(kind: String) -> Dictionary:
	if _cache.has(kind):
		return _cache[kind]
	var d: Dictionary = {}
	var f: GDScript = FILES.get(kind)
	if f != null:
		d = f.get_script_constant_map().get("DATA", {})
	_cache[kind] = d
	return d


## 이 무기를 제 모델·동작으로 그릴 수 있는지.
static func ready(kind: String) -> bool:
	return not of(kind).is_empty()


## 주인공 동작 묶음에 더할 무기 동작 묶음 경로들.
static func moves_files() -> PackedStringArray:
	var out := PackedStringArray()
	for k: String in FILES:
		var p := str(of(k).get("moves", ""))
		if p != "" and ResourceLoader.exists(p):
			out.append(p)
	return out


## 모든 무기 파일에서 칸 하나를 모음(loops = 이름들, stride·stops = 사전 합침).
static func gather(key: String) -> Variant:
	var arr: Array = []
	var dict: Dictionary = {}
	for k: String in FILES:
		var v: Variant = of(k).get(key)
		if v is Array:
			arr.append_array(v)
		elif v is Dictionary:
			dict.merge(v)
	return arr if key == "loops" else dict
