"""판정 그림: tests/hit_map.gd가 낸 JSON 줄들을 위에서 본 그림으로 그린다(화면 캡처가 아니다).

  python3 tools/skills/hit_map_draw.py out.jpg base.jsonl a.jsonl b.jsonl a2.jsonl b2.jsonl [--only=byeorak,bandi]

줄마다 기술 하나, 칸마다 진화 하나(파일 순서). 점 하나 = 2m 간격으로 세운 허수아비, 밝고 클수록 많이 맞음
(한 기술의 다섯 칸이 같은 잣대). 흰 세모 = 쓴 자리(오른쪽을 봄), × = 커서(8m 앞), 하늘색 테 = 깔린 장판.
"""
import json
import math
import sys

from PIL import Image, ImageDraw, ImageFont

FONT = "assets/fonts/NotoSansKR-Regular.ttf"
FONT_B = "assets/fonts/NotoSansKR-Bold.ttf"
X0, X1, Y0, Y1 = -9.5, 17.5, -11.0, 11.0
S = 11                      # 1m = 11px
PW, PH = int((X1 - X0) * S), int((Y1 - Y0) * S)
HEAD = 40
COL_HEAD = 30
LEFT = 170


def _load(path):
    rows = {}
    with open(path, encoding="utf-8") as f:
        for line in f:
            if line.startswith("{"):
                d = json.loads(line)
                rows[d["id"]] = d
    return rows


def _px(x, y, ox, oy):
    return ox + (x - X0) * S, oy + (y - Y0) * S


def _ramp(t):
    # 어두운 주황 → 노랑 → 흰빛
    t = max(0.0, min(1.0, t))
    if t < 0.5:
        k = t / 0.5
        return (int(150 + 105 * k), int(60 + 130 * k), int(20 + 20 * k))
    k = (t - 0.5) / 0.5
    return (255, int(190 + 65 * k), int(40 + 215 * k))


def _panel(img, d, ox, oy, top, fs):
    sub = Image.new("RGB", (PW + 1, PH + 1), (18, 20, 24))
    _draw_panel(ImageDraw.Draw(sub), d, top, fs)
    img.paste(sub, (int(ox), int(oy)))


