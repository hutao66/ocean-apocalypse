param(
    [ValidateRange(1, 8)]
    [int]$Threads = 2
)

$ErrorActionPreference = 'Stop'
$runtimeFolder = Join-Path $PSScriptRoot 'runtime\b12900'
$model = Join-Path $PSScriptRoot 'models\qwen2.5-0.5b-instruct-q4_k_m.gguf'
$server = Get-ChildItem -LiteralPath $runtimeFolder -Filter 'llama-server.exe' -File -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $server -or -not (Test-Path -LiteralPath $model -PathType Leaf)) {
    throw 'Run InstallLocalAI.ps1 to install the pinned CPU runtime and model.'
}

& $server.FullName --host 127.0.0.1 --port 18123 --model $model --alias bench-local --ctx-size 2048 --threads $Threads --parallel 1 --n-gpu-layers 0
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}
