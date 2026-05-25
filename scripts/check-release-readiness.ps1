param(
    [switch]$SkipDeploy,
    [switch]$SkipBuild,
    [switch]$SkipMpv,
    [switch]$SkipPlaybackSmoke,
    [switch]$SkipInstallerPrepare,
    [string]$MpvPath,
    [string]$LibMpvPath,
    [string]$PlaybackMediaPath
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$PortableExe = Join-Path $ProjectRoot "dist\duck-player\duck-player.exe"
$ReleaseChecklist = Join-Path $ProjectRoot "docs\RELEASE_CHECKLIST.md"
$ReleaseNotesTemplate = Join-Path $ProjectRoot "docs\RELEASE_NOTES_TEMPLATE.md"

function Get-ProjectVersion {
    $cmakeLists = Join-Path $ProjectRoot "CMakeLists.txt"
    $content = Get-Content -LiteralPath $cmakeLists -Raw
    $match = [regex]::Match($content, "project\s*\(\s*DuckPlayer[\s\S]*?\bVERSION\s+([0-9]+(?:\.[0-9]+){1,3})", [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $match.Success) {
        throw "Could not determine Duck Player version from CMakeLists.txt."
    }

    return $match.Groups[1].Value
}

function Invoke-ReleaseStep {
    param(
        [string]$Name,
        [scriptblock]$Action
    )

    Write-Host "==> $Name"
    & $Action
    Write-Host "OK: $Name"
}

Invoke-ReleaseStep "Verify release documents" {
    if (-not (Test-Path -LiteralPath $ReleaseChecklist -PathType Leaf)) {
        throw "Missing release checklist: $ReleaseChecklist"
    }
    if (-not (Test-Path -LiteralPath $ReleaseNotesTemplate -PathType Leaf)) {
        throw "Missing release notes template: $ReleaseNotesTemplate"
    }
}

Invoke-ReleaseStep "Verify release version source" {
    $version = Get-ProjectVersion
    $versionHeaderTemplate = Join-Path $ProjectRoot "src\DuckPlayerVersion.h.in"
    $versionBumpScript = Join-Path $ProjectRoot "scripts\bump-version.ps1"
    if (-not (Test-Path -LiteralPath $versionHeaderTemplate -PathType Leaf)) {
        throw "Missing CMake-generated version header template: $versionHeaderTemplate"
    }
    if (-not (Test-Path -LiteralPath $versionBumpScript -PathType Leaf)) {
        throw "Missing release version bump helper: $versionBumpScript"
    }

    Write-Host "Project version: $version"
}

if (-not $SkipDeploy) {
    Invoke-ReleaseStep "Deploy portable build" {
        $deployArgs = @{}
        if ($SkipBuild) {
            $deployArgs.SkipBuild = $true
        }
        if ($SkipMpv) {
            $deployArgs.SkipMpv = $true
        }
        if (-not [string]::IsNullOrWhiteSpace($MpvPath)) {
            $deployArgs.MpvPath = $MpvPath
        }
        if (-not [string]::IsNullOrWhiteSpace($LibMpvPath)) {
            $deployArgs.LibMpvPath = $LibMpvPath
        }

        & (Join-Path $PSScriptRoot "deploy.ps1") @deployArgs
    }
} else {
    Invoke-ReleaseStep "Verify existing portable build" {
        if (-not (Test-Path -LiteralPath $PortableExe -PathType Leaf)) {
            throw "Portable executable not found. Run scripts\deploy.ps1 first or omit -SkipDeploy: $PortableExe"
        }
    }
}

Invoke-ReleaseStep "Check mpv runtime" {
    & (Join-Path $PSScriptRoot "check-mpv-runtime.ps1") -RequireRealPlayback
}

Invoke-ReleaseStep "Check license packaging" {
    & (Join-Path $PSScriptRoot "check-license-packaging.ps1") -Strict
}

Invoke-ReleaseStep "Smoke portable launch" {
    & (Join-Path $PSScriptRoot "smoke-portable.ps1") -SkipDeploy
}

if (-not $SkipPlaybackSmoke) {
    Invoke-ReleaseStep "Smoke playback" {
        $playbackArgs = @{
            SkipDeploy = $true
        }
        if (-not [string]::IsNullOrWhiteSpace($PlaybackMediaPath)) {
            $playbackArgs.MediaPath = $PlaybackMediaPath
        }

        & (Join-Path $PSScriptRoot "smoke-playback.ps1") @playbackArgs
    }
}

if (-not $SkipInstallerPrepare) {
    Invoke-ReleaseStep "Validate installer inputs" {
        & (Join-Path $PSScriptRoot "build-installer.ps1") -SkipDeploy -PrepareOnly
    }
}

Invoke-ReleaseStep "Package portable archive" {
    & (Join-Path $PSScriptRoot "package-portable.ps1") -SkipDeploy
}

Invoke-ReleaseStep "Generate release checksums" {
    & (Join-Path $PSScriptRoot "write-release-checksums.ps1")
}

Write-Host "Release readiness checks passed."
Write-Host "Manual release gates remain in docs\RELEASE_CHECKLIST.md."
