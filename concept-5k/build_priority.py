# -*- coding: utf-8 -*-
"""우선 묶음 P1 (12-22 성훈 님·다른 스레드 요청): 대심연 네 지층·고요한 장면, 하늬재 망명 성채, 새 네임드·보스, 창·아이콘 재질.
본 목록(catalog.jsonl)과 같은 교훈을 지킴: cfg 1이라 긍정문에 부정어·트리거 단어(sun, twilight, spire, cathedral, temple, hall, lantern, roof,
dome, castle, fortress, house, village, sheet) 금지. 출력 priority.jsonl (id P0001~)."""
import json, random, sys, os
OUT = sys.argv[1] if len(sys.argv) > 1 else "."
random.seed(20261222)

SCENE = ("dark semi-realistic painterly concept art for an original dark fantasy action RPG, desaturated cold grey world where strong "
         "color comes only from light sources, heavy stillness and silence, vast scale, haze, single cohesive scene filling the whole frame, highly detailed")
ANC = ("ancient rune-engineering civilization buried deep underground: monumental precise geometric architecture of seamless black stone "
       "and unknown pale alloy, glowing rune circuitry grooves, conduits pulsing like veins, everything five to twenty times human scale")
DEEP = ("the great abyss: an immense quiet underworld far below the surface, a buried ancient kingdom, eerie and beautiful at once, "
        "deep shadows with at least one distant light glowing somewhere in the frame")
NOW = ("survivor culture: stacked black stone slabs, ash brick, riveted pale metal plates, hide and ash-dyed cloth, iron beacon masts burning amber rune fire")
PROP = "dark semi-realistic painterly game asset concept art for an original dark fantasy action RPG, desaturated grey tones, strong color only from glowing light, highly detailed"

ENV = [("쿼터뷰", "isometric 45-degree top-down game camera view, playable ground clearly readable", "LANDSCAPE_16_9"),
       ("원경", "wide establishing view, tiny lone wanderer with a small amber lamp for scale", "LANDSCAPE_16_9"),
       ("눈높이", "eye-level cinematic composition, lone wanderer seen from behind", "LANDSCAPE_16_9"),
       ("세부", "close study of surfaces, carvings and objects", "LANDSCAPE_4_3")]
items = []
def add(cat, sub, ko, prompt, ar):
    items.append(dict(cat=cat, sub=sub, ko=ko, prompt=prompt, negative="", ar=ar))

# ---------- 1. 대심연 네 지층 ----------
strata = {
 "모래 수도": ("an ancient capital buried under sand deep underground, streets hanging on colossal chains, sand pouring in thin streams from the rock ceiling, "
              "distant warm golden windows glowing through falling sand, a giant stopped stone dial instrument",
   ["townsfolk turned to sand statues, dozens standing all facing the same direction", "a home interior where an evening meal is still set on the table, frozen for 812 years, under fine sand",
    "a colossal stopped dial instrument in a plaza, its stone needle about to move", "a chained street swaying over a sand abyss, golden windows far away",
    "a wide plaza where sand falls like slow rain around pale alloy pillars", "the sand sovereign's gilded chamber of pale gold alloy and black stone",
    "a market street of the ancient capital preserved under sand, awnings of metal mesh", "view down from a broken balcony onto lower districts glowing gold"]),
 "거인의 얼음 무덤": ("tombs of a giant race older than the ancient kingdom, stairs sized for giants, upright stone coffins taller than towers, glowing teal and white light spreading from inside the ice",
   ["a huge sleeping face with closed eyes inside a wall of ice, larger than the frame", "giant upright stone coffins in a row disappearing into teal haze",
    "a giant's stairway with steps taller than a person, tiny wanderer climbing", "frozen giant bodies kneeling in clear ice, calm, asleep",
    "an ice crevasse lit teal from within, reflections everywhere", "a burial chamber where the ice inside looks warmer than the air outside, soft glow",
    "a frozen giant city street, frost on colossal pale alloy doors", "a vast frozen lake with shapes asleep beneath the surface"]),
 "거꾸로 선 탑": ("an immense tower hanging upside down from the cavern ceiling, its archive rooms inverted so the ceiling is the floor, a colossal golden glow seeping up from very far below",
   ["an inverted library where shelves hang from the floor above and pages float slowly", "glowing script on the walls reading itself, letters of light drifting",
    "conduits pulsing like a heartbeat along the tower's inner shaft", "a balcony over nothing, a dropped stone vanishes into silence, the gold far below flares once",
    "ritual chamber of the tower scholars still mid-ritual, chains of pale alloy converging on a light", "a spiral stair that runs along the ceiling of an inverted room",
    "rune engines the size of mountains humming inside the tower", "the bound great light far below: a vast molten gold heart breathing slowly"]),
 "이름 없는 지층": ("a nameless stratum older than any kingdom where layers of other eras collide, pearly light from a lake and coral, a bioluminescent forest growing",
   ["a crystal coral lake glowing pearl white, four lights across the water but only three reflected", "a fungus forest of giant glowing caps over still black water",
    "the remains of a titanic creature forming a ridge, its ribs glowing faintly", "fragments of different eras floating and touching: ice tomb, sand street, inverted archive",
    "distant lights being covered one by one by something huge passing silently", "an underground sea of light with islands of pale alloy ruins",
    "a meadow of pale crystal flowers that chime silently", "two strata fused: sand capital walls frozen inside giant ice"]),
}
common = ["a rest point: a cold iron wick stand on a stone ledge, a lone ember glow in the vast dark", "lighting the lamp at a rest point: warm amber fire spreading and darkness withdrawing",
          "a fork of two heavy stone doors carved with glowing glyphs", "an echo: a translucent image of the day of the great fall reflected on still water",
          "a vantage ledge where the floor opens and the glow of the stratum below is visible", "the descent: a carved path spiralling down a chasm wall between strata"]
