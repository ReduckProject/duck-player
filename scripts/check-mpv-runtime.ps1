param(
    [string]$AppDir = "dist\duck-player",
    [string]$LibMpvPath,
    [string]$MpvPath,
    [switch]$RequireRealPlayback,
    [switch]$Json
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$AppDirPath = if ([System.IO.Path]::IsPathRooted($AppDir)) {
    $AppDir
} else {
    Join-Path $ProjectRoot $AppDir
}
$AppDirFull = [System.IO.Path]::GetFullPath($AppDirPath)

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

function Resolve-FirstExistingFile {
    param([string[]]$Candidates)

    foreach ($candidate in $Candidates) {
        $resolved = Resolve-ExistingFile -Path $candidate
        if ($resolved) {
            return $resolved
        }
    }

    return $null
}

function Get-ProjectMpvCandidates {
    $candidates = @(
        (Join-Path $ProjectRoot "build-mingw\mpv\mpv.exe"),
        (Join-Path $ProjectRoot "mpv\mpv.exe")
    )

    $projectMpvDirs = Get-ChildItem -LiteralPath $ProjectRoot -Directory -Filter "mpv-*" -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending
    foreach ($projectMpvDir in $projectMpvDirs) {
        $candidates += Join-Path $projectMpvDir.FullName "mpv.exe"
    }

    return $candidates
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

function Get-ProjectLibMpvCandidates {
    $candidates = @(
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

    return $candidates
}

function Resolve-MpvExecutable {
    $command = Get-Command mpv.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    $commandPath = if ($command) { $command.Source } else { $null }

    return Resolve-FirstExistingFile -Candidates @(
        $MpvPath,
        $env:DUCK_PLAYER_MPV,
        (Join-Path $AppDirFull "mpv.exe"),
        (Join-Path $AppDirFull "mpv\mpv.exe"),
        (Join-Path $AppDirFull "..\mpv\mpv.exe"),
        (Get-ProjectMpvCandidates),
        $commandPath
    )
}

function Resolve-LibMpv {
    param([string]$ResolvedMpvPath)

    $mpvDir = if ($ResolvedMpvPath) { Split-Path -Parent $ResolvedMpvPath } else { $null }

    return Resolve-FirstExistingFile -Candidates @(
        $LibMpvPath,
        $env:DUCK_PLAYER_LIBMPV,
        (Join-Path $AppDirFull "mpv-2.dll"),
        (Join-Path $AppDirFull "libmpv-2.dll"),
        (Join-Path $AppDirFull "mpv\mpv-2.dll"),
        (Join-Path $AppDirFull "mpv\libmpv-2.dll"),
        (Join-Path $AppDirFull "..\mpv\mpv-2.dll"),
        (Join-Path $AppDirFull "..\mpv\libmpv-2.dll"),
        (Get-ProjectLibMpvCandidates),
        (Get-LibMpvSiblingCandidates -Path $MpvPath),
        (Get-LibMpvSiblingCandidates -Path $env:DUCK_PLAYER_MPV),
        (Get-LibMpvSiblingCandidates -Path $ResolvedMpvPath)
    )
}

$resolvedMpvPath = Resolve-MpvExecutable
$resolvedLibMpvPath = Resolve-LibMpv -ResolvedMpvPath $resolvedMpvPath
$selectedBackend = if ($resolvedLibMpvPath) {
    "libmpv dynamic backend"
} elseif ($resolvedMpvPath) {
    "mpv process backend"
} else {
    "Mock backend"
}

$result = [ordered]@{
    appDir = $AppDirFull
    libmpv = $resolvedLibMpvPath
    mpv = $resolvedMpvPath
    selectedBackend = $selectedBackend
    realPlaybackAvailable = [bool]($resolvedLibMpvPath -or $resolvedMpvPath)
}

if ($Json) {
    $result | ConvertTo-Json
} else {
    $libmpvDisplay = if ($result.libmpv) { $result.libmpv } else { "not found" }
    $mpvDisplay = if ($result.mpv) { $result.mpv } else { "not found" }
    Write-Host "App dir: $($result.appDir)"
    Write-Host "libmpv: $libmpvDisplay"
    Write-Host "mpv.exe: $mpvDisplay"
    Write-Host "Selected backend: $($result.selectedBackend)"
}

if ($RequireRealPlayback -and -not $result.realPlaybackAvailable) {
    throw "No mpv runtime found. Install mpv, set DUCK_PLAYER_LIBMPV/DUCK_PLAYER_MPV, or deploy a bundled mpv runtime."
}
