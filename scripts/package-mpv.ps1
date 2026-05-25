param(
    [string]$DestinationDir = "dist\duck-player\mpv",
    [string]$MpvPath,
    [string]$LibMpvPath,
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
        (Join-Path $ProjectRoot "mpv\mpv.exe")
    )

    $projectMpvDirs = Get-ChildItem -LiteralPath $ProjectRoot -Directory -Filter "mpv-*" -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending
    foreach ($projectMpvDir in $projectMpvDirs) {
        $candidates += Join-Path $projectMpvDir.FullName "mpv.exe"
    }

    $candidates += @(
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

function Get-LibMpvSiblingCandidates {
    param([string]$Path)

    if (-not $Path) {
        return @()
    }

    $directory = Split-Path -Parent $Path
    if (-not $directory) {
        return @()
    }

    return @(
        (Join-Path $directory "mpv-2.dll"),
        (Join-Path $directory "libmpv-2.dll")
    )
}

function Resolve-LibMpvPath {
    param(
        [string]$ExplicitPath,
        [string]$ResolvedMpvPath
    )

    $candidates = @()

    if ($ExplicitPath) {
        $candidates += $ExplicitPath
    }

    if ($env:DUCK_PLAYER_LIBMPV) {
        $candidates += $env:DUCK_PLAYER_LIBMPV
    }

    $candidates += @(
        (Join-Path $ProjectRoot "build-mingw\mpv\mpv-2.dll"),
        (Join-Path $ProjectRoot "build-mingw\mpv\libmpv-2.dll"),
        (Join-Path $ProjectRoot "mpv\mpv-2.dll"),
        (Join-Path $ProjectRoot "mpv\libmpv-2.dll")
    )

    $projectMpvDirs = Get-ChildItem -LiteralPath $ProjectRoot -Directory -Filter "mpv-*" -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending
    foreach ($projectMpvDir in $projectMpvDirs) {
        $candidates += Join-Path $projectMpvDir.FullName "mpv-2.dll"
        $candidates += Join-Path $projectMpvDir.FullName "libmpv-2.dll"
    }

    $candidates += Get-LibMpvSiblingCandidates -Path $MpvPath
    $candidates += Get-LibMpvSiblingCandidates -Path $env:DUCK_PLAYER_MPV
    $candidates += Get-LibMpvSiblingCandidates -Path $ResolvedMpvPath

    foreach ($candidate in $candidates) {
        $resolved = Resolve-ExistingFile -Path $candidate
        if ($resolved) {
            return $resolved
        }
    }

    return $null
}

$ResolvedMpvPath = Resolve-MpvPath -ExplicitPath $MpvPath
$ResolvedLibMpvPath = Resolve-LibMpvPath -ExplicitPath $LibMpvPath -ResolvedMpvPath $ResolvedMpvPath

if (-not $ResolvedMpvPath -and -not $ResolvedLibMpvPath) {
    $message = "No mpv runtime found. Install mpv, set DUCK_PLAYER_MPV/DUCK_PLAYER_LIBMPV, pass -MpvPath/-LibMpvPath, put runtime files in build-mingw\mpv, or unpack mpv-* at the project root."
    if ($Required) {
        throw $message
    }

    Write-Warning $message
    return
}

$SourceDirFull = if ($ResolvedMpvPath) {
    [System.IO.Path]::GetFullPath((Split-Path -Parent $ResolvedMpvPath))
} else {
    $null
}

if ($SourceDirFull -and $SourceDirFull.Equals($DestinationFull, [System.StringComparison]::OrdinalIgnoreCase)) {
    Write-Host "mpv executable runtime already in destination: $DestinationFull"
    $SourceDirFull = $null
} elseif (Test-Path $DestinationFull) {
    Remove-Item -LiteralPath $DestinationFull -Recurse -Force
}

New-Item -ItemType Directory -Force -Path $DestinationFull | Out-Null

if ($SourceDirFull) {
    Get-ChildItem -LiteralPath $SourceDirFull -File | ForEach-Object {
        if ($_.Extension -ine ".pdb") {
            Copy-Item -LiteralPath $_.FullName -Destination $DestinationFull
        }
    }
}

if ($ResolvedLibMpvPath) {
    Copy-Item -LiteralPath $ResolvedLibMpvPath -Destination $DestinationFull
}

$optionalDirs = @("portable_config", "scripts", "fonts", "shaders")
foreach ($dir in $optionalDirs) {
    if ($SourceDirFull) {
        $sourceSubdir = Join-Path $SourceDirFull $dir
        if (Test-Path $sourceSubdir) {
            Copy-Item -LiteralPath $sourceSubdir -Destination (Join-Path $DestinationFull $dir) -Recurse
        }
    }
}

if ($ResolvedMpvPath) {
    Write-Host "Packaged mpv executable runtime from: $ResolvedMpvPath"
}
if ($ResolvedLibMpvPath) {
    Write-Host "Packaged libmpv runtime from: $ResolvedLibMpvPath"
}
Write-Host "mpv runtime destination: $DestinationFull"
