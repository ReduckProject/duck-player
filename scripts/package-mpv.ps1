param(
    [string]$DestinationDir = "dist\duck-player\mpv",
    [string]$MpvPath,
    [switch]$Required
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$ProjectRootFull = [System.IO.Path]::GetFullPath($ProjectRoot)
$DestinationPath = if ([System.IO.Path]::IsPathRooted($DestinationDir)) {
    $DestinationDir
} else {
    Join-Path $ProjectRoot $DestinationDir
}
$DestinationFull = [System.IO.Path]::GetFullPath($DestinationPath)

if (-not $DestinationFull.StartsWith("$ProjectRootFull\", [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "Refusing to package mpv outside project root: $DestinationFull"
}

function Resolve-ExistingFile {
    param([string]$Path)

    if (-not $Path -or -not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return $null
    }

    $item = Get-Item -LiteralPath $Path
    if ($item.LinkType -and $item.Target) {
        $target = if ($item.Target -is [array]) { $item.Target[0] } else { $item.Target }
        if (-not [System.IO.Path]::IsPathRooted($target)) {
            $target = Join-Path $item.DirectoryName $target
        }

        if (Test-Path -LiteralPath $target -PathType Leaf) {
            return (Get-Item -LiteralPath $target).FullName
        }
    }

    return $item.FullName
}

function Resolve-MpvPath {
    param([string]$ExplicitPath)

    $candidates = @()

    if ($ExplicitPath) {
        $candidates += $ExplicitPath
    }

    if ($env:DUCK_PLAYER_MPV) {
        $candidates += $env:DUCK_PLAYER_MPV
    }

    $command = Get-Command mpv.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($command) {
        $candidates += $command.Source
    }

    $candidates += @(
        (Join-Path $ProjectRoot "build-mingw\mpv\mpv.exe"),
        "$env:LOCALAPPDATA\Microsoft\WinGet\Links\mpv.exe",
        "$env:LOCALAPPDATA\Programs\mpv\mpv.exe",
        "$env:ProgramFiles\mpv\mpv.exe",
        "${env:ProgramFiles(x86)}\mpv\mpv.exe"
    )

    foreach ($candidate in $candidates) {
        $resolved = Resolve-ExistingFile -Path $candidate
        if ($resolved) {
            return $resolved
        }
    }

    return $null
}

$ResolvedMpvPath = Resolve-MpvPath -ExplicitPath $MpvPath

if (-not $ResolvedMpvPath) {
    $message = "mpv.exe not found. Install mpv, set DUCK_PLAYER_MPV, pass -MpvPath, or put mpv.exe in build-mingw\mpv."
    if ($Required) {
        throw $message
    }

    Write-Warning $message
    return
}

$SourceDir = Split-Path -Parent $ResolvedMpvPath
$SourceDirFull = [System.IO.Path]::GetFullPath($SourceDir)

if ($SourceDirFull.Equals($DestinationFull, [System.StringComparison]::OrdinalIgnoreCase)) {
    Write-Host "mpv runtime already in destination: $DestinationFull"
    return
}

if (Test-Path $DestinationFull) {
    Remove-Item -LiteralPath $DestinationFull -Recurse -Force
}

New-Item -ItemType Directory -Path $DestinationFull | Out-Null

Get-ChildItem -LiteralPath $SourceDirFull -File | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination $DestinationFull
}

$optionalDirs = @("portable_config", "scripts", "fonts", "shaders")
foreach ($dir in $optionalDirs) {
    $sourceSubdir = Join-Path $SourceDirFull $dir
    if (Test-Path $sourceSubdir) {
        Copy-Item -LiteralPath $sourceSubdir -Destination (Join-Path $DestinationFull $dir) -Recurse
    }
}

Write-Host "Packaged mpv runtime from: $ResolvedMpvPath"
Write-Host "mpv runtime destination: $DestinationFull"
