param(
    [switch]$SkipBuild,
    [switch]$SkipDeploy,
    [switch]$SkipMpv,
    [switch]$PrepareOnly,
    [string]$MpvPath,
    [string]$LibMpvPath,
    [string]$IsccPath,
    [string]$Version
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$InstallerScript = Join-Path $ProjectRoot "installer\duck-player.iss"
$DeployDir = Join-Path $ProjectRoot "dist\duck-player"
$DeployExe = Join-Path $DeployDir "duck-player.exe"
$LicenseFile = Join-Path $DeployDir "LICENSE.md"
$NoticeFile = Join-Path $DeployDir "THIRD_PARTY_NOTICES.md"
$InstallerOutputDir = Join-Path $ProjectRoot "dist\installer"

function Get-ProjectVersion {
    $cmakeLists = Join-Path $ProjectRoot "CMakeLists.txt"
    $content = Get-Content -LiteralPath $cmakeLists -Raw
    $match = [regex]::Match($content, "project\s*\(\s*DuckPlayer[\s\S]*?\bVERSION\s+([0-9]+(?:\.[0-9]+){1,3})", [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $match.Success) {
        throw "Could not determine Duck Player version from CMakeLists.txt."
    }

    return $match.Groups[1].Value
}

if ([string]::IsNullOrWhiteSpace($Version)) {
    $Version = Get-ProjectVersion
}

$ExpectedInstaller = Join-Path $InstallerOutputDir "DuckPlayer-$Version-Setup.exe"

function Resolve-Iscc {
    param([string]$ExplicitPath)

    $candidates = @()
    if (-not [string]::IsNullOrWhiteSpace($ExplicitPath)) {
        $candidates += $ExplicitPath
    }
    if (-not [string]::IsNullOrWhiteSpace($env:ISCC_PATH)) {
        $candidates += $env:ISCC_PATH
    }

    $command = Get-Command "ISCC.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($command) {
        $candidates += $command.Source
    }

    $candidates += @(
        "C:\Program Files (x86)\Inno Setup 6\ISCC.exe",
        "C:\Program Files\Inno Setup 6\ISCC.exe"
    )

    foreach ($candidate in $candidates) {
        if ([string]::IsNullOrWhiteSpace($candidate)) {
            continue
        }

        $resolved = [System.IO.Path]::GetFullPath($candidate)
        if (Test-Path -LiteralPath $resolved -PathType Leaf) {
            return $resolved
        }
    }

    return $null
}

if (-not (Test-Path -LiteralPath $InstallerScript -PathType Leaf)) {
    throw "Installer script not found: $InstallerScript"
}

if (-not $SkipDeploy) {
    $deployArgs = @()
    if ($SkipBuild) {
        $deployArgs += "-SkipBuild"
    }
    if ($SkipMpv) {
        $deployArgs += "-SkipMpv"
    }
    if (-not [string]::IsNullOrWhiteSpace($MpvPath)) {
        $deployArgs += "-MpvPath"
        $deployArgs += $MpvPath
    }
    if (-not [string]::IsNullOrWhiteSpace($LibMpvPath)) {
        $deployArgs += "-LibMpvPath"
        $deployArgs += $LibMpvPath
    }

    & (Join-Path $PSScriptRoot "deploy.ps1") @deployArgs
}

if (-not (Test-Path -LiteralPath $DeployExe -PathType Leaf)) {
    throw "Portable executable not found. Run scripts\deploy.ps1 first or omit -SkipDeploy: $DeployExe"
}
if (-not (Test-Path -LiteralPath $LicenseFile -PathType Leaf)) {
    throw "Portable output is missing LICENSE.md: $LicenseFile"
}
if (-not (Test-Path -LiteralPath $NoticeFile -PathType Leaf)) {
    throw "Portable output is missing THIRD_PARTY_NOTICES.md: $NoticeFile"
}

New-Item -ItemType Directory -Path $InstallerOutputDir -Force | Out-Null

if ($PrepareOnly) {
    Write-Host "Installer inputs are ready."
    Write-Host "Installer script: $InstallerScript"
    Write-Host "Portable source: $DeployDir"
    Write-Host "Expected installer: $ExpectedInstaller"
    return
}

$resolvedIscc = Resolve-Iscc -ExplicitPath $IsccPath
if (-not $resolvedIscc) {
    throw "Inno Setup compiler not found. Install Inno Setup 6, put ISCC.exe on PATH, set ISCC_PATH, or pass -IsccPath."
}

& $resolvedIscc "/DAppVersion=$Version" $InstallerScript
if ($LASTEXITCODE -ne 0) {
    throw "Inno Setup compiler failed with exit code $LASTEXITCODE."
}

if (-not (Test-Path -LiteralPath $ExpectedInstaller -PathType Leaf)) {
    throw "Installer build finished, but expected output was not found: $ExpectedInstaller"
}

Write-Host "Installer created: $ExpectedInstaller"
