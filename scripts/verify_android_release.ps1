[CmdletBinding()]
param(
    [string]$Version = '1.2.0',
    [int]$VersionCode = 8,
    [string]$BuildTools = "$env:LOCALAPPDATA\Android\sdk\build-tools\36.0.0"
)
$ErrorActionPreference = 'Stop'
$folder = Join-Path $PSScriptRoot "../build/releases/v$Version"
$signer = Join-Path $BuildTools 'apksigner.bat'
$aapt = Join-Path $BuildTools 'aapt.exe'
$align = Join-Path $BuildTools 'zipalign.exe'
# Certificate from the public 1.0.2 release. Never accept a local debug key.
$expected = '39fd1cc8c92f2234667b985ba68ee410999fef6d0baf3afefe8f85bbcc61091b'
$abis = @('arm64-v8a', 'armeabi-v7a', 'x86_64')
foreach ($type in @('android') + $abis) {
    $file = Get-Item -LiteralPath (Join-Path $folder "Dhikr-Sadaqa-v$Version-$type.apk")
    $cert = & $signer verify --print-certs $file.FullName
    if ($LASTEXITCODE -or !($cert -match "certificate SHA-256 digest: $expected$")) { throw "Signature failed for $type" }
    $info = & $aapt dump badging $file.FullName
    if ($LASTEXITCODE -or !($info -match "^package: name='com\.azkar\.azkar' versionCode='$VersionCode' versionName='$Version'") -or !($info -match "^sdkVersion:'24'")) {
        throw "Unexpected package metadata for $type"
    }
    $native = $info -match '^native-code:'
    foreach ($abi in $abis) {
        if ([bool]($native -match "'$abi'") -ne ($type -eq 'android' -or $type -eq $abi)) { throw "ABI mismatch for $type" }
    }
    & $align -c -P 16 4 $file.FullName
    if ($LASTEXITCODE) { throw "Alignment failed for $type" }
    $hash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    [IO.File]::WriteAllText("$($file.FullName).sha256", "$hash  $($file.Name)$([Environment]::NewLine)", [Text.Encoding]::ASCII)
    Write-Output "$($file.Name) $($file.Length) bytes $hash"
}
