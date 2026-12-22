param([string]$StepArgs)
# Headless fit step: UnrealEditor-Cmd -run=pythonscript -nullrhi with C:/AbyssMH/fit_step.py; args via Saved/Fit/step_args.txt
New-Item -ItemType Directory -Force C:\AbyssMH\Saved\Fit | Out-Null
Set-Content -Path C:\AbyssMH\Saved\Fit\step_args.txt -Value $StepArgs -Encoding ascii
$t0 = Get-Date
$p = Start-Process "C:\Users\coolg\Epic Games\UE_5.9\Engine\Binaries\Win64\UnrealEditor-Cmd.exe" -ArgumentList '"C:/AbyssMH/AbyssMH.uproject" -run=pythonscript -script="C:/AbyssMH/fit_step.py" -nullrhi -unattended -nosplash' -PassThru -WindowStyle Hidden
if (-not $p.WaitForExit(480000)) { "TIMEOUT"; Stop-Process -Id $p.Id -Force }
"step minutes=$([math]::Round(((Get-Date) - $t0).TotalMinutes, 1))"
