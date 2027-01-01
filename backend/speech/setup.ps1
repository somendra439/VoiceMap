# Run from a trusted checkout. Downloads only pinned wheels and public model assets.
$ErrorActionPreference='Stop'
$backend=Split-Path -Parent $PSScriptRoot
$local=Join-Path $backend '.local'
$model=Join-Path $local 'base'
$python=Join-Path $local 'whisper\Scripts\python.exe'
$revision='ebe41f70d5b6dfa9166e2c581c45c9c0cfc57b66'
$hashes=@{
    'config.json'='56A6D8110D311F19C8F0471E562832C7527F146B567275BFCA59FCF7C184DA9A'
    'model.bin'='D01C3014881C9C6F3133C182F3D2887EB6CA1C789A7538C5C007196857A0A6A9'
    'tokenizer.json'='FB7B63191E9BB045082C79FD742A3106A12C99513AB30DF4A0D47FA6CB6FD0AB'
    'vocabulary.txt'='34CE3FE1C5041027B3F8D42912270993F986DBC4BB34CF27F951E34A1E453913'
}
New-Item -ItemType Directory -Force -Path $model | Out-Null
if (!(Test-Path -LiteralPath $python)) {
    uv venv --no-python-downloads --python 3.13 (Join-Path $local 'whisper')
    if ($LASTEXITCODE) { throw 'Install a compatible Python 3.13 runtime first.' }
}
uv pip install --cache-dir (Join-Path $local 'uv') --link-mode copy --only-binary :all: --python $python -r (Join-Path $PSScriptRoot 'requirements.txt')
if ($LASTEXITCODE) { throw 'Unable to install local Whisper dependencies.' }
uv pip check --python $python
if ($LASTEXITCODE) { throw 'Incompatible Whisper packages.' }
foreach ($file in $hashes.Keys) {
    $target=Join-Path $model $file
    if ((Test-Path -LiteralPath $target) -and (Get-FileHash -LiteralPath $target).Hash -eq $hashes[$file]) { continue }
    $part="$target.part"
    curl.exe --proto '=https' --proto-redir '=https' -fsSL --retry 3 -o $part "https://huggingface.co/Systran/faster-whisper-base/resolve/$revision/$file"
    if ($LASTEXITCODE -or (Get-FileHash -LiteralPath $part).Hash -ne $hashes[$file]) {
        throw "Could not verify $file"
    }
    Move-Item -LiteralPath $part -Destination $target -Force
}
Write-Output 'Local multilingual base model verified.'
