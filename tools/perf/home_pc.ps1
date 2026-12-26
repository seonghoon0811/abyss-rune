# 그래픽카드가 있는 윈도우 PC에서 fps·끊김을 재고 영상을 찍는다(game/tests/pc_perf.gd를 부르는 차례).
# 쓰는 법: powershell -ExecutionPolicy Bypass -File home_pc.ps1 -Godot <godot.exe> -Game <game 폴더> -Out <결과 폴더> [-Mode perf|film]
# 게임 저장·설정은 결과 폴더 안에 따로 둔다(APPDATA를 바꿈) → 그 PC에서 하던 게임의 저장은 건드리지 않는다.
param([string]$Godot, [string]$Game, [string]$Out, [string]$Mode = "perf", [string]$Scenes = "", [string]$Gfx = "2", [int]$Secs = 25, [string]$Class = "berserker", [string]$Size = "1920x1080", [int]$Vsync = 0, [string]$Name = "", [switch]$Bench)
New-Item -ItemType Directory -Force -Path $Out, "$Out\appdata" | Out-Null
$env:APPDATA = "$Out\appdata"
if ($Scenes -eq "") { $Scenes = $(if ($Mode -eq "film") { "boss" } else { "camp,field,boss,travel" }) }
if ($Name -eq "") { $Name = "$Mode-g$Gfx" }
$dir = "$Out\$Name"
New-Item -ItemType Directory -Force -Path $dir | Out-Null
# -Bench: home_bench_export.ps1로 만든 배포용 묶음(시작이 곧 pc_perf라 --path·-s가 필요 없다)
$a = @("--resolution", $Size, "--windowed")
if (-not $Bench) { $a = @("--path", "`"$Game`"") + $a }
if ($Mode -eq "film") { $a += @("--fixed-fps", "60", "--write-movie", "`"$dir\film.ogv`"") }
if (-not $Bench) { $a += @("-s", "res://tests/pc_perf.gd") }
$a += @("--", "`"--out=$dir`"", "--scenes=$Scenes", "--gfx=$Gfx", "--secs=$Secs", "--class=$Class", "--vsync=$Vsync", "--film=$(if ($Mode -eq 'film') { 1 } else { 0 })")
# 재는 동안 다른 프로그램이 그래픽카드를 얼마나 쓰는지도 앞뒤로 남긴다
& nvidia-smi --query-gpu=name,utilization.gpu,memory.used,memory.total --format=csv | Tee-Object "$dir\gpu_before.txt"
$p = Start-Process -FilePath $Godot -ArgumentList $a -PassThru -NoNewWindow -RedirectStandardOutput "$dir\log.txt" -RedirectStandardError "$dir\err.txt"
if (-not $p.WaitForExit(900000)) { $p.Kill(); "15분이 지나 이 게임 창만 닫음" }
& nvidia-smi --query-gpu=name,utilization.gpu,memory.used,memory.total --format=csv | Tee-Object "$dir\gpu_after.txt"
if (Test-Path "$dir\fps.txt") { Get-Content -Encoding UTF8 "$dir\fps.txt" }
Get-ChildItem $dir | Select-Object Name, Length
