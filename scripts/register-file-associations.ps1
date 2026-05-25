[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$AppPath = "dist\duck-player\duck-player.exe",
    [string[]]$Extensions = @(".mp4", ".mkv", ".mov", ".avi", ".webm", ".mp3", ".flac", ".wav", ".aac", ".ogg"),
    [switch]$MakeDefault
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$AppPathFull = if ([System.IO.Path]::IsPathRooted($AppPath)) {
    [System.IO.Path]::GetFullPath($AppPath)
} else {
    [System.IO.Path]::GetFullPath((Join-Path $ProjectRoot $AppPath))
}

if (-not (Test-Path -LiteralPath $AppPathFull -PathType Leaf)) {
    throw "Duck Player executable not found: $AppPathFull"
}

$ProgId = "DuckPlayer.Media"
$ApplicationName = "duck-player.exe"
$ApplicationPath = "HKCU:\Software\Classes\Applications\$ApplicationName"
$ProgIdPath = "HKCU:\Software\Classes\$ProgId"
$OpenCommand = "`"$AppPathFull`" `"%1`""
$IconPath = "$AppPathFull,0"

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

function Ensure-RegistryKey {
    param([string]$Path)

    if ($PSCmdlet.ShouldProcess($Path, "Create registry key")) {
        New-Item -Path $Path -Force | Out-Null
    }
}

function Get-HkcuSubKeyPath {
    param([string]$Path)

    if (-not $Path.StartsWith("HKCU:\", [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "Only HKCU registry paths are supported: $Path"
    }

    return $Path.Substring("HKCU:\".Length).Replace("/", "\")
}

function Set-RegistryDefaultValue {
    param(
        [string]$Path,
        [string]$Value
    )

    if ($PSCmdlet.ShouldProcess($Path, "Set default registry value")) {
        $subKeyPath = Get-HkcuSubKeyPath -Path $Path
        $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($subKeyPath, $true)
        try {
            $key.SetValue("", $Value, [Microsoft.Win32.RegistryValueKind]::String)
        } finally {
            $key.Dispose()
        }
    }
}

function Set-RegistryStringValue {
    param(
        [string]$Path,
        [string]$Name,
        [string]$Value
    )

    if ($PSCmdlet.ShouldProcess("$Path\$Name", "Set registry string value")) {
        New-Item -Path $Path -Force | Out-Null
        New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType String -Force | Out-Null
    }
}

function Set-RegistryNoneValue {
    param(
        [string]$Path,
        [string]$Name
    )

    if ($PSCmdlet.ShouldProcess("$Path\$Name", "Set registry value")) {
        $subKeyPath = Get-HkcuSubKeyPath -Path $Path
        $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($subKeyPath, $true)
        try {
            $key.SetValue($Name, [byte[]]@(), [Microsoft.Win32.RegistryValueKind]::None)
        } finally {
            $key.Dispose()
        }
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
        Write-Warning "Registered file associations, but shell refresh notification failed: $($_.Exception.Message)"
    }
}

Set-RegistryDefaultValue -Path $ProgIdPath -Value "Duck Player media"
Set-RegistryDefaultValue -Path (Join-Path $ProgIdPath "DefaultIcon") -Value $IconPath
Set-RegistryDefaultValue -Path (Join-Path $ProgIdPath "shell\open\command") -Value $OpenCommand

Ensure-RegistryKey -Path $ApplicationPath
Set-RegistryStringValue -Path $ApplicationPath -Name "FriendlyAppName" -Value "Duck Player"
Set-RegistryDefaultValue -Path (Join-Path $ApplicationPath "shell\open\command") -Value $OpenCommand

$registeredExtensions = @()
foreach ($extension in $Extensions) {
    $normalized = Normalize-Extension -Extension $extension
    if (-not $normalized) {
        continue
    }

    $extensionPath = "HKCU:\Software\Classes\$normalized"
    Ensure-RegistryKey -Path $extensionPath
    Set-RegistryNoneValue -Path (Join-Path $extensionPath "OpenWithProgids") -Name $ProgId
    Ensure-RegistryKey -Path (Join-Path $extensionPath "OpenWithList\$ApplicationName")

    if ($MakeDefault) {
        Set-RegistryDefaultValue -Path $extensionPath -Value $ProgId
    }

    $registeredExtensions += $normalized
}

Notify-ShellAssociationChanged

Write-Host "Registered Duck Player for: $($registeredExtensions -join ', ')"
Write-Host "Executable: $AppPathFull"
if (-not $MakeDefault) {
    Write-Host "Duck Player was added as an Open With option. Pass -MakeDefault to request default associations where Windows allows it."
}