for st, (base, scenes) in strata.items():
    for shot, stext, ar in ENV:
        for v in range(3):
            add("P1 대심연", st, f"{st} · 대표 · {shot} {v+1}", ", ".join([base, stext, DEEP, ANC, SCENE]), ar)
    for i, sc in enumerate(scenes):
        for shot, stext, ar in ENV[:3]:
            for v in range(2):
                add("P1 대심연", st, f"{st} · 고요 {i+1} · {shot} {v+1}", ", ".join([sc, base, stext, DEEP, SCENE]), ar)
for i, sc in enumerate(common):
    for shot, stext, ar in ENV[:3]:
        for v in range(3):
            add("P1 대심연", "공통", f"공통 · {i+1} · {shot} {v+1}", ", ".join([sc, stext, DEEP, ANC, SCENE]), ar)

# 성훈 님 12-22 15:20: 곳마다 분위기가 뚜렷이 갈림 — 어둡고 암울하고 축축한 곳 / 공허하고 빛을 잃은 곳 / 웅장한 묻힌 왕국(사람이 아주 작게)
moods = {
 "어둡고 축축함": "oppressive gloomy damp depths, dripping water, slick black stone, pools and mist, moss and mould on ancient alloy, cold drops falling, heavy wet air, faint teal glints",
 "공허함": "a hollow empty void where light itself seems lost, endless grey emptiness, colossal fragments floating in silence, dust motes, a single faint pale light very far away, desolate and still",
 "웅장한 묻힌 왕국": "an overwhelmingly grand buried ancient kingdom revealed in a colossal cavern, city towers and gates of seamless black stone and pale alloy rising hundreds of meters, conduits glowing like rivers of light, a tiny lone wanderer barely visible at the bottom, awe-inspiring majesty of a forgotten golden age",
}
for st, (base, scenes) in strata.items():
    for mk, md in moods.items():
        for shot, stext, ar in [ENV[1], ENV[2], ENV[0]]:
            for v in range(3):
                add("P1 대심연", st, f"{st} · 분위기 {mk} · {shot} {v+1}", ", ".join([md, base, stext, DEEP, ANC, SCENE]), ar)

# ---------- 2. 하늬재 망명 성채 ----------
hn_base = ("an exiled queen's stronghold of 312 people: a great old ring of stacked black stone walls being repaired with riveted pale metal plates and timber braces, "
           "inner yards of repaired stone dwellings, small amber rune fires, hungry but dignified people")
