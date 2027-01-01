# Run in a dedicated terminal. No persistent environment changes.
param([switch]$Pull)
$ErrorActionPreference = 'Stop'
$exe = (Get-Command ollama.exe -CommandType Application).Source
$homeDir = Join-Path $PSScriptRoot '.local/ollama'
New-Item -ItemType Directory -Force -Path $homeDir | Out-Null
$env:OLLAMA_HOST = '127.0.0.1:11479'
$env:OLLAMA_MODELS = Join-Path $homeDir 'models'
$env:OLLAMA_NO_CLOUD = '1'
$env:OLLAMA_NUM_PARALLEL = '1'
$env:OLLAMA_MAX_LOADED_MODELS = '1'
$env:OLLAMA_KEEP_ALIVE = '90s'
$env:OLLAMA_CONTEXT_LENGTH = '4096'
$env:OLLAMA_DEBUG = 'false'
$env:USERPROFILE = $homeDir
$env:HOME = $homeDir
if ($Pull) {
    $listener = Get-NetTCPConnection -LocalPort 11479 -State Listen
    if ($listener.LocalAddress -ne '127.0.0.1') { throw 'Start the dedicated loopback runtime first.' }
    & $exe pull qwen3:1.7b
} else {
    & $exe serve
}
exit $LASTEXITCODE
