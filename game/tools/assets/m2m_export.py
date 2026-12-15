"""Mesh2Motion .blend 동작을 변형 뼈만 남긴 glb로 굽는다. Blender의 파이썬(bpy)으로 실행한다.

  <bpy 파이썬> -I game/tools/assets/m2m_export.py <원본 폴더(rigs/human/)> <출력 폴더> 이름=상대경로 ...

- .blend 안 뼈대는 조종 뼈(CTRL·DRV·FK 등) 147개 + 변형 뼈 65개. 변형 뼈만 내보내면 이름이 Quaternius UAL과 같다.
- 모든 프레임을 샘플링해서 내보낸다(조종 뼈 제약이 변형 뼈 회전으로 구워짐).
- `-I`(격리 모드)로 실행해야 한다: 작업 폴더의 파일이 표준 모듈 이름을 가리면 bpy가 시작하다 멈춘다.
"""
import os
import sys

import bpy  # type: ignore


def export_one(blend: str, out: str) -> None:
    bpy.ops.wm.open_mainfile(filepath=blend)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    act = bpy.data.actions[0]
    start, end = act.frame_range
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = int(start), int(end)
    for o in bpy.data.objects:
        o.select_set(o == arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_def_bones=True,
                              export_animations=True, export_force_sampling=True,
                              export_animation_mode="ACTIVE_ACTIONS", export_skins=True, export_apply=False)
    print(f"m2m {os.path.basename(out)}: {act.name} {int(end - start)}프레임 {scene.render.fps}fps")


def main() -> None:
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    src, dst, pairs = args[0], args[1], args[2:]
    os.makedirs(dst, exist_ok=True)
    for pair in pairs:
        name, rel = pair.split("=", 1)
        export_one(os.path.join(src, rel), os.path.join(dst, name + ".glb"))


if __name__ == "__main__":
    main()
