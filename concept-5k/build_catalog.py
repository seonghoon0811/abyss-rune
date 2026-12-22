# -*- coding: utf-8 -*-
"""심연의 룬 — 컨셉 시안 5천 장+ 목록 생성기.
출력: catalog.jsonl (id, cat, sub, ko, prompt, negative, ar, seed), catalog.csv, counts.md
분야마다 '주제 × 구도/빛 변형'으로 늘린다. 시대 양식(중세 유럽 아님)은 STYLE_* 문구로 모든 프롬프트에 고정.
"""
import json, csv, itertools, random, sys, os, re

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
random.seed(20261221)

# ---------- 공통 문구 ----------
BASE = ("dark semi-realistic painterly concept art for an original dark fantasy action RPG, "
        "ashen grey desaturated world where strong color comes only from light sources, "
        "heavy low ceiling of grey ash clouds and fog filling the upper frame, dim diffuse grey ambient light, cold grey palette, moody volumetric haze, single cohesive scene filling the whole frame, highly detailed")
# 지금 사람들의 시대 양식 = '잿빛 황혼 시대'(대일몰 후 800년). 중세 유럽이 아님.
NOW = ("(riveted pale grey metal plates and black stone slabs salvaged and reused in every human structure:1.2), original survivor culture 800 years after the great darkfall: people build with salvaged slabs of seamless black "
       "ancient stone and low flat roofs of riveted pale metal plates, ash-fired clay brick, "
       "bone-white lime plaster, dark weathered timber, hide and woven ash-dyed cloth; round and ring-shaped plans gathered "
       "around tall slender rune-lantern towers that cast warm amber circles of light; "
       "layered hooded mantles, wrapped cloth, lamp harnesses, dust veils")
ANCIENT = ("remains of the greatest ancient kingdom, an advanced rune-engineering civilization far beyond any later age, "
           "monumental precise geometric architecture of seamless black stone and unknown pale alloy, glowing rune circuitry "
           "grooves, pulsing rune energy conduits like veins, rune engines the size of mountain halls, rotating rune-ring gates, "
           "five to twenty times the scale of human buildings")
TWIST = ("twisted runes: murky magenta-violet crystal growths, warped geometry, ash cracks, things fused with stone and shadow, made of crystal, ash and stone")
NEG = ("medieval european castle, gothic cathedral, knight in plate armor, heraldry, tabard, tudor timber-frame house, viking, "
       "roman temple, greek columns, samurai, pagoda, sun, blue sky, sunset, sunrise, rainbow, spaceship, sci-fi city, neon, robot, "
       "modern clothes, cars, guns, anime, cartoon, chibi, cute, low poly, arch, arcade, cloister, romanesque, pointed arch, castle tower, chinese temple, pagoda roof, text, letters, watermark, signature, scribbles, handwriting, logo, frame, border, letterbox, grey bars, "
       "blood, gore, guts, bright saturated colors everywhere, red monster eyes")

RUNE_FAM = {  # 룬 계열 = 빛 색
    "잿불": "ember rune light in deep amber and orange-gold",
    "서리": "frost rune light in pale cyan and ice white",
    "그림자": "shadow rune light in dim violet with black smoke",
    "번개": "storm rune light in crackling blue-white",
    "청록": "verdant rune light in soft teal-green bioluminescence",
    "비전": "arcane rune light in muted violet and pale gold",
}

# 구도 묶음
ENV_SHOTS = [
    ("쿼터뷰", "isometric 45-degree top-down game camera view, playable ground clearly readable", "LANDSCAPE_16_9"),
    ("원경", "wide establishing matte painting, sense of vast scale, tiny human figures for scale", "LANDSCAPE_16_9"),
    ("눈높이", "eye-level atmospheric scene, cinematic composition", "LANDSCAPE_16_9"),
    ("세부", "close detail study of materials, construction and props", "LANDSCAPE_4_3"),
    ("지도", "straight top-down level layout painting like a hand-drawn game map, paths, landmarks and entrances readable", "SQUARE_1_1"),
]
CHAR_SHOTS = [
    ("전신 정면", "full body front view standing, plain dark stone background, dark background", "PORTRAIT_2_3"),
    ("전신 3/4 뒤", "full body three-quarter back view, showing gear and silhouette, dark background", "PORTRAIT_2_3"),
    ("반신 근접", "waist-up close portrait, face and gear details, rim light, dark background", "PORTRAIT_3_4"),
    ("장면 속", "in-scene, seen from isometric 45-degree game camera, lit by its own light source", "LANDSCAPE_16_9"),
]
CREA_SHOTS = [
    ("전신", "full body creature concept, three-quarter view, dark background, clear silhouette", "LANDSCAPE_4_3"),
    ("쿼터뷰 전투", "seen from isometric 45-degree game camera, small hero for scale, readable silhouette", "LANDSCAPE_16_9"),
    ("세부", "close-up of the head and the glowing rune core weak point, texture detail", "LANDSCAPE_4_3"),
]
OBJ_SHOTS = [
    ("단독", "single object isolated, seen from 45-degree above, lying on dark stone floor, soft rim light", "SQUARE_1_1"),
    ("자리", "the same object small in the foreground on the ground, isometric 45-degree game view, simple dark surroundings", "LANDSCAPE_4_3"),
]
OBJ13 = [
    ("단독", "exactly one object centered on a plain dark charcoal background, three-quarter view from slightly above, soft rim light, fine glowing rune details", "SQUARE_1_1"),
    ("자리", "the same object small in the foreground on the ground, isometric 45-degree game view, simple dark surroundings", "LANDSCAPE_4_3"),
]
MAT_SHOTS = [
    ("재질 정사각", "orthographic flat texture swatch of this surface filling the entire frame edge to edge, seen straight from above, even lighting", "SQUARE_1_1"),
    ("재질 쓰임", "the material used on a wall and floor corner, isometric game view, lit by a lamp", "LANDSCAPE_4_3"),
]
LIGHTS = {
    "황혼": "dim diffuse grey ambient light under ash clouds",
    "등불": "warm amber rune lantern light pools in darkness",
    "발광": "natural rune bioluminescence",
    "도관": "pale gold-white light from ancient conduits",
    "틈빛": "a narrow pale beam falling through a crack in the rock ceiling far above",
    "불": "flickering firelight and embers",
}

