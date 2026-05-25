[CmdletBinding(SupportsShouldProcess)]
param(
    [string[]]$Extensions = @(".mp4", ".mkv", ".mov", ".avi", ".webm", ".mp3", ".flac", ".wav", ".aac", ".ogg"),
    [switch]$RemoveDefaults
)

$ErrorActionPreference = "Stop"

$ProgId = "DuckPlayer.Media"
$ApplicationName = "duck-player.exe"
$ApplicationPath = "HKCU:\Software\Classes\Applications\$ApplicationName"
$ProgIdPath = "HKCU:\Software\Classes\$ProgId"

function Normalize-Extension {
    param([string]$Extension)

    $normalized = $Extension.Trim().ToLowerInvariant()
    if ($normalized.Length -eq 0) {
        return $null
    }
    if (-not $normalized.StartsWith(".")) {
        $normalized = ".$normalized"
    }

    return $normalized
}

function Remove-RegistryValueIfPresent {
    param(
        [string]$Path,
        [string]$Name
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        return
    }

    if ($PSCmdlet.ShouldProcess("$Path\$Name", "Remove registry value")) {
        Remove-ItemProperty -LiteralPath $Path -Name $Name -ErrorAction SilentlyContinue
    }
}

function Remove-RegistryKeyIfPresent {
    param([string]$Path)

    if (-not (Test-Path -LiteralPath $Path)) {
        return
    }

    if ($PSCmdlet.ShouldProcess($Path, "Remove registry key")) {
        Remove-Item -LiteralPath $Path -Recurse -Force
    }
}

function Remove-RegistryDefaultIfMatches {
    param(
        [string]$Path,
        [string]$ExpectedValue
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        return
    }

    $key = Get-Item -LiteralPath $Path
    $currentValue = $key.GetValue("")
    if ($currentValue -ne $ExpectedValue) {
        return
    }

    if ($PSCmdlet.ShouldProcess($Path, "Remove default registry value")) {
        $key.DeleteValue("", $false)
    }
}

function Notify-ShellAssociationChanged {
    if ($WhatIfPreference) {
        return
    }

    try {
        Add-Type @"
using System;
using System.Runtime.InteropServices;

public static class ShellChangeNotify {
    [DllImport("shell32.dll")]
    public static extern void SHChangeNotify(int eventId, uint flags, IntPtr item1, IntPtr item2);
}
"@ -ErrorAction Stop
        [ShellChangeNotify]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero)
    } catch {
        Write-Warning "Removed file associations, but shell refresh notification failed: $($_.Exception.Message)"
    }
}

foreach ($extension in $Extensions) {
    $normalized = Normalize-Extension -Extension $extension
    if (-not $normalized) {
        continue
    }

    $extensionPath = "HKCU:\Software\Classes\$normalized"
    Remove-RegistryValueIfPresent -Path (Join-Path $extensionPath "OpenWithProgids") -Name $ProgId
    Remove-RegistryKeyIfPresent -Path (Join-Path $extensionPath "OpenWithList\$ApplicationName")

    if ($RemoveDefaults) {
        Remove-RegistryDefaultIfMatches -Path $extensionPath -ExpectedValue $ProgId
    }
}

if (Test-Path -LiteralPath $ApplicationPath) {
    if ($PSCmdlet.ShouldProcess($ApplicationPath, "Remove Duck Player application registration")) {
        Remove-Item -LiteralPath $ApplicationPath -Recurse -Force
    }
}

if (Test-Path -LiteralPath $ProgIdPath) {
    if ($PSCmdlet.ShouldProcess($ProgIdPath, "Remove Duck Player ProgID registration")) {
        Remove-Item -LiteralPath $ProgIdPath -Recurse -Force
    }
}

Notify-ShellAssociationChanged

Write-Host "Unregistered Duck Player file association entries."
if (-not $RemoveDefaults) {
    Write-Host "Default extension values were left untouched. Pass -RemoveDefaults to remove defaults that still point to DuckPlayer.Media."
}
