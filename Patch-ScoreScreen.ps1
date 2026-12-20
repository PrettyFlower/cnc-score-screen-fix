<#
.SYNOPSIS
    Fixes the missing numbers on the C&C Remastered Collection single-player score screen.

.DESCRIPTION
    Above 120 FPS, the score screen's casualty and buildings-lost numbers stay blank. They use
    a "typewriter" text effect whose timing breaks down at high frame rates. Capping the game
    below 120 FPS (Options > Video > Target FPS) avoids the bug without any patch. This script
    is for keeping a higher frame rate: it changes one byte in ClientG.exe so the number text is
    shown instantly instead.

    It only touches the exact ClientG.exe it was written for (checked by SHA-256), keeps a
    backup next to it (ClientG.exe.orig), and checks the result.

.PARAMETER GamePath
    The CnCRemastered folder. Found from Steam if left out.

.PARAMETER Undo
    Put the original ClientG.exe back from the backup.

.EXAMPLE
    .\Patch-ScoreScreen.ps1

.EXAMPLE
    .\Patch-ScoreScreen.ps1 -Undo
#>
param(
    [string]$GamePath,
    [switch]$Undo
)

$ErrorActionPreference = 'Stop'

$OriginalHash = 'D405ED389548BE51C67740BB6309DE10A5F02BDFC86324A10C9AD3B663C08897'
$PatchedHash  = '37A8130B1EA47E365F8D21C58299469390D920B5BD71687231EA7FEA95BC996C'
$Offset       = 0x23F0F5          # "push 2" before the number text's set-mode call
$Before       = [byte[]](0x6A, 0x02)
$After        = [byte[]](0x6A, 0x00)

function Stop-WithError([string]$message) {
    Write-Host "ERROR: $message" -ForegroundColor Red
    Write-Host 'Nothing was changed.'
    exit 1
}

function Find-GamePath {
    $steam = $null
    foreach ($key in 'HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam') {
        $item = Get-ItemProperty -Path $key -ErrorAction SilentlyContinue
        if ($item -and $item.SteamPath) { $steam = $item.SteamPath; break }
        if ($item -and $item.InstallPath) { $steam = $item.InstallPath; break }
    }
    $libraries = @()
    if ($steam) {
        $libraries += $steam
        $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
        if (Test-Path $vdf) {
            foreach ($line in Get-Content $vdf) {
                if ($line -match '"path"\s+"(.+)"') { $libraries += $Matches[1] -replace '\\\\', '\' }
            }
        }
    }
    $libraries += "${env:ProgramFiles(x86)}\Steam"
    foreach ($library in $libraries | Select-Object -Unique) {
        $candidate = Join-Path $library 'steamapps\common\CnCRemastered'
        if (Test-Path (Join-Path $candidate 'ClientG.exe')) { return $candidate }
    }
    return $null
}

function Get-Sha256([string]$path) {
    return (Get-FileHash -Path $path -Algorithm SHA256).Hash
}

if (-not $GamePath) { $GamePath = Find-GamePath }
if (-not $GamePath) { Stop-WithError 'Could not find the CnCRemastered folder. Pass it with -GamePath "<folder>".' }

$exe    = Join-Path $GamePath 'ClientG.exe'
$backup = Join-Path $GamePath 'ClientG.exe.orig'
if (-not (Test-Path $exe)) { Stop-WithError "No ClientG.exe in $GamePath" }
Write-Host "Game folder: $GamePath"

if (Get-Process -Name 'ClientG' -ErrorAction SilentlyContinue) {
    Stop-WithError 'The game is running. Close it first.'
}

$hash = Get-Sha256 $exe

if ($Undo) {
    if ($hash -eq $OriginalHash) { Write-Host 'ClientG.exe is already the original. Nothing to undo.'; exit 0 }
    if (-not (Test-Path $backup)) { Stop-WithError 'No ClientG.exe.orig backup found. Use "Verify integrity of game files" in Steam instead.' }
    if ((Get-Sha256 $backup) -ne $OriginalHash) { Stop-WithError 'ClientG.exe.orig is not the expected original. Use "Verify integrity of game files" in Steam instead.' }
    try { Copy-Item -Path $backup -Destination $exe -Force }
    catch { Stop-WithError "Could not write ClientG.exe ($($_.Exception.Message)). Try running PowerShell as administrator." }
    if ((Get-Sha256 $exe) -ne $OriginalHash) { Stop-WithError 'Restore did not produce the original file. Use "Verify integrity of game files" in Steam.' }
    Write-Host 'Restored the original ClientG.exe.' -ForegroundColor Green
    exit 0
}

if ($hash -eq $PatchedHash) { Write-Host 'ClientG.exe is already patched. Nothing to do.' -ForegroundColor Green; exit 0 }
if ($hash -ne $OriginalHash) {
    Stop-WithError "ClientG.exe is not the version this patch was made for (SHA-256 $hash). The game may have been updated or modified."
}

$bytes = [System.IO.File]::ReadAllBytes($exe)
if ($bytes[$Offset] -ne $Before[0] -or $bytes[$Offset + 1] -ne $Before[1]) {
    Stop-WithError 'The bytes at the patch location are not what was expected.'
}
$bytes[$Offset + 1] = $After[1]

try {
    if (-not (Test-Path $backup) -or (Get-Sha256 $backup) -ne $OriginalHash) {
        Copy-Item -Path $exe -Destination $backup -Force
    }
    [System.IO.File]::WriteAllBytes($exe, $bytes)
}
catch { Stop-WithError "Could not write to the game folder ($($_.Exception.Message)). Try running PowerShell as administrator." }

if ((Get-Sha256 $exe) -ne $PatchedHash) {
    Copy-Item -Path $backup -Destination $exe -Force
    Stop-WithError 'The patched file did not match the expected result, so the original was put back.'
}

Write-Host 'Patched ClientG.exe. The original is saved as ClientG.exe.orig.' -ForegroundColor Green
Write-Host 'To undo: run this script with -Undo, or use "Verify integrity of game files" in Steam.'