OBJ_NOW = "rough handmade survivor craft of dark wood, hide, rope and salvaged riveted pale metal plates, worn and ash-stained"
BLD_NOW = "small rough survivor building of stacked black stone slabs, ash brick and riveted pale metal plates, low flat roof, simple heavy shapes"
PROP_BASE = "dark semi-realistic painterly game asset concept art for an original dark fantasy action RPG, desaturated grey tones, strong color only from glowing light, highly detailed"
FIXES = [
 ("tall slender rune-lantern towers that cast warm amber circles of light", "tall iron beacon masts burning amber rune fire that cast warm circles of light"),
 ("low flat roofs of riveted pale metal plates", "walls and flat slab tops of riveted pale metal plates"),
 ("rune lantern light pools", "rune lamp light pools"), ("lantern tower", "beacon mast"), ("lamp towers", "beacon masts"), ("lamp tower", "beacon mast"),
 ("lens glass domes", "lens glass panels"), ("lens domes", "lens panels"), ("glass domes", "glass panels"), (" domes", " slabs"), ("dome", "slab"),
 ("lantern", "lamp"), ("Lantern", "Lamp"), (", speaks, organized", ", armed and hostile"),
]
FIXES6 = [
 ("dark weathered timber, ", ""), ("timber", "bone poles"), ("taverns", "drinking tents"), ("tavern", "drinking tent"),
 ("inn interior with hearth and travelers", "travelers rest tent with a fire pit and travelers"),
 ("houses", "stone huts"), ("house", "stone hut"), ("windows", "slits"), ("window", "slit"), ("halls", "chambers"), ("hall", "chamber"),
 ("villages", "settlements"), ("village", "settlement"), ("streets", "lanes"), ("street", "lane"), ("farmstead", "farm huts"),
 ("castle", "stone ring fort"), ("fortress", "stone ring fort"), ("palace", "great stone ring"), ("watch post", "lookout platform"),
]
items = []
def add(cat, sub, ko, desc, shots, style, lights=None, extra=""):
    lights = lights or [None]
    for (sname, stext, ar) in shots:
        for lk in lights:
            ltxt = LIGHTS[lk] if lk else ""
            if cat.startswith("14"):
                p = ", ".join(x for x in [desc, stext, "photographic PBR texture scan, dark muted grey tones, high detail", extra] if x)
            elif cat.startswith("16"):
                p = ", ".join(x for x in [desc, extra] if x)
            elif cat.startswith("12") or cat.startswith("13"):
                p = ", ".join(x for x in [desc, stext, ltxt, PROP_BASE, style, extra] if x)
            else:
                p = ", ".join(x for x in [desc, stext, ltxt, BASE, style, extra] if x)
            if cat[:2] in ("00","01","02","03","09","13","15","16","17"):
                for x, y in FIXES: p = p.replace(x, y)
            if cat[:2] in ("00","01","02","03"):
                for x, y in FIXES6: p = p.replace(x, y)
                if cat[:2] in ("01","02"):
                    p = ("conical dry-stone huts and steep triangular hide tents with straight edges, ring walls of stacked black slabs, "
                         "wide flat grey plain under low grey cloud, full-bleed single image edge to edge, " + p)
                elif cat[:2] == "03":  # v9: 움막·천막 → 사람 사는 나라의 제대로 된 성읍(12-22 기준)
                    p = ("dense thriving permanent town of a living post-darkfall kingdom, terraced multi-level stone buildings stacked up a slope, "
                         "built from massive reused blocks of seamless black ancient stone and pale alloy panels, flat slab tops and stepped terraces, "
                         "narrow lanes busy with crowds of people, many small warm amber fires and smoke, " + p)
                else:
                    p = "nomadic stone-and-hide survivor architecture of low heavy stone huts, hide tents, stone rings and stacked black slabs, " + p
            if cat[:2] == "06":  # v9: 분홍 네온 → 탁하고 어두운 뒤틀림
                p = p.replace("murky magenta-violet crystal growths", "sparse murky grey-violet crystal growths with only a faint dim inner glow, mostly dark ash and black stone, deep shadow")
            if cat[:2] in ("09","10","11") and "weapon" not in desc:  # v9: 미형(로아식 게임 캐릭터 얼굴)
                old_age = re.search(r"\b(old|elder|elderly)\b", desc) is not None
                face = ("refined attractive idealized face, dignified graceful elder features" if old_age else
                        "refined attractive idealized face, handsome or beautiful youthful features, smooth skin, symmetrical")
                p = p.replace(", " + BASE, ", " + face + " like a premium AAA MMORPG character portrait, " + BASE, 1)
            items.append(dict(cat=cat, sub=sub, ko=f"{ko} · {sname}" + (f" · {lk}" if lk else ""),
                              prompt=p, negative=NEG, ar=ar))

# =========================================================
# 0. 시대 양식 정의 시트 (중세 아님을 못 박는 기준 그림)
# =========================================================
era = [
 ("지금 사람 건축 양식 시트", "a post-darkfall settlement street showing its architecture: houses, lamp towers, walls, gates, roofs made of reused ancient alloy plates"),
 ("지금 사람 옷차림 시트", "a group of post-darkfall commoners, wanderers, lamp keepers, miners: layered hooded mantles, wrapped cloth, lamp harnesses, dust veils, scavenged alloy plates"),
 ("지금 사람 물건 양식 시트", "a cluttered workbench of everyday objects: lamps, cookware, tools, carts, all mixing rough handmade wood and hide with salvaged ancient alloy pieces"),
 ("문양 시트", "a carved wall showing ornaments and symbols: hollow ring, empty circle, lantern flame, rune vessel, carved on stone and alloy"),
 ("고대 왕국 양식 시트", "a hall of the ancient rune-engineering civilization: seamless black stone, pale alloy, rune circuitry, conduits, rune engines, ring gates"),
 ("세 시대 단면", "cross-section of the ground showing three eras: post-darkfall timber and brick on top, collapsed kingdoms of later centuries in the middle, immense intact ancient rune-engineering city deep below"),
 ("빛 넷 시트", "one wide landscape showing four light sources together: ashen sky remnant light, warm human fire and rune lanterns, natural rune bioluminescence, pale gold ancient conduit light"),
 ("룬 세 상태 시트", "three runes side by side on a stone slab: living light rune glowing, extinguished grey carved rune, twisted rune with murky violet crystal growth"),
 ("룬 계열 시트", "six carved glyphs in a row on a dark stone wall: ember amber, frost cyan, shadow violet, storm blue-white, verdant teal, arcane pale gold, each as a carved glowing glyph on dark stone"),
 ("작은 왕국 셋 깃발·표식", "emblems and banners of three small post-darkfall kingdoms: grey frost bastion realm, nomadic windpath caravan people, lamp academy scholar city; abstract rune and lantern shapes"),
]
for ko, d in era:
    add("00 시대 양식", "기준 시트", ko, d, [("시트", "one establishing scene that shows this style clearly", "LANDSCAPE_16_9"),
                                          ("시트 B", "a second scene from another angle, isometric 45-degree game view", "LANDSCAPE_16_9")],
        NOW + "; " + ANCIENT if "고대" in ko or "세 시대" in ko else NOW, lights=["황혼", "등불"])