hn = [("성문과 성벽", "the heavy gate in the ring wall with guards opening it, patrols walking on the wall top"),
      ("안뜰 이름책 줄", "inner yard where people queue before a great book of names to confirm their name and receive grain sacks"),
      ("안뜰 구리 세공 장터", "small market of copper smiths in the inner yard, copper glinting in amber light"),
      ("살림터", "living quarter of repaired stone dwellings, lamp gardens of small glowing plants, children running"),
      ("큰 방", "the queen's great chamber: queen Reine on a plain seat of black stone and pale alloy, the keeper of names Oda, guards and attendants, a huge extinguished wick vessel in the center"),
      ("성채 전경", "the whole stronghold seen on a grey hill, ring walls, smoke, a dead great wick tower at its heart"),
      ("밤 보초", "guards on the wall at night watching grey plains, small amber fires"),
      ("곡식 창고", "nearly empty grain store chamber, worried keepers counting sacks")]
for ko, d in hn:
    for shot, stext, ar in ENV:
        for v in range(2):
            add("P1 하늬재", "하늬재 망명 성채", f"하늬재 · {ko} · {shot} {v+1}", ", ".join([d, hn_base, stext, NOW, SCENE]), ar)
people = [("여왕 레이네", "queen Reine, mid 30s, tired but steady eyes, simple dark layered robe with a thin plain pale alloy circlet"),
          ("이름책 맡은 오다", "Oda the keeper of names, older man with ink-stained fingers holding a heavy book of names"),
          ("성채 군사", "stronghold soldier in layered leather and cloth with riveted pale metal plates, spear"),
          ("백성", "exiled commoner family with patched ash-dyed clothing"),
          ("구리 세공인", "copper smith with a leather apron and small hammer")]
for ko, d in people:
    for shot in [("전신", "full body front view standing, dark background", "PORTRAIT_2_3"), ("반신", "waist-up portrait, rim light, dark background", "PORTRAIT_3_4"), ("장면 속", "in-scene, isometric 45-degree game camera, lit by amber fire", "LANDSCAPE_16_9")]:
        for v in range(2):
            add("P1 하늬재", "사람", f"하늬재 · {ko} · {shot[0]} {v+1}", ", ".join([d, shot[1], NOW, PROP]), shot[2])

# ---------- 3. 새 네임드와 보스 ----------
bosses = [
 ("모래 여제 세티라", "the sand empress who embedded runes into her body to become a light herself, gold alloy body fused with a blazing rune core, sand swirling", "모래 수도"),
 ("서리 거인 흐룬", "a frost giant larger than the frame, only partly visible, encased in glowing teal ice, calm and terrifying", "거인의 얼음 무덤"),
 ("심연의 군주 모르가스", "the abyss sovereign of the tower scholars holding a fragment of the great light, robes of pale alloy plates, chains of light", "거꾸로 선 탑"),
 ("이름 없는 거대 유해", "a titanic ancient creature skeleton that wakes, crystal coral growing from its bones, pearl glow", "이름 없는 지층"),
 ("지나가는 큰 것", "something enormous moving silently in the far dark, only its outline against distant lights, never fully seen", "이름 없는 지층"),
 ("수도원 보스", "a fallen keeper of a ruined mountain cloister, tall gaunt figure fused with a stone bell, ash robes", "지상"),
 ("샘굴 보스", "spring cave matriarch: huge root-and-crystal creature rising from teal water", "지하"),
 ("등탑 셋의 우두머리", "commander of the three beacon towers, armored in riveted pale alloy plates with a burning amber beacon on his back", "지상"),
 ("4막 막 보스 · 잠식된 수비대장", "captain of the consumed garrison, armor melted into his body, faceless helm, twisted rune crystals at the joints", "지하"),
 ("등불지기 오르엔", "Orhen the lamp keeper gone mad, giant wick staff, smashing downward with amber fire", "지상"),
 ("피리 무리 우두머리", "piper leader who controls creatures with a bone pipe and rune collars", "지상"),
 ("얼음 갇힌 것", "a being trapped half inside ice, crawling out, teal glow", "얼음 무덤"),
 ("창백한 무리 족장", "chief of the pale tribe, pale stone skin, long fingers, scavenged ancient alloy armor pieces and rune ornaments", "대심연"),
 ("탐식 군체의 어미", "mother of the devourer swarm with many vortex mouths birthing young", "대심연"),
 ("뒤틀린 것", "a twisted rune being whose outline melts into the landscape", "이름 없는 지층"),
]
for ko, d, where in bosses:
    tw = "jagged glowing rune crystals, made of crystal, ash, stone and alloy"
    for shot in [("보스 전경", "wide boss arena from isometric 45-degree camera, tiny hero for scale, ground telegraph glow", "LANDSCAPE_16_9"),
                 ("보스 초상", "dramatic boss key art, imposing", "PORTRAIT_2_3"), ("전신", "full body creature concept, three-quarter view, dark background, clear silhouette", "LANDSCAPE_4_3")]:
        for v in range(3):
            add("P1 네임드·보스", where, f"{ko} · {shot[0]} {v+1}", ", ".join([d, shot[1], tw, ANC if where in ("모래 수도", "거인의 얼음 무덤", "거꾸로 선 탑", "이름 없는 지층", "대심연") else NOW, SCENE]), shot[2])

