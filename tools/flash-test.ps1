# SPDX-License-Identifier: GPL-2.0-only
# M0 smoke test for the raphael port: boot our kernel without writing a
# partition, with the dtbo partition erased first (raphael's ABL would
# otherwise merge Xiaomi's overlay into our device tree and override it).
#
# Usage:  .\flash-test.ps1 -BootImg <path to boot.img>
#         .\flash-test.ps1 -BootImg <path> -Flash     # write boot partition
#         .\flash-test.ps1 -Restore                   # put dtbo/boot back
param(
    [string]$BootImg,
    [switch]$Flash,
    [switch]$Restore,
    [string]$Adb = 'C:\adb\adb.exe',
    [string]$Fastboot = 'C:\adb\fastboot.exe'
)

$ErrorActionPreference = 'Stop'
$backup = Join-Path $PSScriptRoot '..\device-dump\backup\raphael-backup'

function Say($m) { Write-Host "== $m" -ForegroundColor Cyan }

if ($Restore) {
    Say 'restoring dtbo and boot from the dumps'
    & $Fastboot flash dtbo (Join-Path $backup 'dtbo.img')
    if ($Flash) { & $Fastboot flash boot (Join-Path $backup 'boot.img') }
    & $Fastboot reboot
    exit $LASTEXITCODE
}

if (-not $BootImg) { throw 'pass -BootImg <path to boot.img>' }
if (-not (Test-Path $BootImg)) { throw "${BootImg}: missing" }

Say "boot image: $BootImg"
Say 'device check'
# -join first: -notmatch on an array returns the non-matching elements, which
# makes the test read backwards.
$devices = ((& $Adb devices 2>&1) -join "`n")
if ($devices -notmatch '\tdevice|\sdevice\b') { throw 'no adb device; plug the phone in with USB debugging on' }

Say 'rebooting to bootloader'
& $Adb reboot bootloader
Start-Sleep -Seconds 8

Say 'waiting for fastboot'
$ok = $false
for ($i = 0; $i -lt 30; $i++) {
    $fb = & $Fastboot devices 2>$null
    if ($fb -match '\S') { $ok = $true; break }
    Start-Sleep -Seconds 2
}
if (-not $ok) { throw 'fastboot never appeared; hold power+vol-down to enter it manually' }
& $Fastboot devices

Say 'erasing dtbo (restore later with -Restore)'
& $Fastboot erase dtbo

if ($Flash) {
    Say 'writing boot partition'
    & $Fastboot flash boot $BootImg
} else {
    Say 'booting the image from memory (no partition is written)'
    & $Fastboot boot $BootImg
}

Say 'now watch the USB serial port at 115200: it should say "rescue: shell on ttyGS0"'
Say 'if nothing happens, power-cycle back to MIUI, then run with -Restore'