# =========================================================
# 1. 지상
# =========================================================
surface = {
 "R1 잿빛 들판": [
  ("야영지 둘레 들판", "grey dry grassland with mud roads around a ring-walled survivor camp, scattered salvaged-stone farmsteads"),
  ("버려진 농가", "abandoned farmstead of ash brick and alloy-plate roof, dead terraced fields, broken lamp pole"),
  ("무너진 초소", "collapsed watch post built around a dead lamp tower, rope and timber scaffolds"),
  ("외성 폐허 골목", "narrow ruined alleys of an outer town of a fallen kingdom, round houses with caved-in alloy domes"),
  ("무너진 성벽 둔덕", "grass-covered mounds of a collapsed curved town wall made of reused black stone blocks"),
  ("거대 화로 고원", "hill above the ruined town crowned by a colossal extinguished communal brazier tower, ash slopes"),
  ("가라앉은 마을", "half-sunken village where the ground subsided, roofs tilted, pools of still dark water reflecting lamps"),
  ("사슬 약탈단 목책", "raider palisade of sharpened timber and chained alloy plates, cages, crude rune-lantern towers"),
  ("작은 성소 바닥 꺼짐", "small round lantern hut whose floor collapsed revealing a stairway into the underground"),
  ("성문 터", "ruined gate ring of a fallen town, two broken lamp pylons flanking the road"),
  ("계단식 밭과 수로", "terraced fields with stone irrigation channels, dried and grey, scarecrow-like lamp poles"),
  ("마른 강바닥 다리", "dry riverbed crossed by a bridge made from a single fallen ancient alloy beam"),
  ("길가 순례 등불", "roadside pilgrim lantern cairns along a muddy road disappearing into grey haze"),
  ("잿더미 들판", "field of ash drifts and burned stalks, wind-blown ash, distant lamp lights"),
  ("들 가장자리 죽은 나무", "edge of the plains where ruins end and grey dead trees begin, first faint teal glow between trunks"),
 ],
 "R2 빛 결정 숲": [
  ("이끼 거목", "colossal moss-covered ancient tree whose bark glows with teal and violet rune veins"),
  ("빛 고사리 숲 바닥", "forest floor of luminous ferns and glowing mushrooms, soft teal light, mist"),
  ("결정 군집 공터", "clearing with clusters of teal and violet rune crystals growing from roots"),
  ("쓰러진 거목 다리", "fallen giant tree forming a bridge over a misty ravine, glowing moss"),
  ("사냥꾼 야영 터", "hunters camp of hide tents slung between roots, small amber lantern, trophy racks"),
  ("땅에 박힌 고대 조각", "a huge fragment of ancient pale alloy machinery half-buried in the forest, overgrown with glowing moss"),
  ("봉인된 균열 바위", "a boulder split by a violet glowing crack, sealed with chains and rune stakes"),
  ("뿌리 아래 샘굴 입구", "giant roots lifting the earth to form a cave mouth, water sound, teal light within"),
  ("빛 버섯 덩굴 숲", "hanging vines of bioluminescent mushrooms forming curtains of light"),
  ("안개 낀 숲 오솔길", "narrow path through mist between towering glowing trunks"),
  ("룬 이끼 늪", "shallow swamp with luminous moss islands and reflective black water"),
  ("숲속 버려진 관측탑", "abandoned slender observation tower of the lamp academy wrapped in roots"),
  ("결정에 먹힌 사슴 무리 흔적", "forest glade where animals turned into crystal statues, eerie beauty"),
 ],
 "R3 사슬 황무지": [
  ("광맥 절벽", "towering grey cliffs veined with glowing rune ore seams"),
  ("협곡 바닥 길", "canyon floor road between rock pillars, mine cart rails, dust"),
  ("사슬 성채", "raider fortress built into a cliff with chains, cranes and salvaged alloy plates, cages of slaves"),
  ("노예 우리", "rows of iron and alloy cages under crude lantern light, chain posts"),
  ("광차 레일 길", "mine cart rails winding along a cliff ledge with wooden trestles"),
  ("무너진 룬 광산 갱구", "mine entrance braced with timber in a cliff, pulley winch, rails disappearing into darkness"),
  ("룬 광석 더미", "heaps of glowing rune ore and crystal dust, sorting tables"),
  ("결정 가루 바닥 분지", "basin floor covered in pale crystal dust that glitters faintly"),
  ("감시대와 사슬 다리", "watch platforms connected by chain bridges across a gorge"),
  ("약탈단 정련 가마", "raider smelting kilns glowing orange, slaves hauling ore"),
  ("바람 깎인 바위 기둥 숲", "forest of wind-carved rock pillars with ancient conduit fragments exposed"),
 ],
 "R4 무너진 나라의 터": [
  ("솔렌 성전 외관", "colossal temple of the lost light of a fallen kingdom built on top of an ancient rune foundation: stepped ring terraces, a central tower crowned by an empty stone ring"),
  ("성전 본당 내부", "interior of the temple of the lost light: radial nave around a central empty ring altar, alloy ribs, broken lens windows"),
  ("성전 종탑 꼭대기", "top of the temple bell tower with a giant resonant alloy bell, view over ruined city"),
  ("성전 하층 납골 회랑", "grid of low round ossuary corridors beneath the temple with niches"),
  ("고대 룬 기단", "beneath the temple: ancient golden circuit floor around a giant dormant circular rune engine"),
  ("성채 도시 폐허", "large ruined walled city of a fallen kingdom, concentric ring walls, broken lamp towers"),
  ("꺼진 등탑 거리", "street of extinguished lamp towers, cold and grey"),
  ("고대 유적 발굴지", "excavation pit with timber scaffolds revealing a golden ancient doorframe"),
  ("잿빛 왕관 점령 거리", "street occupied by a militant faction, banners of a grey crown, tents and barricades"),
  ("무너진 거대 성탑", "colossal toppled tower lying across the city"),
  ("순례자 등불 제단", "small pilgrim lantern altars at crossroads with offerings"),
 ],
 "그 밖 지상 지역": [
  ("서리 고원 성채령", "snowy highland bastion realm: terraced bastions of black stone with alloy ribs, wall lamps glowing"),
  ("계단 도시 등불 학원", "hillside stepped city of the lamp academy, dozens of slender lamp towers in violet and gold, lens glass domes"),
  ("바람길 유랑 상단", "nomadic caravan of the windpath people: wheeled houses with kite sails, wind-chime lantern poles, moving across grey plains"),
  ("결정 황무지", "badlands of grey rock where rune crystal veins break the surface"),
  ("잿빛 평원 등불 마을", "small lantern village alone in endless grey grassland, warm circle of light"),
  ("등불이 꺼진 마을", "village whose lantern went out, swallowed by darkness, empty"),
  ("왕국 연합 옛 방벽", "remains of a vast defensive wall built by the united kingdoms against creatures from the great abyss"),
  ("떠도는 시장 터", "crossroads market of the wanderers under strings of lanterns"),
  ("재의 해안", "grey ash shoreline with still dark sea, stranded hulls of ancient alloy"),
  ("룬 바람 협곡", "canyon where wind carries glowing rune dust"),
 ],
}
for region, lst in surface.items():
    for ko, d in lst:
        add("01 지상", region, f"{region} · {ko}", d, ENV_SHOTS, NOW + ("; " + ANCIENT if "고대" in d or "ancient" in d else ""),
            lights=["황혼", "등불"] if "R2" not in region else ["발광", "황혼"])

