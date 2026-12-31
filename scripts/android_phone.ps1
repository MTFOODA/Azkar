[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('Install', 'Logs', 'Console')][string]$Action,
    [string]$DeviceId,
    [int]$OwnerId,
    [switch]$Snapshot
)

$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')
$sdk = $env:ANDROID_HOME
if (!$sdk) { $sdk = $env:ANDROID_SDK_ROOT }
if (!$sdk) { $sdk = Join-Path $env:LOCALAPPDATA 'Android/sdk' }
$adb = Join-Path $sdk 'platform-tools/adb.exe'
# -d selects a single physical phone, even when an emulator is open.
$target = @(if ($DeviceId) { '-s', $DeviceId } else { '-d' })
if ((& $adb @target get-state) -ne 'device') { throw 'Connect one authorized phone or specify -DeviceId.' }
$package = 'com.azkar.azkar'

if ($Action -ne 'Install') {
    # A Flutter tag is shared by other apps (including the MIUI launcher).
    # The UID stays valid when Android restarts the app or a widget service.
    $row = & $adb @target shell pm list packages --user current -U $package |
        Where-Object { $_ -match '^package:com\.azkar\.azkar\s+uid:\d+\s*$' } | Select-Object -First 1
    if (!$row) { throw 'Azkar is not installed for the current Android user.' }
    $uid = ($row -split 'uid:')[-1].Trim()
    if ($Action -eq 'Console') {
        $since = Get-Content -LiteralPath 'build/local-phone/log-start.txt' -Raw
        if ($since.Trim() -notmatch '^\d{10}\.\d+$') { throw 'Missing application launch time.' }
        Write-Output 'Dhikr & Sadaqa | Android release mode | Flutter and crash logs'
        # VS Code can end the Dart process without closing the ADB subprocess.
        # Keep a handle to this session and close its reader even on a quiet log.
        $owner = [Diagnostics.Process]::GetProcessById($OwnerId)
        if ($DeviceId -and $DeviceId -notmatch '^[A-Za-z0-9_.:-]+$') { throw 'Invalid device ID.' }
        $info = New-Object Diagnostics.ProcessStartInfo
        $info.FileName = $adb
        $info.Arguments = "$target logcat --uid=$uid -v brief -T $($since.Trim()) flutter:V AndroidRuntime:W DartVM:W System.err:W *:F"
        $info.UseShellExecute = $false
        $info.CreateNoWindow = $true
        $info.RedirectStandardOutput = $true
        $info.StandardOutputEncoding = [Text.Encoding]::UTF8
        $reader = [Diagnostics.Process]::Start($info)
        try {
            $line = $reader.StandardOutput.ReadLineAsync()
            while (!$owner.HasExited) {
                if (!$line.Wait(500)) { continue }
                if ($null -eq $line.Result) { break }
                Write-Output $line.Result
                $line = $reader.StandardOutput.ReadLineAsync()
            }
            if ($reader.HasExited) { exit $reader.ExitCode }
        } finally {
            if (!$reader.HasExited) { $reader.Kill() }
            $reader.Dispose()
            $owner.Dispose()
        }
        exit 0
    }
    $mode = @(if ($Snapshot) { '-d' } else { '-T', '1' })
    & $adb @target logcat "--uid=$uid" -v threadtime @mode
    exit $LASTEXITCODE
}

# Local phone tests only. Keep the public release and its signing key untouched.
$abi = (& $adb @target shell getprop ro.product.cpu.abi).Trim()
if ($abi -notin 'arm64-v8a','armeabi-v7a','x86_64') { throw "Unsupported ABI: $abi" }
$key = Join-Path $env:USERPROFILE '.android/debug.keystore'
$signer = Join-Path $sdk 'build-tools/36.0.0/apksigner.bat'
foreach ($file in @($key, $signer, 'config/production.json')) {
    if (!(Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing $file" }
}
& flutter build apk --release --split-per-abi --dart-define-from-file=config/production.json
if ($LASTEXITCODE) { exit $LASTEXITCODE }
$source = "build/app/outputs/flutter-apk/app-$abi-release.apk"
$null = New-Item -ItemType Directory -Force -Path 'build/local-phone'
$local = "build/local-phone/azkar-$abi-local-only.apk"
& $signer sign --ks $key --ks-key-alias androiddebugkey --ks-pass pass:android --out $local $source
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& $signer verify $local
if ($LASTEXITCODE) { exit $LASTEXITCODE }
# No uninstall or data clearing if Android rejects a different certificate.
& $adb @target install --no-incremental -r $local
if ($LASTEXITCODE) { throw 'Update failed. Keep the existing installation and check the signing key.' }
$epoch = (& $adb @target shell date '+%s.%3N').Trim()
Set-Content -LiteralPath 'build/local-phone/log-start.txt' -Value $epoch -Encoding ascii
& $adb @target shell am start -W -n "$package/.MainActivity"
exit $LASTEXITCODE
