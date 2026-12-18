[CmdletBinding()]
param(
    [string]$AdbPath = '',
    [ValidatePattern('^[A-Za-z0-9_.]+$')]
    [string]$PackageName = 'com.keylabs.kalaya',
    [string]$Serial = '',
    [string]$OutputDirectory = ''
)

$ErrorActionPreference = 'Stop'
if (-not $AdbPath) {
    $command = Get-Command adb -ErrorAction SilentlyContinue
    if ($command) {
        $AdbPath = $command.Source
    } else {
        $AdbPath = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'
    }
}
if (-not (Test-Path -LiteralPath $AdbPath -PathType Leaf)) {
    throw 'ADB was not found. Pass -AdbPath with the Android SDK platform-tools adb.exe path.'
}

$connected = @(& $AdbPath devices)
if ($LASTEXITCODE -ne 0) { throw 'ADB could not list devices.' }
$devices = @($connected | Where-Object { $_ -match '^\S+\s+device$' } | ForEach-Object { ($_ -split '\s+')[0] })
if (-not $Serial) {
    if ($devices.Count -ne 1) {
        throw 'Connect one phone with USB debugging enabled and approve its USB debugging prompt, or pass -Serial.'
    }
    $Serial = $devices[0]
} elseif ($Serial -notin $devices) {
    throw 'The selected phone is disconnected or has not approved USB debugging.'
}

if (-not $OutputDirectory) {
    $projectDirectory = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $OutputDirectory = Join-Path $projectDirectory ".godot\android-crash-reports\$stamp-$PackageName"
}
$null = New-Item -ItemType Directory -Path $OutputDirectory -Force
$OutputDirectory = (Resolve-Path -LiteralPath $OutputDirectory).Path

function Read-Adb {
    param([string[]]$Arguments)
    @(& $AdbPath -s $Serial @Arguments 2>&1) | ForEach-Object { "$_" }
}

function Save-Adb {
    param([string]$FileName, [string[]]$Arguments)
    Read-Adb -Arguments $Arguments | Set-Content -LiteralPath (Join-Path $OutputDirectory $FileName) -Encoding utf8
}

$deviceInfo = foreach ($property in @(
    'ro.product.manufacturer', 'ro.product.model', 'ro.product.device',
    'ro.build.version.release', 'ro.build.version.sdk', 'ro.build.fingerprint',
    'ro.product.cpu.abilist', 'ro.hardware', 'ro.hardware.egl', 'ro.hardware.vulkan'
)) {
    $value = (Read-Adb -Arguments @('shell', 'getprop', $property)) -join ' '
    "$property=$value"
}
$deviceInfo += 'page_size=' + ((Read-Adb -Arguments @('shell', 'getconf', 'PAGE_SIZE')) -join ' ')
$deviceInfo | Set-Content -LiteralPath (Join-Path $OutputDirectory 'device.txt') -Encoding utf8
Save-Adb -FileName 'exit-info.txt' -Arguments @('shell', 'dumpsys', 'activity', 'exit-info', $PackageName)
Save-Adb -FileName 'app-memory.txt' -Arguments @('shell', 'dumpsys', 'meminfo', $PackageName)
Save-Adb -FileName 'package.txt' -Arguments @('shell', 'dumpsys', 'package', $PackageName)
Save-Adb -FileName 'native-crashes.txt' -Arguments @('logcat', '-d', '-b', 'crash', '-v', 'threadtime')

$pattern = [regex]::Escape($PackageName) + '|godot|AndroidRuntime|FATAL EXCEPTION|Fatal signal|tombstoned|crash_dump|vulkan|libGLES_mali|Mali|EGL|lmkd|lowmemorykiller|OutOfMemory|am_crash|am_kill|am_proc_died'
Read-Adb -Arguments @('logcat', '-d', '-b', 'main', '-b', 'system', '-b', 'events', '-t', '8000', '-v', 'threadtime') |
    Select-String -Pattern $pattern -Context 3,6 |
    Out-String -Width 500 |
    Set-Content -LiteralPath (Join-Path $OutputDirectory 'startup-filtered.txt') -Encoding utf8

Write-Output "Saved crash evidence to $OutputDirectory"
Write-Output 'This script reads existing logs. It does not install, launch, stop, uninstall, or clear data from any app.'