# =========================================================
# 2. 잿불 야영지
# =========================================================
camp = [
 ("전경", "the ember camp: a survivor stronghold built inside the ring of an old fortress site, reused black stone and alloy plate walls, giant rune torch at the center"),
 ("룬 횃불", "colossal central rune torch: a tall alloy-ribbed brazier tower holding an amber rune flame, offerings around"),
 ("모닥불 둘레", "small campfire circle where three wanderers sit, long shadows, warm light"),
 ("대장간", "forge built from an ancient alloy furnace shell, molten metal glow, anvils of black stone"),
 ("기록실", "record room: cramped low room with shelves of rubbings of extinguished runes, decoding tables"),
 ("행상인 천막", "masked trader's tent of layered patched cloth with strange abyss goods, chimes"),
 ("순례자의 문", "pilgrims gate: a heavy round stone ring standing on the ground, leading toward the depths, cold wind"),
 ("숙소", "sleeping quarters built into the old wall, hammocks, small lamps"),
 ("외벽과 망루", "camp outer wall of stacked salvaged stone and alloy plates, round watchtowers with lamps"),
 ("동문", "east gate of the camp, heavy stone gatehouse ring"),
 ("북문", "north gate with a lantern watch tower"),
 ("남쪽 쪽문", "low gap in the wall guarded by two lanterns"),
 ("룬 귀환문", "rune return gate: a ring of carved stones that lights up when travelers return"),
 ("짐승 우리·노새", "stable with grey mules and crows on the roof"),
 ("물 긷는 곳", "well and cistern with still reflective water"),
 ("공동 부엌", "communal kitchen with big pots over embers"),
 ("어둠의 가장자리", "edge of the light circle where black mist presses in and eyes glint"),
 ("야영지 성장 1단계", "camp at its first stage: a dying fire, few people"),
 ("야영지 성장 3단계", "camp at middle stage: streets of embers, more buildings revealed by expanded light"),
 ("야영지 성장 5단계", "camp at final stage: village awaiting dawn, many lanterns, hope"),
 ("캐릭터 선택 장면", "wide view of a small campfire in the center with three wanderers around it, character selection scene"),
 ("훈련장", "training yard with wooden dummies and practice rune targets"),
 ("약초·치유소", "healer's corner with dried glowing herbs and lamps"),
 ("작업장 골목", "workshop alley of crafters fixing salvaged alloy"),
]
for ko, d in camp:
    add("02 야영지", "잿불 야영지", ko, d, ENV_SHOTS, NOW, lights=["등불", "불"])

# =========================================================
# 3. 마을·도시·거점
# =========================================================
towns = [
 ("등불 마을 광장", "village square around a lantern tower"),
 ("잔광 도시 (지하 거점)", "afterglow city: a survivor city built inside an underground cavern, terraces clinging to ancient walls, rope lifts, thousands of small lamps"),
 ("매달린 도시", "city hanging from the ceiling of a vast cavern on chains and alloy beams"),
 ("광부 쉼터", "miners shelter dug into a mine side chamber"),
 ("무덤지기 마을", "village of tomb keepers among giant tombs"),
 ("떠도는 행상단 야영", "camp of a wandering trader caravan"),
 ("성채령 시가지", "streets inside the frost bastion realm"),
 ("학원 도시 거리", "streets of the lamp academy city with lens shops and lamp workshops"),
 ("바람길 이동 마을", "moving village of the windpath people at rest"),
 ("시장 거리", "market street under lantern strings"),
 ("여관", "inn interior with hearth and travelers"),
 ("선술집", "tavern of rune wanderers"),
 ("빈민가", "poor district of patched shacks"),
 ("부유층 저택 구역", "wealthy district where houses use whole ancient alloy panels"),
 ("공방 거리", "craft district"),
 ("등불 공장", "factory where people refill rune lanterns"),
 ("룬 해독소", "rune decoding house"),
 ("병영", "militia barracks"),
 ("감옥", "prison"),
 ("묘지", "graveyard of the present era with lantern grave markers"),
 ("항구 (재의 바다)", "harbor on the ash sea with alloy-hulled boats"),
 ("다리 마을", "village built on a giant ancient bridge"),
 ("우물 마을", "village around a deep well into the underground"),
 ("농경 마을", "farming hamlet with fungus farms under lamps"),
 ("버섯 농장 동굴", "underground fungus farm lit by lamps"),
]
for ko, d in towns:
    add("03 마을·도시", "마을·도시", ko, d, ENV_SHOTS, NOW, lights=["등불", "황혼"])

# =========================================================
# 4. 왕궁 (지금의 작은 왕국 궁 + 고대 왕궁)
# =========================================================
palace_now = [
 ("성채령 왕의 홀", "throne hall of the frost bastion realm: austere black stone, ring of wall lamps, fur, alloy throne made from an ancient part"),
 ("학원 수장의 등불 전당", "hall of the lamp academy's head: hundreds of lamps, lens domes, star-like"),
 ("바람길 족장 천막궁", "great tent palace of the windpath chief, layered sails"),
 ("잿빛 왕관 찬탈궁", "palace seized by the grey crown faction, banners, prisoners"),
 ("무너진 나라 왕궁 폐허", "ruined palace of a fallen post-darkfall kingdom"),
 ("왕궁 알현실", "audience chamber"),
 ("왕궁 보물고", "treasury with ancient relics on display"),
 ("왕궁 정원", "palace garden of glowing plants under lamps"),
 ("왕궁 성벽 위 길", "walkway on top of palace walls"),
 ("왕의 침소", "royal bedchamber"),
]
palace_old = [
 ("고대 왕좌의 홀", "ancient throne hall: precise geometric hall of seamless black stone and pale alloy, floating rune core above the throne"),
 ("모래 왕궁", "buried sand palace of the ancient sand kingdom, gold alloy, sand pouring through ceiling cracks"),
 ("서리 왕국 얼음 궁", "frozen palace of the ancient frost kingdom encased in ice"),
 ("무덤 왕국 왕실 묘궁", "royal tomb palace of the ancient tomb kingdom"),
 ("탑의 학파 의식탑", "ritual tower of the ancient tower school where the great light was bound"),
 ("고대 궁 회랑", "ancient palace corridor with conduits"),
 ("고대 궁 금고 문", "ancient vault door with rotating rune rings"),
 ("고대 궁 공중 정원", "ancient hanging garden now dead and crystallized"),
 ("고대 궁 관측실", "ancient observatory with giant lens rings"),
 ("고대 궁 기관실", "engine room powering the palace"),
]
for ko, d in palace_now:
    add("04 왕궁", "지금 왕국", ko, d, ENV_SHOTS, NOW, lights=["등불", "불"])