def _draw_panel(dr, d, top, fs):
    ox = oy = 0
    dr.rectangle([ox, oy, ox + PW, oy + PH], fill=(18, 20, 24), outline=(60, 64, 72))
    for gx in range(-8, 17, 4):
        x, _ = _px(gx, 0, ox, oy)
        dr.line([x, oy + 1, x, oy + PH - 1], fill=(28, 31, 36))
    for gy in range(-8, 11, 4):
        _, y = _px(0, gy, ox, oy)
        dr.line([ox + 1, y, ox + PW - 1, y], fill=(28, 31, 36))
    if d is None:
        dr.text((ox + 10, oy + 10), "없음", font=fs, fill=(150, 150, 150))
        return
    for z in d["zones"]:
        cx, cy = _px(z[0], z[1], ox, oy)
        r = z[2] * S
        ln = z[4] if len(z) > 4 else 0.0
        if ln > 0:   # 긴 틈(심연 개방): pos → pos + dir × length, 반너비 r
            ex, ey = _px(z[0] + z[5] * ln, z[1] + z[6] * ln, ox, oy)
            nx, ny = -z[6] * r, z[5] * r
            sy = -1 if _px(0, 1, 0, 0)[1] < _px(0, 0, 0, 0)[1] else 1
            dr.line([cx + nx, cy + ny * sy, ex + nx, ey + ny * sy], fill=(90, 190, 230), width=2)
            dr.line([cx - nx, cy - ny * sy, ex - nx, ey - ny * sy], fill=(90, 190, 230), width=2)
            for px_, py_ in ((cx, cy), (ex, ey)):
                dr.ellipse([px_ - r, py_ - r, px_ + r, py_ + r], outline=(90, 190, 230), width=1)
        elif len(z) > 7 and z[7]:   # 돌기둥: 기둥마다 작은 네모(장판 테 대신)
            for q in z[7]:
                qx, qy = _px(q[0], q[1], ox, oy)
                dr.rectangle([qx - 5, qy - 5, qx + 5, qy + 5], outline=(90, 190, 230), width=2)
        else:
            dr.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(90, 190, 230), width=2)
    for (x, y), v in zip(d["at"], d["dmg"]):
        cx, cy = _px(x, y, ox, oy)
        if v <= 0:
            dr.ellipse([cx - 1.5, cy - 1.5, cx + 1.5, cy + 1.5], fill=(70, 74, 82))
            continue
        t = math.sqrt(v / top) if top > 0 else 0
        r = 3 + 5.5 * t
        dr.ellipse([cx - r, cy - r, cx + r, cy + r], fill=_ramp(t))
    px, py = _px(0, 0, ox, oy)
    dr.polygon([(px + 9, py), (px - 6, py - 6), (px - 6, py + 6)], fill=(255, 255, 255))
    ex, ey = _px(d["end"][0], d["end"][1], ox, oy)
    if abs(d["end"][0]) + abs(d["end"][1]) > 0.5:
        dr.ellipse([ex - 5, ey - 5, ex + 5, ey + 5], outline=(255, 255, 255), width=2)
        dr.line([px, py, ex, ey], fill=(200, 200, 200), width=1)
    cx, cy = _px(float(d.get("aim", 8.0)), 0, ox, oy)
    dr.line([cx - 6, cy - 6, cx + 6, cy + 6], fill=(120, 230, 140), width=2)
    dr.line([cx - 6, cy + 6, cx + 6, cy - 6], fill=(120, 230, 140), width=2)
    hit = sum(1 for v in d["dmg"] if v > 0)
    tot = sum(d["dmg"])
    dr.rectangle([ox + 1, oy + PH - 24, ox + PW - 1, oy + PH - 1], fill=(12, 13, 16))
    dr.text((ox + 6, oy + PH - 22), "맞은 허수아비 %d · 피해 합 %s" % (hit, f"{tot:,}"), font=fs, fill=(230, 230, 230))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    only = []
    for a in sys.argv[1:]:
        if a.startswith("--only="):
            only = a[7:].split(",")
    out, files = args[0], args[1:]
    title = "지팡이 기술 판정 그림 — 위에서 본 맞은 자리(이펙트 없음 · 연출 전, 게임 규칙을 그대로 돌려 셈)"
    grid = 0
    for a in sys.argv[1:]:
        if a.startswith("--title="):
            title = a[8:]
        if a.startswith("--grid="):
            grid = int(a[7:])
    if grid > 0:
        return _grid(out, _load(files[0]), only, title, grid)
    cols = [_load(p) for p in files]
    tags = [p.rsplit("/", 1)[-1].split(".")[0].replace("m_", "") for p in files]
    ids = [i for i in cols[0] if not only or i in only]
    bal = json.load(open("data/balance.json", encoding="utf-8"))
    arts = {}
    for cls in bal["classes"].values():
        if isinstance(cls, dict):
            arts.update(cls.get("arts", {}))
    W = LEFT + len(cols) * (PW + 10) + 10
    H = HEAD + COL_HEAD + len(ids) * (PH + 12) + 40
    img = Image.new("RGB", (W, H), (10, 11, 14))
    dr = ImageDraw.Draw(img)
    fb = ImageFont.truetype(FONT_B, 22)
    fm = ImageFont.truetype(FONT_B, 17)
    fs = ImageFont.truetype(FONT, 14)
    dr.text((12, 8), title, font=fb, fill=(240, 240, 240))
    names = {"base": "기본(랭크 3)", "a": "진화 a", "b": "진화 b", "a2": "진화 a2", "b2": "진화 b2"}
    for c, tag in enumerate(tags):
        dr.text((LEFT + c * (PW + 10) + 4, HEAD + 4), names.get(tag, tag), font=fm, fill=(210, 210, 210))
    for r, sid in enumerate(ids):
        oy = HEAD + COL_HEAD + r * (PH + 12)
        a = arts.get(sid, {})
        evo = a.get("evo", {})
        dr.text((10, oy + 4), a.get("name", sid), font=fm, fill=(255, 225, 160))
        dr.text((10, oy + 28), "「%s」 Lv%s" % (a.get("rune", ""), a.get("lv", "")), font=fs, fill=(200, 200, 200))
        lines = []
        for k in ("a", "b", "a2", "b2"):
            e = evo.get(k)
            if isinstance(e, dict):
                lines.append("%s %s" % (k, e.get("name", "")))
        for i, ln in enumerate(lines):
            dr.text((10, oy + 56 + i * 20), ln, font=fs, fill=(160, 170, 180))
        rows = [col.get(sid) for col in cols]
        top = max([max(d["dmg"]) for d in rows if d] + [1])
        for c, d in enumerate(rows):
            _panel(img, d, LEFT + c * (PW + 10), oy, top, fs)
    dr.text((12, H - 30), "점 = 2m 간격 허수아비 142(움직이지 않음) · 밝고 클수록 많이 맞음(한 줄 안에서 같은 잣대) · 흰 세모 = 쓴 자리(오른쪽 봄) · 초록 × = 커서(따로 말 없으면 8m) · 하늘색 테 = 장판 · 흰 원 = 기술 뒤 선 자리 · 이 기술 하나만 씀(다른 기술로 새긴 문자 없음)",
            font=fs, fill=(170, 170, 170))
    img.save(out, quality=88)
    print(out, img.size)


