param([string]$ScriptArgs, [int]$TimeoutMin = 9)
# Writes the job file read by Content/Python/init_unreal.py, launches the editor, waits for it to quit (or time out).
$ue = "C:\Users\coolg\Epic Games\UE_5.9\Engine\Binaries\Win64\UnrealEditor.exe"
Set-Content -Path C:\AbyssMH\Saved\job.txt -Value ($ScriptArgs + " --quit") -Encoding ascii
$t0 = Get-Date
$p = Start-Process $ue -ArgumentList '"C:/AbyssMH/AbyssMH.uproject" -log' -PassThru
$done = $p.WaitForExit($TimeoutMin * 60 * 1000)
$min = [math]::Round(((Get-Date) - $t0).TotalMinutes, 1)
"pid=$($p.Id) exited=$done minutes=$min"
$log = "C:\AbyssMH\Saved\Logs\AbyssMH.log"
Select-String $log -Pattern '\[mh_faces\]' | Select-Object -Last 14 | ForEach-Object { $_.Line.Substring(0, [Math]::Min(500, $_.Line.Length)) }
Select-String $log -Pattern 'LogPython: Error|Traceback' | Select-Object -First 6 | ForEach-Object { $_.Line.Substring(0, [Math]::Min(300, $_.Line.Length)) }