for ko, d in palace_old:
    add("04 왕궁", "고대 왕궁", ko, d, ENV_SHOTS, ANCIENT, lights=["도관", "틈빛"])

# =========================================================
# 5. 지하
# =========================================================
under = {
 "얕은 지하 필드": [
  ("꺼진 들판 밑", "vast shallow underground beneath the plains: natural caves, a sunken village, roots hanging from above, grass and small trees growing in light shafts"),
  ("묻힌 마을", "buried village under earth, streets intact, lit by lamps of later scavengers"),
  ("자연 동굴 풀밭", "natural cave meadow under a skylight crack, grass and a small tree"),
  ("지하 강", "underground river with stone banks and hanging roots"),
  ("시대 단면 벽", "cave wall showing layers: earth and roots, later kingdom brick, ancient black stone and alloy at the bottom"),
  ("고대 벽에 매달린 발판", "rough human wooden scaffolds, ropes, tents and ember fires hanging on a flawless colossal ancient wall"),
  ("지하 거점 등불", "small underground outpost with lamps"),
 ],
 "잊힌 지하 묘소": [
  ("격자 납골 회랑", "grid of narrow ossuary corridors with niches, built over an ancient tomb district"),
  ("가족 묘실", "family tomb chamber"),
  ("문지기 묘", "central chamber of the tomb guardian"),
  ("무너진 납골 우물", "collapsed ossuary well"),
  ("바닥 틈 아래 왕실 묘역 불빛", "a crack in the floor revealing distant golden lights of a royal necropolis far below"),
 ],
 "뿌리 아래 샘굴": [
  ("물길 굴", "winding cave along a water channel with root pillars"),
  ("빛 버섯 굴", "cave of glowing mushrooms"),
  ("고인 샘", "still spring reflecting teal light"),
  ("사냥꾼 은신처", "abandoned hunters hideout in a cave"),
 ],
 "무너진 룬 광산": [
  ("3층 갱도", "three levels of mine tunnels linked by lift baskets and ladders"),
  ("노천 채굴 구덩이", "spiral open pit mine descending"),
  ("고대 도관을 파먹은 갱도", "mine tunnel that dug into an ancient glowing conduit"),
  ("광맥 막장", "mine face with glowing rune ore"),
  ("감독관의 방", "overseer's room with ledgers and whips"),
 ],
 "가라앉은 룬 공방": [
  ("원석 창고", "ancient raw ore storage"),
  ("정제로", "ancient refining furnace"),
  ("각인실", "ancient engraving hall with a giant plate for carving runes"),
  ("조립장", "assembly hall with rows of guardian machine frames"),
  ("시험장", "ancient testing arena"),
  ("감독 회랑", "upper observation gallery over the workshop"),
 ],
 "대공동": [
  ("묻힌 외곽 도시", "vast cavern with a buried outer city of the ancient kingdom"),
  ("고대 룬 기관 홀", "colossal ancient rune engine hall with machinery taller than towers, partly awake"),
  ("거상 공장", "ancient colossus factory with conveyor lines and a giant pit"),
  ("잠긴 수로", "flooded ancient aqueduct grid with sluice gates"),
  ("얼음 갇힌 저수조", "frozen reservoir with ice pillars"),
  ("꺼진 빛 교단 성소", "spiral sanctuary of the extinguished light cult"),
  ("외곽 요새", "concentric fortress in the cavern"),
  ("무너진 왕실 묘역", "stepped royal necropolis with archive stacks"),
  ("대공동 빛기둥", "colossal cavern with a single shaft of sky light"),
 ],
}
for g, lst in under.items():
    anc = g in ("가라앉은 룬 공방", "대공동")
    for ko, d in lst:
        add("05 지하", g, f"{g} · {ko}", d, ENV_SHOTS, (ANCIENT if anc else NOW + "; " + ANCIENT),
            lights=(["도관", "틈빛"] if anc else ["등불", "틈빛"]))

# =========================================================
# 6. 작은 심연 4
# =========================================================
rift = {
 "속삭이는 균열(그림자)": ["figure-eight looping paths in darkness with islands of light", "room turned upside down with ceiling debris on the floor", "pools of living shadow", "echo chamber where shadows lag behind", "rest spot at the crossing of two loops"],
 "결정 균열(서리)": ["crystal islands floating over a void linked by growing crystal bridges", "frozen ancient fragments on islands", "crystal nest", "crystal forest island", "a crumbling bridge of crystal"],
 "잿불 삼킨 균열(잿불)": ["a violet fire river flowing in an S curve between banks", "cooled lava islands", "swallowed furnace ruins", "ash desert", "rock bridge over the fire river"],
 "울리는 균열(번개)": ["spiral path down a colossal vertical shaft", "lightning-struck ancient fragments", "devourer nest", "resonating pillar chamber", "sealed descent to the great abyss glowing gold and red below"],
}
for g, lst in rift.items():
    for i, d in enumerate(lst):
        add("06 작은 심연", g, f"{g} · {i+1}", "small abyss rift: " + d, ENV_SHOTS, TWIST + "; " + ANCIENT,
            lights=["발광", "도관"])

# =========================================================
# 7. 대심연
# =========================================================
great = {
 "고대 수도(지층2)": ["immense buried capital city under a rock sky, bridges and towers", "golden palace with sand pouring", "avenues of fallen colossi", "conduit city where glowing pipes run like rivers", "rune engine district", "sealed vault quarter"],
 "거인의 나라(지층3)": ["giant city trapped in ice", "stepped giant tombs, pyramid necropolis", "frozen giant bodies", "ice crevasse with teal reflection"],
 "심연의 핵(지층4)": ["the place where the sun is embedded, molten gold light", "ritual site of the tower school with chains", "lava fissures and broken rune towers", "the fallen sun core"],
 "이름 없는 지층": ["buried ecosystem: fungus forest", "crystal coral lake", "remains of a titanic creature", "mixed fragments of many eras floating", "landscape changed by twisted runes", "underground lake of light"],
 "대심연 가장자리": ["edge of the great abyss: an endless chasm of collapsed continent layers", "descent stairs carved down the chasm", "first glimpse of the great abyss from a sealed descent"],
}
for g, lst in great.items():
    for i, d in enumerate(lst):
        add("07 대심연", g, f"{g} · {i+1}", "the great abyss: " + d, ENV_SHOTS, ANCIENT + "; " + TWIST,
            lights=["도관", "발광"] if "핵" not in g else ["불", "도관"])

