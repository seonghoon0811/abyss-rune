#!/usr/bin/env bash
# 가져온 모델을 눌러 두지 않게 한다(편집기 설정, 저장소에 안 남는 값이라 컴퓨터마다 한 번).
# Godot가 미리 눌러 둔 것은 받기 zip에서 더 안 줄어든다. 그대로 두면 zip이 대신 눌러 받기 파일이 약 24MB 작아지고 읽기도 빠르다.
# 이미 가져온 모델은 그대로라, 처음 켠 컴퓨터에서는 .godot/imported/의 *.scn을 지우고 다시 가져온다.
#   GODOT=<godot 실행 파일> bash tools/plain_resources.sh
set -euo pipefail
VER="$("${GODOT:-godot}" --headless --version | sed -E 's/^([0-9]+\.[0-9]+).*/\1/')"
DIR="${XDG_CONFIG_HOME:-$HOME/.config}/godot"
FILE="$DIR/editor_settings-$VER.tres"
KEY="filesystem/on_save/compress_binary_resources"
mkdir -p "$DIR"
[ -f "$FILE" ] || printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n' > "$FILE"
grep -q "^$KEY = false" "$FILE" && exit 0
sed -i -e "\#^$KEY = #d" -e "s#^\[resource\]#[resource]\n$KEY = false#" "$FILE"
