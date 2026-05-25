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

function Get-HkcuSubKeyPath {
    param([string]$Path)

    if (-not $Path.StartsWith("HKCU:\", [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "Only HKCU registry paths are supported: $Path"
    }

    return $Path.Substring("HKCU:\".Length).Replace("/", "\")
}

function Remove-RegistryDefaultIfMatches {
    param(
        [string]$Path,
        [string]$ExpectedValue
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        return
    }

    if ($PSCmdlet.ShouldProcess($Path, "Remove default registry value")) {
        $subKeyPath = Get-HkcuSubKeyPath -Path $Path
        $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($subKeyPath, $true)
        if (-not $key) {
            return
        }

        try {
            $currentValue = $key.GetValue("")
            if ($currentValue -eq $ExpectedValue) {
                $key.DeleteValue("", $false)
            }
        } finally {
            $key.Dispose()
        }
    }
}

function Test-ProgIdStillReferenced {
    $classesRoot = "HKCU:\Software\Classes"
    if (-not (Test-Path -LiteralPath $classesRoot)) {
        return $false
    }

    $extensionKeys = Get-ChildItem -LiteralPath $classesRoot -ErrorAction SilentlyContinue |
        Where-Object { $_.PSChildName.StartsWith(".") }

    foreach ($extensionKey in $extensionKeys) {
        $key = Get-Item -LiteralPath $extensionKey.PSPath
        if ($key.GetValue("") -eq $ProgId) {
            return $true
        }

        $openWithProgIdsPath = Join-Path $extensionKey.PSPath "OpenWithProgids"
        if (-not (Test-Path -LiteralPath $openWithProgIdsPath)) {
            continue
        }

        $openWithKey = Get-Item -LiteralPath $openWithProgIdsPath
        if ($openWithKey.GetValueNames() -contains $ProgId) {
            return $true
        }
    }

    return $false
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

$progIdStillReferenced = Test-ProgIdStillReferenced
if ($progIdStillReferenced) {
    Write-Host "Duck Player application registration was kept because extension entries still reference $ProgId."
} else {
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
}

Notify-ShellAssociationChanged

Write-Host "Unregistered Duck Player file association entries."
if (-not $RemoveDefaults) {
    Write-Host "Default extension values were left untouched. Pass -RemoveDefaults to remove defaults that still point to DuckPlayer.Media."
}