# =========================================================
# 8. 크리처 (몸 틀 × 변형 단계 × 룬 계열)
# =========================================================
bodies = {
 "밤짐승": ["grey long-legged night hound", "large-eyed night stalker cat", "ash-furred wolf", "night crow flock", "pale long-necked grazer", "burrowing ash mole", "night boar", "giant moth", "silent owl beast", "scavenger hyena"],
 "룬 짐승": ["rune wolf with crystal spine", "crystal crow", "rune scorpion", "venom wasp", "sand leaper insect", "frost wolf", "horned reindeer", "abyss bat", "lava lizard", "rune boar", "cave spider", "glowing deer", "rune bear", "stone-backed tortoise", "eel of underground rivers"],
 "룬 감염자": ["hungry pilgrim", "miner husk", "infected soldier of a fallen kingdom", "rune priest", "shrouded tomb dead", "frost-furred dead", "gold-adorned sand dead", "tower school robed husk", "infected villager", "infected child-sized ghoul"],
 "룬 잔해": ["resonator (explodes)", "ember golem", "rune devourer with vortex mouth", "shadow vine", "floating crystal cluster", "ash wraith", "stone shard swarm", "lantern mimic"],
 "식물·균류": ["walking glowing tree", "spore fungus colony creature", "strangling glow vine", "crystal flower trap", "moss crawler", "root serpent"],
 "고대 기계": ["ancient guardian sentry machine", "conduit crawler", "ring drone", "alloy colossus fragment walker", "vault warden", "engine spider", "repair automaton gone wrong"],
 "인간형 부족": ["pale tribe hunter", "pale tribe shaman", "pale tribe spear thrower", "consumed knight of the capital (alloy fused)", "tomb watcher with stone slab shield"],
}
stages = [("감염", "stage one: one glowing rune embedded, skin around it cracked like ash"),
          ("결정화", "stage two: rune crystals grow along the bones, asymmetric limbs, extra eyes"),
          ("잠식", "stage three: twisted runes cover more than half the body, fused with stone or armor, faceless")]
for g, lst in bodies.items():
    for b in lst:
        if g == "밤짐승":
            add("08 크리처", g, f"{g} · {b}", f"eerie gaunt night-adapted {b} with elongated limbs, ash-grey matted fur and huge pale reflective eyes, unsettling predator of a lightless world", CREA_SHOTS, "", lights=["황혼"])
            continue
        fams = random.sample(list(RUNE_FAM), 3)
        for sk, sd in stages:
            for f in fams:
                add("08 크리처", g, f"{g} · {b} · {sk} · {f}", f"abyss-twisted monster, a {b}: {sd}, jagged glowing rune crystals erupting from its body, {RUNE_FAM[f]}, one bright glowing weak point",
                    CREA_SHOTS[:2], TWIST)

# 네임드·보스
bosses = [
 ("묘지의 군주 바르곤", "lord of the graves, colossal undead king in burial shroud and ancient alloy crown, grieving"),
 ("모래 여제 세티라", "sand empress who embedded runes into her body to become a sun herself, gold alloy, blazing core"),
 ("서리 거인 흐룬", "frost giant larger than the screen, only partly visible, ice prison"),
 ("심연의 군주 모르가스", "abyss sovereign holding a fragment of the sun, tower school regalia, terrifying"),
 ("지층 포식자", "titanic worm eating through strata, ancient building fragments embedded in its body"),
 ("걷는 성전", "a ruined stepped ring temple fused with rune crystals walking as a colossus, windows glowing as weak points"),
 ("탐식 군체의 어미", "mother of the devourer swarm, many vortex mouths, birthing young"),
 ("잠식된 영주", "consumed lord commanding fused knights"),
 ("기단의 수호자", "ancient guardian machine of the rune foundation"),
 ("잿빛 왕 오슬란", "the grey king, human warlord of the grey crown faction on a bell tower"),
 ("굶주린 순례자 엘다", "named infected pilgrim reaching for light"),
 ("흰 이빨 바르크", "white-fanged named rune beast"),
 ("울음 공명체", "wailing resonator, incomplete crystal being"),
 ("탑의 서기 이온", "scribe of the tower, infected scholar"),
 ("균열 수호자 · 그림자", "guardian of the shadow rift"),
 ("균열 수호자 · 서리", "guardian of the crystal rift"),
 ("균열 수호자 · 잿불", "guardian of the ember-swallowing rift"),
 ("균열 수호자 · 번개", "guardian of the resonating rift"),
 ("거상 공장장", "colossus factory master machine"),
 ("수로의 포식자", "predator of the flooded aqueduct"),
 ("꺼진 빛 교주", "high priest of the extinguished light cult"),
 ("사슬 약탈단 두목", "chain raider boss controlling a rune-collared beast"),
]
for ko, d in bosses:
    add("08 크리처", "네임드·보스", ko, d + ", boss scale with small hero for scale",
        [("보스 전경", "wide boss arena shot from isometric 45-degree camera, tiny hero, body merged with terrain", "LANDSCAPE_16_9"),
         ("보스 초상", "dramatic boss key art", "PORTRAIT_2_3"),
         ("보스 세부", "close view of the boss glowing weak point mid-attack, ground telegraph glow", "LANDSCAPE_16_9")],
        TWIST + "; " + ANCIENT, lights=["도관", "불", "발광"])

# =========================================================
# 9. 사람 적 조직
# =========================================================
factions = {
 "사슬 약탈단": ["raider with rune slave collar whip", "beast handler controlling a creature with a rune collar", "chain thrower", "raider archer on watchtower", "raider brute", "slaver captain"],
 "잿빛 왕관": ["grey crown spearman", "grey crown shield bearer", "grey crown crossbowman", "grey crown standard bearer", "bell ringer dead"],
 "꺼진 빛 교단": ["cult acolyte with extinguished lantern", "cult sacrificer", "cult high priest", "cult chanter with violet light", "cult fanatic"],
 "룬에 물든 악인": ["rune-maddened bandit", "rune addict", "corrupted mayor of a tiny self-made kingdom", "rune hunter mercenary"],
}
for g, lst in factions.items():
    for b in lst:
        add("09 사람 적", g, f"{g} · {b}", b + ", human enemy of the post-darkfall era, speaks, organized", CHAR_SHOTS, NOW, lights=["등불", "불"])

