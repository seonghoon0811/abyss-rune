# -*- coding: utf-8 -*-
"""장비 그림 부위 × 등급 목록(12-22, 짐 창 다시 — 성훈 님 「낮은 등급은 종류가 적고 높아질수록 종류가 많아지게」).
등급 1 빈 것 = 1종, 2 룬 스민 = 2종, 3 각인된 = 3종, 4 고대 유물 = 3종, 5 왕국 세트 = 2벌. 부위 9(무기 셋: 대검·활·지팡이) × 11 = 99장.
등급이 바탕색이 아니라 생김새로 갈리게:
  1 = 생존자가 옛 합금 판을 주워 두드려 맞춘 것 + 잿물 천, 빛 없음, 단순한 실루엣
  2 = 같은 생존자 손질 + 룬이 스며 금 간 틈에서 약한 잿불 빛
  3 = 고대 = 이음매 없는 검은 돌빛 합금 + 흰빛 합금 테, 가는 빛 홈 한 줄, 45° 깎은 면
  4 = 고대 유물 = 결정 핵, 공중에 뜬 조각, 빛 홈 여러 줄, 실루엣이 크게 다름
  5 = 왕국 세트 = 묻힌 왕국 의장, 같은 무늬로 한 벌, 가장 화려(그래도 금박·보석 박이 중세풍 금지)
SDXL Lightning cfg 1이라 네거티브는 안 먹음 → 긍정문에 금지어(lantern·castle·sheet·board·iron·rivet·leather 등)를 넣지 않음.
쓰는 법: python build_items_grade.py > items_grade.jsonl → run_queue.py items_grade.jsonl out_items_grade --scale 0.75
"""
import json, sys, zlib

STYLE = ("single game inventory item icon, one object only, centered with empty margin, isolated on a plain flat dark charcoal background, "
         "three-quarter view, dark semi-realistic painterly render like a high-end action RPG inventory icon, crisp silhouette, "
         "warm key light from top left and cool rim light from behind, highly detailed surface wear, muted ash grey palette where color comes only from glowing runes")
WORLD = {
    1: "crude survivor-made gear hammered from a salvaged pale grey alloy plate and wrapped ash-dyed cloth, plain and dull, no glow, simple shape",
    2: "survivor-made gear of salvaged pale alloy plates and wrapped cloth, faint amber rune light seeping from thin cracks",
    3: "ancient rune-engineered gear of seamless polished black stone-like alloy with thin pale white alloy trims, chamfered 45 degree edges, one thin glowing rune groove line",
    4: "ancient relic of seamless black alloy and pale white alloy, a glowing crystal core, small segments floating apart held by light, several glowing rune grooves, striking unusual silhouette",
    5: "royal regalia of a buried ancient rune kingdom, seamless black and white alloy with flowing engraved rune patterns lit from within, majestic elegant silhouette, part of a matching set",
}
GLOW = {"ember": "amber ember light", "frost": "pale icy blue light", "storm": "pale teal light", "shade": "soft violet light", "life": "warm white light"}

