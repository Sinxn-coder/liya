param([string]$Editor = 'C:\Program Files\Epic Games\UE_5.9\Engine\Binaries\Win64\UnrealEditor.exe', [switch]$Furnished)
$ErrorActionPreference = 'Stop'
$folder = if ($Furnished) { 'Residence/Furnished' } else { 'StudyV3' }
if (!(Test-Path "$PSScriptRoot/Content/$folder/SalonMap.umap")) {throw 'Build SalonMap first'}
$project = Join-Path $PSScriptRoot 'LiyaStudy.uproject'
$file = Join-Path $PSScriptRoot 'Saved\meter.csv'
if ($Furnished) { $file = Join-Path $PSScriptRoot '../docs/world/unreal-samples.csv' }
$watch = [Diagnostics.Stopwatch]::StartNew()
$options = @('"' + $project + '"') + @("/Game/$folder/SalonMap",'-game','-windowed','-ResX=1280','-ResY=720','-unattended','-NoSound','-NoLiveCoding','-NoSplash','-NoAnalytics','-csvCaptureFrames=1800','-ExitAfterCsvProfiling','-ExecCmds="t.MaxFPS 60,shot"')
$p = Start-Process -FilePath $Editor -ArgumentList $options -PassThru -WindowStyle Normal
'seconds,cpuSeconds,workingBytes,gpuPct,gpuMiB' | Set-Content $file
while (!$p.HasExited) {
    $p.Refresh()
    $gpu = nvidia-smi --query-gpu=utilization.gpu,memory.used --format=csv,noheader,nounits
    "$([math]::Round($watch.Elapsed.TotalSeconds,3)),$($p.CPU),$($p.WorkingSet64),$gpu" | Add-Content $file
    Start-Sleep -Milliseconds 950
}
if ($p.ExitCode -ne 0) {throw "Unreal exited with $($p.ExitCode)"}
Get-ChildItem "$env:LOCALAPPDATA\UnrealEngine\5.9\Saved\Profiling\CSV" -Filter '*.csv' | Sort-Object LastWriteTime -Descending | Select-Object -First 1 FullName