def _grid(out, rows, only, title, ncol):
    """진화 없이 기본만: 기술 여럿을 ncol칸 격자로(칸마다 제 잣대)."""
    ids = [i for i in rows if not only or i in only]
    bal = json.load(open("data/balance.json", encoding="utf-8"))
    arts = {}
    for cls in bal["classes"].values():
        if isinstance(cls, dict):
            arts.update(cls.get("arts", {}))
    nrow = (len(ids) + ncol - 1) // ncol
    TOP = 52
    W = ncol * (PW + 12) + 12
    H = HEAD + nrow * (PH + TOP + 12) + 40
    img = Image.new("RGB", (W, H), (10, 11, 14))
    dr = ImageDraw.Draw(img)
    fb = ImageFont.truetype(FONT_B, 22)
    fm = ImageFont.truetype(FONT_B, 17)
    fs = ImageFont.truetype(FONT, 14)
    dr.text((12, 8), title, font=fb, fill=(240, 240, 240))
    for n, sid in enumerate(ids):
        r, c = divmod(n, ncol)
        ox = 12 + c * (PW + 12)
        oy = HEAD + r * (PH + TOP + 12)
        a = arts.get(sid, {})
        pth = bal.get("growth", {}).get("paths", {}).get(a.get("path", ""), {})
        tag = "전직 %s" % pth.get("name", a.get("path", "")) if a.get("path") else "몸 기술"
        dr.text((ox + 2, oy + 4), "%s 「%s」" % (a.get("name", sid), a.get("rune", "")), font=fm, fill=(255, 225, 160))
        dr.text((ox + 2, oy + 28), "Lv%s · %s · 대기 %s초" % (a.get("lv", ""), tag, a.get("cd", "")), font=fs, fill=(190, 190, 190))
        d = rows[sid]
        _panel(img, d, ox, oy + TOP, max(max(d["dmg"]), 1), fs)
    dr.text((12, H - 30), "점 = 2m 간격 허수아비(움직이지 않음) · 밝고 클수록 많이 맞음(칸마다 제 잣대) · 흰 세모 = 쓴 자리(오른쪽 봄) · 초록 × = 커서(따로 말 없으면 8m) · 하늘색 테 = 장판 · 흰 원 = 기술 뒤 선 자리 · 이 기술 하나만 씀",
            font=fs, fill=(170, 170, 170))
    img.save(out, quality=88)
    print(out, img.size)


if __name__ == "__main__":
    main()
