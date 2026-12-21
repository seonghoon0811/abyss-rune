"""메타휴먼 작업용 빈 언리얼 프로젝트 만들기 (집 PC에서 보통 파이썬으로 실행 — 언리얼 안 켜도 됨).

언리얼은 게임 엔진이 아니라 '얼굴 만들고 꺼내는 도구'로만 쓴다(12-21 성훈 님 결정, 게임은 Godot).
코드 모듈 없는 블루프린트 프로젝트라 .uproject 글과 설정 ini 두 개면 열린다.

  python new_project.py --dir C:/AbyssMH --engine 5.9

- DX12 + SM6: 메타휴먼 가닥 머리카락·편집기가 요구(GTX 16 계열도 SM6 됨).
- 가상 텍스처 끔: 조립 때 램을 32GB 넘게 먹을 수 있다는 에픽 안내 — 집 PC 램은 16GB.
- 플러그인 이름은 엔진 폴더(Engine/Plugins)를 뒤져 실제 있는 것만 켠다(판마다 이름이 바뀐 적 있음).
- 5.9 집 PC에 있는 MetaHuman 플러그인 14개 중 얼굴 만들기에 쓰는 셋(Character·CoreTech·SDK)만 켠다.
"""
from __future__ import annotations

import argparse
import json
import os
import pathlib

WANT = ("MetaHumanCharacter", "MetaHumanCoreTech", "MetaHumanSDK", "RigLogic",
        "HairStrands", "PythonScriptPlugin", "EditorScriptingUtilities")

ENGINE_INI = """[/Script/WindowsTargetPlatform.WindowsTargetSettings]
DefaultGraphicsRHI=DefaultGraphicsRHI_DX12
-D3D12TargetedShaderFormats=PCD3D_SM5
+D3D12TargetedShaderFormats=PCD3D_SM6

[/Script/Engine.RendererSettings]
r.VirtualTextures=False
r.HairStrands.Enable=True
r.SkinCache.CompileShaders=True
r.Support.HairStrands=True
"""

EDITOR_INI = """[/Script/UnrealEd.EditorPerformanceSettings]
bThrottleCPUWhenNotForeground=True
"""


def find_plugins(engine_root: pathlib.Path) -> dict[str, str]:
    found: dict[str, str] = {}
    for p in (engine_root / "Engine" / "Plugins").rglob("*.uplugin"):
        found[p.stem] = str(p)
    return found


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", required=True, help="프로젝트 폴더(없으면 만듦)")
    ap.add_argument("--engine", default="5.9")
    ap.add_argument("--engine-root", default="", help="예: C:/Program Files/Epic Games/UE_5.9")
    ap.add_argument("--name", default="AbyssMH")
    a = ap.parse_args()
    root = pathlib.Path(a.engine_root or f"C:/Program Files/Epic Games/UE_{a.engine}")
    have = find_plugins(root) if root.exists() else {}
    plugins = []
    for n in WANT:
        if not have or n in have:
            plugins.append({"Name": n, "Enabled": True})
    # 다른 MetaHuman* 플러그인(Animator·보정·군중·실험판 Generator·Runtime 등)은 켜지 않는다 — 얼굴 만들기엔 필요 없고,
    # 처음 열 때 셰이더 굽기·램만 늘린다(집 PC 램 16GB). 필요한 의존 플러그인은 MetaHumanCharacter가 스스로 켠다.
    meta = sorted(k for k in have if k.lower().startswith("metahuman"))
    proj = pathlib.Path(a.dir)
    (proj / "Config").mkdir(parents=True, exist_ok=True)
    (proj / "Content").mkdir(exist_ok=True)
    up = {"FileVersion": 3, "EngineAssociation": a.engine, "Category": "", "Description": "Abyss Rune MetaHuman workshop",
          "Plugins": plugins}
    (proj / f"{a.name}.uproject").write_text(json.dumps(up, indent=2), encoding="utf-8")
    (proj / "Config" / "DefaultEngine.ini").write_text(ENGINE_INI, encoding="utf-8")
    (proj / "Config" / "DefaultEditor.ini").write_text(EDITOR_INI, encoding="utf-8")
    print("프로젝트:", proj / f"{a.name}.uproject")
    print("켠 플러그인:", ", ".join(p["Name"] for p in plugins))
    if have:
        missing = [n for n in WANT if n not in have]
        if missing:
            print("엔진에 없는 이름(건너뜀):", ", ".join(missing))
    else:
        print("엔진 폴더를 못 찾아 이름 확인 없이 적음:", root)
    print("엔진에 있는 MetaHuman 플러그인:", ", ".join(meta) or "(없음 — 설치 옵션 MetaHuman Creator Core Data 확인)")
    os.makedirs(proj / "Saved" / "Export", exist_ok=True)


if __name__ == "__main__":
    main()