# =========================================================
# 10. 직업(클래스) 3 × 남녀 × 장비 단계
# =========================================================
classes = {
 "파수꾼": "watcher from the grey frost bastion realm, burns runes to protect, heavy two-handed greatsword held with both hands, rune vessel on the blade",
 "길잡이": "pathfinder from the windpath kingdom, lights the way and hunts, bow and lantern, light agile gear",
 "점등사": "lamplighter from the lamp academy, reads and engraves runes, staff with a rune lantern cage, scroll case",
}
tiers = [("방랑자 차림", "worn wanderer clothing, patched layers, scavenged parts, survival look"),
         ("중간 장비", "better gear with a few salvaged ancient alloy plates and glowing grooves"),
         ("고대 장비", "late game: ancient rune-engineered alloy armor pieces glowing softly, still layered over wanderer clothes")]
for c, cd in classes.items():
    for sex in ["남", "여"]:
        sx = "man" if sex == "남" else "woman"
        for tk, td in tiers:
            add("10 직업", c, f"{c} · {sex} · {tk}", f"{cd}, a {sx} in their 20s or 30s, {td}, earthy undyed colors",
                CHAR_SHOTS, NOW, lights=["등불", "황혼"])
        for pose in ["idle breathing", "basic attack swing", "skill casting with rune light", "dash", "sitting at campfire", "hit reaction"]:
            add("10 직업", c, f"{c} · {sex} · 동작 {pose}", f"{cd}, a {sx}, action pose: {pose}, motion study",
                [("동작", "single dynamic full body pose, dark background", "LANDSCAPE_4_3")], NOW)
    add("10 직업", c, f"{c} · 무기 시트", f"a weapon for {cd}: several variants from wanderer to ancient tier, rune vessel visible",
        OBJ_SHOTS, NOW + "; " + ANCIENT)

# =========================================================
# 11. NPC (상호작용 + 배경)
# =========================================================
npc_main = [
 ("횃불지기 세라", "keeper of the rune torch, calm woman, soot-marked mantle"),
 ("대장장이 두르간", "blacksmith, burly, both arms intact, leather apron with alloy plates"),
 ("기록실 해독가", "decoder of runes, ink-stained, magnifying lens of ancient glass"),
 ("가면 행상인", "masked trader with bells and abyss goods"),
 ("광부 토르", "miner survivor"), ("미라", "female survivor scout"), ("얼음 아이", "child survivor wrapped in furs"), ("카스", "wandering mercenary"),
 ("노인 이야기꾼", "old storyteller"), ("약초꾼", "herbalist"), ("등불 수리공", "lantern repairer"), ("짐꾼", "porter"),
 ("잔광 도시 시장", "mayor of the afterglow city"), ("학원 사절", "envoy of the lamp academy"), ("성채령 전령", "messenger of the bastion realm"), ("바람길 상단장", "caravan master"),
]
npc_bg = ["villager carrying water", "children playing near lamp", "mother with baby", "old woman spinning cloth", "lamp lighter climbing pole",
          "guard on wall", "fisherman on ash sea", "farmer with fungus basket", "beggar", "pilgrim", "musician with string instrument",
          "cook at pot", "laundress", "drunk wanderer", "refugee family", "healer tending wounded", "scribe", "carpenter", "mason fitting alloy plate",
          "rope maker", "goat herder", "crow keeper", "gravedigger", "night watchman", "freed slave"]
for ko, d in npc_main:
    add("11 NPC", "상호작용 NPC", ko, d + ", post-darkfall era person, interactable character", CHAR_SHOTS, NOW, lights=["등불"])
for d in npc_bg:
    add("11 NPC", "배경 NPC", d, d + ", background villager of the post-darkfall era", CHAR_SHOTS[:2] + [CHAR_SHOTS[3]], NOW, lights=["등불", "황혼"])

# =========================================================
# 12. 건물·구조물 (종류 × 지역 양식)
# =========================================================
btypes = ["round dwelling", "two-story house", "lamp tower", "watchtower", "gatehouse", "wall segment", "storehouse", "lantern hut", "workshop",
          "bridge", "well house", "stable", "market stall", "tent", "ruined house", "stairway", "gate frame", "fence and palisade"]
bstyles = {
 "잿불 야영지": NOW, "잿빛 들판 폐허": NOW + ", ruined and ash-covered", "성채령": NOW + ", frost highland, black stone and alloy ribs, snow",
 "등불 학원": NOW + ", slender lamp towers and lens glass, violet and gold lamps", "바람길": NOW + ", portable, sails, wind chimes, hide",
 "사슬 약탈단": NOW + ", crude, chains, cages, sharpened timber", "지하 거점": NOW + ", built against cave walls on scaffolds",
}
for (sk, st), b in itertools.product(bstyles.items(), btypes):
    add("12 건물", sk, f"{sk} · {b}", f"one single {b} standing alone, {BLD_NOW}", OBJ_SHOTS, st.replace(NOW, ""))
ancient_struct = ["conduit pylon", "rune ring gate", "seamless black stone wall section", "alloy colossus remains", "sealed vault", "rune engine core",
                  "floating rune core", "ancient stair", "ancient lift shaft", "ancient bridge", "guardian machine frame", "circuit floor plate",
                  "lens tower", "broken aqueduct", "observatory dome"]
for b in ancient_struct:
    for state in ["intact", "broken", "overgrown and taken over by humans"]:
        add("12 건물", "고대 구조물", f"고대 · {b} · {state}", f"ancient {b}, {state}", OBJ_SHOTS, ANCIENT, lights=["도관"])

# =========================================================
# 13. 물건·소품·상호작용
# =========================================================
props = ["rune lantern", "street lamp", "brazier", "campfire", "cooking pot", "cart", "barrel", "crate", "sack", "rope coil", "ladder",
         "pickaxe pile", "mine cart", "lift basket and pulley", "lever", "sluice gate wheel", "bell", "altar", "offering bowl", "grave marker",
         "coffin", "ossuary niche", "candle cluster", "book stack and scrolls", "rune rubbing", "map table", "anvil", "grindstone", "loom",
         "weapon rack", "training dummy", "cage", "chain post", "banner", "tent", "bedroll", "fungus basket", "water jar", "bone pile",
         "stone stele with extinguished rune", "rune seal door", "glowing rune shrine", "corpse with pack", "light crystal",
         "rune ore vein", "echo apparition", "vantage point marker"]
chests = ["coffin chest of the tomb", "mine cart loot", "tool chest of the ancient workshop", "offering box of the temple", "hunter's pack",
          "raider loot crate", "pack frozen in ice", "pack consumed by crystal"]
