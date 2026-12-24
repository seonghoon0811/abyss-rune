# 사람이 받는 것과 같은 배포용(release) 실행 파일로 재려고, 이 PC의 사본에서 재기용 묶음을 만든다(g1.3.423).
# 배포용 실행 파일은 -s 스크립트를 받지 않는다 → 사본의 시작을 pc_perf로 바꾸고 tests를 함께 묶는다. 저장소 원본에서는 쓰지 말 것(사본의 설정 파일을 고침).
# 쓰는 법: powershell -ExecutionPolicy Bypass -File home_bench_export.ps1 -Godot <godot_console.exe> -Game <사본 game 폴더> -Exe <만들 AbyssBench.exe>
# 먼저 Godot 4.7.2 export templates의 windows_release_x86_64.exe가 있어야 한다. 있는 곳을 -Template 으로 준다.
param([string]$Godot, [string]$Game, [string]$Exe, [string]$Template)
$utf8 = New-Object System.Text.UTF8Encoding($false)
function Edit($file, $pairs) {
	$t = [IO.File]::ReadAllText($file, $utf8)
	foreach ($p in $pairs) { if (-not $t.Contains($p[1])) { if (-not $t.Contains($p[0])) { throw "$file 에 없음: $($p[0])" }; $t = $t.Replace($p[0], $p[1]) } }
	[IO.File]::WriteAllText($file, $t, $utf8)
}
Edit "$Game\project.godot" @(, @('run/main_scene="res://src/app/main.tscn"', "run/main_scene=`"res://tests/bench_empty.tscn`"`nrun/main_loop_type=`"PcPerf`""))
Edit "$Game\tests\pc_perf.gd" @(, @("extends SceneTree", "class_name PcPerf`nextends SceneTree"))
$tpl = $Template.Replace("\", "/")
$t = [IO.File]::ReadAllText("$Game\export_presets.cfg", $utf8)
$t = $t.Replace('exclude_filter="tests/*, tools/*,', 'exclude_filter="tools/*,').Replace('custom_template/release=""', "custom_template/release=`"$tpl`"")
[IO.File]::WriteAllText("$Game\export_presets.cfg", $t, $utf8)
New-Item -ItemType Directory -Force -Path (Split-Path $Exe) | Out-Null
& $Godot --headless --path $Game --import
& $Godot --headless --path $Game --export-release "Windows" $Exe
Get-Item $Exe | Select-Object Name, Length
