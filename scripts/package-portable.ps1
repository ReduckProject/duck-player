param(
    [switch]$SkipDeploy,
    [switch]$SkipBuild,
    [switch]$SkipMpv,
    [string]$MpvPath,
    [string]$LibMpvPath,
    [string]$OutputPath
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$PortableDir = Join-Path $ProjectRoot "dist\duck-player"
$PortableExe = Join-Path $PortableDir "duck-player.exe"
$PortableLicense = Join-Path $PortableDir "LICENSE.md"
$PortableNotice = Join-Path $PortableDir "THIRD_PARTY_NOTICES.md"
$ReleaseDir = Join-Path $ProjectRoot "dist\release"

Add-Type -AssemblyName System.IO.Compression.FileSystem

function Get-ProjectVersion {
    $cmakeLists = Join-Path $ProjectRoot "CMakeLists.txt"
    $content = Get-Content -LiteralPath $cmakeLists -Raw
    $match = [regex]::Match($content, "project\s*\(\s*DuckPlayer[\s\S]*?\bVERSION\s+([0-9]+(?:\.[0-9]+){1,3})", [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $match.Success) {
        throw "Could not determine Duck Player version from CMakeLists.txt."
    }

    return $match.Groups[1].Value
}

function Get-OutputArchivePath {
    param([string]$Path)

    if ([string]::IsNullOrWhiteSpace($Path)) {
        $version = Get-ProjectVersion
        return [System.IO.Path]::GetFullPath((Join-Path $ReleaseDir "DuckPlayer-$version-portable.zip"))
    }

    if ([System.IO.Path]::IsPathRooted($Path)) {
        return [System.IO.Path]::GetFullPath($Path)
    }

    return [System.IO.Path]::GetFullPath((Join-Path $ProjectRoot $Path))
}

if (-not $SkipDeploy) {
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

if (-not (Test-Path -LiteralPath $PortableExe -PathType Leaf)) {
    throw "Portable executable not found. Run scripts\deploy.ps1 first or omit -SkipDeploy: $PortableExe"
}
if (-not (Test-Path -LiteralPath $PortableLicense -PathType Leaf)) {
    throw "Portable output is missing LICENSE.md: $PortableLicense"
}
if (-not (Test-Path -LiteralPath $PortableNotice -PathType Leaf)) {
    throw "Portable output is missing THIRD_PARTY_NOTICES.md: $PortableNotice"
}

$archivePath = Get-OutputArchivePath -Path $OutputPath
$archiveDir = Split-Path -Parent $archivePath
New-Item -ItemType Directory -Path $archiveDir -Force | Out-Null

if (Test-Path -LiteralPath $archivePath -PathType Leaf) {
    Remove-Item -LiteralPath $archivePath -Force
}

Compress-Archive -LiteralPath $PortableDir -DestinationPath $archivePath -CompressionLevel Optimal

if (-not (Test-Path -LiteralPath $archivePath -PathType Leaf)) {
    throw "Portable archive was not created: $archivePath"
}

$archive = [System.IO.Compression.ZipFile]::OpenRead($archivePath)
try {
    $entryNames = @($archive.Entries | ForEach-Object { $_.FullName.Replace("/", "\") })
    foreach ($requiredEntry in @("duck-player\duck-player.exe", "duck-player\LICENSE.md", "duck-player\THIRD_PARTY_NOTICES.md")) {
        if ($entryNames -notcontains $requiredEntry) {
            throw "Portable archive is missing required entry: $requiredEntry"
        }
    }
} finally {
    $archive.Dispose()
}

Write-Host "Portable archive created: $archivePath"