# ---------- 4. 창·아이콘 재질과 그림체 ----------
ui = [("창 테두리 돌·합금", "game UI window frame, dark basalt stone panel with a thin riveted pale metal border and faint amber rune inlay in the corners, flat front view, empty dark center"),
      ("창 테두리 가죽·천", "game UI window frame made of dark stitched leather stretched over pale metal corner plates, flat front view, empty center"),
      ("창 테두리 고대", "game UI window frame of seamless black ancient stone with glowing pale gold circuit grooves along the edge, flat front view, empty center"),
      ("버튼", "set of game UI buttons on dark stone, riveted pale metal rims, amber glow on the hovered one, flat front view"),
      ("체력 구슬", "game HUD orb for health: a glass rune vessel holding glowing amber liquid, set in black stone and pale metal, flat front view"),
      ("자원 구슬", "game HUD orb: a glass rune vessel holding glowing teal light, set in black stone and pale metal, flat front view"),
      ("행동 막대", "game skill bar: a long strip of black stone with riveted pale metal slots, flat front view"),
      ("아이템 칸", "inventory grid of square slots carved into dark stone with thin pale metal edges, flat front view"),
      ("지도 판", "game map frame: aged grey hide parchment pinned on dark stone, flat front view")]
for ko, d in ui:
    for v in range(4):
        add("P1 창·아이콘", "창", f"창 · {ko} · {v+1}", ", ".join([d, PROP]), "LANDSCAPE_4_3")
icon_subj = ["greatsword slash", "whirlwind", "leap slam", "arrow volley", "lamp burst", "rune trap", "shield of ash", "frost ring", "shadow step", "storm strike",
             "verdant heal", "arcane seal", "health draught flask", "rune shard", "light fragment currency", "ancient alloy armor piece", "ring", "amulet", "return gate", "map"]
fams = ["deep amber", "pale cyan", "dim violet", "blue-white", "soft teal", "pale gold"]
for s in icon_subj:
    for v in range(3):
        add("P1 창·아이콘", "아이콘", f"아이콘 · {s} · {v+1}", ", ".join([f"square game icon of {s}, painterly emblem, glowing {random.choice(fams)} rune light on a dark stone backdrop, bold readable silhouette, centered", PROP]), "SQUARE_1_1")

for i, it in enumerate(items):
    it["id"] = f"P{i+1:04d}"; it["seed"] = random.randint(1, 2**31 - 1)
BAD = ["sun", "twilight", "spire", "cathedral", "temple", " hall", "lantern", "roof", "dome", "castle", "fortress", "house", "village", "sheet", "no ", "not "]
for it in items:
    low = it["prompt"].lower()
    for b in BAD:
        assert b not in low, (it["id"], b)
os.makedirs(OUT, exist_ok=True)
with open(os.path.join(OUT, "priority.jsonl"), "w", encoding="utf-8") as f:
    for it in items: f.write(json.dumps(it, ensure_ascii=False) + "\n")
from collections import Counter
print(len(items), Counter(i["cat"] for i in items))