# 부위마다 등급별 생김새(1:1개, 2:2, 3:3, 4:3, 5:2)
KINDS = {
    "greatsword": {
        1: [("plain heavy two-handed greatsword, straight broad blade cut from an old alloy plate, cloth wrapped long grip", "ember")],
        2: [("two-handed greatsword with a thick back and single sharpened edge, cloth wrapped grip", "ember"),
            ("broad two-handed greatsword with a notched spine and a stepped crossguard of stacked plates", "ember")],
        3: [("two-handed greatsword with a wide black blade, diamond cross-section and a central rune groove", "frost"),
            ("two-handed greatsword with a long tapering black blade and angular swept white alloy guard wings", "storm"),
            ("two-handed greatsword with a hooked black blade tip and a stepped white alloy guard", "ember")],
        4: [("two-handed greatsword whose blade splits into two parallel tines with a beam of light floating between them", "storm"),
            ("two-handed greatsword with a black blade made of separate floating segments held together by light", "frost"),
            ("two-handed greatsword with a crystal blade core visible through cut windows in the black blade", "shade")],
        5: [("royal two-handed greatsword of the buried kingdom, long elegant black blade with flowing white alloy inlay", "life"),
            ("royal two-handed greatsword of the buried kingdom, wide black blade with a crescent white alloy guard and rune crown pommel", "ember")],
    },
    "bow": {
        1: [("plain recurve bow of two salvaged alloy strips bound with cloth", "ember")],
        2: [("recurve bow of layered salvaged alloy strips with a cloth grip", "ember"),
            ("short curved bow with hooked tips and a wrapped grip", "ember")],
        3: [("elegant recurve bow of black alloy limbs with white alloy tips and a glowing string", "frost"),
            ("long bow of black alloy with an angular grip and a rune groove along each limb", "storm"),
            ("double-curved bow of black alloy with sharp chamfered limbs", "ember")],
        4: [("bow whose two limbs float apart from the grip held by light, glowing string", "frost"),
            ("bow with a crystal set in the grip and light streaming along the limbs", "shade"),
            ("bow with wing-like layered black alloy limbs", "storm")],
        5: [("royal bow of the buried kingdom, long sweeping black limbs with white alloy filigree lines", "life"),
            ("royal bow of the buried kingdom, crescent shaped with a rune crown at the grip", "ember")],
    },
    "staff": {
        1: [("plain walking staff of dark wood capped with a salvaged alloy ring", "ember")],
        2: [("staff with a small hanging glass light vessel on a hook", "ember"),
            ("staff topped with a wrapped bundle of alloy shards", "ember")],
        3: [("tall hexagonal black alloy staff with a crystal held in an open white alloy claw", "shade"),
            ("tall black alloy staff with a ring head and a rune groove spiralling down", "frost"),
            ("black alloy staff with a forked head holding a glowing shard", "storm")],
        4: [("staff with a crystal heart floating inside rotating rings of black alloy", "shade"),
            ("staff whose head is a hovering cluster of black alloy plates around light", "frost"),
            ("staff with a long crystal spine visible through cut windows", "storm")],
        5: [("royal sceptre staff of the buried kingdom, tall black alloy shaft crowned with a white alloy halo", "life"),
            ("royal staff of the buried kingdom with a sunburst of white alloy blades around a crystal", "ember")],
    },
    "helm": {
        1: [("plain round cap helmet hammered from a salvaged alloy plate with a cloth hood", "ember")],
        2: [("cloth hood with a salvaged pale alloy face mask", "ember"),
            ("open alloy helmet with cheek plates and a wrapped cloth neck guard", "ember")],
        3: [("seamless black alloy closed helm with a single V shaped glowing visor slit", "frost"),
            ("black alloy half helm with white alloy cheek guards and swept back fins, open face", "storm"),
            ("tall black alloy helm with a narrow face and a crest of three thin fins", "ember")],
        4: [("closed helm with a halo of floating black alloy plates around the head", "frost"),
            ("helm with a glowing crystal set in the brow and light seams", "shade"),
            ("smooth faceless helm with a glowing rune ring around the crown", "storm")],
        5: [("royal crowned helm of the buried kingdom, seamless black with a white alloy crown of upright blades", "life"),
            ("royal helm of the buried kingdom with long swept wings and flowing engraved runes", "ember")],
    },
    "armor": {
        1: [("plain chest armor of a salvaged alloy breastplate over a layered ash cloth tunic", "ember")],
        2: [("layered hooded mantle coat of ash cloth with salvaged alloy shoulder plates", "ember"),
            ("light vest of overlapping salvaged alloy scales over cloth", "ember")],
        3: [("black alloy cuirass with chamfered chest plates, layered shoulder plates and a white alloy collar", "frost"),
            ("black alloy chest armor with a high collar and long tasset plates", "storm"),
            ("fitted black alloy breastplate with thin rune grooves branching from the center", "ember")],
        4: [("chest armor with a glowing crystal heart and light veins spreading across black alloy", "frost"),
            ("chest armor with floating shoulder plates held by light", "storm"),
            ("chest armor of layered black alloy shell plates like a carapace with light seams", "shade")],
        5: [("royal chest armor of the buried kingdom, white alloy collar of radiating blades over black alloy", "life"),
            ("royal mantle armor of the buried kingdom with a long cloth train and engraved rune breastplate", "ember")],
    },
    "gloves": {
        1: [("pair of plain wrapped cloth gloves with a salvaged alloy knuckle plate", "ember")],
        2: [("pair of cloth gloves with alloy finger plates", "ember"),
            ("pair of fingerless wraps with long cloth bracers", "ember")],
        3: [("pair of black alloy gauntlets with chamfered finger plates and a white alloy cuff", "frost"),
            ("pair of long black alloy bracers with three engraved rune glyphs", "shade"),
            ("pair of slim black alloy gloves with a glowing groove along each finger", "storm")],
        4: [("pair of gauntlets with floating knuckle plates held by light", "frost"),
            ("pair of gauntlets with a crystal set in the back of the hand", "shade"),
            ("pair of claw tipped black alloy gauntlets", "storm")],
        5: [("pair of royal gauntlets of the buried kingdom with flowing white alloy inlay", "life"),
            ("pair of royal gauntlets of the buried kingdom with flared rune cuffs", "ember")],
    },
    "boots": {
        1: [("pair of plain cloth wrapped boots with a salvaged alloy toe plate", "ember")],
        2: [("pair of wrapped boots with alloy shin plates", "ember"),
            ("pair of light short boots of layered cloth and alloy strips", "ember")],
        3: [("pair of black alloy greaves with knee plates and a glowing shin groove", "frost"),
            ("pair of light black alloy boots with small swept white alloy wings at the ankle", "storm"),
            ("pair of heavy black alloy boots with chamfered plates", "ember")],
        4: [("pair of boots with floating ankle plates held by light", "frost"),
            ("pair of boots with crystal heel spurs", "shade"),
            ("pair of sleek black alloy boots with light veins", "storm")],
        5: [("pair of royal boots of the buried kingdom with white alloy filigree", "life"),
            ("pair of royal greaves of the buried kingdom with rune crown knee plates", "ember")],
    },
    "amulet": {
        1: [("plain pendant of a polished alloy shard on a cord", "ember")],
        2: [("small glass light vial pendant capped with salvaged alloy", "ember"),
            ("pendant of a cracked stone with a seeping ember rune", "ember")],
        3: [("diamond shaped black stone pendant with a white alloy rim and glowing crystal", "frost"),
            ("round black alloy disc pendant with one engraved glowing rune glyph", "shade"),
            ("long black alloy spike pendant with a rune groove", "storm")],
        4: [("pendant of a crystal floating inside rings of black alloy", "shade"),
            ("pendant of three floating black alloy shards around light", "frost"),
            ("pendant of a glowing eye shaped crystal in white alloy", "storm")],
        5: [("royal pendant of the buried kingdom, white alloy sunburst with black stone center", "life"),
            ("royal pendant of the buried kingdom, crescent of black alloy cradling a crystal", "ember")],
    },
    "ring": {
        1: [("plain ring of a bent alloy band", "ember")],
        2: [("ring of two twisted alloy bands", "ember"),
            ("alloy ring with a small cracked stone", "ember")],
        3: [("faceted black alloy ring with a glowing groove around it", "storm"),
            ("white alloy ring with a crystal in a chamfered black setting", "frost"),
            ("signet ring of black alloy with an engraved rune glyph", "shade")],
        4: [("ring with a crystal floating above the band", "shade"),
            ("ring of three interlocking bands of black and white alloy with light between them", "frost"),
            ("ring with a halo of small floating shards", "storm")],
        5: [("royal ring of the buried kingdom, white alloy crown band with black stone", "life"),
            ("royal ring of the buried kingdom with flowing engraved runes lit from within", "ember")],
    },
}
GRADE_KO = {1: "빈 것", 2: "룬 스민", 3: "각인된", 4: "고대 유물", 5: "왕국 세트"}

def main():
    out = []
    for slot, grades in KINDS.items():
        for g, kinds in grades.items():
            for k, (what, glow) in enumerate(kinds):
                light = "" if g == 1 else f", the rune light is {GLOW[glow]}"
                prompt = f"{what}, {WORLD[g]}{light}, {STYLE}"
                iid = f"I_{slot}_{g}{chr(97 + k)}"
                out.append({"cat": "13 물건", "sub": f"장비 그림 {slot}", "ko": f"{slot} · {GRADE_KO[g]} · {k + 1}",
                            "prompt": prompt, "negative": "", "ar": "SQUARE_1_1",
                            "seed": zlib.crc32(iid.encode()) % 2000000000, "id": iid})
    # 먼저 나와야 할 것(시안에 쓰는 대검·갑옷·투구) 앞으로
    order = {"greatsword": 0, "armor": 1, "helm": 2, "gloves": 3, "boots": 4, "ring": 5, "amulet": 6, "bow": 7, "staff": 8}
    out.sort(key=lambda x: order[x["id"].split("_")[1]])
    for o in out:
        print(json.dumps(o, ensure_ascii=False))

if __name__ == "__main__":
    main()
