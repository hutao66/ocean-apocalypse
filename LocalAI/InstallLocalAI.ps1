$ErrorActionPreference = 'Stop'

$runtimeVersion = 'b12900'
$runtimeName = "llama-$runtimeVersion-bin-win-cpu-x64.zip"
$runtimeUrl = "https://github.com/ggml-org/llama.cpp/releases/download/$runtimeVersion/$runtimeName"
$runtimeBytes = 25441198
$runtimeSha = 'a42bf47b04636cc41a7bde6f3c8da2ce42435d8d8f5403123dc172aaf64316cc'
$models = Join-Path $PSScriptRoot 'models'
$runtime = Join-Path $PSScriptRoot 'runtime'
$runtimeFolder = Join-Path $runtime $runtimeVersion
$modelName = 'qwen2.5-0.5b-instruct-q4_k_m.gguf'
$modelUrl = "https://huggingface.co/Qwen/Qwen2.5-0.5B-Instruct-GGUF/resolve/main/$modelName"
$modelBytes = 491400032
$modelSha = '74a4da8c9fdbcd15bd1f6d01d621410d31c6fc00986f5eb687824e7b93d7a9db'

function Test-VerifiedFile([string]$Path, [long]$Bytes, [string]$Sha256) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return $false
    }
    $file = Get-Item -LiteralPath $Path
    return ($file.Length -eq $Bytes -and (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -eq $Sha256)
}

function Get-VerifiedDownload([string]$Url, [string]$Path, [long]$Bytes, [string]$Sha256) {
    if (Test-VerifiedFile $Path $Bytes $Sha256) {
        return
    }
    $partial = "$Path.download"
    Write-Host "Downloading $([IO.Path]::GetFileName($Path))"
    curl.exe --fail --location --silent --show-error --retry 2 --connect-timeout 20 --output $partial $Url
    if ($LASTEXITCODE -ne 0) {
        throw "Download failed with curl exit code $LASTEXITCODE."
    }
    if (-not (Test-VerifiedFile $partial $Bytes $Sha256)) {
        throw "Downloaded file does not match the pinned size and SHA-256."
    }
    Move-Item -LiteralPath $partial -Destination $Path -Force
}

New-Item -ItemType Directory -Path $models, $runtime -Force | Out-Null
$archive = Join-Path $runtime $runtimeName
$model = Join-Path $models $modelName
$server = Get-ChildItem -LiteralPath $runtimeFolder -Filter 'llama-server.exe' -File -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $server) {
    Get-VerifiedDownload $runtimeUrl $archive $runtimeBytes $runtimeSha
    Expand-Archive -LiteralPath $archive -DestinationPath $runtimeFolder -Force
    $server = Get-ChildItem -LiteralPath $runtimeFolder -Filter 'llama-server.exe' -File -Recurse | Select-Object -First 1
    if (-not $server) {
        throw "The verified archive did not contain llama-server.exe."
    }
}

Get-VerifiedDownload $modelUrl $model $modelBytes $modelSha
Write-Host "Local AI installed. Run StartLocalAI.ps1 to serve the model."