for p in props:
    for era_k, st in [("지금", NOW), ("고대", ANCIENT)]:
        add("13 물건", era_k, f"{era_k} · {p}", f"a single {p}, one small prop object only, " + (OBJ_NOW if era_k == "지금" else "ancient pale alloy and black stone with glowing rune grooves"), OBJ13, "", lights=["등불"] if era_k == "지금" else ["도관"])
for c in chests:
    add("13 물건", "보물 그릇", c, f"a single {c}, one treasure container prop only, {OBJ_NOW}", OBJ13, "", lights=["등불", "발광"])
weapons = ["greatsword", "bow", "heavy crossbow", "staff with lantern cage", "spellbook", "orb", "axe", "spear", "dagger", "shield (round alloy disc)", "gauntlet", "hammer"]
for w in weapons:
    for tk in ["wanderer crude", "salvaged alloy", "ancient rune-engineered", "kingdom set: frost bastion", "kingdom set: lamp academy", "kingdom set: windpath"]:
        add("13 물건", "무기", f"무기 · {w} · {tk}", f"{w}, {tk} version, with a rune vessel socket", [OBJ13[0]], NOW + "; " + ANCIENT)
for f, fd in RUNE_FAM.items():
    for s in ["light rune on altar", "extinguished rune stone", "twisted rune growth", "rune vessel filled", "rune shard drop on ground"]:
        add("13 물건", "룬", f"룬 · {f} · {s}", f"{s}, {fd}", OBJ13, ANCIENT)

# =========================================================
# 14. 바닥·벽 재질
# =========================================================
mats = ["packed mud road", "ash drift ground", "cracked flagstones of reused black stone", "alloy plate floor", "ancient circuit floor",
        "grass and moss ground", "glowing moss ground", "crystal dust ground", "gravel and rubble", "wet cave rock", "ice floor",
        "ash brick wall", "lime plaster wall", "timber plank wall", "stacked salvaged stone wall", "seamless ancient black stone wall",
        "conduit wall", "root wall", "ore vein wall", "twisted rune crystal wall", "sand floor of sand palace", "ossuary bone wall",
        "fungus floor", "hide and cloth tent wall", "chain mesh", "lava crust floor", "violet fire scorched ground", "ice wall with frozen shapes"]
for m in mats:
    for v in ["clean", "worn", "damaged"]:
        add("14 바닥·벽", "재질", f"{m} · {v}", f"{m}, {v}", MAT_SHOTS, NOW + "; " + ANCIENT if "ancient" in m or "conduit" in m or "circuit" in m else NOW)

# =========================================================
# 15. 자연
# =========================================================
nature = ["grey dead tree", "ash shrub", "giant moss tree", "glowing fern", "glowing mushroom", "crystal cluster", "boulder", "rock pillar",
          "cliff face", "stalactites", "still pool", "underground waterfall", "river", "swamp", "ash dune", "snow drift", "ice crystal",
          "hanging roots", "vines", "grass patch", "dry reeds", "rune-infused flower", "lichen covered rock", "fallen log", "fungus shelf"]
for n in nature:
    for z in ["surface grey plains", "glowing forest", "underground", "small abyss twisted"]:
        add("15 자연", z, f"{n} · {z}", f"natural element outdoors, a {n}, {z} variant, untouched wilderness", OBJ_SHOTS, TWIST if "abyss" in z else "")

# =========================================================
# 16. 전투·이펙트·화면 분위기
# =========================================================
fx = ["greatsword three-hit combo slam", "whirlwind spin for two seconds", "leap slam", "arrow volley with rune light", "lantern burst",
      "rune engraving trap", "enemy telegraph red circle on ground", "elite enemy aura", "loot drop beam by rarity", "dungeon entrance moment",
      "boss phase change", "rune resonance", "death and return to torch", "level up glow", "skill shower many skills at once"]
for f in fx:
    for fam in RUNE_FAM:
        add("16 전투·이펙트", "스킬·연출", f"{f} · {fam}", f"visual effect concept, glowing magic skill effect only, {f}, {RUNE_FAM[fam]}, bright particles, light trails, sparks and shockwave rings, isolated on pure black background, seen from 45 degrees above, vfx reference",
            [("이펙트", "", "SQUARE_1_1")], "")

# =========================================================
# 17. 기존 5차 시안 보완 (약했던 것)
# =========================================================
redo = [("고대 기관 홀", "ancient rune engine hall, precise machinery"), ("도관 도시", "ancient conduit city"),
        ("쓰러진 거상", "fallen alloy colossus"), ("활", "recurve bow clearly shaped, laid flat"), ("중쇠뇌", "heavy crossbow, laid flat"),
        ("지팡이 새장", "staff with lantern cage head"), ("대장장이 두 팔", "blacksmith with two arms hammering"),
        ("대검 두 손", "warrior holding a greatsword with both hands, single blade"), ("학원 도시 하늘", "lamp academy city under a flat grey ash sky"),
        ("구덩이 가장자리 야영지", "camp at the edge of a pit"), ("스킬 샤워", "dozens of skills at once in quarter view"),
        ("뒤틀린 룬 몬스터 색", "monster with mixed rune states, mixed amber teal and violet, dark background")]
for ko, d in redo:
    add("17 기존 시안 보완", "5차 약점", ko, d, [("A", "", "LANDSCAPE_16_9"), ("B", "alternate composition", "LANDSCAPE_16_9"), ("C", "isometric 45-degree game view", "LANDSCAPE_16_9")],
        NOW + "; " + ANCIENT, lights=["도관", "등불"])

# ---------- 저장 ----------
for i, it in enumerate(items):
    it["id"] = f"C{i+1:05d}"
    it["seed"] = random.randint(1, 2**31 - 1)
os.makedirs(OUT, exist_ok=True)
with open(os.path.join(OUT, "catalog.jsonl"), "w", encoding="utf-8") as f:
    for it in items:
        f.write(json.dumps(it, ensure_ascii=False) + "\n")
with open(os.path.join(OUT, "catalog.csv"), "w", encoding="utf-8-sig", newline="") as f:
    w = csv.writer(f); w.writerow(["id", "분야", "묶음", "이름", "비율", "seed", "prompt"])
    for it in items:
        w.writerow([it["id"], it["cat"], it["sub"], it["ko"], it["ar"], it["seed"], it["prompt"]])
from collections import Counter
cc = Counter(it["cat"] for it in items)
with open(os.path.join(OUT, "counts.md"), "w", encoding="utf-8") as f:
    f.write("| 분야 | 장수 |\n| --- | --- |\n")
    for k in sorted(cc): f.write(f"| {k} | {cc[k]} |\n")
    f.write(f"| **합계** | **{len(items)}** |\n")
print(len(items)); print(sorted(cc.items()))
